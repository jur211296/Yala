//
//  BudgetAlertService.swift
//  Yala
//
//  Service for checking budgets and sending alerts when thresholds are crossed.
//

import Foundation
import SwiftData

/// Service for checking budgets and sending alerts when thresholds are crossed
@MainActor
@Observable
final class BudgetAlertService {
    static let shared = BudgetAlertService()

    private var modelContext: ModelContext?
    private var isChecking = false
    private let tracker: BudgetAlertTracker

    /// Sustituye el envío real (`NotificationService.sendNotification`) en tests.
    /// Mismo contrato: `true` = iOS aceptó el request.
    var sendOverride: ((_ budgetName: String, _ threshold: Int, _ spent: Double, _ limit: Double, _ currencyCode: String) async -> Bool)?

    private init() {
        self.tracker = .shared
    }

    /// Init de test — tracker aislado (`BudgetAlertTracker(defaults:)`). No usar en producción.
    init(tracker: BudgetAlertTracker) {
        self.tracker = tracker
    }

    func setContext(_ context: ModelContext?) {
        self.modelContext = context
    }

    // MARK: - Main Check Method

    /// Check all budgets with alerts enabled and notify if thresholds crossed
    func checkBudgetsAndNotify() async {
        // Card p0iu: los presupuestos PERSONALES no avisan en «Solo grupos»; los de grupo van por `GroupBudgetAlertService`.
        guard !PersonalRemindersPause.isPaused() else { return }
        // Check global toggle first (default false, enabled via onboarding)
        let globalEnabled = UserDefaults.standard.bool(forKey: "budgetAlertsEnabled")
        guard globalEnabled else { return }

        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }

        guard let context = modelContext else { return }

        // 1. Fetch budgets with alerts enabled
        let descriptor = FetchDescriptor<Budget>(
            predicate: #Predicate { $0.isActive && $0.alertEnabled }
        )

        let budgets: [Budget]
        do {
            budgets = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("BudgetAlertService: Error fetching budgets: \(error)")
            #endif
            return
        }

        guard !budgets.isEmpty else { return }

