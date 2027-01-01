//
//  CashFlowPlanViewModel.swift
//  Yala
//
//  ViewModel for cash flow plan management: setup, CRUD, projection.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - Suggested Line

struct SuggestedLine: Identifiable {
    let id = UUID()
    let category: Category?
    let subcategory: Subcategory?
    let scheduledPayment: ScheduledPayment?
    let name: String
    let isIncome: Bool
    var suggestedAmount: Double
    var estimationMethod: EstimationMethod
    let monthsWithActivity: Int
    var isSelected: Bool
    /// `suggestedAmount` salió de convertir el pago programado con una tasa no exacta («≈»).
    var isApproximate: Bool = false
    /// Se repite cada mes con un monto parecido (UX 2.2 · L18-5): va a la vista al crear el plan; los gastos que no,
    /// van plegados en «Gastos que cambian» (`CashFlowSetupLogic.isRecurring`).
    var isRecurring: Bool = false
}

// MARK: - ViewModel

@MainActor @Observable
final class CashFlowPlanViewModel {
    private var modelContext: ModelContext?

    // State
    private(set) var plan: CashFlowPlan?
    var hasPlan: Bool { plan != nil }
    private(set) var projection: CashFlowProjection?
    /// «Al 30 de noviembre tendrías» del mes en curso, con su cuenta (decisión 30 de 2.3): la misma cifra que «Ver
    /// proyectado» del Panel. `nil` sin plan o sin cuentas que sumen.
    private(set) var monthEnd: MonthEndBalanceLogic.Result?
    /// Sube cuando un cambio del plan llega sin hoja de por medio que recalcule al cerrarse (borrar una
    /// línea desde su menú, guardar el horizonte). `CashFlowTableView` lo observa y recalcula: la proyección
    /// es un valor calculado y no ve sola que el plan cambió. Antes, la línea borrada seguía en pantalla y el
    /// horizonte nuevo no se aplicaba hasta salir y volver.
    private(set) var planRevision: Int = 0
    /// El plan se acaba de crear en esta sesión (UX 2.2 · L18-6): la guía de 3 pasos del plan solo sale entonces, una
    /// vez, y no al abrir un plan que ya existía.
    var planJustCreated: Bool = false
    var suggestedLines: [SuggestedLine] = []
    private(set) var isLoading: Bool = false

    // Cash flow comment state
    private(set) var cashFlowComment: String?
    private(set) var isLoadingComment: Bool = false
    private var lastCommentProjectionHash: Int = 0
    private var lastCommentWasAI: Bool = false

    // Deviation comment state
    private(set) var deviationComment: String?
    private(set) var isLoadingDeviationComment: Bool = false
    private var lastDeviationKey: String = ""

    // UI state
    var showChartsSheet: Bool = false
    var showOthersBreakdown: Bool = false
    var showOthersIncomeBreakdown: Bool = false
    var showAddLine: Bool = false
    var addLineIsIncome: Bool = false
    var showEditStartingBalance: Bool = false

    // Month selection (strip + detail)
    var selectedMonthKey: String = CashFlowProjectionCalculator.monthKey(for: .now, calendar: .current)

    var selectedMonth: CashFlowMonth? {
        projection?.months.first { $0.monthKey == selectedMonthKey }
    }

    /// Un cambio del plan hecho fuera de este fichero (las extensiones de `CashFlow/`: «Cálculo del monto», «Considerar
    /// a futuro», agregar una subcategoría): el flujo de caja recalcula con `planRevision`, y sin esto la tarjeta del
    /// detalle de una línea o el total de una hoja abierta seguían con la cifra de antes.
    func marcarPlanCambiado() {
        planRevision += 1
    }

    func line(for lineID: UUID) -> CashFlowLine? {
        plan?.lines?.first { $0.id == lineID }
    }

    /// Un cambio del plan mueve «Ver proyectado» de Tendencias y de los widgets Gasto y Saldo (card «Flujo proyectado en
    /// Tendencias y Panel»). Guardar solo no basta: Estadísticas recalcula por `dataVersion` y la foto de los widgets por
    /// `updateCache` (el Panel ya lo veía por `StoreSaveCounter`). Lo encontró la review del 2026-11-06.
    static func announcePlanChange(_ context: ModelContext) {
        SessionState.shared.incrementDataVersion()
        WidgetDataCache.updateCache(context: context)
    }

    func setContext(_ ctx: ModelContext) {
        modelContext = ctx
        loadPlan()
    }

    /// Ya se miró si hay plan (tirones 2.3.1 · 7). Hasta entonces la pantalla de configuración asoma un instante sin que
    /// haga falta, y no debe calcular sus sugerencias (169 ms en el iPhone 14 al entrar con un plan que sí existe).
    private(set) var planCargado = false

    func loadPlan() {
        guard let ctx = modelContext else { return }
        do {
            var descriptor = FetchDescriptor<CashFlowPlan>()
            descriptor.fetchLimit = 1
            let plans = try ctx.fetch(descriptor)
            plan = plans.first
            planCargado = true
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error loading plan: \(error)")
            #endif
        }
    }

    // MARK: - Setup Suggestions

    /// Cached index for recalculating estimation methods without re-fetching
    private var cachedIndex: TransactionIndex?
    private var cachedReferenceDate: Date?
    private var cachedCurrencyCode: String?

