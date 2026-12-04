//
//  ReferenciaNotaCurvaYFotoPreLote9.swift
//  YalaTests / Eficiencia9NotaCurvaYFoto
//
//  Copias CONGELADAS del código previo al lote 9 de eficiencia (28-nov-2026), tal cual estaban en `origin/2.3` en
//  `4e693d4502`, con el tipo renombrado: la nota de salud (`FinancialScoreCalculator` → `NotaDeSaludPreLote9`, con sus
//  alertas `FinancialScoreAlertsLogic` → `AlertasNotaPreLote9`), la curva (`TrendDataProcessor` → `CurvaPreLote9`) y el
//  armado de la proyección (`ProjectedFlowBuilder.build(_:context:motor:)` → `ArmadoProyeccionPreLote9.build`, al día
//  con `785dc62a3f`: el PR de arreglos del flujo de caja le sumó el rótulo de los ingresos fijos detectados). Las
//  pruebas de paridad comparan el código nuevo contra estas copias. No se tocan: si una cambia, deja de ser el antes.
//  Lo único añadido es `@MainActor` en cada tipo: en la app lo daba el aislamiento por defecto del target.
//

import Foundation
import SwiftData

@testable import Yala

// swiftlint:disable all

// MARK: - Nota de salud, tal cual

@MainActor
enum NotaDeSaludPreLote9 {

    /// La parte que más sube el total si llega a 100 (UX 2.2 · L3-14): lo que le falta, por su peso. No siempre es la
    /// de nota más baja: con Presupuestos 80 y Ritmo 75, Presupuestos suma 8 puntos y Ritmo 6,25. A igualdad, la de nota
    /// más baja. `nil` si no hay ninguna con nota o si todas van bien (90 o más).
    static func weakestPart(of score: FinancialScore) -> FinancialScoreDetailKind? {
        let parts: [(FinancialScoreDetailKind, Int?, Double)] = [
            (.budget, score.budget, weightBudget),
            (.activity, score.activity, weightRhythm),
            (.bills, score.bills, weightCommitments),
            (.savings, score.savings, weightSavings)
        ]
        let candidates = parts.compactMap { kind, value, weight -> (FinancialScoreDetailKind, Int, Double)? in
            guard let value, value < 90 else { return nil }
            return (kind, value, Double(100 - value) * weight)
        }
        let best = candidates.max { lhs, rhs in
            lhs.2 == rhs.2 ? lhs.1 > rhs.1 : lhs.2 < rhs.2
        }
        return best?.0
    }

    // MARK: - Tuning

    /// Pesos del composite (re-normalizados cuando algún sub-score es `nil`). Visibles: la hoja de la nota los enseña
    /// (UX 2.2 · L3-14), y así no pueden divergir de lo que se calcula.
    /// Con «Lo que te queda» (lote 2 de la nota de salud) las tres de siempre conservan su proporción (40 : 25 : 35):
    /// sin la parte nueva, la nota es exactamente la de antes.
    static let weightBudget       = 0.32
    static let weightRhythm       = 0.20
    static let weightCommitments  = 0.28
    static let weightSavings      = 0.20

    // Lo que te queda: 20 % o más de lo que entró vale 100; de 0 a 20 %, de 50 a 100 en línea; gastar más de lo que entra
    // baja de 50 con una pendiente suave y un suelo de 30, el de un presupuesto (lote 2, «no desanimar»).
    static let savingsFullRate  = 0.20
    static let savingsFloor     = 30

    /// Partes con datos que hacen falta para dar una nota (decisión 9 de la revisión 2.3, PN-2 · A: «dos de tres»).
    /// Con una sola, la nota era esa parte re-ponderada al 100 % y daba 100 con dos registros.
    static let minimumPartsForTotal = 2

    // Presupuestos: rozar el límite al final del ciclo resta 3. Pasarse resta según cuánto (lote 1 de la nota de
    // salud): 100 − 70 × exceso², con el exceso sobre el límite topado en el doble. Pasarse un 10 % resta 1; un 50 %, 18;
    // el doble, 70 → 30, que es el suelo de UN presupuesto: ninguno solo hunde la nota total.
    private static let budgetPenaltyNearAndLate  = 3
    static let budgetOverspendCurve              = 70.0
    static let budgetOverspendFloor              = 30

    // Ritmo: 3 días de gracia y luego 8 puntos por día, en línea recta. score = 100 − max(0, hueco − 3) × 8.
    // El hueco incluye los días desde el último registro hasta hoy en un período en curso (lote 1 de la nota de salud).
    static let rhythmGraceDays = 3
    static let rhythmSlope     = 8

    // Cobertura: ratio del saldo proyectado vs pendientes que produce score 100.
    private static let coverageFullMargin = 1.0  // 0..1× ⇒ 70..100; ≥1× ⇒ 100.

    // MARK: - Public API

    /// Computes the composite financial score for the selected period.
    ///
    /// - Parameters:
    ///   - transactions: Todas las transacciones (filtradas internamente por período/buckets).
    ///   - budgets: Presupuestos activos.
    ///   - scheduledPayments: Pagos programados (filtrados por `isActive` aquí).
    ///   - accounts: Cuentas (para `LiveBalanceCalculator` en Compromisos).
    ///   - paidAmounts: Mapa `[paymentID: [PaidOccurrenceInfo]]` para el rango del período.
    ///   - period: Período seleccionado por el usuario.
    ///   - customRange: Rango cuando `period == .custom`.
    ///   - preferredCurrencyCode: Moneda preferida (Compromisos convierte montos al TC actual).
    ///   - converter: `CurrencyConverting` (default `.shared`).
    ///   - now: Fecha de referencia (inyectable para tests).
    ///   - calendar: Calendar para month/day boundaries.
    static func calculate(
        transactions: [TransactionItem],
        budgets: [Budget],
        scheduledPayments: [ScheduledPayment],
        accounts: [Account],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        period: DetailPeriod,
        customRange: DateInterval? = nil,
        preferredCurrencyCode: String,
        converter: CurrencyConverting = CurrencyConverter.shared,
        now: Date = .now,
        calendar: Calendar = .current,
        includeBridgedGroupTx: Bool = true,
        adjustment: GroupBridgeStatsAdjustment = .none,
        coverageAccounts: [Account]? = nil,
        countsSavings: Bool = true,
        indice: IndiceFechasMovimientos<TransactionItem>? = nil
    ) -> FinancialScore {
        let plan = Self.plan(
            transactions: transactions, budgets: budgets, scheduledPayments: scheduledPayments, accounts: accounts,
            paidAmounts: paidAmounts, period: period, customRange: customRange,
            preferredCurrencyCode: preferredCurrencyCode, converter: converter, now: now, calendar: calendar,
            includeBridgedGroupTx: includeBridgedGroupTx, adjustment: adjustment, coverageAccounts: coverageAccounts,
            countsSavings: countsSavings, indice: indice
        )
        plan.pasos.forEach { $0() }
        return plan.resultado()
    }

    /// La nota por partes (lote 4 de eficiencia, 26-nov-2026): `pasos` calcula cada parte (presupuesto, ritmo,
    /// compromisos, lo que te queda, alertas) y `resultado` las junta. `calculate` los corre seguidos; el Panel cede el
    /// hilo entre uno y otro (`CesionDelHilo`), porque con 16.004 movimientos la nota entera era un bloque de más de un
    /// segundo. Mismos pasos y en el mismo orden: la misma nota.
    struct Plan {
        let pasos: [() -> Void]
        let resultado: () -> FinancialScore
    }

    /// Lo que cada paso deja calculado.
    @MainActor
    private final class Partes {
        var budget: Int?
        var rhythm: Int?
        var commitments: Int?
        var savingsFigures: SavingsFigures?
        var alerts = FinancialScoreAlerts()
    }

