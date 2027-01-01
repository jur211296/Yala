//
//  ScheduledPaymentsViewModel.swift
//  Yala
//
//  ViewModel for managing scheduled payments, filtering, and UI state
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class ScheduledPaymentsViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?

    // MARK: - Debounce state

    private var recalculateTask: Task<Void, Never>?
    private var pendingReload = false
    private(set) var isInBackground = false

    // MARK: - Monthly totals cache

    private struct MonthlyTotalsCache {
        let monthAnchor: Date
        let preferredCurrency: String
        let ratedPaid: ScheduledPaymentCalendarLogic.RatedSum
        let ratedPending: ScheduledPaymentCalendarLogic.RatedSum
        let subscriptionsPerMonth: SubscriptionsPerMonth?
    }
    /// Lo que cuestan al mes las suscripciones activas, con lo anual y lo semanal repartido (PAGO-42).
    struct SubscriptionsPerMonth: Equatable {
        let amount: Double
        /// Alguna es de monto variable, o lo convertido con una tasa aproximada pesa.
        let isEstimate: Bool
    }
    private var cachedMonthlyTotals: MonthlyTotalsCache?

    // MARK: - Data

    private(set) var allPayments: [ScheduledPayment] = []

    // MARK: - Tab State

    /// Currently selected tab (recurring, subscriptions, all)
    var selectedTab: ScheduledPaymentsTab = .all

    // MARK: - Filter State

    /// Selected account IDs for filtering
    var selectedAccounts: Set<PersistentIdentifier> = []

    /// Selected category IDs for filtering
    var selectedCategories: Set<PersistentIdentifier> = []

    /// Selected subcategory IDs for filtering
    var selectedSubcategories: Set<PersistentIdentifier> = []

    /// Selected tag IDs for filtering
    var selectedTags: Set<PersistentIdentifier> = []

    /// Selected transaction natures (income/expense)
    var selectedTransactionNatures: Set<String> = []

    // MARK: - UI State

    /// Whether to show the filters sheet
    var showFiltersSheet: Bool = false

    /// Whether to show the payment editor sheet
    var showPaymentEditor: Bool = false

    /// The payment being edited (nil for new payment)
    var editingPayment: ScheduledPayment?

    /// Whether to hide inactive payments
    var hideInactive: Bool = false

    // MARK: - View Mode State
    // La vista (Lista, Línea de tiempo, Calendario) vive en `AppPreferences.scheduledPaymentsViewMode`, recordada.

    /// Selected month for both list and calendar views (shared)
    var selectedMonth: Date = Date.now

    /// Whether to show the period selector sheet
    var showPeriodSelector: Bool = false

    // MARK: - Computed Data

    /// Payments grouped by due status (filtered by selectedMonth)
    var groupedPayments: [(status: DueStatus, payments: [ScheduledPaymentSummary])] = []

    /// Paid count for each payment in the selected month (paymentID -> count)
    private(set) var paidStatusForMonth: [String: Int] = [:]

    /// Cached paid amounts — pre-computed in calculatePaymentData(), consumed by calculateMonthlyTotal()
    private(set) var cachedPaidAmounts: [String: [PaidOccurrenceInfo]] = [:]

    /// Smart label for the selected month
    var monthYearLabel: String {
        let calendar = Calendar.current
        let now = Date.now
        if calendar.isDate(selectedMonth, equalTo: now, toGranularity: .month) {
            return L10n.Period.thisMonth
        } else if let lastMonth = calendar.date(byAdding: .month, value: -1, to: now),
                  calendar.isDate(selectedMonth, equalTo: lastMonth, toGranularity: .month) {
            return L10n.Period.lastMonth
        } else if let nextMonth = calendar.date(byAdding: .month, value: 1, to: now),
                  calendar.isDate(selectedMonth, equalTo: nextMonth, toGranularity: .month) {
            return L10n.Period.nextMonth
        } else {
            return ScheduledPaymentDateText.monthYear(selectedMonth)
        }
    }

    // MARK: - Paid/Pending Totals

    /// All flat summaries from groupedPayments
    private var allSummaries: [ScheduledPaymentSummary] {
        groupedPayments.flatMap(\.payments)
    }

    /// Monthly total of paid payments (excluding income and skipped), converted to preferred currency
    func monthlyTotalPaid(preferredCurrencyCode: String) -> Double {
        ensureMonthlyTotalsCached(preferredCurrencyCode: preferredCurrencyCode).ratedPaid.total
    }

    /// Monthly total of pending (unpaid, non-skipped) payments (excluding income), converted to preferred currency
    func monthlyTotalPending(preferredCurrencyCode: String) -> Double {
        ensureMonthlyTotalsCached(preferredCurrencyCode: preferredCurrencyCode).ratedPending.total
    }

    /// Qué cifras de la cabecera llevan «≈» por la tasa: las que suman lo convertido con una aproximada, si pesa
    /// (`ApproximateMarkThreshold`). Sale de la misma pasada que las cifras.
    func monthlyTotalsApproximateByRate(preferredCurrencyCode: String) -> (paid: Bool, pending: Bool, total: Bool) {
        let totals = ensureMonthlyTotalsCached(preferredCurrencyCode: preferredCurrencyCode)
        return (totals.ratedPaid.isApproximate, totals.ratedPending.isApproximate,
                (totals.ratedPaid + totals.ratedPending).isApproximate)
    }

    /// «Tus suscripciones equivalen a S/ 233 al mes»: sigue los filtros de la lista, no el mes elegido. `nil` sin ninguna.
    func subscriptionsPerMonth(preferredCurrencyCode: String) -> SubscriptionsPerMonth? {
        ensureMonthlyTotalsCached(preferredCurrencyCode: preferredCurrencyCode).subscriptionsPerMonth
    }

    private func computeSubscriptionsPerMonth(preferredCurrencyCode: String) -> SubscriptionsPerMonth? {
        let subscriptions = getSubscriptions(from: VentasEnFlujo.sinVentas(allPayments))
            .filter(EquivalenteMensual.esSuscripcionQueCuenta)
        guard !subscriptions.isEmpty else { return nil }
        var sum = ScheduledPaymentCalendarLogic.RatedSum()
        for payment in subscriptions {
            let converted = convertedForTotals(
                payment.amount * EquivalenteMensual.multiplicador(de: payment),
                from: payment.currencyCode, to: preferredCurrencyCode)
            sum.add(converted.amount, isApproximate: converted.isApproximate)
        }
        return SubscriptionsPerMonth(
            amount: sum.total,
            // Una variable en la que tu parte es 0 no mueve la cifra: la regla de `monthEstimates`, la del mismo hero.
            isEstimate: sum.isApproximate || subscriptions.contains { $0.isVariableAmount && $0.amount != 0 })
    }

    /// Un importe en la divisa preferida con la última tasa, y si esa tasa es aproximada.
    private func convertedForTotals(
        _ amount: Double, from sourceCurrency: String, to preferredCurrencyCode: String
    ) -> (amount: Double, isApproximate: Bool) {
        guard sourceCurrency != preferredCurrencyCode, amount > 0 else { return (amount, false) }
        let converter = CurrencyConverter.shared
        guard let context = modelContext else {
            // Sin almacén, la tabla fija de la app: nunca es la tasa del día.
            let fallback = converter.convertWithFallback(
                Decimal(amount), from: sourceCurrency, to: preferredCurrencyCode)
            return (NSDecimalNumber(decimal: fallback).doubleValue, true)
        }
        let checked = converter.convertCheckedWithLatestRate(
            Decimal(amount), from: sourceCurrency, to: preferredCurrencyCode, context: context)
        return (NSDecimalNumber(decimal: checked.amount).doubleValue, !checked.quality.isExact)
    }

    /// Returns cached totals if valid; otherwise computes paid+pending in a single pass and caches.
    @discardableResult
    private func ensureMonthlyTotalsCached(preferredCurrencyCode: String) -> MonthlyTotalsCache {
        let anchor = Calendar.current.startOfMonth(for: selectedMonth)
        if let cache = cachedMonthlyTotals,
           cache.preferredCurrency == preferredCurrencyCode,
           Calendar.current.isDate(cache.monthAnchor, equalTo: selectedMonth, toGranularity: .month) {
            return cache
        }

        var paid = ScheduledPaymentCalendarLogic.RatedSum()
        var pending = ScheduledPaymentCalendarLogic.RatedSum()
        for summary in allSummaries {
            // Misma regla que el total del mes (`calculateMonthlyTotal`): lo pagado cuenta siempre, aunque el pago ya no
            // esté activo (una sola vez aprobada, última fecha antes del fin); lo pendiente, solo si está activo. Un pago
            // pausado salía en «Pendiente» y no en el total, y las cifras dejaban de sumar.
            guard !summary.isSkippedForMonth,
                  summary.isPaidForMonth || summary.payment.isActive,
                  summary.payment.transactionType != "income" else { continue }
            let contribution = convertedForTotals(
                summary.displayAmount, from: summary.displayCurrencyCode, to: preferredCurrencyCode)
            if summary.isPaidForMonth {
                paid.add(contribution.amount, isApproximate: contribution.isApproximate)
            } else {
                pending.add(contribution.amount, isApproximate: contribution.isApproximate)
            }
        }

        let totals = MonthlyTotalsCache(
            monthAnchor: anchor,
            preferredCurrency: preferredCurrencyCode,
            ratedPaid: paid,
            ratedPending: pending,
            subscriptionsPerMonth: computeSubscriptionsPerMonth(preferredCurrencyCode: preferredCurrencyCode)
        )
        cachedMonthlyTotals = totals
        return totals
    }

    private func invalidateMonthlyTotals() { cachedMonthlyTotals = nil }

    // MARK: - Filter Computed Properties

    /// Whether any filters are active
    var hasActiveFilters: Bool {
        !selectedAccounts.isEmpty ||
        !selectedCategories.isEmpty ||
        !selectedSubcategories.isEmpty ||
        !selectedTags.isEmpty ||
        !selectedTransactionNatures.isEmpty
    }

    /// Count of active filters
    var activeFilterCount: Int {
        var count = 0
        if !selectedAccounts.isEmpty { count += 1 }
        if !selectedCategories.isEmpty || !selectedSubcategories.isEmpty { count += 1 }
        if !selectedTags.isEmpty { count += 1 }
        if !selectedTransactionNatures.isEmpty { count += 1 }
        return count
    }

    // MARK: - Initialization

    init() {}

    // MARK: - Context Setup

    func setContext(_ context: ModelContext) {
        let isNewContext = self.modelContext !== context
        self.modelContext = context
        if isNewContext { loadPayments() }
    }

    func loadPayments() {
        guard let context = modelContext else { return }

        let descriptor = FetchDescriptor<ScheduledPayment>(
            sortBy: [SortDescriptor(\.nextDueDate)]
        )

        do {
            // Un pago que espera su borrado con «Deshacer» ya no sale (UX 2.2 · L10-15).
            let fetched = ScheduledPaymentPendingDeletion.shared.visible(try context.fetch(descriptor))
            if fetched != allPayments {
                allPayments = fetched
                // Clean up skipped dates older than 1 year (prevents unbounded growth via iCloud sync)
                for payment in allPayments {
                    payment.cleanupOldSkippedDates()
                }
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error loading payments: \(error)")
            #endif
        }
    }

    /// Save + refresco de widget/UI + re-plan de summaries agendadas. Los sitios que
    /// mutan inputs del planner (skip/unskip, asociar/desvincular TX) pasan por aquí;
    /// `advanceOccurrence` NO re-planea a propósito (crear el draft adelantado no cambia
    /// `nextDueDate` — el re-plan llega al APROBAR, vía `handleDraftApproved`).
    private func persistAndRefresh(context: ModelContext) throws {
        try context.save()
        WidgetDataCache.updateCache(context: context)
        SessionState.shared.incrementDataVersion()
        ScheduledPaymentNotificationService.shared.requestSummaryReplan()
    }

    // MARK: - Skip/Unskip

    func skipOccurrence(payment: ScheduledPayment, date: Date) {
        guard let context = modelContext else { return }
        let schedule = payment.occurrenceSchedule
        let skippedBefore = payment.skippedDates
        payment.skipDate(date)
        rejectPendingDraft(for: payment, occurrence: date, schedule: schedule, skippedBefore: skippedBefore)
        do {
            try persistAndRefresh(context: context)
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error saving skip: \(error)")
            #endif
        }
        loadPayments()
    }

    /// `true` si la fecha volvió y se guardó: el «Deshacer» del aviso vibra solo entonces (card C3).
    @discardableResult
    func unskipOccurrence(payment: ScheduledPayment, date: Date) -> Bool {
        guard let context = modelContext else { return false }
        payment.unskipDate(date)
        ScheduledPaymentDraftService.recreateDraftIfNeeded(for: payment, date: date, context: context)
        var saved = false
        do {
            try persistAndRefresh(context: context)
            saved = true
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error saving unskip: \(error)")
            #endif
        }
        loadPayments()
        return saved
    }

    /// Retira el pendiente de la ocurrencia que se acaba de resolver (asociada o saltada), y SOLO ese: los de otras
    /// fechas del mismo pago siguen en la Bandeja (`ScheduledDraftOccurrenceLogic.retiresOnResolving`, lote E de
    /// hallazgos 2.3.1). `schedule` y `skippedBefore` son los del pago antes de este gesto.
    private func rejectPendingDraft(
        for payment: ScheduledPayment, occurrence: Date, schedule: ScheduledDraftOccurrenceLogic.Schedule,
        skippedBefore: Set<String>
    ) {
        guard let context = modelContext else { return }
        let paymentID = payment.id.uuidString
        do {
            let descriptor = FetchDescriptor<InboxDraft>(
                predicate: #Predicate<InboxDraft> { draft in
                    draft.statusRaw == "pending" && draft.sourceScheduledPaymentID != nil
                }
            )
            let drafts = try context.fetch(descriptor)
            for draft in drafts where draft.sourceScheduledPaymentID == paymentID
                && ScheduledDraftOccurrenceLogic.retiresOnResolving(
                    draftDate: draft.scheduledOccurrenceDate, occurrence: occurrence, schedule: schedule,
                    isAccountedFor: { skippedBefore.contains(ScheduledPayment.dateKey(for: $0)) }) {
                draft.statusRaw = "rejected"
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error rejecting draft: \(error)")
            #endif
        }
    }

    // MARK: - Pausar / reanudar (UX 2.2 · L10-7)

    /// Pausa o reanuda un pago desde el detalle o la pulsación larga de la fila. Pausado no avisa ni cuenta en las cifras
    /// (B11). Al reanudar, la próxima fecha pasa a la primera desde hoy: lo que cayó en pausa no deja un borrador en la
    /// Bandeja por un pago que la persona decidió no hacer.
    func setPaused(_ payment: ScheduledPayment, paused: Bool) {
        guard let context = modelContext else { return }
        if paused {
            guard payment.isActive else { return }
            payment.isActive = false
        } else {
            guard payment.isPausedByUser else { return }
            payment.nextDueDate = ScheduledPaymentListLogic.resumedNextDueDate(
                current: payment.nextDueDate, today: Date.now
            ) { month in
                getPaymentDatesInMonth(payment: payment, month: month)
            }
            payment.isActive = true
        }
        do {
            try persistAndRefresh(context: context)
            // Reanudado y con la próxima fecha hoy: su borrador entra en la Bandeja ahora, no en el próximo arranque.
            if !paused, ScheduledPaymentEditorViewModel.llevarALaBandejaSiVence(payment, context: context) > 0 {
                SessionState.shared.incrementDataVersion()
            }
            // Pausar o reanudar, una vez guardado (card C4; mapa de `DS.Haptic`).
            DS.Haptic.success()
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error saving pause: \(error)")
            #endif
        }
        loadPayments()
        calculatePaymentData(payments: allPayments)
    }

    // MARK: - Cambio de precio (S2 de pagos recurrentes)

    /// «Actualizar» del aviso «Netflix subió a S/ 49,90»: el pago pasa al precio de los dos últimos cobros. Los registros
    /// pasados no se tocan.
    func updateAmount(_ payment: ScheduledPayment, to amount: Double) {
        guard let context = modelContext, amount > 0, amount.isFinite else { return }
        payment.amount = amount
        do {
            try persistAndRefresh(context: context)
            DS.Haptic.success()
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error saving amount: \(error)")
            #endif
        }
        loadPayments()
        calculatePaymentData(payments: allPayments)
    }

    // MARK: - «Ya lo pagué» → «Apuntarlo ahora» (UX 2.2 · L10-9, L10-11)

    /// El borrador con el que se apunta una fecha (`ScheduledPaymentPayNow.draftForPaying`, compartido con el widget).
    func draftForPaying(_ payment: ScheduledPayment, occurrence: Date) -> (draft: InboxDraft, isNew: Bool)? {
        guard let context = modelContext else { return nil }
        return ScheduledPaymentPayNow.draftForPaying(payment, occurrence: occurrence, context: context)
    }

    /// «Apuntarlo ahora» en un toque (`ScheduledPaymentPayNow.recordPaymentNow`, la misma lógica que el botón del widget
    /// de Pagos planificados). Lanza lo que lance la Bandeja.
    @discardableResult
    func recordPaymentNow(
        _ payment: ScheduledPayment,
        occurrence: Date,
        amount: Double,
        draftService: DraftService,
        currencyConverter: CurrencyConverter
    ) throws -> TransactionItem? {
        guard let context = modelContext else { return nil }
        guard let recorded = try ScheduledPaymentPayNow.recordPaymentNowUndoable(
            payment, occurrence: occurrence, amount: amount, draftService: draftService,
            currencyConverter: currencyConverter, context: context)
        else { return nil }
        // El detalle lo recoge al cerrarse la hoja y enseña «Apuntaste … · Deshacer» (decisión 24 de 2.3, D1).
        recordedPaymentAwaitingNotice = recorded.undo
        loadPayments()
        calculatePaymentData(payments: allPayments)
        return recorded.transaction
    }

    // MARK: - Deshacer «Apuntar» y «Ya no está pagado» (decisión 24 de 2.3, D1 + D2)

    /// Lo último que apuntó «Apuntarlo ahora», hasta que el detalle enseñe su aviso. Se consume una vez.
    @ObservationIgnored private(set) var recordedPaymentAwaitingNotice: RecordedPaymentUndo?

    /// Lo apuntado que espera su aviso, consumido: un segundo cierre de la hoja no vuelve a enseñarlo.
    func takeRecordedPaymentAwaitingNotice() -> RecordedPaymentUndo? {
        defer { recordedPaymentAwaitingNotice = nil }
        return recordedPaymentAwaitingNotice
    }

    /// «Deshacer» del aviso «Apuntaste …»: el registro creado espera su borrado con su propio aviso «Eliminaste … ·
    /// Deshacer», como en Registros (`RecordPendingDeletion`); al vencer, `undoRecordedPayment` lo borra y devuelve el
    /// pago y el borrador a como estaban. `refresh` repinta el detalle.
    func requestUndoRecordedPayment(_ undo: RecordedPaymentUndo, name: String, refresh: @escaping @MainActor () -> Void) {
        guard let context = modelContext else { return }
        let onUndo = DevolucionesService.soltarMientrasEspera([undo.transactionID], context: context)
        RecordPendingDeletion.shared.request(
            id: undo.transactionID,
            transferPairID: nil,
            name: name,
            refreshAfterUndo: { WidgetDataCache.updateCache(context: context); refresh() },
            onUndo: onUndo[undo.transactionID]
        ) { [weak self] in
            ScheduledPaymentPayNow.undoRecordedPayment(undo, context: context)
            self?.loadPayments()
            if let self { self.calculatePaymentData(payments: self.allPayments) }
            refresh()
        }
    }

    /// «Ya no está pagado → Borrar el registro»: los registros de esa fecha esperan su borrado con «Deshacer», como en
    /// Registros. Mientras esperan no se ven en ninguna pantalla, así que la fecha ya sale sin pagar.
    func requestDeleteUnpaidRecords(
        _ entries: [(id: PersistentIdentifier, transferPairID: String?, name: String)],
        refresh: @escaping @MainActor () -> Void
    ) {
        guard let context = modelContext, !entries.isEmpty else { return }
        RecordPendingDeletion.shared.requestBatch(
            entries,
            refreshAfterUndo: { WidgetDataCache.updateCache(context: context); refresh() },
            onUndo: DevolucionesService.soltarMientrasEspera(entries.map(\.id), context: context)
        ) { [weak self] stillPending in
            ScheduledPaymentPayNow.deleteRecords(Array(stillPending), context: context)
            self?.loadPayments()
            if let self { self.calculatePaymentData(payments: self.allPayments) }
            refresh()
        }
    }

    /// Deshace un alta a medias: si el borrador se CREÓ para «Pagar ahora» (`draftForPaying` con `isNew`) y la persona
    /// cerró sin guardar, no se queda en la Bandeja como un pendiente que nadie pidió. Uno que ya esperaba ahí no se toca.
    func discardUnusedPayNowDraft(_ draft: InboxDraft) {
        guard let context = modelContext, draft.status == .pending, draft.approvedTransaction == nil else { return }
        context.delete(draft)
        do {
            try context.save()
            SessionState.shared.incrementDataVersion()
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error discarding pay-now draft: \(error)")
            #endif
        }
    }

    // MARK: - Paid Status

    /// Apply shared filters (active, accounts, subcategories, categories, tags, natures) to a payment list.
    private func applyPaymentFilters(_ payments: [ScheduledPayment]) -> [ScheduledPayment] {
        var filtered = payments

        if hideInactive {
            filtered = filtered.filter { $0.isActive }
        }
        if !selectedAccounts.isEmpty {
            filtered = filtered.filter { payment in
                guard let accountID = payment.account?.persistentModelID else { return false }
                return selectedAccounts.contains(accountID)
            }
        }
        if !selectedSubcategories.isEmpty {
            filtered = filtered.filter { payment in
                guard let subID = payment.subcategory?.persistentModelID else { return false }
                return selectedSubcategories.contains(subID)
            }
        }
        if !selectedCategories.isEmpty && selectedSubcategories.isEmpty {
            filtered = filtered.filter { payment in
                guard let catID = payment.subcategory?.safeCategory.persistentModelID else { return false }
                return selectedCategories.contains(catID)
            }
        }
        if !selectedTags.isEmpty {
            // CSV-mirror SSOT: map selectedTags (PersistentIdentifier) → Set<UUID> via local Tag fetch,
            // then compare against payment.resolvedTagIDs (CSV-first with M2M fallback).
            let selectedTagUUIDs: Set<UUID>
            do {
                let allTags = try (modelContext?.fetch(FetchDescriptor<Tag>())) ?? []
                selectedTagUUIDs = Set(
                    allTags.filter { selectedTags.contains($0.persistentModelID) }.map(\.id)
                )
            } catch {
                #if DEBUG
                print("ScheduledPaymentsViewModel: applyPaymentFilters tag fetch error: \(error)")
                #endif
                selectedTagUUIDs = []
            }
            if !selectedTagUUIDs.isEmpty {
                filtered = filtered.filter { payment in
                    let paymentTagIDs = payment.resolvedTagIDs(scheduleBackfill: true) ?? []
                    return !paymentTagIDs.isDisjoint(with: selectedTagUUIDs)
                }
            }
        }

        return filtered
    }

    private func loadPaidAmounts(for payments: [ScheduledPayment], month: Date) -> [String: [PaidOccurrenceInfo]] {
        guard let context = modelContext else { return [:] }
        return ScheduledPaymentPaidStatusHelper.loadPaidAmounts(for: payments, month: month, context: context)
    }

    // MARK: - Data Calculation

    /// Calculate and group payments for display, filtered by selectedMonth
    func calculatePaymentData(payments: [ScheduledPayment]) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date.now)
        let isCurrentMonth = calendar.isDate(selectedMonth, equalTo: today, toGranularity: .month)
        let isPastMonth = calendar.startOfMonth(for: selectedMonth) < calendar.startOfMonth(for: today)

        // Filter by tab (payment category)
        var filtered = payments
        if let categoryFilter = selectedTab.categoryFilter {
            filtered = filtered.filter { $0.paymentCategory == categoryFilter }
        }

        // Filter income payments in expenses-only mode
        if SessionState.shared.isExpensesOnlyMode {
            filtered = filtered.filter { $0.transactionType != "income" }
        }

        // Apply shared filters
        filtered = applyPaymentFilters(filtered)

        // Apply transaction nature filter (income/expense)
        if !selectedTransactionNatures.isEmpty {
            filtered = filtered.filter { payment in
                selectedTransactionNatures.contains(payment.transactionType)
            }
        }

        // Filter to only payments with occurrences in selectedMonth
        filtered = filtered.filter { payment in
            !getPaymentDatesInMonth(payment: payment, month: selectedMonth).isEmpty
        }

        // Load paid amounts for ALL payments (not just filtered) so calculateMonthlyTotal() can use the cache
        cachedPaidAmounts = loadPaidAmounts(for: payments, month: selectedMonth)
        let paidAmounts = cachedPaidAmounts
        paidStatusForMonth = paidAmounts.mapValues(\.count)

        // Calculate summaries with one entry per occurrence
        var summaries: [ScheduledPaymentSummary] = []
        for payment in filtered {
            let dates = getPaymentDatesInMonth(payment: payment, month: selectedMonth)
            var remainingInfos = paidAmounts[payment.id.uuidString] ?? []

            for date in dates.sorted() {
                let dueStatus: DueStatus
                if isPastMonth {
                    dueStatus = .past
                } else if isCurrentMonth {
                    let dueDate = calendar.startOfDay(for: date)
                    let daysUntil = calendar.dateComponents([.day], from: today, to: dueDate).day ?? 0
                    if daysUntil < 0 { dueStatus = .past }
                    else if daysUntil == 0 { dueStatus = .today }
                    else { dueStatus = .upcoming }
                } else {
                    dueStatus = .upcoming
                }

                let daysUntilDue = calendar.dateComponents([.day], from: today, to: date).day ?? 0
                let (icon, color) = getPaymentDisplayProperties(payment: payment)
                let isSkipped = payment.isDateSkipped(date)
                let isPaid = !remainingInfos.isEmpty && !isSkipped
                var occurrencePaidAmount: Double? = nil
                var occurrencePaidCurrency: String? = nil
                if isPaid {
                    let info = remainingInfos.removeFirst()
                    occurrencePaidAmount = info.amount
                    occurrencePaidCurrency = info.currencyCode
                }

                summaries.append(ScheduledPaymentSummary(
                    payment: payment,
                    dueDate: date,
                    dueStatus: dueStatus,
                    daysUntilDue: daysUntilDue,
                    icon: icon,
                    color: color,
                    isPaidForMonth: isPaid,
                    isSkippedForMonth: isSkipped,
                    paidAmount: occurrencePaidAmount,
                    paidCurrencyCode: occurrencePaidCurrency
                ))
            }
        }

        // Group by due status
        let grouped = Dictionary(grouping: summaries) { $0.dueStatus }

        // Sort by status order and create final array
        groupedPayments = DueStatus.allCases
            .compactMap { status -> (status: DueStatus, payments: [ScheduledPaymentSummary])? in
                guard let payments = grouped[status], !payments.isEmpty else { return nil }
                let sortedPayments = payments.sorted(by: ScheduledPaymentSummary.isOrderedBefore)
                return (status: status, payments: sortedPayments)
            }
            .sorted { $0.status.sortOrder < $1.status.sortOrder }

        invalidateMonthlyTotals()
    }

    // MARK: - Display Properties

    /// Determine display icon and color for a payment
    func getPaymentDisplayProperties(payment: ScheduledPayment) -> (icon: String, color: String) {
        Self.paymentDisplayProperties(for: payment)
    }

    /// El icono y el color de un pago sin logo: los de su subcategoría (o su categoría), o el de siempre según el tipo.
    /// Criterio común: lo usan la lista de Pagos planificados y el Flujo de caja (`FlujoPagoIcono`).
    static func paymentDisplayProperties(for payment: ScheduledPayment) -> (icon: String, color: String) {
        // If has subcategory, use its icon/color
        if let subcategory = payment.subcategory {
            let icon = subcategory.iconName ?? subcategory.safeCategory.iconName ?? "creditcard.fill"
            let color = subcategory.colorHex ?? subcategory.safeCategory.colorHex
            return (icon, color)
        }

        // Default based on payment category
        if payment.paymentCategory == PaymentCategory.subscription.rawValue {
            return ("creditcard.and.123", AppConstants.defaultColorHex) // Electric indigo
        } else {
            return ("arrow.trianglehead.2.clockwise.rotate.90", AppConstants.defaultColorHex)
        }
    }

    // MARK: - Filter Actions

    /// Clear all filters
    func clearFilters() {
        selectedAccounts.removeAll()
        selectedCategories.removeAll()
        selectedSubcategories.removeAll()
        selectedTags.removeAll()
        selectedTransactionNatures.removeAll()
    }

    // MARK: - Editor Actions

    /// Open editor for new payment
    func createNewPayment() {
        editingPayment = nil
        showPaymentEditor = true
    }

    // MARK: - Transaction Association (M3)

    /// Fetch candidate transactions for manual association with a scheduled payment.
    /// Filters: within ±15 days of the occurrence date, same type (income/expense), no existing association.
    /// The window spans adjacent months so a payment registered just before/after the due date is still found.
    /// Sorted by amount proximity to payment amount.
    func fetchCandidateTransactions(for payment: ScheduledPayment, referenceDate: Date) -> [TransactionItem] {
        guard let context = modelContext else { return [] }
        let calendar = Calendar.current
        let referenceDay = calendar.startOfDay(for: referenceDate)
        let window = ScheduledPaymentDetailLogic.linkWindowDays
        guard let windowStart = calendar.date(byAdding: .day, value: -window, to: referenceDay),
              let windowEnd = calendar.date(byAdding: .day, value: window + 1, to: referenceDay) else { return [] }

        do {
            var descriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate<TransactionItem> { tx in
                    tx.date >= windowStart && tx.date < windowEnd &&
                    tx.scheduledPaymentID == nil
                },
                sortBy: [SortDescriptor(\.date, order: .reverse)]
            )
            descriptor.fetchLimit = 100 // Perf: candidate picker — window-bounded + unlinked
            var transactions = try context.fetch(descriptor)

            // Mismo tipo (gasto con gasto, ingreso con ingreso) y nunca una transferencia ni un ajuste de saldo: la lista
            // ofrecía «Transferencia a Ahorros» y hasta la entrada de una transferencia como gasto a vincular.
            let isPaymentIncome = payment.transactionType == "income"
            transactions = transactions.filter { tx in
                ScheduledPaymentDetailLogic.isLinkCandidate(
                    adjustmentType: tx.balanceAdjustmentType,
                    categoryIsIncome: tx.category?.isIncome,
                    amount: tx.amount,
                    paymentIsIncome: isPaymentIncome
                )
            }

            // Sort: note match > subcategory > currency > account > amount proximity > recency
            transactions.sort { tx1, tx2 in
                // 1. Note contains payment name (case-insensitive)
                let tx1NoteMatch = tx1.note?.localizedCaseInsensitiveContains(payment.name) == true
                let tx2NoteMatch = tx2.note?.localizedCaseInsensitiveContains(payment.name) == true
                if tx1NoteMatch != tx2NoteMatch { return tx1NoteMatch }

                // 2. Same subcategory
                if let paymentSubID = payment.subcategory?.persistentModelID {
                    let tx1SubMatch = tx1.subcategory?.persistentModelID == paymentSubID
                    let tx2SubMatch = tx2.subcategory?.persistentModelID == paymentSubID
                    if tx1SubMatch != tx2SubMatch { return tx1SubMatch }
                }

                // 3. Currency match
                let tx1CurrencyMatch = tx1.currencyCode == payment.currencyCode
                let tx2CurrencyMatch = tx2.currencyCode == payment.currencyCode
                if tx1CurrencyMatch != tx2CurrencyMatch { return tx1CurrencyMatch }

                // 4. Account match
                if let paymentAccount = payment.account {
                    let paymentAccountID = paymentAccount.persistentModelID
                    let tx1AccountMatch = tx1.account?.persistentModelID == paymentAccountID
                    let tx2AccountMatch = tx2.account?.persistentModelID == paymentAccountID
                    if tx1AccountMatch != tx2AccountMatch { return tx1AccountMatch }
                }

                // 5. Amount proximity (magnitudes: el gasto se guarda en negativo)
                let diff1 = ScheduledPaymentDetailLogic.amountDistance(transactionAmount: tx1.amount, paymentAmount: payment.amount)
                let diff2 = ScheduledPaymentDetailLogic.amountDistance(transactionAmount: tx2.amount, paymentAmount: payment.amount)
                if diff1 != diff2 { return diff1 < diff2 }

                // 6. Most recent first
                return tx1.date > tx2.date
            }

            return transactions
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error fetching candidate transactions: \(error)")
            #endif
            return []
        }
    }

    /// Asocia un registro ya hecho a la ocurrencia `occurrence` del pago («Ya lo pagué» desde el pago o desde la Bandeja).
    ///
    /// La próxima fecha avanza con la MISMA regla que aprobar el pendiente (`approvalAdvancesPointer`): no avanza si
    /// `occurrence` es una ocurrencia atrasada sin cubrir, porque se comería la siguiente (hallazgo de 2.3.1: avanzaba
    /// siempre). Se mide ANTES de enlazar el registro, que no cuenta como «otro que ya la cubre», y solo cuenta otro
    /// registro del MISMO día: con lunes y martes, la ventana de ±1 día tomaba el del martes por el del lunes (revisor con
    /// checklist, ronda 1).
    ///
    /// La fecha de pago no retrocede, como en `ScheduledPaymentDraftService.recordPaidOccurrence`. Si la próxima fecha no
    /// avanza, la fecha de pago es la de la ocurrencia y no la del registro: un registro fechado después de la próxima
    /// fecha la dejaba por encima y el arranque siguiente (`processDuePayments`) se comía la vigente igual.
    func associateTransaction(_ transaction: TransactionItem, to payment: ScheduledPayment, occurrence: Date) {
        let schedule = payment.occurrenceSchedule
        let skippedBefore = payment.skippedDates
        let advances = ScheduledDraftOccurrenceLogic.approvalAdvancesPointer(
            draftDate: occurrence, schedule: schedule,
            isAccountedFor: { day in
                skippedBefore.contains(ScheduledPayment.dateKey(for: day))
                    || hasOtherLinkedTransaction(of: payment, sameDayAs: day, excluding: transaction)
            }
        )
        transaction.scheduledPaymentID = payment.id.uuidString

        let paidDate = advances ? transaction.date : Calendar.current.startOfDay(for: occurrence)
        let previousPaidDate = payment.lastPaidDate
        let resolvedOccurrence = payment.nextDueDate
        payment.lastPaidDate = max(previousPaidDate ?? paidDate, paidDate)
        if advances {
            ScheduledPaymentDraftService.advanceToNextDueDate(payment: payment)
            // Mismo borde que aprobar (lote nocturno A): el registro del viernes asociado al lunes de un pago de lunes y
            // jueves dejaba la fecha de pago en el jueves o después, y el arranque saltaba el jueves sin pendiente.
            if let lastPaid = payment.lastPaidDate {
                payment.lastPaidDate = ScheduledPaymentDraftService.paidDateBelowNextDue(
                    lastPaid, previous: previousPaidDate, resolved: resolvedOccurrence, nextDue: payment.nextDueDate)
            }
        }

        // El pendiente de esa ocurrencia sobra; los de otras fechas, no.
        rejectPendingDraft(for: payment, occurrence: occurrence, schedule: schedule, skippedBefore: skippedBefore)

        guard let context = modelContext else { return }
        do {
            try persistAndRefresh(context: context)
            // «Ya lo apunté»: el pago queda pagado con ese registro (card C4; mapa de `DS.Haptic`).
            DS.Haptic.success()
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error associating transaction: \(error)")
            #endif
        }
    }

    /// Si OTRO registro ya está enlazado al pago en el mismo día que `day`, como lee Planificación una fecha pagada
    /// (`unlinkTransactionsForDate`). Si la lectura falla, `false`: la próxima fecha no avanza y no se pierde la siguiente.
    private func hasOtherLinkedTransaction(
        of payment: ScheduledPayment, sameDayAs day: Date, excluding transaction: TransactionItem
    ) -> Bool {
        guard let context = modelContext else { return false }
        let calendar = Calendar.current
        let windowStart = calendar.startOfDay(for: day)
        guard let windowEnd = calendar.date(byAdding: .day, value: 1, to: windowStart) else { return false }
        let paymentID = payment.id.uuidString
        let excludedID = transaction.persistentModelID
        do {
            let linked = try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate<TransactionItem> { tx in
                tx.scheduledPaymentID == paymentID && tx.date >= windowStart && tx.date < windowEnd
            }))
            return linked.contains { $0.persistentModelID != excludedID }
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error checking linked transactions: \(error)")
            #endif
            return false
        }
    }

    /// Unlink a transaction from its scheduled payment
    func unlinkTransaction(_ transaction: TransactionItem) {
        transaction.scheduledPaymentID = nil

        guard let context = modelContext else { return }
        do {
            try persistAndRefresh(context: context)
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error unlinking transaction: \(error)")
            #endif
        }
    }

    /// Unlink all transactions for a scheduled payment on a specific date (batch save)
    func unlinkTransactionsForDate(paymentID: UUID, date: Date) {
        guard let context = modelContext else { return }
        let calendar = Calendar.current
        let paymentIDString = paymentID.uuidString

        do {
            let predicate = #Predicate<TransactionItem> { tx in
                tx.scheduledPaymentID == paymentIDString
            }
            let descriptor = FetchDescriptor<TransactionItem>(predicate: predicate)
            let linkedTransactions = try context.fetch(descriptor)

            var didUnlink = false
            for tx in linkedTransactions {
                if calendar.isDate(tx.date, inSameDayAs: date) {
                    tx.scheduledPaymentID = nil
                    didUnlink = true
                }
            }

            if didUnlink {
                try persistAndRefresh(context: context)
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error unlinking transactions for date: \(error)")
            #endif
        }
    }

    // MARK: - Advance Occurrence

    /// Advance (pay early) the next occurrence of a scheduled payment.
    /// Creates a draft with today's date and advances nextDueDate.
    @discardableResult
    func advanceOccurrence(payment: ScheduledPayment) -> InboxDraft? {
        guard let context = modelContext else { return nil }
        guard let draft = ScheduledPaymentDraftService.createAdvancedDraft(from: payment, context: context) else { return nil }
        do {
            try context.save()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error saving advance: \(error)")
            #endif
            return nil
        }
        loadPayments()
        return draft
    }

    // MARK: - Fetch Linked Transactions

    /// Fetch transactions linked to a scheduled payment (for real history data).
    func fetchLinkedTransactions(for payment: ScheduledPayment, months: Int = 4) -> [TransactionItem] {
        guard let context = modelContext else { return [] }
        let calendar = Calendar.current
        let paymentIDString = payment.id.uuidString
        guard let startDate = calendar.date(byAdding: .month, value: -months, to: Date.now) else { return [] }

        do {
            let predicate = #Predicate<TransactionItem> { tx in
                tx.scheduledPaymentID == paymentIDString &&
                tx.date >= startDate
            }
            let descriptor = FetchDescriptor<TransactionItem>(
                predicate: predicate,
                sortBy: [SortDescriptor(\.date, order: .reverse)]
            )
            return try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("ScheduledPaymentsViewModel: Error fetching linked transactions: \(error)")
            #endif
            return []
        }
    }

    // MARK: - Subscriptions Calendar

    /// Get all subscriptions (filtered)
    func getSubscriptions(from payments: [ScheduledPayment]) -> [ScheduledPayment] {
        var filtered = payments.filter { $0.paymentCategory == PaymentCategory.subscription.rawValue }
        if SessionState.shared.isExpensesOnlyMode {
            filtered = filtered.filter { $0.transactionType != "income" }
        }
        return applyPaymentFilters(filtered)
    }

    /// Get all recurring payments (non-subscription, filtered)
    func getRecurringPayments(from payments: [ScheduledPayment]) -> [ScheduledPayment] {
        var filtered = payments.filter { $0.paymentCategory == PaymentCategory.recurring.rawValue }
        if SessionState.shared.isExpensesOnlyMode {
            filtered = filtered.filter { $0.transactionType != "income" }
        }
        return applyPaymentFilters(filtered)
    }

    /// Calculate total monthly subscription spending for a given month, converting all amounts to preferredCurrencyCode
    func calculateMonthlyTotal(subscriptions: [ScheduledPayment], for month: Date, preferredCurrencyCode: String? = nil) -> Double {
        var total: Double = 0
        let converter = CurrencyConverter.shared
        let targetCurrency = preferredCurrencyCode

        // Only count expenses (exclude income payments). Un pago inactivo cuenta solo lo que ya se pagó: antes se descartaba
        // entero y un pago de una sola vez aprobado este mes desaparecía del total.
        let expensePayments = subscriptions.filter { $0.transactionType != "income" }

        let paidAmounts = cachedPaidAmounts

        for payment in expensePayments {
            let occurrences = getPaymentDatesInMonth(payment: payment, month: month)
            var remainingInfos = paidAmounts[payment.id.uuidString] ?? []

            for date in occurrences.sorted() {
                let isSkipped = payment.isDateSkipped(date)
                let amount: Double
                let currency: String

                if !remainingInfos.isEmpty && !isSkipped {
                    let info = remainingInfos.removeFirst()
                    amount = info.amount
                    currency = info.currencyCode
                } else if !isSkipped && payment.isActive {
                    amount = payment.amount
                    currency = payment.currencyCode
                } else {
                    continue
                }

                if let target = targetCurrency, currency != target, amount > 0 {
                    let decimalAmount = Decimal(amount)
                    let converted: Decimal
                    if let context = modelContext {
                        converted = converter.convertWithLatestRate(decimalAmount, from: currency, to: target, context: context)
                    } else {
                        converted = converter.convertWithFallback(decimalAmount, from: currency, to: target)
                    }
                    total += NSDecimalNumber(decimal: converted).doubleValue
                } else {
                    total += amount
                }
            }
        }

        return total
    }

    /// Get payment dates for a subscription in a given month (delegates to shared calculator)
    func getPaymentDatesInMonth(payment: ScheduledPayment, month: Date) -> [Date] {
        ScheduledPaymentDateCalculator.paymentDatesInMonth(
            params: payment.dateCalculatorParams, month: month
        )
    }

    /// Move calendar to previous month
    func previousMonth() {
        let calendar = Calendar.current
        if let newMonth = calendar.date(byAdding: .month, value: -1, to: selectedMonth) {
            selectedMonth = newMonth
        }
    }

    /// Move calendar to next month
    func nextMonth() {
        let calendar = Calendar.current
        if let newMonth = calendar.date(byAdding: .month, value: 1, to: selectedMonth) {
            selectedMonth = newMonth
        }
    }

    // MARK: - Debounced Recalculation

    /// Suppresses recalculation when the app leaves active state — prevents 0x8BADF00D.
    func setBackground(_ value: Bool) {
        isInBackground = value
        if value {
            recalculateTask?.cancel()
            recalculateTask = nil
            pendingReload = false
        }
    }

    /// Cancel any pending recalculation (call from `.onDisappear`).
    func cancelRecalculation() {
        recalculateTask?.cancel()
    }

    /// Compute-only debounced (150ms). Use when a filter/UI input changed
    /// but the underlying DB hasn't mutated (tab switch, selectedMonth change).
    func recalculateData() {
        scheduleRecalculation(reload: false)
    }

    /// Reload + compute debounced (150ms). Use when DB mutations could have
    /// occurred (editor dismiss, `dataVersion` bump).
    func reloadAndRecalculate() {
        scheduleRecalculation(reload: true)
    }

    /// Shared debounce (150ms). `pendingReload` ensures a reload request isn't lost
    /// if a subsequent compute-only call arrives within the debounce window.
    private func scheduleRecalculation(reload: Bool) {
        guard !isInBackground else { return }
        guard UIApplication.shared.applicationState == .active else { return }
        if reload { pendingReload = true }
        recalculateTask?.cancel()
        recalculateTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            guard !Task.isCancelled else { return }
            let shouldReload = pendingReload
            pendingReload = false
            if shouldReload { loadPayments() }
            calculatePaymentData(payments: allPayments)
        }
    }
}

// MARK: - Subscriptions View Mode

/// Lista · Línea de tiempo · Calendario (UX 2.2 · L10-1: Jürgen pidió la línea de tiempo como otra vista).
enum PaymentsViewMode: String, CaseIterable, Identifiable {
    case list
    case timeline
    case calendar

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .list: return "list.bullet"
        case .timeline: return "calendar.day.timeline.left"
        case .calendar: return "calendar"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .list: return L10n.UXL10.viewList
        case .timeline: return L10n.UXL10.viewTimeline
        case .calendar: return L10n.UXL10.viewCalendar
        }
    }
}