    func generateSuggestions(
        transactions: [TransactionItem],
        scheduledPayments: [ScheduledPayment],
        categories: [Category],
        currencyCode: String = ""
    ) {
        let calendar = Calendar.current
        let now = Date.now
        let components = calendar.dateComponents([.year, .month], from: now)
        guard let currentMonthStart = calendar.date(from: components) else { return }

        // Build and cache TransactionIndex for method recalculation.
        // A0-Bridge: excluye TX con subcat sistema (Préstamo a grupos, Liquidación, etc.)
        // del análisis de Cash Flow — son artefactos contables que distorsionan proyecciones.
        let validTransactions = transactions.filter {
            $0.category != nil
                && $0.balanceAdjustmentType == nil
                && $0.subcategory?.isAnySystem != true
        }
        let resolvedCurrency = currencyCode.isEmpty ? "USD" : currencyCode
        // Netea los gastos de grupo bridgeados a "mi parte". Se construye del set AMPLIO
        // (`transactions`, con AMBAS hermanas) aunque el index se arme del subset filtrado.
        let adjustment: GroupBridgeStatsAdjustment = modelContext
            .map { GroupBridgeStatsAdjustment.build(from: transactions, context: $0) }
            ?? .build(from: transactions)
        let index = TransactionIndex(
            transactions: validTransactions, currencyCode: resolvedCurrency,
            adjustment: adjustment, converter: CurrencyConverter.shared, calendar: calendar
        )
        cachedIndex = index
        cachedReferenceDate = currentMonthStart
        cachedCurrencyCode = resolvedCurrency

        // Group key: subcategory ID if available, otherwise category ID
        struct ActivityKey: Hashable {
            let subcategoryID: PersistentIdentifier?
            let categoryID: PersistentIdentifier?
        }

        var activity: [ActivityKey: (months: Set<String>, name: String, isIncome: Bool, category: Category, subcategory: Subcategory?)] = [:]

        for tx in validTransactions {
            guard let category = tx.category else { continue }
            let txMonthStart = calendar.dateComponents([.year, .month], from: tx.date)
            guard let txDate = calendar.date(from: txMonthStart) else { continue }

            let monthDiff = calendar.dateComponents([.month], from: txDate, to: currentMonthStart).month ?? 0
            guard monthDiff >= 0 && monthDiff < 6 else { continue }

            let monthKey = CashFlowProjectionCalculator.monthKey(for: tx.date, calendar: calendar)

            let key: ActivityKey
            let displayName: String
            let subcategory: Subcategory?

            if let sub = tx.subcategory {
                key = ActivityKey(subcategoryID: sub.persistentModelID, categoryID: category.persistentModelID)
                displayName = sub.name
                subcategory = sub
            } else {
                key = ActivityKey(subcategoryID: nil, categoryID: category.persistentModelID)
                displayName = category.name
                subcategory = nil
            }

            var entry = activity[key] ?? (
                months: Set<String>(),
                name: displayName, isIncome: category.isIncome,
                category: category, subcategory: subcategory
            )
            entry.months.insert(monthKey)
            activity[key] = entry
        }

        var suggestions: [SuggestedLine] = []

        for (_, entry) in activity {
            let monthCount = entry.months.count
            guard monthCount >= 2 else { continue }

            // Calculate amount using the real calculator (converted currency, same logic as projection)
            let tempLine = CashFlowLine(
                name: entry.name,
                isIncome: entry.isIncome,
                estimationMethod: .average6m,
                category: entry.category,
                subcategory: entry.subcategory
            )
            let calculatedAmount = CashFlowProjectionCalculator.estimateAverage(
                months: 6, line: tempLine, referenceDate: currentMonthStart,
                index: index, calendar: calendar
            )
            // Los 6 meses completos anteriores, para saber si se repite (L18-5).
            let monthlyTotals: [Double] = (1...6).compactMap { offset in
                calendar.date(byAdding: .month, value: -offset, to: currentMonthStart).map {
                    CashFlowProjectionCalculator.lookupTotal(
                        line: tempLine, index: index,
                        monthKey: CashFlowProjectionCalculator.monthKey(for: $0, calendar: calendar)
                    )
                }
            }

            suggestions.append(SuggestedLine(
                category: entry.category,
                subcategory: entry.subcategory,
                scheduledPayment: nil,
                name: entry.name,
                isIncome: entry.isIncome,
                suggestedAmount: calculatedAmount,
                estimationMethod: .average6m,
                monthsWithActivity: monthCount,
                isSelected: monthCount >= 4,
                isRecurring: CashFlowSetupLogic.isRecurring(monthlyTotals: monthlyTotals)
            ))
        }

        // ScheduledPayment-based suggestions
        let existingSubKeys = Set(suggestions.compactMap { $0.subcategory?.persistentModelID })
        let existingCatKeys = Set(suggestions.compactMap { $0.category?.persistentModelID })

        for payment in scheduledPayments where payment.isActive {
            let converted = ScheduledPaymentAmountConversion.magnitude(
                of: payment, in: resolvedCurrency, converter: CurrencyConverter.shared
            )
            let paymentSubKey = payment.subcategory?.persistentModelID
            let paymentCatKey = payment.subcategory?.category?.persistentModelID

            // Skip if subcategory or category already covered by transaction-based suggestions
            if let subKey = paymentSubKey, existingSubKeys.contains(subKey) { continue }
            if let catKey = paymentCatKey, existingCatKeys.contains(catKey) { continue }

            suggestions.append(SuggestedLine(
                category: payment.subcategory?.category,
                subcategory: payment.subcategory,
                scheduledPayment: payment,
                name: payment.name,
                isIncome: payment.transactionType == "income",
                suggestedAmount: converted.amount,
                estimationMethod: .scheduled,
                monthsWithActivity: 6,
                isSelected: true,
                isApproximate: converted.isApproximate,
                isRecurring: true
            ))
        }

        // Orden estable con montos iguales: `activity` es un diccionario y su orden cambia en cada proceso (lote L29).
        suggestedLines = FlujoCrearPlanLogica.ordenDeLaPropuesta(suggestions)
    }

    // MARK: - Select All

    func selectAllSuggestedLines() {
        for index in suggestedLines.indices {
            suggestedLines[index].isSelected = true
        }
    }

    // MARK: - Update Estimation Method

    func updateEstimationMethod(for lineID: UUID, to method: EstimationMethod, manualAmount: Double? = nil) {
        guard let idx = suggestedLines.firstIndex(where: { $0.id == lineID }) else { return }
        suggestedLines[idx].estimationMethod = method
        suggestedLines[idx].suggestedAmount = calculateAmount(
            for: suggestedLines[idx], method: method, manualAmount: manualAmount
        )
        suggestedLines[idx].isApproximate = method == .scheduled
            && (scheduledConversion(for: suggestedLines[idx])?.isApproximate ?? false)
    }

    /// Preview amount for a method without mutating state
    func previewAmount(for line: SuggestedLine, method: EstimationMethod, manualAmount: Double? = nil) -> Double {
        calculateAmount(for: line, method: method, manualAmount: manualAmount)
    }

    /// El pago de la línea en la divisa del plan; `nil` si la línea no lleva pago.
    private func scheduledConversion(for line: SuggestedLine) -> ScheduledPaymentAmountConversion.Result? {
        guard let payment = line.scheduledPayment else { return nil }
        return ScheduledPaymentAmountConversion.magnitude(
            of: payment, in: cachedCurrencyCode ?? payment.currencyCode, converter: CurrencyConverter.shared
        )
    }