    static func plan(
        transactions: [TransactionItem],
        budgets: [Budget],
        scheduledPayments: [ScheduledPayment],
        accounts: [Account],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        period: DetailPeriod,
        customRange: DateInterval? = nil,
        preferredCurrencyCode: String,
        converter: CurrencyConverting = CurrencyConverter.shared,
        now: Date = .now,
        calendar: Calendar = .current,
        includeBridgedGroupTx: Bool = true,
        adjustment: GroupBridgeStatsAdjustment = .none,
        coverageAccounts: [Account]? = nil,
        countsSavings: Bool = true,
        indice: IndiceFechasMovimientos<TransactionItem>? = nil
    ) -> Plan {
        // `indice` (lote 4 de eficiencia, 26-nov-2026): los movimientos de un intervalo sin recorrer el historial entero.
        // Devuelve los mismos elementos y en el mismo orden que el filtro por ese intervalo, así que cada parte de la nota
        // da la misma cifra con él o sin él (`YalaTests/EficienciaRecalculoPanel/`). Con 16.004 movimientos y 24
        // presupuestos, cada ciclo de cada presupuesto recorría los 16 mil.
        let movimientosEn: ((DateInterval) -> [TransactionItem])? = indice.map { indice in { indice.elementos(en: $0) } }
        let interval = period.dateInterval(customRange: customRange, now: now)
        let intervalTransactions = (movimientosEn?(interval) ?? transactions).filter {
            interval.contains($0.date) && BridgedTransactionFilter.shouldInclude(
                splitExpenseID: $0.splitExpenseID,
                splitSettlementID: $0.splitSettlementID,
                includeGroupsToggle: includeBridgedGroupTx
            )
        }

        let partes = Partes()
        let pasoPresupuesto: () -> Void = {
        partes.budget = calculateBudget(
            budgets: budgets,
            transactions: transactions,
            interval: interval,
            now: now,
            calendar: calendar,
            adjustment: adjustment,
            movimientosEn: movimientosEn
        )
        }
        let pasoRitmo: () -> Void = {
        partes.rhythm = calculateRhythm(
            transactions: intervalTransactions,
            lastRecordDate: lastRecordDate(
                transactions: transactions,
                interval: interval,
                now: now,
                includeBridgedGroupTx: includeBridgedGroupTx,
                indice: indice
            ),
            interval: interval,
            period: period,
            now: now,
            calendar: calendar
        )
        }
        let pasoCompromisos: () -> Void = {
        partes.commitments = calculateCommitments(
            scheduledPayments: scheduledPayments,
            paidAmounts: paidAmounts,
            transactions: transactions,
            accounts: coverageAccounts ?? Self.coverageAccounts(accounts, scope: .fromDefaults()),
            interval: interval,
            period: period,
            preferredCurrencyCode: preferredCurrencyCode,
            converter: converter,
            now: now,
            calendar: calendar,
            adjustment: adjustment,
            movimientosEn: movimientosEn
        )
        }
        let pasoLoQueTeQueda: () -> Void = {
        partes.savingsFigures = countsSavings
            ? Self.savingsFigures(
                transactions: transactions,
                accounts: accounts,
                interval: interval,
                currencyCode: preferredCurrencyCode,
                includeBridgedGroupTx: includeBridgedGroupTx,
                adjustment: adjustment,
                converter: converter,
                now: now,
                calendar: calendar,
                movimientosEn: movimientosEn
            )
            : nil
        }
        let pasoAlertas: () -> Void = {
        partes.alerts = AlertasNotaPreLote9.alerts(
            transactions: transactions,
            budgets: budgets,
            accounts: accounts,
            periodInterval: interval,
            now: now,
            calendar: calendar,
            adjustment: adjustment,
            converter: converter,
            movimientosEn: movimientosEn
        )
        }
        return Plan(
            pasos: [pasoPresupuesto, pasoRitmo, pasoCompromisos, pasoLoQueTeQueda, pasoAlertas],
            resultado: {
                let savings = partes.savingsFigures?.rate.map { savingsScore(rate: $0) }
                let total = computeTotal(
                    budget: partes.budget, rhythm: partes.rhythm, commitments: partes.commitments, savings: savings
                )
                return FinancialScore(total: total, budget: partes.budget, activity: partes.rhythm,
                                      bills: partes.commitments, savings: savings,
                                      savingsFigures: savings == nil ? nil : partes.savingsFigures, alerts: partes.alerts)
            }
        )
    }

    // MARK: - Weighted total con re-normalización

    /// «Lo que te queda» no cuenta para el mínimo de partes (PN-2: «dos de tres» sigue siendo de las tres de siempre): se
    /// suma a una nota que ya existe, pero no la desbloquea. Con solo registros e ingresos no hay nota todavía.
    private static func computeTotal(budget: Int?, rhythm: Int?, commitments: Int?, savings: Int? = nil) -> Int? {
        let partsWithData = [budget, rhythm, commitments].compactMap { $0 }.count
        guard partsWithData >= minimumPartsForTotal else { return nil }

        var weightedSum: Double = 0
        var totalWeight: Double = 0

        if let budget {
            weightedSum += Double(budget) * weightBudget
            totalWeight += weightBudget
        }
        if let rhythm {
            weightedSum += Double(rhythm) * weightRhythm
            totalWeight += weightRhythm
        }
        if let commitments {
            weightedSum += Double(commitments) * weightCommitments
            totalWeight += weightCommitments
        }
        if let savings {
            weightedSum += Double(savings) * weightSavings
            totalWeight += weightSavings
        }
        guard totalWeight > 0 else { return nil }

        let raw = weightedSum / totalWeight
        return clamp(Int(raw.rounded()))
    }

    // MARK: - Lo que te queda (lote 2 de la nota de salud)

    /// La nota de la parte a partir de la tasa (lo que queda sobre lo que entró). 20 % o más → 100; 0 % → 50;
    /// gastar un 20 % más de lo que entra → 30, que es el suelo.
    static func savingsScore(rate: Double) -> Int {
        guard rate.isFinite else { return savingsFloor }
        if rate >= savingsFullRate { return 100 }
        if rate >= 0 { return clamp(Int((50 + 50 * rate / savingsFullRate).rounded())) }
        return max(savingsFloor, clamp(Int((50 + 100 * rate).rounded())))
    }