        // 2. Fetch transactions within budget periods (not all history)
        let earliestDate = budgets.compactMap { budget -> Date? in
            // Desde el inicio del DÍA: el único cuenta días enteros (`BudgetPeriodInterval.unique`) y su
            // fecha guardada puede llevar hora; desde la hora se perderían los gastos de esa mañana.
            if let start = budget.startDate { return Calendar.current.startOfDay(for: start) }
            return Calendar.current.date(byAdding: .year, value: -1, to: Date.now)
        }.min() ?? Calendar.current.date(byAdding: .year, value: -1, to: Date.now) ?? Date.now
        let capturedDate = earliestDate
        let txDescriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.date >= capturedDate }
        )
        let transactions: [TransactionItem]
        do {
            transactions = try context.fetch(txDescriptor)
        } catch {
            #if DEBUG
            print("BudgetAlertService: Error fetching transactions: \(error)")
            #endif
            return
        }

        // 3. Check each budget
        // Neteo del bridge de grupos construido UNA vez del set amplio recién fetcheado.
        let adjustment = GroupBridgeStatsAdjustment.build(from: transactions, context: context)
        for budget in budgets {
            await checkBudget(budget, transactions: transactions, adjustment: adjustment)
        }
        // Avisos inteligentes (2.4, lote 3): a punto de pasarte, ritmo alto y buena racha, con lo ya leído.
        await AvisosInteligentesMotor.evaluarYEnviar(
            budgets: budgets, transacciones: transactions, ajuste: adjustment, tracker: tracker)
    }

    // MARK: - Budget Check

    private func checkBudget(_ budget: Budget, transactions: [TransactionItem], adjustment: GroupBridgeStatsAdjustment = .none) async {
        // Parse configured thresholds
        guard let thresholdsString = budget.alertThresholds else { return }
        // Con los avisos inteligentes encendidos, un presupuesto mensual se queda solo con el 100 % (2.4, lote 3).
        let configuredThresholds = AvisosInteligentesAjuste.umbralesEfectivos(Set(
            thresholdsString.split(separator: ",").compactMap { component -> Int? in
                let trimmed = component.trimmingCharacters(in: .whitespaces)
                guard let value = Int(trimmed) else {
                    #if DEBUG
                    print("BudgetAlertService: Warning — unparseable threshold component: '\(component)'")
                    #endif
                    return nil
                }
                return value
            }
        ), inteligentesEncendidos: AvisosInteligentesMotor.aplicaA(periodType: budget.periodType))
        guard !configuredThresholds.isEmpty else { return }

        // Calculate spending
        let interval = getCurrentPeriodInterval(for: budget)
        let checked = BudgetsViewModel.calculateSpendingChecked(
            budget: budget, transactions: transactions, interval: interval, adjustment: adjustment)
        let spending = checked.spent

        // El límite del período con la regla del presupuesto (`LimiteDelPresupuesto`), la cifra de las pantallas.
        let limite = LimiteDelPresupuesto.delPeriodo(budget, intervalo: interval)
        let limit = limite.limite
        guard limit > 0 else { return }
        let percentage = (spending / limit) * 100.0

        // Get period key and check for new thresholds
        let periodKey = tracker.periodKey(for: budget)
        let newThresholds = tracker.getNewThresholds(
            budgetID: budget.id,
            periodKey: periodKey,
            currentPercentage: percentage,
            configuredThresholds: configuredThresholds
        )

        // Get currency for notification
        let currencyCode = budget.currencyCode

        await notifyCrossedThresholds(
            budgetID: budget.id,
            budgetName: budget.name,
            periodKey: periodKey,
            newThresholds: newThresholds,
            spent: spending,
            limit: limit,
            currencyCode: currencyCode,
            approximateMagnitude: checked.approximateMagnitude,
            limitApproximateMagnitude: limite.magnitudAproximada
        )
    }

    /// Marca los thresholds cruzados y envía UNA notificación (la del más alto cruzado).
    ///
    /// Asimetría DELIBERADA del marcado:
    /// - Los thresholds cruzados PERO NO enviados (todos menos el más alto) se marcan
    ///   INCONDICIONALMENTE: su supresión es la intención anti-spam — no queremos avisos
    ///   separados 50/75/90 del mismo período cuando un salto los cruzó todos de golpe.
    /// - El threshold efectivamente ENVIADO (el más alto) se marca SOLO con entrega confirmada
    ///   por iOS (`sendNotification -> Bool`, paridad con `ScheduledPaymentNotificationService`):
    ///   un fallo silencioso — permisos revocados, wipe personal armado, throttle de iOS — no
    ///   debe suprimir el alerta del período; el próximo check lo reintenta.
    ///
    /// Extraído de `checkBudget` como seam de test (el marcado del enviado queda gateado por
    /// la entrega, verificable sin `ModelContext` ni `Date.now`).
    func notifyCrossedThresholds(
        budgetID: UUID,
        budgetName: String,
        periodKey: String,
        newThresholds: [Int],
        spent: Double,
        limit: Double,
        currencyCode: String,
        approximateMagnitude: Double = 0,
        limitApproximateMagnitude: Double = 0
    ) async {
        guard let maxThreshold = newThresholds.max() else { return }

        // Cruzados-pero-no-enviados: supresión intencional (solo se avisa del más alto).
        for threshold in newThresholds where threshold != maxThreshold {
            tracker.markNotified(budgetID: budgetID, periodKey: periodKey, threshold: threshold)
        }

        // El enviado (el más alto): marca solo tras entrega confirmada.
        let delivered = await sendNotification(
            budgetID: budgetID,
            budgetName: budgetName,
            periodKey: periodKey,
            threshold: maxThreshold,
            spent: spent,
            limit: limit,
            currencyCode: currencyCode,
            approximateMagnitude: approximateMagnitude,
            limitApproximateMagnitude: limitApproximateMagnitude
        )
        if delivered {
            tracker.markNotified(budgetID: budgetID, periodKey: periodKey, threshold: maxThreshold)
        }
    }

    // MARK: - Period Interval (uses current date, not ViewModel state)

    /// Calcula el intervalo del período actual. `now` se inyecta opcionalmente
    /// en tests para hacer el resultado determinístico (sin depender de `Date.now`).
    func getCurrentPeriodInterval(for budget: Budget, now: Date = .now) -> DateInterval {
        // Mismo periodo que el Panel e Insights: cierra en su último segundo (`BudgetPeriodInterval`).
        BudgetPeriodInterval.current(for: budget, now: now, calendar: userConfiguredCalendar())
    }

    // MARK: - Notifications

    /// Envía la notificación del threshold. Retorna `true` si iOS aceptó el request
    /// (`NotificationService.sendNotification -> Bool`) — el llamador gatea el dedup con ese valor.
    private func sendNotification(
        budgetID: UUID,
        budgetName: String,
        periodKey: String,
        threshold: Int,
        spent: Double,
        limit: Double,
        currencyCode: String,
        approximateMagnitude: Double,
        limitApproximateMagnitude: Double = 0
    ) async -> Bool {
        if let override = sendOverride {
            return await override(budgetName, threshold, spent, limit, currencyCode)
        }

        let message = Self.notificationBody(
            budgetName: budgetName, threshold: threshold, spent: spent, limit: limit, currencyCode: currencyCode,
            approximateMagnitude: approximateMagnitude, limitApproximateMagnitude: limitApproximateMagnitude)

        // Solo la notificación, en el acto y también con Yala delante: la tarjeta en vivo de presupuesto se quitó porque
        // repetía lo mismo (YAL-689).
        // Título «Presupuestos» y el nombre solo en el cuerpo, que ya lo trae; el toque abre ESE presupuesto
        // (UX 2.2 · L9-5). Antes llevaba solo «budgets» y abría la lista, a veces en otra pestaña.
        return await NotificationService.shared.sendNotification(
            title: Self.notificationTitle,
            body: message,
            deepLink: BudgetAlertRouting.deepLink(for: budgetID),
            identifier: Self.notificationIdentifier(budgetID: budgetID, periodKey: periodKey, threshold: threshold)
        )
    }

    /// Uno por presupuesto, período y umbral. Con los avisos de iOS denegados la entrega falla y se reintenta con cada
    /// gasto: el del texto cambiaba con el importe, y cada intento dejaba otra fila en Bandeja › Avisos.
    static func notificationIdentifier(budgetID: UUID, periodKey: String, threshold: Int) -> String {
        "budgetAlert.\(budgetID.uuidString.lowercased()).\(periodKey).\(threshold)"
    }

    /// El texto del aviso. Lo gastado y el límite llevan «≈» si lo que salió de una tasa aproximada pesa en su cifra: la
    /// regla de la fila de Presupuestos (`ApproximateMarkThreshold`, YAL-698).
    static func notificationBody(
        budgetName: String, threshold: Int, spent: Double, limit: Double, currencyCode: String,
        approximateMagnitude: Double, limitApproximateMagnitude: Double
    ) -> String {
        let symbol = CurrencyUtils.symbol(for: currencyCode)
        func amount(_ value: Double, approximate: Double) -> String {
            let mark = ApproximateMarkThreshold.marks(approximate: approximate, total: value) ? "≈ " : ""
            return "\(mark)\(symbol)\(value.formatted(.number.precision(.fractionLength(0...2))))"
        }
        let spentStr = amount(spent, approximate: approximateMagnitude)
        let limitStr = amount(limit, approximate: limitApproximateMagnitude)

        switch threshold {
        case 50: return L10n.Budgets.alertMessage50(budgetName, spentStr, limitStr)
        case 75: return L10n.Budgets.alertMessage75(budgetName, spentStr, limitStr)
        case 90: return L10n.Budgets.alertMessage90(budgetName, spentStr, limitStr)
        case 100: return L10n.Budgets.alertMessage100(budgetName, spentStr, limitStr)
        default: return "\(budgetName): \(threshold)%"
        }
    }

    /// El título de toda alerta de presupuesto.
    static var notificationTitle: String {
        L10n.Planning.budgets
    }
}

// MARK: - Calendar Extensions