    private func calculateAmount(for line: SuggestedLine, method: EstimationMethod, manualAmount: Double? = nil) -> Double {
        if method == .manual {
            return manualAmount ?? line.suggestedAmount
        }
        if method == .scheduled, let converted = scheduledConversion(for: line) {
            return converted.amount
        }
        guard let index = cachedIndex, let refDate = cachedReferenceDate else {
            return line.suggestedAmount
        }
        let calendar = Calendar.current
        let tempLine = CashFlowLine(
            name: line.name,
            isIncome: line.isIncome,
            estimationMethod: method,
            category: line.category,
            subcategory: line.subcategory
        )
        switch method {
        case .average3m:
            return CashFlowProjectionCalculator.estimateAverage(months: 3, line: tempLine, referenceDate: refDate, index: index, calendar: calendar)
        case .average6m:
            return CashFlowProjectionCalculator.estimateAverage(months: 6, line: tempLine, referenceDate: refDate, index: index, calendar: calendar)
        case .average12m:
            return CashFlowProjectionCalculator.estimateAverage(months: 12, line: tempLine, referenceDate: refDate, index: index, calendar: calendar)
        case .lastMonth:
            return CashFlowProjectionCalculator.estimateLastMonth(line: tempLine, referenceDate: refDate, index: index, calendar: calendar)
        case .trend:
            return CashFlowProjectionCalculator.estimateTrend(line: tempLine, referenceDate: refDate, index: index, calendar: calendar)
        default:
            return line.suggestedAmount
        }
    }

    // MARK: - Create Plan

    /// `typedIncome`: lo que la persona contestó a «¿Cuánto recibes al mes?» (decisión 33 de 2.3) cuando no había
    /// ningún ingreso que sugerir. Entra como una línea de ingreso con ese monto fijo, atada a `incomeCategory` para que
    /// el sueldo real cuente en ella al llegar (`CashFlowSetupLogic.typedIncomeCategory`).
    func createPlan(startingBalance: Double, typedIncome: Double? = nil, incomeCategory: Category? = nil) {
        guard let ctx = modelContext else { return }

        let newPlan = CashFlowPlan(name: "", startingBalance: startingBalance)
        ctx.insert(newPlan)

        var sortOffset = 0
        if let typedIncome, typedIncome > 0 {
            let line = CashFlowLine(
                name: incomeCategory?.name ?? L10n.UXL18.typedIncomeLineName,
                isIncome: true,
                sortOrder: 0,
                estimationMethod: .manual,
                manualAmount: typedIncome,
                category: incomeCategory
            )
            ctx.insert(line)
            line.plan = newPlan
            sortOffset = 1
        }

        let selectedSuggestions = suggestedLines.filter(\.isSelected)
        for (index, suggestion) in selectedSuggestions.enumerated() {
            let method = suggestion.estimationMethod
            let line = CashFlowLine(
                name: suggestion.name,
                isIncome: suggestion.isIncome,
                sortOrder: index + sortOffset,
                estimationMethod: method,
                manualAmount: method == .manual ? suggestion.suggestedAmount : nil,
                category: suggestion.category,
                subcategory: suggestion.subcategory,
                scheduledPayment: suggestion.scheduledPayment
            )
            ctx.insert(line)
            line.plan = newPlan
        }

        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error creating plan: \(error)")
            #endif
        }