    /// Lo que entró y salió en el período con la regla del hero del Panel (`HeroBucketsCalculator`: con signo, la
    /// categoría manda, sin ajustes de saldo, con «mi parte» de Grupos), sobre todas las cuentas que guardan su historial
    /// y sin filtros de sesión: la nota no depende de lo que esté filtrado. En un período en curso, hasta el final de hoy
    /// (lo fechado después no ha pasado). `nil` si no entró nada.
    static func savingsFigures(
        transactions: [TransactionItem],
        accounts: [Account],
        interval: DateInterval,
        currencyCode: String,
        includeBridgedGroupTx: Bool,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting,
        now: Date = .now,
        calendar: Calendar,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> SavingsFigures? {
        let endOfToday = calendar.date(byAdding: DateComponents(day: 1, second: -1), to: calendar.startOfDay(for: now))
            ?? now
        guard interval.start <= endOfToday else { return nil }
        let upToToday = DateInterval(start: interval.start, end: min(interval.end, endOfToday))
        let eligible = Set(accounts.filter(\.keepsHistory).map(\.persistentModelID))
        // Solo cuentan las filas de `upToToday` (el resto cae fuera de los dos intervalos del hero; el anterior es vacío):
        // con `movimientosEn` (lote 4) no se recorre el historial entero, y la suma sale en el mismo orden.
        let rows = (movimientosEn?(upToToday) ?? transactions).filter {
            BridgedTransactionFilter.shouldInclude(
                splitExpenseID: $0.splitExpenseID,
                splitSettlementID: $0.splitSettlementID,
                includeGroupsToggle: includeBridgedGroupTx
            )
        }
        let buckets = HeroBucketsCalculator.calculate(
            transactions: rows,
            monthInterval: upToToday,
            prevInterval: DateInterval(start: .distantPast, duration: 0),
            periodInterval: upToToday,
            eligibleAccountIDs: eligible,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )
        guard buckets.periodIncome > 0 else { return nil }
        return SavingsFigures(income: buckets.periodIncome, expense: buckets.periodExpense,
                              incomeIsApproximate: buckets.periodIncomeApproximate,
                              expenseIsApproximate: buckets.periodExpenseApproximate,
                              isApproximate: buckets.periodNetApproximate)
    }

    // MARK: - Budget sub-score (period-aware con buckets ponderados)

    private static func calculateBudget(
        budgets: [Budget],
        transactions: [TransactionItem],
        interval: DateInterval,
        now: Date,
        calendar: Calendar,
        adjustment: GroupBridgeStatsAdjustment,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> Int? {
        guard !budgets.isEmpty else { return nil }

        var bucketScores: [Int] = []

        for budget in budgets {
            guard budget.limitAmount > 0 else { continue }
            let buckets = generateBuckets(for: budget, withinInterval: interval, calendar: calendar)
            for bucket in buckets {
                guard bucketIsValid(bucket, for: budget, calendar: calendar) else { continue }
                // El gasto se cuenta en el bucket CERRADO en su último segundo: `bucket` termina en la
                // medianoche del siguiente y un gasto de ese instante contaba en los dos.
                let closed = BudgetPeriodInterval.closing(bucket, calendar: calendar)
                let spending = BudgetsViewModel.calculateSpending(
                    budget: budget,
                    transactions: movimientosEn?(closed) ?? transactions,
                    interval: closed,
                    adjustment: adjustment
                )
                let score = scoreForBucket(
                    spending: spending,
                    limit: budget.limitAmount,
                    bucket: bucket,
                    now: now,
                    calendar: calendar
                )
                bucketScores.append(score)
            }
        }

        guard !bucketScores.isEmpty else { return nil }
        let avg = bucketScores.reduce(0, +) / bucketScores.count
        return clamp(avg)
    }

    /// Para `unique`, el bucket = rango del propio budget. Para los demás, cuenta el período en el que se creó y los
    /// siguientes: un presupuesto creado a mitad de mes cuenta en la nota desde ya y, si ya se pasó, la baja (decisión
    /// de Jürgen del 22-nov-2026). Hasta entonces esperaba al período siguiente y la nota salía 100 con el presupuesto
    /// pasado. Los períodos enteros anteriores a su creación no cuentan: no se gastó contra este límite. Interno: la
    /// hoja de Salud financiera lo usa para la historia de cada presupuesto.
    static func bucketIsValid(
        _ bucket: DateInterval, for budget: Budget, calendar: Calendar
    ) -> Bool {
        if budget.periodType == BudgetPeriodType.unique.rawValue {
            return true
        }
        let createdDay = calendar.startOfDay(for: budget.createdAt)
        return bucket.end > createdDay
    }

    /// Buckets aplicables al período según `budget.periodType`.
    private static func generateBuckets(
        for budget: Budget, withinInterval interval: DateInterval, calendar: Calendar
    ) -> [DateInterval] {
        guard let periodType = BudgetPeriodType(rawValue: budget.periodType) else { return [] }
        switch periodType {
        case .monthly:
            return enumerateBuckets(component: .month, interval: interval, calendar: calendar)
        case .weekly:
            return enumerateBuckets(component: .weekOfYear, interval: interval, calendar: calendar)
        case .yearly:
            return enumerateBuckets(component: .year, interval: interval, calendar: calendar)
        case .unique:
            guard let start = budget.startDate, let end = budget.endDate,
                  calendar.startOfDay(for: start) <= calendar.startOfDay(for: end) else { return [] }
            // Días enteros, como en Presupuestos (`BudgetPeriodInterval.unique`).
            let bucket = BudgetPeriodInterval.unique(start: start, end: end, calendar: calendar)
            return interval.intersects(bucket) ? [bucket] : []
        }
    }

    /// Genera todos los ciclos `component` que intersectan `interval`.
    private static func enumerateBuckets(
        component: Calendar.Component, interval: DateInterval, calendar: Calendar
    ) -> [DateInterval] {
        var result: [DateInterval] = []
        guard var cycleStart = calendar.dateInterval(of: component, for: interval.start)?.start else {
            return []
        }
        while cycleStart < interval.end {
            guard let cycle = calendar.dateInterval(of: component, for: cycleStart) else { break }
            result.append(cycle)
            guard let next = calendar.date(byAdding: component, value: 1, to: cycleStart) else { break }
            cycleStart = next
        }
        return result
    }

    /// La nota de un ciclo de un presupuesto.
    /// - Hasta el límite: 100; entre el 90 % y el 100 % con menos del 30 % del ciclo por delante, 97.
    /// - Pasado el límite: `overspendScore` (curva suave, suelo 30).
    private static func scoreForBucket(
        spending: Double, limit: Double, bucket: DateInterval, now: Date, calendar: Calendar
    ) -> Int {
        let ratio = spending / limit
        if ratio > 1.0 { return overspendScore(ratio: ratio) }

        let totalDays = max(1, calendar.dateComponents([.day], from: bucket.start, to: bucket.end).day ?? 30)
        let isClosed = bucket.end <= now
        let daysElapsed = max(0, calendar.dateComponents([.day], from: bucket.start, to: now).day ?? 0)
        let daysRemaining = max(0, totalDays - daysElapsed)
        let remainingRatio = isClosed ? 0 : Double(daysRemaining) / Double(totalDays)

        if ratio >= 0.9, remainingRatio < 0.3 {
            return 100 - budgetPenaltyNearAndLate
        }
        return 100
    }

    /// Pasarse de un presupuesto pesa según cuánto: `100 − 70 × exceso²`, con el exceso (lo gastado sobre el límite,
    /// en veces el límite) topado en 1 y la nota en 30. Pasarse un poco casi no resta; el castigo fuerte llega cerca
    /// del doble. Interno para los tests.
    static func overspendScore(ratio: Double) -> Int {
        let excess = min(max(ratio - 1.0, 0), 1.0)
        let raw = 100.0 - budgetOverspendCurve * excess * excess
        return max(budgetOverspendFloor, clamp(Int(raw.rounded())))
    }

    // MARK: - Rhythm sub-score (antes Activity)

    /// El último día con un registro real (sin ajustes de saldo ni transferencias) hasta el fin del período y hasta
    /// hoy, mirando TODO el historial: quien dejó de registrar antes de que empezara el período sigue teniendo un
    /// hueco que cuenta. `nil` si nunca registró nada.
    private static func lastRecordDate(
        transactions: [TransactionItem],
        interval: DateInterval,
        now: Date,
        includeBridgedGroupTx: Bool,
        indice: IndiceFechasMovimientos<TransactionItem>? = nil
    ) -> Date? {
        let limit = min(interval.end, now)
        // Con el índice, del más nuevo hacia atrás hasta el primero que cuenta: la misma fecha que el máximo del filtro.
        if let indice, indice.tieneIndice, indice.count == transactions.count {
            return indice.ultimaFecha(hasta: limit) {
                $0.balanceAdjustmentType == nil && BridgedTransactionFilter.shouldInclude(
                    splitExpenseID: $0.splitExpenseID,
                    splitSettlementID: $0.splitSettlementID,
                    includeGroupsToggle: includeBridgedGroupTx
                )
            }
        }
        return transactions
            .filter {
                $0.balanceAdjustmentType == nil && $0.date <= limit && BridgedTransactionFilter.shouldInclude(
                    splitExpenseID: $0.splitExpenseID,
                    splitSettlementID: $0.splitSettlementID,
                    includeGroupsToggle: includeBridgedGroupTx
                )
            }
            .map(\.date)
            .max()
    }

    private static func calculateRhythm(
        transactions: [TransactionItem],
        lastRecordDate: Date?,
        interval: DateInterval,
        period: DetailPeriod,
        now: Date,
        calendar: Calendar
    ) -> Int? {
        // Sin ordenar los movimientos (lote 4 de eficiencia): el hueco sale de los DÍAS con registro, y cada día se calcula
        // una vez. Ordenar los 16 mil por fecha (leída de SwiftData en cada comparación) era la mitad del ritmo.
        let nonAdjustment = transactions.filter { $0.balanceAdjustmentType == nil }
        let days = Set(nonAdjustment.map { calendar.startOfDay(for: $0.date) })

        // Período en curso: el hueco desde el último registro hasta hoy también cuenta (lote 1 de la nota de salud).
        // Hoy no cuenta como día sin registrar: aún no ha terminado.
        let trailingGap: Int? = {
            guard interval.start <= now, now <= interval.end, let lastRecordDate else { return nil }
            let days = calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: lastRecordDate), to: calendar.startOfDay(for: now)
            ).day ?? 0
            return max(0, days - 1)
        }()
        guard !nonAdjustment.isEmpty || trailingGap != nil else { return nil }

        let useMonthlyAvg = shouldUseMonthlyAverage(
            period: period, interval: interval, calendar: calendar
        )

        let gap: Double
        if useMonthlyAvg {
            var monthlyGaps = computeMonthlyMaxGaps(days: days, calendar: calendar)
            // El hueco hasta hoy entra en el mes en curso, entero.
            if let trailingGap {
                let currentMonth = calendar.dateComponents([.year, .month], from: now)
                monthlyGaps[currentMonth] = max(monthlyGaps[currentMonth] ?? 0, trailingGap)
            }
            guard !monthlyGaps.isEmpty else { return nil }
            gap = Double(monthlyGaps.values.reduce(0, +)) / Double(monthlyGaps.count)
        } else {
            gap = Double(max(computeMaxGap(days: days, calendar: calendar), trailingGap ?? 0))
        }

        return rhythmScore(gap: gap)
    }