        plan = newPlan
        planJustCreated = true
    }

    // MARK: - CRUD

    /// Agrega la línea al plan, salvo que otra ya cubra lo mismo (`FlujoLineasSinDuplicar`, el criterio del motor):
    /// entonces no inserta nada y devuelve `false`. Cubre todos los caminos de «Agregar línea» y un doble toque.
    @discardableResult
    func addLine(_ line: CashFlowLine) -> Bool {
        guard let ctx = modelContext, let plan else { return false }
        if FlujoLineasSinDuplicar.existente(para: line, en: plan.lines ?? []) != nil { return false }
        ctx.insert(line)
        line.plan = plan
        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error adding line: \(error)")
            #endif
        }
        return true
    }

    func removeLine(_ line: CashFlowLine) {
        guard let ctx = modelContext else { return }
        ctx.delete(line)
        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error removing line: \(error)")
            #endif
        }
        planRevision += 1
    }

    func reorderLines(_ offsets: IndexSet, to destination: Int) {
        guard let plan, var lines = plan.lines else { return }
        lines.sort { $0.sortOrder < $1.sortOrder }
        lines.move(fromOffsets: offsets, toOffset: destination)
        for (index, line) in lines.enumerated() {
            line.sortOrder = index
        }
        do {
            try modelContext?.save()
            if let modelContext { Self.announcePlanChange(modelContext) }
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error reordering: \(error)")
            #endif
        }
    }

    func promoteFromOthers(_ category: Category) {
        guard let ctx = modelContext, let plan else { return }
        let visibleSubs = (category.subcategories ?? [])
            .filter(\.isVisible)
            .sorted { $0.sortOrder < $1.sortOrder }
        // Una línea por cosa, con el criterio del motor (`FlujoLineasSinDuplicar`): lo que ya tiene línea no se repite.
        func yaEnElPlan(_ sub: Subcategory?) -> Bool {
            FlujoLineasSinDuplicar.yaEnElPlan(
                categoria: category, subcategoria: sub, esIngreso: category.isIncome, lineas: plan.lines ?? []
            )
        }
        var maxOrder = (plan.lines ?? []).map(\.sortOrder).max() ?? 0

        if visibleSubs.isEmpty {
            guard !yaEnElPlan(nil) else { return }
            let line = CashFlowLine(
                name: category.name, isIncome: category.isIncome,
                sortOrder: maxOrder + 1, estimationMethod: .average6m,
                category: category
            )
            ctx.insert(line)
            line.plan = plan
        } else {
            let faltan = visibleSubs.filter { !yaEnElPlan($0) }
            guard !faltan.isEmpty else { return }
            for sub in faltan {
                maxOrder += 1
                let line = CashFlowLine(
                    name: sub.name, isIncome: category.isIncome,
                    sortOrder: maxOrder, estimationMethod: .average6m,
                    category: category, subcategory: sub
                )
                ctx.insert(line)
                line.plan = plan
            }
        }

        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error promoting lines: \(error)")
            #endif
        }
    }

    // MARK: - Overrides

    func setOverride(line: CashFlowLine, monthKey: String, amount: Double, note: String) {
        guard let ctx = modelContext else { return }

        // Remove existing override for same monthKey. También uno del legado (`overrides`) que aún no migró:
        // si no, quedarían dos ajustes del mismo mes y la pantalla enseñaría cualquiera de los dos.
        for existing in Self.overrides(of: line, monthKey: monthKey) {
            ctx.delete(existing)
        }

        let override = CashFlowOverride(monthKey: monthKey, amount: amount, note: note)
        ctx.insert(override)
        // `cashFlowLine`, NUNCA `line`: el campo de `line` lo rechaza iCloud en Production
        // (`CashFlowOverrideLineMigration`).
        override.cashFlowLine = line

        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error setting override: \(error)")
            #endif
        }
    }

    /// «Este mes y los siguientes» (UX 2.2 · L18-8): el monto nuevo vale desde `monthKey`. Antes pasaba la línea entera a
    /// «monto fijo», y eso cambiaba también los meses anteriores, pasados incluidos. Ahora guarda un cambio «desde este
    /// mes» (`CashFlowAmountChangeLogic`) y no toca el método: los meses anteriores siguen con el suyo.
    ///
    /// El ajuste de un solo mes que tuviera ESTE mes se retira, o taparía el cambio que se acaba de pedir. Los ajustes de
    /// un solo mes de los meses siguientes se quedan: son excepciones que la persona puso a propósito. La nota no se
    /// guarda: un cambio de varios meses no lleva nota.
    func setAmountFromMonthOnward(line: CashFlowLine, monthKey: String, amount: Double) {
        guard let ctx = modelContext else { return }
        for existing in Self.overrides(of: line, monthKey: monthKey) {
            ctx.delete(existing)
        }
        let updated = CashFlowAmountChangeLogic.applying(
            .init(monthKey: monthKey, amount: amount), to: line.amountChanges
        )
        line.amountChangesRaw = CashFlowAmountChangeLogic.encode(updated)
        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error setting amount from month onward: \(error)")
            #endif
        }
    }

    /// «Cómo se calcula · Cambiar» (UX 2.2 · L18-7): cambia el método de la línea para todos los meses, como hacía la
    /// hoja de configuración. Retira los cambios «desde este mes»: el método nuevo es lo que la persona quiere ver, y un
    /// cambio de noviembre que siguiera tapándolo haría que «Cambiar» no cambiara nada en los meses siguientes. Los
    /// ajustes de un solo mes se quedan.
    func changeEstimationMethod(line: CashFlowLine, to method: EstimationMethod, manualAmount: Double?) {
        guard let ctx = modelContext else { return }
        // Abrir «Cambiar» y guardar sin tocar nada no es un cambio: retirar los cambios «desde este mes» ahí
        // reescribía meses sin que la persona lo pidiera.
        let sameMethod = line.estimationMethod == method.rawValue
        let sameAmount = method != .manual || manualAmount == nil || manualAmount == line.manualAmount
        guard !(sameMethod && sameAmount) else { return }
        line.estimationMethod = method.rawValue
        if method == .manual {
            line.manualAmount = manualAmount ?? line.manualAmount
        }
        line.amountChangesRaw = nil
        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error changing estimation method: \(error)")
            #endif
        }
        planRevision += 1
    }

    /// Prepara las cifras de cada método para una línea ya creada (la hoja de «Cambiar»): el índice de movimientos del
    /// asistente solo existe mientras se crea el plan. Mismo filtro que `generateSuggestions`.
    func prepareMethodPreviews(transactions: [TransactionItem], currencyCode: String) {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: .now)
        guard let currentMonthStart = calendar.date(from: components) else { return }
        let validTransactions = transactions.filter {
            $0.category != nil && $0.balanceAdjustmentType == nil && $0.subcategory?.isAnySystem != true
        }
        let resolvedCurrency = currencyCode.isEmpty ? "USD" : currencyCode
        let adjustment: GroupBridgeStatsAdjustment = modelContext
            .map { GroupBridgeStatsAdjustment.build(from: transactions, context: $0) }
            ?? .build(from: transactions)
        cachedIndex = TransactionIndex(
            transactions: validTransactions, currencyCode: resolvedCurrency,
            adjustment: adjustment, converter: CurrencyConverter.shared, calendar: calendar
        )
        cachedReferenceDate = currentMonthStart
        cachedCurrencyCode = resolvedCurrency
    }

    func removeOverride(line: CashFlowLine, monthKey: String) {
        guard let ctx = modelContext else { return }
        let existing = Self.overrides(of: line, monthKey: monthKey)
        if !existing.isEmpty {
            existing.forEach { ctx.delete($0) }
            do {
                try ctx.save()
                Self.announcePlanChange(ctx)
            } catch {
                #if DEBUG
                print("CashFlowPlanViewModel: Error removing override: \(error)")
                #endif
            }
        }
    }

    /// Los ajustes de ese mes de la línea, en las dos relaciones: la nueva y la de legado que aún no migró.
    static func overrides(of line: CashFlowLine, monthKey: String) -> [CashFlowOverride] {
        ((line.monthOverrides ?? []) + (line.overrides ?? [])).filter { $0.monthKey == monthKey }
    }

    // MARK: - Recalculate

    /// Con qué se calculó la última proyección (encargo de fluidez del 20-nov-2026): con la misma firma, el mismo plan y
    /// nada sin guardar, `recalculate(firma:)` no repite el cálculo. `nil` hasta el primero.
    private var ultimaFirma: FlujoRecalculoFirma?
    private var ultimoPlanID: PersistentIdentifier?
    /// Cuántas proyecciones se calcularon de verdad. Lo leen los tests de `FlujoDeCajaFluidez`.
    private(set) var proyeccionesCalculadas = 0
    /// Sube con cada cálculo que empieza (tirones 2.3.1 · 7): un cálculo por tramos solo publica si nadie empezó otro
    /// mientras cedía el hilo, para que un resultado viejo no pise uno nuevo.
    private var generacionDelCalculo = 0

    func recalculate(
        transactions: [TransactionItem],
        allExpenseCategories: [Category],
        allIncomeCategories: [Category] = [],
        scheduledPayments: [ScheduledPayment],
        currencyCode: String,
        converter: CurrencyConverting,
        accounts: [Account] = [],
        includeGroups: Bool = true,
        firma: FlujoRecalculoFirma? = nil
    ) {
        guard let plan else {
            projection = nil
            monthEnd = nil
            ultimaFirma = nil
            ultimoPlanID = nil
            return
        }

        // Sin firma (quien llama quiere el cálculo sí o sí), se calcula. Con firma, solo si cambió algo de lo que lee.
        if let firma {
            let mismoPlan = ultimoPlanID == plan.persistentModelID
            let debe = FlujoFluidezLogica.flujoDebeRecalcular(
                ultima: mismoPlan ? ultimaFirma : nil,
                actual: firma,
                hayProyeccion: projection != nil,
                hayCambiosSinGuardar: modelContext?.hasChanges ?? false
            )
            guard debe else {
                // La proyección que se ve ya es la buena: la pantalla está lista (cierra la marca del chip).
                LoadTimeMarks.ready(.cashFlow)
                return
            }
        }
        ultimaFirma = firma
        ultimoPlanID = plan.persistentModelID
        proyeccionesCalculadas += 1
        generacionDelCalculo += 1
        let guardadosAlEmpezar = StoreSaveCounter.shared.count

        // Límites móviles (19-nov-2026): las líneas que el P4 guardó como monto fijo vuelven a su promedio, una vez.
        migrarLimitesSembradosSiHaceFalta(transactions: transactions, currencyCode: currencyCode)

        let lines = (plan.lines ?? []).filter(\.isEnabled)
        // «Al 30 tendrías» recibe los pagos con sus ventas: su proyección ya las pone cuota a cuota, como el cierre del mes.
        let pagosConVentas = scheduledPayments
        // Ventas en cuotas 2.4: entran cuota a cuota por `VentasEnFlujo`, no como un pago mensual.
        let scheduledPayments = VentasEnFlujo.sinVentas(scheduledPayments)

        // El horizonte entero es gratis a propósito (decisión 2 de la revisión 2.3, 2026-11-09): Free lo tiene desde 2.1,
        // y el recorte a 3 meses adelante y ninguno atrás que había aquí nunca actuaba.
        let monthsAhead = plan.defaultMonthsAhead
        let monthsBack = plan.defaultMonthsBack

        // Netea los gastos de grupo bridgeados a "mi parte" en la proyección. Set AMPLIO
        // (`transactions`, con AMBAS hermanas); sin context cae al `build(from:)` puro.
        let adjustment: GroupBridgeStatsAdjustment = modelContext
            .map { GroupBridgeStatsAdjustment.build(from: transactions, context: $0) }
            ?? .build(from: transactions)

        // Motor del mes (S1 del replanteo, 18-nov-2026): lo real son los movimientos de las cuentas que suman en el saldo
        // del Panel, el saldo de cada mes sale de esas cuentas y los pagos pendientes, de los mismos pagos que «Al 30
        // tendrías» (`MonthEndBalanceLogic`). Sin cuentas que sumen, todos los movimientos y sin saldo.
        let now = Date.now
        let calendar = Calendar.current
        let scope = FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: accounts, transactions: transactions, includeGroups: includeGroups
        )
        let balance = scope.map {
            FlujoMotorMesEntrada.FuenteSaldo(
                accounts: $0.accounts, transactions: $0.transactions, currencyCode: currencyCode, converter: converter
            )
        }
        let lastMonth = calendar.date(
            byAdding: .month, value: monthsAhead, to: calendar.dateInterval(of: .month, for: now)?.start ?? now
        ) ?? now
        let filtroDePagos = scope.map {
            ProjectedFlowBuilder.PaymentFilter(accounts: EntityFilter(included: Set($0.accounts.map(\.persistentModelID))))
        } ?? .none
        let occurrences = FlujoMotorMesEntrada.ocurrencias(
            allTransactions: transactions,
            scheduledPayments: scheduledPayments,
            paymentFilter: filtroDePagos,
            currencyCode: currencyCode, adjustment: adjustment, converter: converter,
            lastMonth: lastMonth, now: now, calendar: calendar
        ) + VentasEnFlujo.ocurrencias(
            context: modelContext, divisa: currencyCode, converter: converter,
            ahora: now, ultimoMes: lastMonth, filtro: filtroDePagos, calendar: calendar
        )
        let cuentasDelSaldo = EntityFilter(included: Set((scope?.accounts ?? []).map(\.persistentModelID)))
        let prestamos = PrestamosEnFlujo.filas(
            context: modelContext, divisa: currencyCode, converter: converter, ahora: now, ultimoMes: lastMonth,
            cuentasDelSaldo: cuentasDelSaldo, calendar: calendar
        )
        let fechadosConPersonas = scope == nil ? [] : PrestamosEnFlujo.fechados(
            context: modelContext, divisa: currencyCode, converter: converter, ahora: now,
            hasta: PrestamosLogic.finDelMes(lastMonth, calendar: calendar), cuentasDelSaldo: cuentasDelSaldo,
            calendar: calendar
        )
        // «Me están devolviendo»: sube el cierre y no es ingreso, como la cuota ya cobrada.
        let devoluciones = scope == nil ? [] : VentasEnFlujo.devoluciones(
            context: modelContext, divisa: currencyCode, converter: converter, ahora: now, ultimoMes: lastMonth,
            cuentasDelSaldo: cuentasDelSaldo, calendar: calendar
        )
        // Las devoluciones de un gasto con fecha por delante: suben el cierre y tampoco son ingreso.
        let devolucionesDeGastos = scope.map {
            DevolucionesEnFlujo.fechados(
                $0.transactions, divisa: currencyCode, adjustment: adjustment, converter: converter, ahora: now,
                hasta: PrestamosLogic.finDelMes(lastMonth, calendar: calendar), cuentasDelSaldo: cuentasDelSaldo,
                calendar: calendar)
        } ?? []
        let prestamosFechados = fechadosConPersonas + devoluciones + devolucionesDeGastos
        projection = CashFlowProjectionCalculator.calculate(
            plan: plan,
            lines: lines,
            transactions: scope?.transactions ?? transactions,
            allExpenseCategories: allExpenseCategories,
            allIncomeCategories: allIncomeCategories,
            scheduledPayments: scheduledPayments,
            monthsBack: monthsBack,
            monthsAhead: monthsAhead,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter,
            balance: balance,
            occurrences: occurrences,
            prestamos: prestamos,
            prestamosFechados: prestamosFechados,
            historyTransactions: transactions,
            now: now,
            calendar: calendar
        )
        monthEnd = MonthEndBalanceLogic.compute(
            accounts: accounts,
            transactions: transactions,
            scheduledPayments: pagosConVentas,
            currencyCode: currencyCode,
            includeGroups: includeGroups,
            adjustment: adjustment,
            converter: converter,
            context: modelContext,
            now: now,
            calendar: calendar
        )
        // Lo que el propio cálculo guardó (la migración de una vez de los límites, al abrir el plan) no cuenta como un
        // cambio de fuera: sin esto, la siguiente aparición repetía el cálculo entero (medido: 838 ms al volver de
        // Registros la primera vez).
        if let firma {
            ultimaFirma = firma.conGuardados(firma.storeSaves + StoreSaveCounter.shared.count - guardadosAlEmpezar)
        }
        LoadTimeMarks.ready(.cashFlow)
    }

    /// Lo mismo que `recalculate`, por etapas que ceden el hilo (tirones 2.3.1 · 7): entrar en Flujo de caja congelaba la
    /// pantalla ~900 ms en el iPhone 14 con 3.100 registros. Los movimientos de la historia se resuelven por tramos y el
    /// resto, etapa a etapa; la proyección y «Al 30 tendrías» se publican juntas al final. Un cálculo cortado (`sigue`
    /// devuelve `false`, la tarea se cancela o empezó otro cálculo) no publica nada ni deja firma.
    func recalcularPorTramos(
        transactions: [TransactionItem],
        allExpenseCategories: [Category],
        allIncomeCategories: [Category] = [],
        scheduledPayments: [ScheduledPayment],
        currencyCode: String,
        converter: CurrencyConverting,
        accounts: [Account] = [],
        includeGroups: Bool = true,
        firma: FlujoRecalculoFirma? = nil,
        sigue: @escaping @MainActor () -> Bool = { true }
    ) async {
        guard let plan else {
            projection = nil
            monthEnd = nil
            ultimaFirma = nil
            ultimoPlanID = nil
            return
        }
        let planID = plan.persistentModelID
        if let firma {
            let debe = FlujoFluidezLogica.flujoDebeRecalcular(
                ultima: ultimoPlanID == planID ? ultimaFirma : nil,
                actual: firma,
                hayProyeccion: projection != nil,
                hayCambiosSinGuardar: modelContext?.hasChanges ?? false
            )
            guard debe else {
                LoadTimeMarks.ready(.cashFlow)
                return
            }
        }
        generacionDelCalculo += 1
        let generacion = generacionDelCalculo
        let cesion = CesionDelHilo(sigue: { [weak self] in sigue() && self?.generacionDelCalculo == generacion })
        do {
            // Lo que guarda la migración de una vez es del propio cálculo; un guardado de fuera mientras se cede, no.
            let guardadosAntesDeMigrar = StoreSaveCounter.shared.count
            migrarLimitesSembradosSiHaceFalta(transactions: transactions, currencyCode: currencyCode)
            let guardadosPropios = StoreSaveCounter.shared.count - guardadosAntesDeMigrar
            try await cesion.ceder()

            let lines = (plan.lines ?? []).filter(\.isEnabled)
            // «Al 30 tendrías» recibe los pagos con sus ventas: su proyección ya las pone cuota a cuota, como el cierre del mes.
            let pagosConVentas = scheduledPayments
            // Ventas en cuotas 2.4: entran cuota a cuota por `VentasEnFlujo`, no como un pago mensual.
            let scheduledPayments = VentasEnFlujo.sinVentas(scheduledPayments)
            let monthsAhead = plan.defaultMonthsAhead
            let monthsBack = plan.defaultMonthsBack
            let adjustment: GroupBridgeStatsAdjustment = modelContext
                .map { GroupBridgeStatsAdjustment.build(from: transactions, context: $0) }
                ?? .build(from: transactions)
            try await cesion.ceder()

            let now = Date.now
            let calendar = Calendar.current
            let scope = FlujoMotorMesEntrada.alcanceDelSaldo(
                accounts: accounts, transactions: transactions, includeGroups: includeGroups
            )
            let balance = scope.map {
                FlujoMotorMesEntrada.FuenteSaldo(
                    accounts: $0.accounts, transactions: $0.transactions, currencyCode: currencyCode, converter: converter
                )
            }
            let lastMonth = calendar.date(
                byAdding: .month, value: monthsAhead, to: calendar.dateInterval(of: .month, for: now)?.start ?? now
            ) ?? now
            let filtroDePagos = scope.map {
                ProjectedFlowBuilder.PaymentFilter(accounts: EntityFilter(included: Set($0.accounts.map(\.persistentModelID))))
            } ?? .none
            let occurrences = FlujoMotorMesEntrada.ocurrencias(
                allTransactions: transactions,
                scheduledPayments: scheduledPayments,
                paymentFilter: filtroDePagos,
                currencyCode: currencyCode, adjustment: adjustment, converter: converter,
                lastMonth: lastMonth, now: now, calendar: calendar
            ) + VentasEnFlujo.ocurrencias(
                context: modelContext, divisa: currencyCode, converter: converter,
                ahora: now, ultimoMes: lastMonth, filtro: filtroDePagos, calendar: calendar
            )
            let cuentasDelSaldo = EntityFilter(included: Set((scope?.accounts ?? []).map(\.persistentModelID)))
            let prestamos = PrestamosEnFlujo.filas(
                context: modelContext, divisa: currencyCode, converter: converter, ahora: now, ultimoMes: lastMonth,
                cuentasDelSaldo: cuentasDelSaldo, calendar: calendar
            )
            let fechadosConPersonas = scope == nil ? [] : PrestamosEnFlujo.fechados(
                context: modelContext, divisa: currencyCode, converter: converter, ahora: now,
                hasta: PrestamosLogic.finDelMes(lastMonth, calendar: calendar), cuentasDelSaldo: cuentasDelSaldo,
                calendar: calendar
            )
            // «Me están devolviendo»: sube el cierre y no es ingreso, como la cuota ya cobrada.
            let devoluciones = scope == nil ? [] : VentasEnFlujo.devoluciones(
                context: modelContext, divisa: currencyCode, converter: converter, ahora: now, ultimoMes: lastMonth,
                cuentasDelSaldo: cuentasDelSaldo, calendar: calendar
            )
            // Las devoluciones de un gasto con fecha por delante: suben el cierre y tampoco son ingreso.
            let devolucionesDeGastos = scope.map {
                DevolucionesEnFlujo.fechados(
                    $0.transactions, divisa: currencyCode, adjustment: adjustment, converter: converter, ahora: now,
                    hasta: PrestamosLogic.finDelMes(lastMonth, calendar: calendar), cuentasDelSaldo: cuentasDelSaldo,
                    calendar: calendar)
            } ?? []
            let prestamosFechados = fechadosConPersonas + devoluciones + devolucionesDeGastos
            try await cesion.ceder()

            // Los movimientos de lo real y de la historia, por tramos (lo más caro del cálculo: ~210 ms en el teléfono).
            let startOfTomorrow = LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar).startOfTomorrow
            let reales = scope?.transactions ?? transactions
            let movimientos = try await Self.movimientosPorTramos(
                reales, currencyCode: currencyCode, adjustment: adjustment, converter: converter,
                startOfTomorrow: startOfTomorrow, calendar: calendar, cesion: cesion
            )
            let historia = scope == nil ? movimientos.movimientos : try await Self.movimientosPorTramos(
                transactions, currencyCode: currencyCode, adjustment: adjustment, converter: converter,
                startOfTomorrow: startOfTomorrow, calendar: calendar, cesion: cesion
            ).movimientos
            try await cesion.ceder()
            // Los saldos reales (cierres pasados y el de hoy), en una pasada por tramos (tirones 2.3.1 · 8): de una vez,
            // dentro del calculador, eran ~50-60 ms en el teléfono. El de hoy sirve también a «Al 30 tendrías».
            let saldos = try await balance?.precalcular(
                instantes: CashFlowProjectionCalculator.instantesDeSaldo(
                    monthsBack: monthsBack, monthsAhead: monthsAhead, now: now, calendar: calendar),
                now: now, calendar: calendar, cesion: cesion
            )
            try await cesion.ceder()
            // Mientras se cedía pudo cambiar el plan (otra pantalla lo reinició o lo creó): lo calculado ya no vale.
            guard self.plan?.persistentModelID == planID else { throw CancellationError() }

            let proyeccion = CashFlowProjectionCalculator.calculate(
                plan: plan,
                lines: lines,
                transactions: reales,
                allExpenseCategories: allExpenseCategories,
                allIncomeCategories: allIncomeCategories,
                scheduledPayments: scheduledPayments,
                monthsBack: monthsBack,
                monthsAhead: monthsAhead,
                currencyCode: currencyCode,
                adjustment: adjustment,
                converter: converter,
                balance: balance,
                occurrences: occurrences,
                prestamos: prestamos,
                prestamosFechados: prestamosFechados,
                historyTransactions: transactions,
                movimientosCalculados: movimientos,
                historiaCalculada: historia,
                saldosCalculados: saldos,
                now: now,
                calendar: calendar
            )
            try await cesion.ceder()
            // «Al 30 tendrías» con lo ya convertido y el saldo de hoy ya sumado, por etapas (tirones 2.3.1 · 8): rehacía la
            // proyección entera de una vez (~140 ms en el teléfono). Lo real son las cuentas del saldo (`scope`), las
            // mismas que las suyas; sin ellas devuelve `nil`, como siempre.
            let finDeMes = try await MonthEndBalanceLogic.compute(
                accounts: accounts,
                transactions: transactions,
                scheduledPayments: pagosConVentas,
                currencyCode: currencyCode,
                includeGroups: includeGroups,
                adjustment: adjustment,
                converter: converter,
                context: modelContext,
                motor: scope == nil ? nil : ProjectedFlowBuilder.MovimientosMotor(
                    contados: movimientos, historia: historia),
                hoy: saldos?.hoy,
                cesion: cesion,
                now: now,
                calendar: calendar
            )
            cesion.cerrar()
            guard !Task.isCancelled, sigue(), generacionDelCalculo == generacion,
                  self.plan?.persistentModelID == planID else { return }
            projection = proyeccion
            monthEnd = finDeMes
            ultimaFirma = firma.map { $0.conGuardados($0.storeSaves + guardadosPropios) }
            ultimoPlanID = planID
            proyeccionesCalculadas += 1
            LoadTimeMarks.ready(.cashFlow)
        } catch {
            // Cortado: no publica nada y no deja firma; la siguiente aparición calcula.
            return
        }
    }

    /// `FlujoMotorMesEntrada.movimientos` por tramos de 400 registros, cediendo entre tramo y tramo si toca. Cada registro
    /// da su movimiento sin mirar a los demás, así que el resultado es el mismo y en el mismo orden que de una vez.
    static func movimientosPorTramos(
        _ transactions: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        startOfTomorrow: Date,
        calendar: Calendar,
        cesion: CesionDelHilo,
        tamano: Int = 400
    ) async throws -> (movimientos: [FlujoMotorMes.Movimiento], aproximado: Bool) {
        var movimientos: [FlujoMotorMes.Movimiento] = []
        movimientos.reserveCapacity(transactions.count)
        var aproximado = false
        var desde = 0
        while desde < transactions.count {
            let hasta = min(desde + tamano, transactions.count)
            let tramo = FlujoMotorMesEntrada.movimientos(
                Array(transactions[desde..<hasta]), currencyCode: currencyCode, adjustment: adjustment,
                converter: converter, startOfTomorrow: startOfTomorrow, calendar: calendar
            )
            movimientos.append(contentsOf: tramo.movimientos)
            if tramo.aproximado { aproximado = true }
            desde = hasta
            try await cesion.cederSiToca()
        }
        return (movimientos, aproximado)
    }

    // MARK: - Update Starting Balance

    func updateStartingBalance(_ newBalance: Double, date: Date? = nil) {
        guard let plan else { return }
        plan.startingBalance = newBalance
        plan.startingBalanceDate = date
        do {
            try plan.modelContext?.save()
            if let planContext = plan.modelContext { Self.announcePlanChange(planContext) }
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error updating starting balance: \(error)")
            #endif
        }
    }

    func updateHorizon(monthsAhead: Int, monthsBack: Int, showAccumulatedBalance: Bool) {
        guard let plan else { return }
        plan.defaultMonthsAhead = monthsAhead
        plan.defaultMonthsBack = monthsBack
        plan.showAccumulatedBalance = showAccumulatedBalance
        do {
            try plan.modelContext?.save()
            if let planContext = plan.modelContext { Self.announcePlanChange(planContext) }
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error updating horizon: \(error)")
            #endif
        }
        planRevision += 1
    }

    // MARK: - Reset

    func resetPlan() {
        guard let ctx = modelContext, let plan else { return }

        // .cascade deleteRule handles lines and overrides automatically
        ctx.delete(plan)
        // Lo apagado en «Considerar a futuro» era de este plan: el siguiente empieza con todo encendido (19-nov-2026).
        FlujoFijosAFuturo.olvidarTodo()

        do {
            try ctx.save()
            Self.announcePlanChange(ctx)
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Error resetting plan: \(error)")
            #endif
        }

        self.plan = nil
        projection = nil
    }

    // MARK: - New Scheduled Payment Detection

    func checkNewScheduledPayments(payments: [ScheduledPayment]) -> [ScheduledPayment] {
        guard let plan else { return [] }
        // Todos los pagos de cada línea, no solo el de la relación (encargo del 2026-11-20).
        let linkedPaymentIDs = Set((plan.lines ?? []).filter { !$0.isDeleted }.flatMap(\.scheduledPaymentIDs))
        return payments.filter { payment in
            payment.isActive && !linkedPaymentIDs.contains(payment.id)
        }
    }

    // MARK: - Cash Flow Comment

    func loadCashFlowComment(currencyCode: String) async {
        guard let projection else { return }

        let hash = InsightsLLMService.projectionHash(projection)
        let needsReload = cashFlowComment == nil || hash != lastCommentProjectionHash || !lastCommentWasAI
        guard needsReload else { return }

        isLoadingComment = true
        do {
            cashFlowComment = try await InsightsLLMService.shared.generateCashFlowInsight(
                projection: projection,
                currencyCode: currencyCode
            )
            lastCommentWasAI = true
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: LLM error: \(error)")
            #endif
            cashFlowComment = nil
            lastCommentWasAI = false
        }
        isLoadingComment = false
        lastCommentProjectionHash = hash
    }

    func loadDeviationComment(
        deviations: [(name: String, planned: Double, actual: Double, excess: Double)],
        currencyCode: String
    ) async {
        let key = deviations.map(\.name).joined(separator: ",")
        guard !deviations.isEmpty, key != lastDeviationKey || deviationComment == nil else { return }

        isLoadingDeviationComment = true
        do {
            deviationComment = try await InsightsLLMService.shared.generateDeviationInsight(
                deviations: deviations,
                currencyCode: currencyCode
            )
        } catch {
            #if DEBUG
            print("CashFlowPlanViewModel: Deviation LLM error: \(error)")
            #endif
            deviationComment = nil
        }
        isLoadingDeviationComment = false
        lastDeviationKey = key
    }

    // Snapshot intencional: estos comments se almacenan en `cashFlowComment` /
    // `deviationComment` del VM y se regeneran al recompute del plan, no al cambiar
    // prefs en runtime. YalaFormatter deprecated permitido aquí — el string queda
    // stale hasta el próximo recompute (UX aceptable: comment del sheet, no UI viva).
    static func generateRuleBasedComment(_ projection: CashFlowProjection, currencyCode: String) -> String {
        let months = projection.months
        guard !months.isEmpty else { return "" }

        // El saldo de los meses que vienen (el mes en curso incluido): uno cerrado ya pasó, y sin cuentas que sumen no
        // hay saldo del que hablar (`accumulatedBalance == nil`). Antes leía `?? 0` y decía «tendrías S/ 0».
        let ahead = Self.monthsWithBalanceAhead(months)
        let negativeMonths = ahead.filter { ($0.accumulatedBalance ?? 0) < 0 }
        let currentMonth = months.first(where: { $0.isCurrent })

        // Check for months going negative
        if let firstNegative = negativeMonths.first {
            let monthName = firstNegative.date.formatted(.dateTime.month(.wide)).lowercased()
            return L10n.CashFlowPlan.commentNegative(monthName)
        }

        // Current month tight (net < 10% of income)
        if let current = currentMonth, current.totalIncome > 0,
           current.netFlow < current.totalIncome * 0.1 {
            let margin = YalaFormatterStatic.currency(value: current.netFlow, currencyCode: currencyCode)
            return L10n.CashFlowPlan.commentTight(margin)
        }

        // All positive — good health
        if negativeMonths.isEmpty, let lastMonth = ahead.last {
            let endBalance = YalaFormatterStatic.currency(value: lastMonth.accumulatedBalance ?? 0, currencyCode: currencyCode)
            return L10n.CashFlowPlan.commentHealthy(endBalance)
        }

        // Default
        return L10n.CashFlowPlan.commentDefault(months.count)
    }

    /// La frase de «Gastos por revisar». Las cifras son promedios por mes de `monthCount` meses (los de la gráfica), y la
    /// frase lo dice (decisión 35 de la revisión 2.3); con un solo mes, ese mes es el actual y no hay promedio.
    static func generateDeviationRuleComment(
        _ deviations: [(name: String, amount: Double)],
        monthCount: Int,
        currencyCode: String
    ) -> String {
        guard !deviations.isEmpty else { return "" }

        let top = deviations[0]
        let topFormatted = YalaFormatterStatic.currency(value: top.amount, currencyCode: currencyCode)
        let averages = monthCount > 1

        if deviations.count == 1 {
            return averages
                ? L10n.CashFlowPlan.deviationAverageSingle(monthCount, top.name, topFormatted)
                : L10n.CashFlowPlan.deviationThisMonthSingle(top.name, topFormatted)
        }

        let totalExcess = deviations.reduce(0.0) { $0 + $1.amount }
        let totalFormatted = YalaFormatterStatic.currency(value: totalExcess, currencyCode: currencyCode)
        return averages
            ? L10n.CashFlowPlan.deviationAverageMultiple(monthCount, top.name, topFormatted, totalFormatted)
            : L10n.CashFlowPlan.deviationThisMonthMultiple(top.name, topFormatted, totalFormatted)
    }

    /// Los meses del mes en curso en adelante que llevan saldo.
    static func monthsWithBalanceAhead(_ months: [CashFlowMonth]) -> [CashFlowMonth] {
        months.filter { !$0.isPast && $0.accumulatedBalance != nil }
    }

    static func generateCombinedComment(
        _ projection: CashFlowProjection,
        savings: [(actual: Double, planned: Double)],
        currencyCode: String
    ) -> String {
        let months = projection.months
        guard !months.isEmpty else { return "" }

        // El saldo de los meses que vienen (el mes en curso incluido): uno cerrado ya pasó, y sin cuentas que sumen no
        // hay saldo del que hablar (`accumulatedBalance == nil`). Antes leía `?? 0` y decía «tendrías S/ 0».
        let ahead = Self.monthsWithBalanceAhead(months)
        let negativeMonths = ahead.filter { ($0.accumulatedBalance ?? 0) < 0 }
        let currentMonth = months.first(where: { $0.isCurrent })
        let hasSavings = !savings.isEmpty
        let avgActual = hasSavings ? savings.map(\.actual).reduce(0, +) / Double(savings.count) : 0
        let avgPlanned = hasSavings ? savings.map(\.planned).reduce(0, +) / Double(savings.count) : 0

        // 1. Balance goes negative
        if let firstNegative = negativeMonths.first {
            let monthName = firstNegative.date.formatted(.dateTime.month(.wide)).lowercased()
            return L10n.CashFlowPlan.commentNegative(monthName)
        }

        // 2. Actual savings consistently below plan
        if hasSavings, avgPlanned > 0, avgActual < avgPlanned * 0.8 {
            let diff = YalaFormatterStatic.currency(value: avgPlanned - avgActual, currencyCode: currencyCode)
            return L10n.CashFlowPlan.commentSavingsBelow(diff)
        }

        // 3. Current month tight (net < 10% of income)
        if let current = currentMonth, current.totalIncome > 0,
           current.netFlow < current.totalIncome * 0.1 {
            let margin = YalaFormatterStatic.currency(value: current.netFlow, currencyCode: currencyCode)
            return L10n.CashFlowPlan.commentTight(margin)
        }

        // 4. Actual savings beat plan
        if hasSavings, avgActual >= avgPlanned, avgPlanned > 0, let lastMonth = ahead.last {
            let diff = YalaFormatterStatic.currency(value: avgActual - avgPlanned, currencyCode: currencyCode)
            let endBalance = YalaFormatterStatic.currency(value: lastMonth.accumulatedBalance ?? 0, currencyCode: currencyCode)
            return L10n.CashFlowPlan.commentSavingsAbove(diff, endBalance)
        }

        // 5. Healthy plan
        if negativeMonths.isEmpty, let lastMonth = ahead.last {
            if hasSavings {
                let avgFormatted = YalaFormatterStatic.currency(value: avgActual, currencyCode: currencyCode)
                let endBalance = YalaFormatterStatic.currency(value: lastMonth.accumulatedBalance ?? 0, currencyCode: currencyCode)
                return L10n.CashFlowPlan.commentHealthyWithSavings(avgFormatted, endBalance)
            }
            let endBalance = YalaFormatterStatic.currency(value: lastMonth.accumulatedBalance ?? 0, currencyCode: currencyCode)
            return L10n.CashFlowPlan.commentHealthy(endBalance)
        }

        // 6. Default
        return L10n.CashFlowPlan.commentDefault(months.count)
    }

}