    /// 3 días de gracia y luego 8 puntos por día, sin saltos. Interno para los tests.
    static func rhythmScore(gap: Double) -> Int {
        let raw = 100.0 - max(0.0, gap - Double(rhythmGraceDays)) * Double(rhythmSlope)
        return clamp(Int(raw.rounded()))
    }

    /// Períodos multi-mes ⇒ promedio de gaps mensuales (evita que un gap antiguo
    /// aplaste el score absoluto).
    private static func shouldUseMonthlyAverage(
        period: DetailPeriod, interval: DateInterval, calendar: Calendar
    ) -> Bool {
        switch period {
        case .thisYear, .lastYear, .allTime: return true
        case .custom:
            let months = calendar.dateComponents([.month], from: interval.start, to: interval.end).month ?? 0
            return months >= 2
        default: return false
        }
    }

    /// maxGap en días entre transacciones consecutivas (excluye balance adjustments).
    /// Días consecutivos = 0 días sin registrar.
    static func computeMaxGap(
        days: Set<Date>, calendar: Calendar
    ) -> Int {
        let unique = days.sorted()
        guard unique.count > 1 else { return 0 }
        var maxGap = 0
        for i in 1..<unique.count {
            let diff = calendar.dateComponents([.day], from: unique[i-1], to: unique[i]).day ?? 0
            maxGap = max(maxGap, diff - 1)
        }
        return maxGap
    }

    /// Agrupa los días con registro por `(year, month)` y devuelve el maxGap de cada mes. El mes de un día es el de sus
    /// movimientos (el inicio del día cae en el mismo mes). Meses sin transacciones no contribuyen.
    static func computeMonthlyMaxGaps(
        days: Set<Date>, calendar: Calendar
    ) -> [DateComponents: Int] {
        let grouped = Dictionary(grouping: days) { day -> DateComponents in
            calendar.dateComponents([.year, .month], from: day)
        }
        return grouped.mapValues { computeMaxGap(days: Set($0), calendar: calendar) }
    }

    // MARK: - Commitments sub-score (antes Bills)

    private static func calculateCommitments(
        scheduledPayments: [ScheduledPayment],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        transactions: [TransactionItem],
        accounts: [Account],
        interval: DateInterval,
        period: DetailPeriod,
        preferredCurrencyCode: String,
        converter: CurrencyConverting,
        now: Date,
        calendar: Calendar,
        adjustment: GroupBridgeStatsAdjustment,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> Int? {
        if isShortPeriod(period) { return nil }

        let active = scheduledPayments.filter {
            $0.isActive && $0.transactionType != TransactionType.income.rawValue
        }
        guard !active.isEmpty else { return nil }

        // Compromisos opera sobre el CICLO NATURAL completo del período (no
        // truncado a hoy como hace `period.dateInterval` para `.thisMonth`/
        // `.thisYear`). Si el usuario está a mitad de mes y miramos `thisMonth`,
        // los pagos pendientes del resto del mes deben contar.
        let cmtInterval = Self.commitmentsInterval(
            period: period, fallback: interval, now: now, calendar: calendar
        )

        // 1. Cobertura
        let pendingTotal = sumPendingPayments(
            active: active,
            paidAmounts: paidAmounts,
            interval: cmtInterval,
            preferredCurrencyCode: preferredCurrencyCode,
            converter: converter,
            calendar: calendar
        )
        // `accounts` llega ya recortado a «Tu dinero hoy» (`coverageAccounts`): sin tarjetas de crédito, como la hoja.
        // La cobertura cuenta TODO lo apuntado, también lo fechado en el futuro, y no el saldo de hoy de la pantalla
        // (`LiveBalanceCalculator.TodayCutoff`). Lo pendiente descuenta lo ya pagado con un movimiento enlazado aunque
        // su fecha sea futura: el alquiler apuntado hoy para el día 25 no está ni en el saldo de hoy ni en lo pendiente,
        // y con el saldo de hoy la cobertura salía mejor de lo real en su importe (review del 2026-10-18).
        let liveBalance = LiveBalanceCalculator.liveBalance(
            accounts: accounts,
            transactions: transactions,
            preferredCurrencyCode: preferredCurrencyCode,
            asOf: .distantFuture,
            converter: converter
        )
        let coverageScore = computeCoverageScore(
            liveBalance: liveBalance, pendingTotal: pendingTotal
        )

        // 2. Carga
        let income = sumIncomeTransactions(
            movimientosEn?(cmtInterval) ?? transactions,
            interval: cmtInterval,
            currencyCode: preferredCurrencyCode,
            adjustment: adjustment,
            converter: converter
        )
        let loadScore = computeLoadScore(
            commitmentsTotal: pendingTotal, income: income
        )

        let composite = (coverageScore + loadScore) / 2.0
        return clamp(Int(composite.rounded()))
    }

    /// Intervalo natural del período para Compromisos. `.thisWeek` → semana
    /// completa; `.thisMonth` → mes calendario completo (no truncado a hoy);
    /// `.thisYear` → año completo. Otros períodos retornan el `fallback` recibido
    /// (ya cerrado, móvil hasta hoy o sin fin).
    /// Lo usa también «Lo que te falta pagar» de Estadísticas › Resumen
    /// (`InsightsCalculator`, decisión A de Jürgen del 2026-10-27: hasta el fin del período).
    /// Aquí `.thisWeek` no llega: la puntuación descarta los períodos cortos antes.
    static func commitmentsInterval(
        period: DetailPeriod, fallback: DateInterval, now: Date = .now, calendar: Calendar = .current
    ) -> DateInterval {
        // El mes y el año naturales de `Calendar` acaban en la medianoche del siguiente, y `DateInterval` es cerrado: un
        // pago que vence el día 1 del mes siguiente contaba como compromiso de este. Acaban en 23:59:59.
        func closed(_ interval: DateInterval) -> DateInterval {
            DateInterval(start: interval.start, end: max(interval.start, interval.end.addingTimeInterval(-1)))
        }
        switch period {
        case .thisWeek:
            guard let weekInterval = calendar.dateInterval(of: .weekOfYear, for: now) else { return fallback }
            return closed(weekInterval)
        case .thisMonth:
            guard let monthInterval = calendar.dateInterval(of: .month, for: now) else { return fallback }
            return closed(monthInterval)
        case .thisYear:
            guard let yearInterval = calendar.dateInterval(of: .year, for: now) else { return fallback }
            return closed(yearInterval)
        default:
            return fallback
        }
    }

    private static func computeCoverageScore(liveBalance: Double, pendingTotal: Double) -> Double {
        if pendingTotal <= 0 { return 100 }
        let projected = liveBalance - pendingTotal
        if projected < 0 {
            // Negativo: ratio en (-∞, 0). ratio = -1 ⇒ score 0.
            let ratio = projected / pendingTotal
            return max(0, 50 + ratio * 50)
        }
        // Positivo: 0 ⇒ 70, hasta margin 1.0× ⇒ 100.
        let ratio = projected / pendingTotal
        return min(100, 70 + min(ratio, coverageFullMargin) * 30)
    }

    private static func computeLoadScore(commitmentsTotal: Double, income: Double) -> Double {
        guard income > 0 else { return 50 }  // sin datos de ingreso → neutral.
        let ratio = commitmentsTotal / income
        switch ratio {
        case ..<0.3:  return 100 - (ratio / 0.3) * 20             // 0..0.3 ⇒ 100..80
        case ..<0.5:  return 80 - ((ratio - 0.3) / 0.2) * 20      // 0.3..0.5 ⇒ 80..60
        case ..<0.7:  return 60 - ((ratio - 0.5) / 0.2) * 30      // 0.5..0.7 ⇒ 60..30
        case ..<1.0:  return 30 - ((ratio - 0.7) / 0.3) * 30      // 0.7..1.0 ⇒ 30..0
        default:      return 0
        }
    }

    /// Períodos cortos donde Compromisos no aporta (pagos son típicamente mensuales).
    private static func isShortPeriod(_ period: DetailPeriod) -> Bool {
        switch period {
        case .thisWeek, .last7Days: return true
        default: return false
        }
    }

    /// Suma pagos pendientes (no pagados, no skipped) en `interval`, convertidos a moneda preferida.
    private static func sumPendingPayments(
        active: [ScheduledPayment],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        interval: DateInterval,
        preferredCurrencyCode: String,
        converter: CurrencyConverting,
        calendar: Calendar
    ) -> Double {
        pendingOccurrences(active: active, paidAmounts: paidAmounts, interval: interval, calendar: calendar)
            .reduce(0) { total, occurrence in
                let converted = converter.convertWithLatestRate(
                    Decimal(abs(occurrence.payment.amount)),
                    from: occurrence.payment.currencyCode,
                    to: preferredCurrencyCode
                )
                return total + NSDecimalNumber(decimal: converted).doubleValue
            }
    }

    /// Las ocurrencias que faltan pagar en `interval`: ni saltadas ni pagadas con un movimiento enlazado (lo pagado
    /// descuenta las primeras ocurrencias del pago). Itera mes por mes (el `ScheduledPaymentDateCalculator` solo soporta
    /// month). La usan la nota (`sumPendingPayments`) y la hoja de Salud financiera («Te falta pagar este mes»), para que
    /// las dos digan lo mismo.
    static func pendingOccurrences(
        active: [ScheduledPayment],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        interval: DateInterval,
        calendar: Calendar
    ) -> [(payment: ScheduledPayment, date: Date)] {
        var result: [(payment: ScheduledPayment, date: Date)] = []
        for payment in active {
            var paidRemaining = paidAmounts[payment.id.uuidString]?.count ?? 0
            for date in enumerateOccurrences(payment: payment, interval: interval, calendar: calendar) {
                if payment.isDateSkipped(date) { continue }
                if paidRemaining > 0 {
                    paidRemaining -= 1
                    continue
                }
                result.append((payment: payment, date: date))
            }
        }
        return result
    }

    // MARK: - «Tu dinero hoy» de la cobertura

    /// Qué cuentas suman en «Tu dinero hoy»: el interruptor de Grupos del saldo y lo que la persona cambió por cuenta.
    @MainActor
    struct CoverageScope: Equatable {
        var includeGroupsInTotal: Bool
        var moneyOverrides: [UUID: Bool]

        /// Lo que guarda la app. La usan la nota de Estadísticas (que no conoce `AppPreferences`) y la hoja.
        static func fromDefaults(_ defaults: UserDefaults = .standard) -> CoverageScope {
            CoverageScope(
                includeGroupsInTotal: (defaults.object(forKey: AppPreferences.Keys.includeGroupsInPanelTotal) as? Bool)
                    ?? true,
                moneyOverrides: PanelMoneyScopeLogic.decode(
                    defaults.string(forKey: AppPreferences.Keys.panelMoneyAccountOverrides) ?? ""
                )
            )
        }
    }

    /// Las cuentas de «Tu dinero hoy» del hero del Panel sin filtro de sesión: las del saldo (con el interruptor de
    /// Grupos) que cuentan como dinero para usar (`PanelMoneyScopeLogic`, sin tarjetas de crédito por defecto). La
    /// cobertura de Compromisos y la hoja de Salud financiera parten de aquí (pregunta 3 del 20-nov-2026): con todas las
    /// cuentas, una tarjeta con deuda alta hundía la cobertura aunque el dinero cubriera los pagos.
    static func coverageAccounts(_ accounts: [Account], scope: CoverageScope) -> [Account] {
        PanelMoneyScopeLogic.moneyAccounts(
            accounts, totalAccountIDs: totalAccountIDs(accounts, scope: scope), overrides: scope.moneyOverrides
        )
    }

    /// Las cuentas del saldo grande del Panel sin filtro de sesión (`panelTotalAccountIDs` sin chip de cuentas).
    static func totalAccountIDs(_ accounts: [Account], scope: CoverageScope) -> Set<PersistentIdentifier> {
        let total = PanelTotalAccountsLogic.accountsForTotal(
            accounts, includeGroups: scope.includeGroupsInTotal, hasSelectedAccount: false
        )
        return Set(total.filter(\.sumsInBalance).map(\.persistentModelID))
    }

    /// Suma ingresos del período (excluye balance adjustments). Income-aware: suprime las patas
    /// de préstamo derivadas del bridge de grupos (ingreso fantasma +lent) y netea la pata real.
    ///
    /// Cada fila se resuelve con `CashFlowCalculator.resolvedAmount`, la regla de Estadísticas: una
    /// fila guardada con otra divisa principal (cambio de divisa sin recalcular) se reconvierte a
    /// `currencyCode` con la tasa de su día. Sumar su `amountInPreferredCurrency` tal cual mezclaba
    /// dos escalas en el denominador de la carga de Compromisos.
    /// Interno (no privado) para poder probarlo sin montar pagos programados.
    static func sumIncomeTransactions(
        _ transactions: [TransactionItem],
        interval: DateInterval,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> Double {
        transactions
            .filter {
                interval.contains($0.date)
                    && $0.balanceAdjustmentType == nil
                    && TransactionClassificationLogic.isIncome($0)
                    && !adjustment.isSuppressed($0)
            }
            .reduce(0) {
                $0 + abs(CashFlowCalculator.resolvedAmount(
                    $1, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                ).value)
            }
    }

    /// Itera occurrences mes por mes dentro del intervalo, filtrando al rango exacto.
    private static func enumerateOccurrences(
        payment: ScheduledPayment, interval: DateInterval, calendar: Calendar
    ) -> [Date] {
        var result: [Date] = []
        guard var cursor = calendar.dateInterval(of: .month, for: interval.start)?.start else {
            return []
        }
        while cursor < interval.end {
            let monthDates = ScheduledPaymentDateCalculator.paymentDatesInMonth(
                params: payment.dateCalculatorParams,
                month: cursor,
                calendar: calendar
            )
            for date in monthDates where interval.contains(date) {
                result.append(date)
            }
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = next
        }
        return result.sorted()
    }

    // MARK: - Utilities

    private static func clamp(_ value: Int, min: Int = 0, max: Int = 100) -> Int {
        Swift.max(min, Swift.min(max, value))
    }
}

// MARK: - Alertas de la nota, tal cual

@MainActor
enum AlertasNotaPreLote9 {

    /// Las alertas de hoy. Vacías si el período de la nota no incluye hoy: una alerta de hoy bajo «Mes pasado» hablaría
    /// de otra cosa que la nota.
    static func alerts(
        transactions: [TransactionItem],
        budgets: [Budget],
        accounts: [Account],
        periodInterval: DateInterval,
        now: Date,
        calendar: Calendar,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> FinancialScoreAlerts {
        guard periodInterval.contains(now) else { return FinancialScoreAlerts() }
        return FinancialScoreAlerts(
            overBudgets: overBudgets(
                transactions: transactions, budgets: budgets, now: now, calendar: calendar,
                adjustment: adjustment, converter: converter, movimientosEn: movimientosEn
            ),
            negativeAccounts: negativeAccounts(
                accounts: accounts, transactions: transactions, now: now, converter: converter
            )
        )
    }

    /// Lo gastado con la cuenta de Planificación (`BudgetsViewModel.calculateSpending`) en el período EN CURSO de cada
    /// presupuesto (`BudgetPeriodInterval.current`), y «pasado» con la regla de la fila (`BudgetRemainingLogic.isOver`).
    ///
    /// `movimientosEn` (lote 4 de eficiencia) da los movimientos de un intervalo sin recorrer los 16 mil por presupuesto
    /// (`IndiceFechasMovimientos`, en el orden original): `calculateSpending` filtra igual por dentro, así que la cifra es
    /// la misma.
    static func overBudgets(
        transactions: [TransactionItem],
        budgets: [Budget],
        now: Date,
        calendar: Calendar,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> [String] {
        budgets
            .filter { $0.isActive && $0.limitAmount > 0 }
            .compactMap { budget -> String? in
                let current = BudgetPeriodInterval.current(for: budget, now: now, calendar: calendar)
                guard current.contains(now) else { return nil }
                let spent = BudgetsViewModel.calculateSpending(
                    budget: budget, transactions: movimientosEn?(current) ?? transactions, interval: current,
                    adjustment: adjustment, converter: converter
                )
                guard BudgetRemainingLogic.isOver(limit: budget.limitAmount, spent: spent) else { return nil }
                return budget.name
            }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// El saldo de hoy de cada cuenta, el de su tarjeta en el carrusel (`AccountBalanceCalculator`). Fuera: tarjetas de
    /// crédito y sus líneas (el negativo es la deuda), cuentas de Grupos y las que no suman en un saldo
    /// (`Account.sumsInBalance`: excluidas de las estadísticas o archivadas, decisión 6 de 2.3).
    static func negativeAccounts(
        accounts: [Account],
        transactions: [TransactionItem],
        now: Date,
        converter: CurrencyConverting
    ) -> [String] {
        let watched = accounts.filter { isWatched($0) }
        guard !watched.isEmpty else { return [] }
        let balances = AccountBalanceCalculator.batchCalculateBalances(
            accounts: watched, transactions: transactions, asOf: now, converter: converter
        )
        return watched
            .filter { account in
                let value = ((balances[account.persistentModelID] ?? 0) as NSDecimalNumber).doubleValue
                return value < 0 && !CurrencyFormattingHelper.isShownAsZero(value)
            }
            .map(\.name)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func isWatched(_ account: Account) -> Bool {
        account.sumsInBalance
            && !account.isSystemAccount
            && account.parentAccountID == nil
            && AccountType(rawValue: account.type) != .creditCard
    }
}

// MARK: - Curva de saldo, tal cual

@MainActor
struct CurvaPreLote9 {

    // MARK: - Constants (Single Source of Truth)

    /// Window size for moving average calculation
    static let smoothingWindowSize = 14

    /// Minimum data points before applying smoothing
    static let smoothingThreshold = 30

    /// Periods that require smoothing
    static let smoothingPeriods: [DetailPeriod] = [.thisYear, .lastYear, .allTime]

    // MARK: - Result Type

    struct TrendProcessingResult {
        /// Points for chart visualization (smoothed when applicable)
        let points: [PanelViewModel.BarPoint]
        /// Original unsmoothed points for hover display and data queries
        let rawPoints: [PanelViewModel.BarPoint]
        let yDomain: ClosedRange<Double>
        let totalIncome: Double
        let totalExpense: Double
        /// The actual final balance before any smoothing is applied.
        /// Use this for KPI display instead of the last smoothed point.
        let finalBalance: Double
        /// Dot suelto "hoy" con saldo vivo. No-nil solo cuando metric==.balance
        /// y el período cubre hoy. La curva conserva sus puntos históricos
        /// intactos; este anchor se renderiza separado en `TrendChartView`.
        let liveAnchor: PanelViewModel.BarPoint?
        /// Desglose por moneda nativa del saldo vivo (`liveAnchor`). Habilita
        /// UX educativa multi-currency. Nil cuando `liveAnchor` es nil.
        let liveAnchorNativeBalances: [String: Decimal]?
        /// `true` si el saldo vivo se armó con alguna tasa que no era la de hoy. Viaja pegado al
        /// desglose porque lo pinta la misma pantalla: la hoja «¿Cuánto tienes hoy?». `false`
        /// cuando no hay anchor — sin número que marcar no hay marca.
        let liveAnchorIsApproximate: Bool
        /// `true` si `finalBalance` —el número que se pinta como saldo del período— salió con una tasa que no era la
        /// del día y esa parte pesa (`ApproximateMarkThreshold`). Con anchor vale lo mismo que `liveAnchorIsApproximate`;
        /// en un período cerrado mide la calidad de las tasas del CIERRE (`BalanceValuation`), que es de donde sale el
        /// último punto (ticket `fx-historical-balance-curve-unmarked`). Hasta el 2026-11-23 el período cerrado no se
        /// medía y la marca desaparecía al pasar de «Este mes» a «Mes pasado». `false` fuera de `.balance`.
        let finalBalanceIsApproximate: Bool
    }

    // MARK: - Main Processing Entry Point

    /// Process transactions into chart-ready data points.
    /// Both PanelViewModel and TrendsDetailViewModel should use this method.
    ///
    /// - Parameter liveBalanceOverride: Si se pasa y `metric == .balance`,
    ///   construye un `liveAnchor` separado (dot suelto en `Date.now`) con
    ///   el valor. La curva mantiene sus puntos históricos intactos — el
    ///   dot lo renderiza `TrendChartView` aparte. `finalBalance` deriva de
    ///   este valor cuando aplica para que el KPI siga reflejando el saldo
    ///   al TC actual. El breakdown por moneda nativa se propaga vía
    ///   `liveAnchorNativeBalances` para UX educativa multi-currency.
    static func processTrendData(
        transactions: [TransactionItem],
        accounts: [Account],
        metric: TrendType,
        period: DetailPeriod,
        grouping: TrendGrouping,
        interval: DateInterval,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        liveBalanceOverride: LiveBalanceCalculator.LiveAnchorInfo? = nil,
        asOf now: Date = .now,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> TrendProcessingResult {
        let calendar = Calendar.current

        // 1. Filter transactions to interval first, then calculate totals and date range
        // This ensures min/max dates don't include transactions outside the interval
        let intervalTransactions = transactions.filter { interval.contains($0.date) }

        var totalIncome: Double = 0
        var totalExpense: Double = 0
        var minDate: Date?
        var maxDate: Date?

        for transaction in intervalTransactions {
            // Excluir patas de préstamo derivadas del bridge de los totales income/expense
            // (la pata real, misma fecha, conserva el rango de la curva).
            guard !adjustment.isSuppressed(transaction) else { continue }

            // Exclude balance adjustments from income/expense totals
            // (they should only affect balance, not income/expense stats)
            let isBalanceAdjustment = transaction.balanceAdjustmentType != nil

            if !isBalanceAdjustment {
                // `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto), y
                // `resolvedAmount` lo lleva a `currencyCode` aunque la fila se guardara en otra
                // divisa principal: es la regla del hero del Panel, que comparte pantalla con este
                // total (`stats-aggregators-sum-stored-amounts-from-other-preferred-currencies`).
                let amount = CashFlowCalculator.resolvedAmount(
                    transaction, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                ).value
                // La categoría decide el bucket; acumulación signed (paridad con
                // CashFlowCalculator): un monto de signo contrario a su categoría
                // reduce el bucket (reembolso), no suma magnitud.
                if TransactionClassificationLogic.isIncome(transaction) {
                    totalIncome += amount
                } else {
                    totalExpense -= amount
                }
            }

            let date = transaction.date
            if let currentMin = minDate { if date < currentMin { minDate = date } } else { minDate = date }
            if let currentMax = maxDate { if date > currentMax { maxDate = date } } else { maxDate = date }
        }

        // 2. Determine actual data range from transactions (avoid empty leading periods)
        guard let firstTransactionDate = minDate,
            let lastTransactionDate = maxDate
        else {
            // No transactions - return empty result
            return TrendProcessingResult(
                points: [],
                rawPoints: [],
                yDomain: 0...100,
                totalIncome: 0,
                totalExpense: 0,
                finalBalance: 0,
                liveAnchor: nil,
                liveAnchorNativeBalances: nil,
                liveAnchorIsApproximate: false,
                finalBalanceIsApproximate: false
            )
        }

        // Use actual data range, capped to the interval end
        let effectiveStart = max(firstTransactionDate, interval.start)
        // Add 1 second to include transactions at exactly lastTransactionDate
        // (DateInterval.contains uses date < end, so we need end > lastTransactionDate)
        let dataEnd = min(lastTransactionDate.addingTimeInterval(1), interval.end)
        // El saldo llega hasta HOY (`LiveBalanceCalculator.TodayCutoff`): con un rango propio que acaba después, la curva
        // seguía hasta el último movimiento futuro y acababa lejos de la cifra y de la curva por cuenta (review del
        // 2026-10-18). Ingresos y gastos no cambian.
        let effectiveEnd = metric == .balance
            ? min(dataEnd, LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar).startOfTomorrow)
            : dataEnd

        // Create effective interval for filtering (must match bucket range)
        let bucketStartDate = grouping.dateKey(for: effectiveStart, calendar: calendar)

        // Safety check: DateInterval crashes if start > end
        guard bucketStartDate <= effectiveEnd else {
            return TrendProcessingResult(
                points: [],
                rawPoints: [],
                yDomain: 0...100,
                totalIncome: totalIncome,
                totalExpense: totalExpense,
                finalBalance: 0,
                liveAnchor: nil,
                liveAnchorNativeBalances: nil,
                liveAnchorIsApproximate: false,
                finalBalanceIsApproximate: false
            )
        }

        let effectiveInterval = DateInterval(start: bucketStartDate, end: effectiveEnd)

        // 3. Build date buckets only for actual data range
        // Use < instead of <= because interval.end is exclusive
        var buckets: [Date: Double] = [:]
        var current = bucketStartDate
        let endDate = effectiveEnd

        while current < endDate {
            buckets[current] = 0
            if let next = calendar.date(byAdding: grouping.calendarComponent, value: 1, to: current)
            {
                current = next
            } else {
                break
            }
        }

        // 3. Fill buckets based on metric
        // Magnitud dudosa del ÚLTIMO bucket de saldo (el que da `finalBalance` sin anchor).
        var lastBalanceApproximateMagnitude: Double = 0
        switch metric {
        case .balance:
            lastBalanceApproximateMagnitude = fillBalanceBuckets(
                &buckets,
                transactions: transactions,
                interval: effectiveInterval,  // Use the matched interval
                grouping: grouping,
                calendar: calendar,
                currencyCode: currencyCode,
                // El último punto vale el saldo al CIERRE del periodo mostrado (o de hoy), no al de su
                // último movimiento: un mes cerrado vale lo que tenías el último día, a la tasa de ese día.
                valuationCap: min(interval.end, Date.now),
                converter: converter
            )

        case .income:
            // Clasificación por categoría (paridad con el total y CashFlow); la
            // curva acumula signed → un ingreso de monto negativo la baja.
            fillCumulativeBuckets(
                &buckets,
                transactions: transactions.filter {
                    TransactionClassificationLogic.isIncome($0) && $0.balanceAdjustmentType == nil
                        && !adjustment.isSuppressed($0)
                },
                grouping: grouping,
                calendar: calendar,
                valueTransform: {
                    CashFlowCalculator.resolvedAmount(
                        $0, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                    ).value
                }
            )

        case .expense:
            // Signed: un gasto (monto negativo) sube la curva; un reembolso
            // (monto positivo en categoría de gasto) la baja.
            fillCumulativeBuckets(
                &buckets,
                transactions: transactions.filter {
                    !TransactionClassificationLogic.isIncome($0) && $0.balanceAdjustmentType == nil
                        && !adjustment.isSuppressed($0)
                },
                grouping: grouping,
                calendar: calendar,
                valueTransform: {
                    -CashFlowCalculator.resolvedAmount(
                        $0, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                    ).value
                }
            )
        }

        // 4. Convert to BarPoints
        // For cumulative charts (all metrics now), keep all points after first non-zero value
        var rawPoints = buckets.map { date, value in
            PanelViewModel.BarPoint(date: date, value: value)
        }.sorted { $0.date < $1.date }

        // Remove leading zeros (before first transaction)
        if let firstNonZeroIndex = rawPoints.firstIndex(where: { $0.value != 0 }) {
            rawPoints = Array(rawPoints[firstNonZeroIndex...])
        }

        // 5. Apply smoothing only for balance on long periods (visual only)
        // Solo con puntos diarios: la media de 14 puntos sobre puntos por mes (Estadísticas con datos largos, G2 de la
        // decisión 28) promediaría más de un año y aplanaría la curva.
        let shouldSmooth =
            grouping == .day
            && smoothingPeriods.contains(period)
            && metric == .balance
            && rawPoints.count > smoothingThreshold

        // Smoothed points are for chart visualization only
        let chartPoints: [PanelViewModel.BarPoint]
        if shouldSmooth {
            chartPoints = TrendProcessingHelper.movingAverage(
                for: rawPoints,
                window: smoothingWindowSize
            )
        } else {
            chartPoints = rawPoints
        }

        // 5.5. Construye el liveAnchor (dot suelto "hoy") cuando aplica.
        //      `startOfDay` estabiliza el `BarPoint` para que `PanelTrendData`
        //      Equatable mantenga su cache (sin esto, cada render cambia la
        //      fecha por microsegundos e invalida toda la struct observable).
        let liveAnchor: PanelViewModel.BarPoint?
        let liveAnchorNativeBalances: [String: Decimal]?
        let liveAnchorIsApproximate: Bool
        if let info = liveBalanceOverride, metric == .balance, !rawPoints.isEmpty {
            let anchorDate = calendar.startOfDay(for: Date.now)
            liveAnchor = PanelViewModel.BarPoint(date: anchorDate, value: info.value)
            liveAnchorNativeBalances = info.nativeBalances
            liveAnchorIsApproximate = info.amountsAreApproximate
        } else {
            liveAnchor = nil
            liveAnchorNativeBalances = nil
            // Sin anchor no hay número vivo que marcar. Los tres van juntos en el mismo `if` para
            // que no pueda quedar una marca huérfana de su valor.
            liveAnchorIsApproximate = false
        }

        let finalBalance = liveAnchor?.value ?? rawPoints.last?.value ?? 0
        // La marca es del número que se pinta: con anchor, la del saldo vivo; sin él, la del cierre del último bucket,
        // contra el saldo mostrado (es una resta: el denominador honesto es lo que se ve, no la suma que lo formó).
        let finalBalanceIsApproximate: Bool
        if liveAnchor != nil {
            finalBalanceIsApproximate = liveAnchorIsApproximate
        } else if metric == .balance, !rawPoints.isEmpty {
            finalBalanceIsApproximate = ApproximateMarkThreshold.marks(
                approximate: lastBalanceApproximateMagnitude, total: finalBalance
            )
        } else {
            finalBalanceIsApproximate = false
        }

        // 6. yDomain: cuenta también el liveAnchor, que puede caer fuera del rango histórico. Entra en el cálculo y no
        //    se suma después: así el margen de los extremos también lo deja respirar, y el saldo de hoy no queda pegado
        //    al borde de la gráfica (decisión 11 de la revisión 2.3; el eje sigue sin arrancar en cero).
        let yDomain = TrendProcessingHelper.calculateYDomain(
            for: liveAnchor.map { rawPoints + [$0] } ?? rawPoints,
            isExpense: metric == .expense
        )

        return TrendProcessingResult(
            points: chartPoints,
            rawPoints: rawPoints,
            yDomain: yDomain,
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            finalBalance: finalBalance,
            liveAnchor: liveAnchor,
            liveAnchorNativeBalances: liveAnchorNativeBalances,
            liveAnchorIsApproximate: liveAnchorIsApproximate,
            finalBalanceIsApproximate: finalBalanceIsApproximate
        )
    }

    // MARK: - Private Helpers

    /// Fill balance buckets with running balance calculation.
    ///
    /// Cada punto es el saldo NATIVO acumulado hasta el cierre de su bucket, valorado con el tipo de cambio de ese
    /// cierre; el de hoy, con la regla del saldo vivo (`BalanceValuation`). Así el último punto de una curva que llega
    /// a hoy ES la cifra del saldo, y el de un periodo cerrado, lo que valía el saldo ese día. Hasta el 2026-10-16
    /// sumaba cada fila al tipo de su fecha, y con una cuenta en dólares la curva acababa lejos de la cifra
    /// (ticket `panel-balance-chart-contradicts-its-own-figure`).
    ///
    /// Devuelve la magnitud que salió de una tasa dudosa en el ÚLTIMO bucket (`BalanceValuation.value`): es la duda del
    /// saldo de cierre de un período pasado (ticket `fx-historical-balance-curve-unmarked`).
    @discardableResult
    private static func fillBalanceBuckets(
        _ buckets: inout [Date: Double],
        transactions: [TransactionItem],
        interval: DateInterval,
        grouping: TrendGrouping,
        calendar: Calendar,
        currencyCode: String,
        valuationCap: Date,
        converter: CurrencyConverting
    ) -> Double {
        // Quien llama pasa las filas de las cuentas cuyo historial se ve (ya sin las excluidas), y una cuenta archivada
        // está ahí pero no suma en un saldo (`Account.sumsInBalance`, decisión 6 de 2.3). Sin este filtro la curva acababa
        // lejos de la cifra, que ya la deja fuera. Solo quita las archivadas: el resto del filtrado es de quien llama.
        let transactions = transactions.filter { $0.account?.isArchivedByThePerson != true }

        // Start with 0 - initial balance is now a transaction
        var native: [String: Decimal] = [:]

        // Add transactions before interval
        for transaction in transactions where transaction.date < interval.start {
            LiveBalanceCalculator.addNative(transaction, to: &native)
        }

        // Group transactions by bucket date
        let transactionsByBucket = Dictionary(
            grouping: transactions.filter { interval.contains($0.date) }
        ) { transaction in
            grouping.dateKey(for: transaction.date, calendar: calendar)
        }

        let sortedDates = buckets.keys.sorted()
        var closings = sortedDates.map {
            BalanceValuation.closingInstant(bucketStart: $0, grouping: grouping, cap: valuationCap, calendar: calendar)
        }
        // El último bucket acaba en el último movimiento, pero el saldo no cambia hasta el cierre: se valora al cierre.
        if let last = closings.indices.last { closings[last] = max(closings[last], valuationCap) }
        let valuation = BalanceValuation(
            currencies: Set(transactions.map(\.currencyCode)),
            to: currencyCode,
            closingDates: closings,
            converter: converter,
            calendar: calendar
        )

        // Fill buckets with cumulative balance
        var lastApproximateMagnitude: Double = 0
        for (index, date) in sortedDates.enumerated() {
            if let txns = transactionsByBucket[date] {
                for txn in txns {
                    LiveBalanceCalculator.addNative(txn, to: &native)
                }
            }
            if index == sortedDates.count - 1 {
                // El último punto: el mismo valor que `doubleValue`, con su parte dudosa.
                let valued = valuation.value(native, at: closings[index])
                buckets[date] = NSDecimalNumber(decimal: valued.total).doubleValue
                lastApproximateMagnitude = NSDecimalNumber(decimal: valued.approximateMagnitude).doubleValue
            } else {
                buckets[date] = valuation.doubleValue(native, at: closings[index])
            }
        }
        return lastApproximateMagnitude
    }

    /// Fill buckets with cumulative (running total) values for income/expense
    private static func fillCumulativeBuckets(
        _ buckets: inout [Date: Double],
        transactions: [TransactionItem],
        grouping: TrendGrouping,
        calendar: Calendar,
        valueTransform: (TransactionItem) -> Double
    ) {
        // Group transactions by bucket date
        let transactionsByBucket = Dictionary(
            grouping: transactions
        ) { transaction in
            grouping.dateKey(for: transaction.date, calendar: calendar)
        }

        // Fill buckets with cumulative sum
        var runningTotal: Double = 0
        let sortedDates = buckets.keys.sorted()

        for date in sortedDates {
            if let txns = transactionsByBucket[date] {
                for txn in txns {
                    runningTotal += valueTransform(txn)
                }
            }
            buckets[date] = runningTotal
        }
    }
}

// MARK: - Armado de la proyección, tal cual

@MainActor
enum ArmadoProyeccionPreLote9 {
    /// `motor`: los movimientos del motor del mes ya convertidos (`PrecalculoMotor`); `nil` los convierte aquí, de una vez.
    static func build(_ inputs: ProjectedFlowBuilder.Inputs, context: ModelContext?, motor: ProjectedFlowBuilder.MovimientosMotor?) -> ProjectedFlowBuilder.Result {
        guard !inputs.days.isEmpty else {
            return ProjectedFlowBuilder.Result(flows: [:], incomeSource: .scheduledOnly, expenseSource: .scheduledOnly, isApproximate: false)
        }
        var flows: [Date: ProjectedFlowBuilder.DayFlow] = [:]
        var isApproximate = false

        // 1. Pagos planificados, en su día o mañana si vencieron sin registrarse.
        let occurrences = ProjectedFlowBuilder.scheduledOccurrences(inputs)
        for occurrence in occurrences {
            flows[occurrence.day, default: ProjectedFlowBuilder.DayFlow()] += occurrence.flow
            if occurrence.isApproximate { isApproximate = true }
        }

        // 2. Movimientos ya fechados por delante (respuesta 7A: entran en la proyección).
        let futureDated = ProjectedFlowBuilder.futureDatedFlows(inputs)
        for (day, flow) in futureDated.flows { flows[day, default: ProjectedFlowBuilder.DayFlow()] += flow }
        if futureDated.isApproximate { isApproximate = true }

        // 3. Lo no planificado, del motor del mes del flujo de caja (`FlujoMotorMes`). Con plan y sin filtros, lo que les
        // falta a las líneas y, en gastos, «otros» por la mediana de 6 meses (S1 del replanteo, 18-nov-2026). Sin plan, o
        // con filtros que el plan no sabe repartir, el mismo motor sin líneas: «otros» por la mediana (S6). En los dos,
        // los ingresos sin línea no se proyectan (P6). Hasta S6, sin plan seguía el ritmo de los últimos 90 días, por
        // día y por lado: el sueldo se proyectaba aunque no fuera a llegar y un gasto puntual se repartía en el mes.
        var incomeSource: ProjectedFlowCalculator.Source = .scheduledOnly
        var expenseSource: ProjectedFlowCalculator.Source = .scheduledOnly
        var remaining: ProjectedFlowBuilder.PlanRemaining?
        if !inputs.hasSessionFilters, let plan = ProjectedFlowBuilder.planRemaining(inputs, occurrences: occurrences, context: context) {
            remaining = plan
            incomeSource = .plan
            expenseSource = .plan
        } else if let others = ProjectedFlowBuilder.othersRemaining(inputs, occurrences: occurrences, motor: motor) {
            remaining = others
            // El gasto estimado se sigue nombrando «tu ritmo de gasto»: la mediana es lo que gastas en un mes normal. Los
            // ingresos fijos detectados se nombran en el rótulo (card «Ver proyectado: el rótulo no nombra los ingresos
            // fijos detectados», 28-nov-2026).
            if others.hasExpenseLines { expenseSource = .rhythm }
            if others.hasIncomeLines { incomeSource = .detectedIncome }
        }
        if let remaining {
            if remaining.isApproximate { isApproximate = true }
            let spread = ProjectedFlowCalculator.spread(
                remainingByMonth: remaining.remainingByMonth, over: inputs.days, today: inputs.today,
                calendar: inputs.calendar
            )
            for (day, flow) in spread { flows[day, default: ProjectedFlowBuilder.DayFlow()] += flow }
            // Los fijos detectados que llegan una vez al mes, en su día (o mañana si ya pasó sin llegar).
            for (day, flow) in ProjectedFlowBuilder.dayPlacedFlows(remaining.byDayOfMonth, inputs: inputs) {
                flows[day, default: ProjectedFlowBuilder.DayFlow()] += flow
            }
        }

        return ProjectedFlowBuilder.Result(flows: flows, incomeSource: incomeSource, expenseSource: expenseSource, isApproximate: isApproximate)
    }

}
