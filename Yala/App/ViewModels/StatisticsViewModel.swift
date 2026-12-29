//
//  StatisticsViewModel.swift
//  Yala
//
//  ViewModel for the Trends Detail View.
//

import Foundation
import SwiftData
import SwiftUI

/// ViewModel for the Trends Detail View
/// Manages filter state, metric selection, and data calculations
@MainActor
@Observable
final class StatisticsViewModel: Filterable {

    // MARK: - Navigation State

    /// Currently selected tab
    var selectedTab: DetailViewTab = .trends

    // MARK: - Metric State (SSOT: Read/Write from SessionState.shared)

    /// Currently selected metric (Saldo, Ingreso, Gasto)
    var selectedMetric: TrendMetric {
        get { SessionState.shared.selectedTrendMetric }
        set { SessionState.shared.selectedTrendMetric = newValue }
    }

    /// Whether to show aggregated view (true) or per-account view (false)
    var isAggregatedView: Bool = true

    // MARK: - Lo que las páginas recuerdan entre cambios de chip (encargo de fluidez, 24-nov-2026)

    /// Lo último que calcularon las tarjetas de Tendencias, con su firma (`StatisticsPageMemory`). Vive aquí porque este
    /// ViewModel es del contenedor y sobrevive a que la página se desmonte al cambiar de chip. Sin observar: guardarlo
    /// no repinta nada.
    @ObservationIgnored var trendsCardsMemory = StatisticsPageMemory<TrendsCardsKey, TrendsCardsSnapshot>()
    /// Lo mismo para las tartas, rankings y necesidades de Distribución.
    @ObservationIgnored var distributionMemory = StatisticsPageMemory<DistributionKey, DistributionSnapshot>()
    /// Con qué entradas se calculó el `sankeyData` que hay: al volver a Distribución con las mismas, no se recalcula.
    @ObservationIgnored var sankeyComputedFor: DistributionSankeyKey?

    // MARK: - Trend Locking Logic

    // Check if any category/subcategory/need filters are active. Solo los INCLUIDOS: ocultar una categoría no convierte
    // la vista en «solo gastos» (antes, con el modo excluir, tampoco).
    var hasCategoryFilters: Bool {
        return !selectedCategories.isEmpty || !selectedSubcategories.isEmpty || !selectedNeeds.isEmpty
    }

    /// Enforce metric logic based on filters
    /// Simple rule: chip is source of truth, category/need filters auto-create expense chip
    private func enforceMetricLock() {
        // In expenses-only mode, always force expense metric
        if SessionState.shared.isExpensesOnlyMode {
            selectedMetric = .expense
            return
        }

        // Derive selectedMetric from selectedTransactionNatures (single source of truth)
        if selectedTransactionNatures.count == 1 {
            if selectedTransactionNatures.contains(.income) {
                selectedMetric = .income
            } else if selectedTransactionNatures.contains(.expense) {
                selectedMetric = .expense
            }
        } else if selectedTransactionNatures.isEmpty {
            // Sin chip, el saldo; también con una categoría o una necesidad puestas: la curva no las sigue y la tarjeta lo
            // avisa (YAL-829).
            selectedMetric = .balance
        }
    }

    /// Called when user manually selects a metric (legacy - selector now sets chips directly)
    func setMetricManually(_ metric: TrendMetric) {
        selectedMetric = metric
    }

    // MARK: - Filter State (SSOT: Read/Write from SessionState.shared)

    /// Selected accounts for filtering (empty = all)
    var selectedAccounts: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedAccountIDs }
        set { SessionState.shared.selectedAccountIDs = newValue }
    }

    /// Selected categories for filtering
    var selectedCategories: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedCategoryIDs }
        set { SessionState.shared.selectedCategoryIDs = newValue }
    }

    /// Selected subcategories for filtering
    var selectedSubcategories: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedSubcategoryIDs }
        set { SessionState.shared.selectedSubcategoryIDs = newValue }
    }

    /// Selected tags for filtering
    var selectedTags: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedTags }
        set { SessionState.shared.selectedTags = newValue }
    }

    /// Selected needs for filtering
    var selectedNeeds: Set<SubcategoryNeed> {
        get { SessionState.shared.selectedNeeds }
        set { SessionState.shared.selectedNeeds = newValue }
    }

    /// Selected transaction natures for filtering (empty = all)
    /// Used for income/expense filter chips in Statistics
    var selectedTransactionNatures: Set<TransactionNature> {
        get { SessionState.shared.selectedTransactionNatures }
        set { SessionState.shared.selectedTransactionNatures = newValue }
    }

    /// Selected currencies for filtering (empty = all)
    var selectedCurrencies: Set<CurrencyCode> {
        get { SessionState.shared.selectedCurrencies }
        set { SessionState.shared.selectedCurrencies = newValue }
    }

    /// Amount filter condition
    var amountCondition: AmountFilterCondition {
        get { SessionState.shared.amountCondition }
        set { SessionState.shared.amountCondition = newValue }
    }

    /// Search text for note filtering
    var searchText: String {
        get { SessionState.shared.searchText }
        set { SessionState.shared.searchText = newValue }
    }

    var excludedAccounts: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedAccountIDs }
        set { SessionState.shared.excludedAccountIDs = newValue }
    }

    var excludedCategories: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedCategoryIDs }
        set { SessionState.shared.excludedCategoryIDs = newValue }
    }

    var excludedSubcategories: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedSubcategoryIDs }
        set { SessionState.shared.excludedSubcategoryIDs = newValue }
    }

    var excludedNeeds: Set<SubcategoryNeed> {
        get { SessionState.shared.excludedNeeds }
        set { SessionState.shared.excludedNeeds = newValue }
    }

    var excludedTags: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedTags }
        set { SessionState.shared.excludedTags = newValue }
    }

    var excludedCurrencies: Set<CurrencyCode> {
        get { SessionState.shared.excludedCurrencies }
        set { SessionState.shared.excludedCurrencies = newValue }
    }

    var sharedExpenseFilter: SharedExpenseFilter = .all

    /// Selected period (using DetailPeriod for expanded options)
    var detailPeriod: DetailPeriod {
        get { SessionState.shared.selectedPeriod }
        set { SessionState.shared.selectedPeriod = newValue }
    }

    /// Custom date range (synced from SessionState)
    var customDateRange: DateInterval? {
        get { SessionState.shared.customDateRange }
        set { SessionState.shared.customDateRange = newValue }
    }

    // MARK: - Sheet State

    /// Whether to show the filters sheet
    var showFiltersSheet: Bool = false

    /// Focused date for chart scrubbing interaction
    var focusedDate: Date? = nil

    // MARK: - Computed Data

    /// Trend data points for the chart (may be smoothed for visualization)
    var trendPoints: [PanelViewModel.BarPoint] = []
    /// Original unsmoothed points for hover/KPI display
    var rawTrendPoints: [PanelViewModel.BarPoint] = []

    /// The metric that the current trendPoints data corresponds to
    /// Used to prevent rendering stale data with the wrong color during metric switches
    var dataMetric: TrendMetric = .balance

    /// Y-axis domain for the chart
    var yDomain: ClosedRange<Double> = 0...100

    /// Dot suelto "hoy" con saldo vivo. La View lo renderiza separado de la
    /// curva (PointMark con anillo) cuando la métrica es .balance y el
    /// período cubre hoy. Nil en otros casos.
    var trendLiveAnchor: PanelViewModel.BarPoint? = nil

    /// Desglose por moneda nativa del `trendLiveAnchor`. Habilita el sheet
    /// educativo "Tu saldo hoy" desde la pill "Hoy ⓘ" del chart.
    var trendLiveAnchorBreakdown: [String: Decimal]? = nil

    /// «Ver proyectado»: la continuación estimada hasta el final del período. `nil` si el período no tiene días por
    /// delante (entonces no hay control) o en la vista por cuenta. Se calcula siempre que haya días por delante: la
    /// píldora solo decide si se pinta, y así encenderla no espera a otra pasada.
    var projection: ProjectedFlowCalculator.Projection? = nil

    /// `true` si el saldo vivo se armó con alguna tasa que no era la de hoy. Va a la misma hoja
    /// educativa, que sin la marca declaraba exacto el número que existe para explicar que no lo es.
    var trendLiveAnchorIsApproximate: Bool = false

    /// La marca del saldo que enseña el KPI de Tendencias sin anchor: el cierre de un período pasado
    /// (`TrendDataProcessor.finalBalanceIsApproximate`, ticket `fx-historical-balance-curve-unmarked`).
    var trendFinalBalanceIsApproximate: Bool = false

    /// Trend grouping based on period
    var trendGrouping: TrendGrouping = .day

    /// Date interval for the current period
    var currentInterval: DateInterval = DateInterval(start: Date.now, end: Date.now)

    /// Per-account trend series (when not aggregated)
    var accountSeries: [AccountTrendSeries] = []

    /// Recent records for the "Últimos registros" section
    var recentRecords: [TransactionItem] = []

    /// Total income for the current period (calculated from transactions)
    var totalIncome: Double = 0

    /// Total expense for the current period (calculated from transactions)
    var totalExpense: Double = 0

    /// «≈» de `totalIncome` / `totalExpense` (`SideApproximateMark`): el KPI de ingresos o de gastos de Tendencias lleva
    /// la marca cuando la parte convertida con una tasa dudosa pesa en su lado (lote B de hallazgos 2.3.1).
    var totalIncomeIsApproximate: Bool = false
    var totalExpenseIsApproximate: Bool = false

    /// Current actual balance (sum of accounts' current balance)
    var currentBalance: Double = 0

    /// Sankey flow data for the Distribution tab widget.
    /// Computed via `calculateSankeyData(...)`; recomputes only when the non-category
    /// deps change (see `sankeyInputKey`). Tap-filtering does NOT invalidate this.
    private(set) var sankeyData: SankeyData = .empty

    /// Totales de los últimos 12 períodos COMPLETOS anteriores al seleccionado,
    /// del más antiguo al más reciente (ticket trends-insight-card-v2-bullets, D2).
    /// Alimenta la racha del Trend Insight Card y el contexto de la IA de
    /// Tendencias. Vacío en Todo el tiempo / Personalizado.
    private(set) var historicalTotals: [TrendHistoryPoint] = []

    /// Movimientos del período seleccionado con los filtros activos — el gate
    /// «≥ 5 movimientos» del Trend Insight Card. Se calcula aquí porque, cuando se
    /// escribió, `InsightsViewModel.insightData` solo se recalculaba en Resumen y
    /// Distribución y en Tendencias quedaba con el conteo del período anterior.
    /// Desde el 2026-10-05 `insightData` sigue al período en todas las pestañas
    /// (`StatisticsRecalculation`); este conteo se mantiene porque es correcto.
    private(set) var periodTransactionCount: Int = 0

    /// Firma de las entradas del último `calculateHistoricalTotals`: si no cambia,
    /// no se recalcula (R-V2-4 — cambiar de métrica no la invalida).
    @ObservationIgnored private var historicalTotalsSignature: Int?

    /// Maximum number of records to show
    let maxRecentRecords: Int = 10

    /// Chart X-axis domain derived from actual data points
    var chartDomain: ClosedRange<Date> {
        guard let firstPoint = trendPoints.first?.date,
            let lastPoint = trendPoints.last?.date
        else {
            return currentInterval.start...currentInterval.end
        }
        return firstPoint...lastPoint
    }

    /// Total value for the selected metric (for KPI display)
    var totalMetricValue: Double {
        switch selectedMetric {
        case .balance:
            // For balance, show the latest value (current balance)
            return trendPoints.last?.value ?? 0
        case .income:
            // For income, use pre-calculated sum from transactions
            return totalIncome
        case .expense:
            // For expense, use pre-calculated sum from transactions
            return totalExpense
        }
    }

    // MARK: - Initialization

    init(context: StatisticsContext) {
        self.selectedMetric = context.initialMetric
        // Note: detailPeriod is NOT set here because it's a computed property that writes to SessionState.
        // Setting it would overwrite the user's period selection. The period comes from SessionState directly.

        if let accountID = context.accountID {
            self.selectedAccounts = [accountID]
        }

        if let categoryID = context.categoryID {
            self.selectedCategories = [categoryID]
        }

        if let need = context.need {
            self.selectedNeeds = [need]
        }

        if let interval = context.dateInterval {
            self.currentInterval = interval
        }
    }

    // MARK: - Computed Properties

    /// Whether any filters are active (delegates to Filterable.filterCriteria)
    var hasActiveFilters: Bool { filterCriteria.hasActiveFilters }

    /// Whether transaction nature filter shows a chip (exactly 1 selected)
    var hasTransactionNatureFilter: Bool {
        selectedTransactionNatures.count == 1
    }

    /// Number of active filter types (delegates to Filterable.filterCriteria)
    var activeFilterCount: Int { filterCriteria.activeFilterCount }

    /// Clear all active filters
    func clearFilters() {
        selectedAccounts.removeAll()
        selectedCategories.removeAll()
        selectedSubcategories.removeAll()
        selectedTags.removeAll()
        selectedNeeds.removeAll()
        selectedTransactionNatures.removeAll()
        selectedCurrencies.removeAll()
        searchText = ""
        amountCondition = .any
        excludedAccounts.removeAll()
        excludedCategories.removeAll()
        excludedSubcategories.removeAll()
        excludedNeeds.removeAll()
        excludedTags.removeAll()
        excludedCurrencies.removeAll()
    }

    // MARK: - Period Interval

    /// Calculate the date interval for the current period
    var panelDateInterval: DateInterval {
        detailPeriod.dateInterval(customRange: customDateRange)
    }

    // MARK: - Sankey Input Key

    /// Snapshot of all filter/period deps that should trigger a Sankey recompute.
    /// Deliberately excludes `selectedCategories`, `selectedSubcategories`, `selectedMetric`
    /// and `selectedTransactionNatures` — tap-filtering and metric switches do NOT alter
    /// the flow structure, only the dimming overlay in the view.
    struct SankeyInputKey: Equatable {
        let interval: DateInterval
        /// Planned-occurrences interval (independent of `interval`). Differs from
        /// `interval` because planned extends to end-of-current-month, while transactions
        /// stay truncated to today. Including it here triggers a recompute when
        /// crossing month boundaries with `.thisYear` active.
        let plannedInterval: DateInterval?
        let accounts: Set<PersistentIdentifier>
        let tags: Set<PersistentIdentifier>
        let currencies: Set<CurrencyCode>
        let needs: Set<SubcategoryNeed>
        let amountCondition: AmountFilterCondition
        let searchText: String
        /// Lo oculto de cada dimensión: ocultar una cuenta, etiqueta, categoría… cambia el flujo.
        let excluded: ExcludedEntitiesKey
        /// «Solo gastos» quita la columna de ingresos y el sobrante: cambiar el modo recalcula el flujo.
        let expensesOnly: Bool
    }

    /// Los excluidos de todas las dimensiones, como clave de recálculo.
    struct ExcludedEntitiesKey: Equatable {
        let accounts: Set<PersistentIdentifier>
        let categories: Set<PersistentIdentifier>
        let subcategories: Set<PersistentIdentifier>
        let tags: Set<PersistentIdentifier>
        let needs: Set<SubcategoryNeed>
        let currencies: Set<CurrencyCode>
    }

    var excludedEntitiesKey: ExcludedEntitiesKey {
        ExcludedEntitiesKey(
            accounts: excludedAccounts, categories: excludedCategories, subcategories: excludedSubcategories,
            tags: excludedTags, needs: excludedNeeds, currencies: excludedCurrencies
        )
    }

    var sankeyInputKey: SankeyInputKey {
        SankeyInputKey(
            interval: panelDateInterval,
            plannedInterval: detailPeriod.plannedInterval(customRange: customDateRange),
            accounts: selectedAccounts,
            tags: selectedTags,
            currencies: selectedCurrencies,
            needs: selectedNeeds,
            amountCondition: amountCondition,
            searchText: searchText,
            excluded: excludedEntitiesKey,
            expensesOnly: SessionState.shared.isExpensesOnlyMode
        )
    }

    /// True when the Sankey shows planificados truncated to end-of-current-month.
    /// Drives the hint shown below the chart.
    var shouldShowPlannedHint: Bool {
        detailPeriod.shouldShowPlannedHint(customRange: customDateRange)
    }

    // MARK: - Data Calculation

    /// Calculate trend data based on current filters and metric
    func calculateTrendData(
        accounts: [Account],
        transactions: [TransactionItem],
        allTags: [Tag],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        scheduledPayments: [ScheduledPayment] = [],
        context: ModelContext? = nil,
        now: Date = .now,
        proyeccionAparte: Bool = false
    ) {
        let entrada = TrendPasada(
            accounts: accounts, transactions: transactions, allTags: allTags, defaultCurrencyCode: defaultCurrencyCode,
            adjustment: adjustment, scheduledPayments: scheduledPayments, context: context, now: now,
            proyeccionAparte: proyeccionAparte)
        let filtrado = trendFiltrar(entrada)
        trendTotales(entrada, filtrado)
        trendCurva(entrada, filtrado)
        trendHistoricos(entrada)
    }

    /// La misma pasada que `calculateTrendData`, en cuatro tramos que ceden el hilo entre uno y otro (lote de ajustes
    /// 2.3.1, 7-dic-2026). Medido en el simulador con 3.100 registros: de una vez era un bloque de ~90-140 ms del hilo
    /// principal al entrar en Estadísticas, y ninguna de sus piezas pasaba de ~25 ms. Son las MISMAS funciones, en el
    /// mismo orden y con las mismas entradas que `calculateTrendData`: las cifras no cambian. Si la cesión se corta, lo
    /// publicado hasta ahí se queda (lo tapa el esqueleto de la primera pasada) y la pasada siguiente lo rehace entero.
    func calculateTrendDataInSteps(
        accounts: [Account],
        transactions: [TransactionItem],
        allTags: [Tag],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        scheduledPayments: [ScheduledPayment] = [],
        context: ModelContext? = nil,
        now: Date = .now,
        proyeccionAparte: Bool = false,
        cesion: CesionDelHilo
    ) async throws {
        let entrada = TrendPasada(
            accounts: accounts, transactions: transactions, allTags: allTags, defaultCurrencyCode: defaultCurrencyCode,
            adjustment: adjustment, scheduledPayments: scheduledPayments, context: context, now: now,
            proyeccionAparte: proyeccionAparte)
        let filtrado = trendFiltrar(entrada)
        try await cesion.ceder()
        trendTotales(entrada, filtrado)
        try await cesion.ceder()
        trendCurva(entrada, filtrado)
        try await cesion.ceder()
        trendHistoricos(entrada)
        cesion.cerrar()
    }

    /// Lo que `calculateTrendData` recibe, junto, para pasarlo entre sus tramos.
    private struct TrendPasada {
        let accounts: [Account]
        let transactions: [TransactionItem]
        let allTags: [Tag]
        let defaultCurrencyCode: String
        let adjustment: GroupBridgeStatsAdjustment
        let scheduledPayments: [ScheduledPayment]
        let context: ModelContext?
        let now: Date
        let proyeccionAparte: Bool
    }

    /// Lo que el primer tramo deja a los siguientes.
    private struct TrendFiltrado {
        let interval: DateInterval
        let criteria: FilterCriteria
        let filtered: [TransactionItem]
        let eligibleAccounts: [Account]
    }

    /// Tramo 1: el intervalo, la granularidad de la curva y el filtro del historial.
    private func trendFiltrar(_ entrada: TrendPasada) -> TrendFiltrado {
        let transactions = entrada.transactions
        let accounts = entrada.accounts
        let now = entrada.now
        // Enforce metric lock based on filters
        enforceMetricLock()
        proyeccionPendiente = nil

        // Get interval
        let interval = panelDateInterval
        currentInterval = interval

        // Por día hasta unos tres meses de datos y por mes a partir de ahí (G2 de la decisión 28): con diez años, la
        // curva pintaba ~3.650 puntos y el eje no se leía. El último punto sigue valiendo lo de hoy: el saldo de un mes
        // se valora a su cierre o a hoy (`BalanceValuation.closingInstant`), y el saldo vivo va aparte (`liveAnchor`).
        let newGrouping = StatisticsChartGranularityLogic.curveGrouping(
            dataSpanDays: StatisticsChartGranularityLogic.dataSpanDays(
                earliestDate: StatisticsChartGranularityLogic.earliestDate(
                    of: transactions.lazy.map(\.date), in: interval),
                interval: interval,
                now: now
            ),
            intervalEndsAfterToday: interval.end > LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: Calendar.current)
                .startOfTomorrow
        )
        if newGrouping != trendGrouping { trendGrouping = newGrouping }

        // Build filter criteria and apply
        let criteria = buildTrendFilterCriteria(interval: interval, allTags: entrada.allTags)

        let filtered = FilterService.filterForTrends(
            transactions: transactions,
            accounts: accounts,
            criteria: criteria
        )

        let eligibleAccounts = computeEligibleAccounts(from: accounts)
        return TrendFiltrado(interval: interval, criteria: criteria, filtered: filtered, eligibleAccounts: eligibleAccounts)
    }

    /// Tramo 2: los totales del período.
    private func trendTotales(_ entrada: TrendPasada, _ filtrado: TrendFiltrado) {
        // Calculate totals from filtered data
        calculateTotals(
            filtered: filtrado.filtered,
            eligibleAccounts: filtrado.eligibleAccounts,
            allTransactions: entrada.transactions,
            defaultCurrencyCode: entrada.defaultCurrencyCode,
            adjustment: entrada.adjustment
        )
    }

    /// Tramo 3: la curva (o las curvas por cuenta), la proyección pendiente, los últimos registros y el conteo.
    private func trendCurva(_ entrada: TrendPasada, _ filtrado: TrendFiltrado) {
        let accounts = entrada.accounts
        let transactions = entrada.transactions
        let defaultCurrencyCode = entrada.defaultCurrencyCode
        let adjustment = entrada.adjustment
        let scheduledPayments = entrada.scheduledPayments
        let context = entrada.context
        let now = entrada.now
        let proyeccionAparte = entrada.proyeccionAparte
        let interval = filtrado.interval
        let criteria = filtrado.criteria
        let filtered = filtrado.filtered
        let eligibleAccounts = filtrado.eligibleAccounts
        // La curva de saldo solo sigue a las cuentas; los totales, los registros y el conteo siguen todos los filtros.
        let balanceIgnoresFilters = selectedMetric == .balance && BalanceCurveFilter.ignoresFilters(criteria)
        let curveCriteria = balanceIgnoresFilters ? BalanceCurveFilter.onlyAccounts(criteria) : criteria
        let curveTransactions = balanceIgnoresFilters
            ? FilterService.filterForTrends(transactions: transactions, accounts: accounts, criteria: curveCriteria)
            : filtered
        // Calculate trend points based on metric using unified TrendDataProcessor
        if isAggregatedView {
            let trendType = mapMetricToTrendType(selectedMetric)
            let liveBalanceOverride = LiveBalanceCalculator.liveBalanceOverride(
                for: trendType,
                interval: interval,
                accounts: eligibleAccounts,
                transactions: transactions,
                preferredCurrencyCode: defaultCurrencyCode
            )
            let result = TrendDataProcessor.processTrendData(
                transactions: curveTransactions,
                accounts: eligibleAccounts,
                metric: trendType,
                period: detailPeriod,
                grouping: trendGrouping,
                interval: interval,
                currencyCode: defaultCurrencyCode,
                adjustment: adjustment,
                liveBalanceOverride: liveBalanceOverride
            )
            if result.points != trendPoints { trendPoints = result.points }
            if result.rawPoints != rawTrendPoints { rawTrendPoints = result.rawPoints }
            yDomain = result.yDomain
            // Con la curva sin esos filtros, sus totales son los de todas las cuentas: los del período salen de lo filtrado.
            let ownTotals = balanceIgnoresFilters
                ? Self.periodTotals(
                    filtered: filtered.filter { interval.contains($0.date) },
                    currencyCode: defaultCurrencyCode, adjustment: adjustment
                )
                : nil
            let newIncome = ownTotals?.income ?? result.totalIncome
            let newExpense = ownTotals?.expense ?? result.totalExpense
            let incomeApproximate = ownTotals?.marks.incomeIsApproximate ?? result.totalIncomeIsApproximate
            let expenseApproximate = ownTotals?.marks.expenseIsApproximate ?? result.totalExpenseIsApproximate
            if newIncome != totalIncome { totalIncome = newIncome }
            if newExpense != totalExpense { totalExpense = newExpense }
            if incomeApproximate != totalIncomeIsApproximate { totalIncomeIsApproximate = incomeApproximate }
            if expenseApproximate != totalExpenseIsApproximate { totalExpenseIsApproximate = expenseApproximate }
            if result.liveAnchor != trendLiveAnchor { trendLiveAnchor = result.liveAnchor }
            if result.liveAnchorNativeBalances != trendLiveAnchorBreakdown { trendLiveAnchorBreakdown = result.liveAnchorNativeBalances }
            if result.liveAnchorIsApproximate != trendLiveAnchorIsApproximate { trendLiveAnchorIsApproximate = result.liveAnchorIsApproximate }
            if result.finalBalanceIsApproximate != trendFinalBalanceIsApproximate { trendFinalBalanceIsApproximate = result.finalBalanceIsApproximate }
            let pendiente = ProyeccionPendiente(
                metric: trendType,
                grouping: trendGrouping,
                period: detailPeriod,
                interval: interval,
                criteria: curveCriteria,
                accounts: accounts,
                transactions: transactions,
                filtered: curveTransactions,
                realPoints: result.rawPoints,
                liveAnchorValue: result.liveAnchor?.value,
                defaultCurrencyCode: defaultCurrencyCode,
                adjustment: adjustment,
                scheduledPayments: scheduledPayments,
                context: context,
                now: now
            )
            if proyeccionAparte {
                // La primera pasada de Estadísticas la calcula en su propio tramo, cediendo (tirones 2.3.1 · 8).
                proyeccionPendiente = pendiente
            } else {
                let newProjection = calculateProjection(pendiente)
                if newProjection != projection { projection = newProjection }
            }
            dataMetric = selectedMetric
        } else {
            if projection != nil { projection = nil }
            calculatePerAccountTrend(
                transactions: curveTransactions,
                accounts: eligibleAccounts,
                interval: interval,
                defaultCurrencyCode: defaultCurrencyCode,
                adjustment: adjustment
            )
        }

        // Calculate recent records
        buildRecentRecords(from: filtered)

        // `filtered` no lleva recorte de fecha con la métrica Saldo: se cuenta
        // dentro del intervalo para que el gate no dependa de la métrica.
        let count = filtered.reduce(0) { partial, tx in
            interval.contains(tx.date) && tx.balanceAdjustmentType == nil ? partial + 1 : partial
        }
        if count != periodTransactionCount { periodTransactionCount = count }
    }

    /// Tramo 4: los totales de todo el historial.
    private func trendHistoricos(_ entrada: TrendPasada) {
        calculateHistoricalTotals(
            accounts: entrada.accounts,
            transactions: entrada.transactions,
            allTags: entrada.allTags,
            defaultCurrencyCode: entrada.defaultCurrencyCode,
            adjustment: entrada.adjustment
        )
    }

    // MARK: - Flujo proyectado

    /// Lo que la proyección de la tarjeta de tendencia lee, tomado en `calculateTrendData`.
    struct ProyeccionPendiente {
        let metric: TrendType
        let grouping: TrendGrouping
        let period: DetailPeriod
        let interval: DateInterval
        let criteria: FilterCriteria
        let accounts: [Account]
        let transactions: [TransactionItem]
        let filtered: [TransactionItem]
        let realPoints: [PanelViewModel.BarPoint]
        let liveAnchorValue: Double?
        let defaultCurrencyCode: String
        let adjustment: GroupBridgeStatsAdjustment
        let scheduledPayments: [ScheduledPayment]
        let context: ModelContext?
        let now: Date
    }

    /// La proyección que `calculateTrendData(proyeccionAparte: true)` dejó para su propio tramo. La borra la pasada
    /// siguiente de `calculateTrendData`: una proyección pedida por una pasada no la publica otra.
    private var proyeccionPendiente: ProyeccionPendiente?

    /// Calcula la proyección que quedó pendiente, por tramos que ceden el hilo (tirones 2.3.1 · 8, 6-dic-2026). Medido en
    /// el iPhone 14 con la cuenta real (3.078 registros): en la entrada a Estadísticas el tramo de tendencias encadenaba
    /// la curva y esta proyección, ~150 ms de proyección de una vez. Las cifras son las de `calculateProjection`: mismo
    /// filtro (por trozos, en el mismo orden) y el mismo armado (`ProjectedFlowBuilder.build` con cesión). Si la cesión la
    /// corta, no publica nada y lanza.
    func calcularProyeccionPendiente(cesion: CesionDelHilo) async throws {
        guard let pendiente = proyeccionPendiente else { return }
        let newProjection = try await calculateProjection(pendiente, cesion: cesion)
        // Otra pasada pudo empezar mientras se cedía: esa pidió (o calculó) la suya.
        guard proyeccionPendiente.map({ $0.now == pendiente.now }) == true else { throw CancellationError() }
        proyeccionPendiente = nil
        if newProjection != projection { projection = newProjection }
    }

    /// La proyección de la tarjeta de tendencia (card «Flujo proyectado en Tendencias y Panel»). Lee los mismos filtros
    /// que la curva; sin recorte de fecha, porque el ritmo mira los últimos tres meses y los movimientos futuros quedan
    /// fuera del período de la curva.
    private func calculateProjection(_ p: ProyeccionPendiente) -> ProjectedFlowCalculator.Projection? {
        guard let inputs = prepararProyeccion(p, historyCounted: historyCounted(p)) else { return nil }
        let built = ProjectedFlowBuilder.build(inputs, context: p.context)
        return terminarProyeccion(p, days: inputs.days, built: built)
    }

    /// `calculateProjection` por tramos que ceden: el filtro sin recorte de fecha por trozos y el armado por etapas.
    private func calculateProjection(
        _ p: ProyeccionPendiente, cesion: CesionDelHilo
    ) async throws -> ProjectedFlowCalculator.Projection? {
        let history: [TransactionItem]
        if p.criteria.dateInterval == nil {
            history = p.filtered
        } else {
            var undated = p.criteria
            undated.dateInterval = nil
            history = try await cesion.porTrozos(p.transactions) {
                FilterService.filterForTrends(transactions: $0, accounts: p.accounts, criteria: undated)
            }
        }
        guard let inputs = prepararProyeccion(p, historyCounted: history) else { return nil }
        let built = try await ProjectedFlowBuilder.build(inputs, context: p.context, cesion: cesion)
        return terminarProyeccion(p, days: inputs.days, built: built)
    }

    private func historyCounted(_ p: ProyeccionPendiente) -> [TransactionItem] {
        guard p.criteria.dateInterval != nil else { return p.filtered }
        var undated = p.criteria
        undated.dateInterval = nil
        return FilterService.filterForTrends(transactions: p.transactions, accounts: p.accounts, criteria: undated)
    }

    private func prepararProyeccion(
        _ p: ProyeccionPendiente, historyCounted: [TransactionItem]
    ) -> ProjectedFlowBuilder.Inputs? {
        let calendar = Calendar.current
        let horizon = ProjectedFlowCalculator.horizon(for: p.period, interval: p.interval, calendar: calendar)
        let days = ProjectedFlowCalculator.futureDays(in: horizon, today: p.now, calendar: calendar)
        guard !days.isEmpty else { return nil }
        // La proyección del saldo sigue a las cuentas que suman, como la del Panel (`balanceTransactions`): una cuenta
        // archivada no va a moverse y no entra en ese ritmo (decisión 6 de 2.3). La de ingresos o gastos, con todo.
        let counted = p.metric == .balance
            ? historyCounted.filter { $0.account?.isArchivedByThePerson != true } : historyCounted
        let inputs = ProjectedFlowBuilder.Inputs(
            today: p.now,
            calendar: calendar,
            overdueWindowStart: ProjectedFlowBuilder.overdueWindowStart(today: p.now, calendar: calendar),
            days: days,
            allTransactions: p.transactions,
            countedTransactions: counted,
            hasSessionFilters: ProjectedFlowBuilder.filtersNarrowData(p.criteria),
            scheduledPayments: p.scheduledPayments,
            paymentFilter: projectionPaymentFilter(metric: p.metric, criteria: p.criteria, accounts: p.accounts),
            currencyCode: p.defaultCurrencyCode,
            adjustment: p.adjustment,
            converter: CurrencyConverter.shared
        )
        return inputs
    }

    private func terminarProyeccion(
        _ p: ProyeccionPendiente, days: [Date], built: ProjectedFlowBuilder.Result
    ) -> ProjectedFlowCalculator.Projection? {
        ProjectedFlowBuilder.chartProjection(
            metric: p.metric,
            grouping: p.grouping,
            realPoints: p.realPoints,
            liveAnchorValue: p.liveAnchorValue,
            result: built,
            days: days,
            today: p.now,
            calendar: Calendar.current
        )
    }

    /// Los pagos planificados de la proyección. En la de Saldo, sin los de una cuenta archivada por la persona, como la
    /// del Panel (que los acota a `balanceAccounts`): esa cuenta ya no suma y su línea no debe bajar por ella.
    private func projectionPaymentFilter(
        metric: TrendType, criteria: FilterCriteria, accounts: [Account]
    ) -> ProjectedFlowBuilder.PaymentFilter {
        var filter = ProjectedFlowBuilder.paymentFilter(from: criteria)
        guard metric == .balance else { return filter }
        let archived = Set(accounts.filter(\.isArchivedByThePerson).map(\.persistentModelID))
        filter.accounts = EntityFilter(
            included: criteria.selectedAccounts.subtracting(archived),
            excluded: criteria.excludedAccounts.union(archived)
        )
        return filter
    }

    // MARK: - Historical Totals (Trend Insight Card V2)

    /// Recalcula `historicalTotals` si cambió alguna entrada. Usa los mismos
    /// filtros que la tendencia (sin recorte de métrica) y la misma clasificación
    /// que `calculateTotals`: la categoría decide el bucket y la acumulación es
    /// signed, con la proyección «mi parte» de los gastos de grupo.
    func calculateHistoricalTotals(
        accounts: [Account],
        transactions: [TransactionItem],
        allTags: [Tag],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none
    ) {
        let calendar = userConfiguredCalendar()
        let intervals = TrendHistoryLogic.previousIntervals(
            for: detailPeriod,
            anchor: TrendHistoryLogic.historyAnchor(for: detailPeriod, interval: panelDateInterval),
            calendar: calendar
        )
        guard let first = intervals.first, let last = intervals.last else {
            historicalTotalsSignature = nil
            if !historicalTotals.isEmpty { historicalTotals = [] }
            return
        }

        var criteria = FilterCriteria(
            selectedAccounts: selectedAccounts,
            selectedCategories: selectedCategories,
            selectedSubcategories: selectedSubcategories,
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds,
            selectedCurrencies: selectedCurrencies,
            excludedAccounts: excludedAccounts,
            excludedCategories: excludedCategories,
            excludedSubcategories: excludedSubcategories,
            excludedTags: excludedTags,
            excludedNeeds: excludedNeeds,
            excludedCurrencies: excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: amountCondition,
            searchText: searchText,
            dateInterval: DateInterval(start: first.start, end: last.end)
        )
        criteria.populateTagUUIDs(fromCatalog: allTags)

        var hasher = Hasher()
        hasher.combine(criteria.hashValue)
        hasher.combine(SessionState.shared.dataVersion)
        hasher.combine(transactions.count)
        hasher.combine(defaultCurrencyCode)
        // El toggle «incluir gastos de grupo en estadísticas» cambia qué filas cuentan
        // (mismo motivo que la firma de InsightsViewModel.calculateInsightsData).
        hasher.combine((UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true)
        let signature = hasher.finalize()
        guard signature != historicalTotalsSignature else { return }
        historicalTotalsSignature = signature

        let filtered = FilterService.filterForTrends(
            transactions: transactions,
            accounts: accounts,
            criteria: criteria
        )
        let entries = Self.historyEntries(
            filtered: filtered, currencyCode: defaultCurrencyCode, adjustment: adjustment
        )
        let points = TrendHistoryLogic.aggregate(entries: entries, intervals: intervals)
        if points != historicalTotals { historicalTotals = points }
    }

    /// Las entradas del histórico: ingreso y gasto de cada fila, con la clasificación de
    /// `periodTotals`. Cada importe se resuelve con `CashFlowCalculator.resolvedAmount`: una fila
    /// guardada en otra divisa principal se reconvierte, o el histórico y el total del período que
    /// tiene al lado darían números distintos para el mismo mes
    /// (`trends-aggregators-sum-stored-amounts-from-other-preferred-currencies`).
    static func historyEntries(
        filtered: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> [TrendHistoryEntry] {
        filtered.compactMap { tx in
            guard tx.balanceAdjustmentType == nil, !adjustment.isSuppressed(tx) else { return nil }
            let isIncome = TransactionClassificationLogic.isIncome(tx)
            let amount = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            ).value
            return TrendHistoryEntry(date: tx.date, isIncome: isIncome, amount: isIncome ? amount : -amount)
        }
    }

    // MARK: - Sankey Data

    /// Recompute the Sankey flow data for the Distribution widget.
    ///
    /// Uses a dedicated `FilterCriteria` that **omits** `selectedCategories` /
    /// `selectedSubcategories` so the flow structure remains stable when the user
    /// taps a category or subcategory elsewhere (dimming happens in the view).
    /// Always applies the current `panelDateInterval`, independent of `selectedMetric`.
    ///
    /// The "Planificados" branch is computed via `PlannedOccurrenceBuilder` from the
    /// pending occurrences of active expense scheduled payments within `interval`.
    /// Pass `scheduledPayments: []` to disable the branch (rollback path).
    func calculateSankeyData(
        allTransactions: [TransactionItem],
        accounts: [Account],
        scheduledPayments: [ScheduledPayment],
        allTags: [Tag],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none
    ) {
        let interval = panelDateInterval
        let criteria = buildSankeyFilterCriteria(interval: interval, allTags: allTags)
        let filtered = FilterService.filterForTrends(
            transactions: allTransactions,
            accounts: accounts,
            criteria: criteria
        )
        // Use the dedicated planned interval (extends to end-of-current-month for
        // active periods, nil for retrospective ones). Distinct from `interval`
        // which truncates to today for transactions.
        let plannedPending: [PlannedOccurrence]
        if let plannedInterval = detailPeriod.plannedInterval(customRange: customDateRange) {
            plannedPending = PlannedOccurrenceBuilder.build(
                scheduledPayments: scheduledPayments,
                filteredTransactions: filtered,
                interval: plannedInterval,
                selectedAccounts: selectedAccounts,
                excludedAccounts: excludedAccounts,
                excludedCategories: excludedCategories,
                excludedSubcategories: excludedSubcategories,
                defaultCurrencyCode: defaultCurrencyCode,
                converter: CurrencyConverter.shared
            )
        } else {
            plannedPending = []
        }
        let newData = SankeyFlowCalculator.compute(
            transactions: filtered,
            interval: interval,
            currencyCode: defaultCurrencyCode,
            maxPerColumn: 15,
            plannedPending: plannedPending,
            plannedSplit: .byKind,
            propagatePlannedToCategories: true,
            adjustment: adjustment,
            periodIsClosed: PeriodTenseLogic.isClosed(period: detailPeriod, customRange: customDateRange),
            expensesOnly: SessionState.shared.isExpensesOnlyMode
        )
        if newData != sankeyData { sankeyData = newData }
    }

    /// Build a FilterCriteria dedicated to the Sankey widget:
    /// - Omits the INCLUDED `selectedCategories`/`selectedSubcategories` (tap filters don't shrink the flow); the
    ///   excluded ones do leave it.
    /// - Always sets `dateInterval: interval` (unlike `buildTrendFilterCriteria`, which sets nil for `.balance`).
    private func buildSankeyFilterCriteria(interval: DateInterval, allTags: [Tag]) -> FilterCriteria {
        var criteria = FilterCriteria(
            selectedAccounts: selectedAccounts,
            selectedCategories: [],
            selectedSubcategories: [],
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds,
            selectedCurrencies: selectedCurrencies,
            excludedAccounts: excludedAccounts,
            // Lo OCULTO sí sale del flujo, como de la tarta: «Ocultar Comida» la quita. Lo elegido con «Ver solo» no
            // recorta el flujo; la vista atenúa el resto.
            excludedCategories: excludedCategories,
            excludedSubcategories: excludedSubcategories,
            excludedTags: excludedTags,
            excludedNeeds: excludedNeeds,
            excludedCurrencies: excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: amountCondition,
            searchText: searchText,
            dateInterval: interval
        )
        criteria.populateTagUUIDs(fromCatalog: allTags)
        return criteria
    }

    // MARK: - Calculation Helpers

    /// Build FilterCriteria for trend calculations
    private func buildTrendFilterCriteria(interval: DateInterval, allTags: [Tag]) -> FilterCriteria {
        let isBalanceMetric = selectedMetric == .balance
        var criteria = FilterCriteria(
            selectedAccounts: selectedAccounts,
            selectedCategories: selectedCategories,
            selectedSubcategories: selectedSubcategories,
            selectedTags: selectedTags,
            selectedNeeds: selectedNeeds,
            selectedCurrencies: selectedCurrencies,
            excludedAccounts: excludedAccounts,
            excludedCategories: excludedCategories,
            excludedSubcategories: excludedSubcategories,
            excludedTags: excludedTags,
            excludedNeeds: excludedNeeds,
            excludedCurrencies: excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: amountCondition,
            searchText: searchText,
            dateInterval: isBalanceMetric ? nil : interval
        )
        criteria.populateTagUUIDs(fromCatalog: allTags)
        return criteria
    }

    /// ¿Hay puesto un filtro que la curva de saldo no sigue? Todos menos el de cuentas.
    var balanceIgnoresActiveFilter: Bool {
        BalanceCurveFilter.ignoresFilters(buildTrendFilterCriteria(interval: panelDateInterval, allTags: []))
    }

    /// Las cuentas cuyos movimientos cuentan en Estadísticas: las archivadas también (`Account.keepsHistory`). Un saldo
    /// deja fuera las archivadas en sus piezas base (`LiveBalanceCalculator`, `TrendDataProcessor.fillBalanceBuckets`).
    private func computeEligibleAccounts(from accounts: [Account]) -> [Account] {
        let accountFilter = EntityFilter(included: selectedAccounts, excluded: excludedAccounts)
        return accounts.filter { account in
            guard account.keepsHistory else { return false }
            return accountFilter.matches(account.persistentModelID)
        }
    }

    /// KPI de Balance para las pestañas que muestran un número bajo el selector
    /// de período (hoy: Distribución). Devuelve **el mismo número que el Panel**
    /// — stock vivo al TC actual si el período cubre hoy, saldo histórico al
    /// cierre si es un período cerrado.
    ///
    /// Replica los insumos de `PanelViewModel.balanceTransactions`, que son la
    /// razón por la que las dos pantallas divergían:
    ///
    /// - **Sin recorte de fecha.** El saldo acumula todo el histórico; recortarlo
    ///   al período devuelve el FLUJO del período, que es el bug original.
    /// - **Sin `BridgedTransactionFilter`.** Igual que el Panel: el toggle de
    ///   "incluir gastos de grupo en estadísticas" no aplica al saldo, porque el
    ///   saldo refleja montos reales que sí están en la cuenta.
    /// - **Cuentas pre-filtradas** y **sin chips**: un saldo es lo que hay en las
    ///   cuentas (decisión del 2026-10-22), igual que en el Panel.
    ///
    /// Límite conocido: con **dos o más cuentas seleccionadas** el número puede
    /// no coincidir con el Panel, porque el Panel colapsa la selección a su
    /// primer elemento (`selectedAccountID` = `selectedAccountIDs.first`) y aquí
    /// se respeta el set completo. Es una asimetría preexistente del Panel y
    /// corregirla queda fuera de este cambio ("no tocar Panel").
    func balanceKPI(
        accounts: [Account],
        transactions: [TransactionItem],
        allTags: [Tag],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> BalanceKPICalculator.Result {
        let eligibleAccounts = computeEligibleAccounts(from: accounts)
        let eligibleAccountIDs = Set(eligibleAccounts.map { $0.persistentModelID })
        let interval = panelDateInterval

        // Un saldo es lo que hay en las cuentas (decisión de Jürgen del 2026-10-22, la del saldo del Panel): todos los
        // movimientos de las cuentas elegibles, sin recorte de fecha y SIN los chips de categoría, etiqueta, moneda,
        // importe o nota. Hasta el 2026-10-25 este KPI sí los aplicaba y, con «Ocultar Comida» a un toque en la tarta,
        // el saldo de Distribución bajaba en todo lo gastado en Comida mientras el del Panel no se movía. `allTags` se
        // queda en la firma: los llamadores no cambian.
        let balanceTransactions = transactions.filter { transaction in
            guard let account = transaction.account else { return false }
            return eligibleAccountIDs.contains(account.persistentModelID)
        }

        return BalanceKPICalculator.result(
            transactions: balanceTransactions,
            accounts: eligibleAccounts,
            interval: interval,
            period: detailPeriod,
            currencyCode: defaultCurrencyCode,
            adjustment: adjustment,
            converter: converter
        )
    }

    /// Ingreso y gasto del período: el KPI de la tarjeta de Tendencias.
    ///
    /// La categoría decide el bucket; acumulación signed (paridad con
    /// TrendDataProcessor/CashFlowCalculator): un reembolso reduce el bucket.
    /// `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto) y excluye las
    /// patas de préstamo derivadas (préstamo a grupos). Cada importe se resuelve con la regla
    /// de la curva de debajo (`CashFlowCalculator.resolvedAmount`): una fila guardada en otra
    /// divisa principal se reconvierte, o el KPI y su curva darían números distintos.
    static func periodTotals(
        filtered: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> (income: Double, expense: Double, marks: SideApproximateMark) {
        var income: Double = 0
        var expense: Double = 0
        var marks = SideApproximateMark()
        for tx in filtered where tx.balanceAdjustmentType == nil && !adjustment.isSuppressed(tx) {
            let resolved = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            let isIncome = TransactionClassificationLogic.isIncome(tx)
            if isIncome { income += resolved.value } else { expense -= resolved.value }
            // «≈» del KPI por lado, como el hero (lote B de hallazgos 2.3.1).
            marks.add(isIncome: isIncome, value: resolved.value, approximateMagnitude: resolved.approximateMagnitude)
        }
        return (income, expense, marks)
    }

    /// Calculate total income, expense, and current balance
    private func calculateTotals(
        filtered: [TransactionItem],
        eligibleAccounts: [Account],
        allTransactions: [TransactionItem],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment
    ) {
        let totals = Self.periodTotals(
            filtered: filtered, currencyCode: defaultCurrencyCode, adjustment: adjustment
        )
        if totals.income != totalIncome { totalIncome = totals.income }
        if totals.expense != totalExpense { totalExpense = totals.expense }
        if totals.marks.incomeIsApproximate != totalIncomeIsApproximate {
            totalIncomeIsApproximate = totals.marks.incomeIsApproximate
        }
        if totals.marks.expenseIsApproximate != totalExpenseIsApproximate {
            totalExpenseIsApproximate = totals.marks.expenseIsApproximate
        }

        // KPI Saldo Actual: usa LiveBalanceCalculator (TC actual sobre saldo
        // nativo) en vez de sumar snapshots históricos — coherente con la
        // card de Balance Total del Panel.
        let newBalance = LiveBalanceCalculator.liveBalance(
            accounts: eligibleAccounts,
            transactions: allTransactions,
            preferredCurrencyCode: defaultCurrencyCode
        )
        if newBalance != currentBalance { currentBalance = newBalance }
    }

    /// Build recent records filtered by selected metric
    private func buildRecentRecords(from filtered: [TransactionItem]) {
        let metricFiltered: [TransactionItem]
        switch selectedMetric {
        case .balance:
            metricFiltered = filtered
        case .income:
            metricFiltered = filtered.filter {
                $0.balanceAdjustmentType == nil && TransactionClassificationLogic.isIncome($0)
            }
        case .expense:
            metricFiltered = filtered.filter {
                $0.balanceAdjustmentType == nil && !TransactionClassificationLogic.isIncome($0)
            }
        }
        let newRecent = Array(
            metricFiltered.sorted {
                return $0.createdAt > $1.createdAt
            }.prefix(maxRecentRecords)
        )
        if newRecent != recentRecords { recentRecords = newRecent }
    }

    /// Convert TrendMetric to TrendType for TrendDataProcessor
    private func mapMetricToTrendType(_ metric: TrendMetric) -> TrendType {
        switch metric {
        case .balance: return .balance
        case .income: return .income
        case .expense: return .expense
        }
    }

    /// Calculate per-account trend (multiple lines)
    private func calculatePerAccountTrend(
        transactions: [TransactionItem],
        accounts: [Account],
        interval: DateInterval,
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none
    ) {
        let calendar = Calendar.current
        var allSeries: [AccountTrendSeries] = []

        // Generate bucket dates
        var bucketDates: [Date] = []
        var current = trendGrouping.dateKey(for: interval.start, calendar: calendar)
        let endDate = interval.end

        while current <= endDate {
            bucketDates.append(current)
            if let next = calendar.date(
                byAdding: trendGrouping.calendarComponent, value: 1, to: current)
            {
                current = next
            } else {
                break
            }
        }

        // Colors for accounts
        let accountColors: [Color] = [
            .electricIndigo, .hotPink, .brandPrimary, .teal, .orange, .purple, .green,
        ]

        // Con la métrica de saldo, una cuenta archivada no tiene línea: no suma en ningún saldo (decisión 6 de 2.3). Con
        // ingresos o gastos, sí, porque su historial se ve. El color sigue a la posición en `accounts`, así que no cambia
        // al pasar de una métrica a otra.
        for (index, account) in accounts.enumerated() where selectedMetric != .balance || account.sumsInBalance {
            let accountTransactions = transactions.filter {
                $0.account?.persistentModelID == account.persistentModelID
            }
            let buckets = Self.accountBuckets(
                metric: selectedMetric,
                accountTransactions: accountTransactions,
                bucketDates: bucketDates,
                intervalStart: interval.start,
                grouping: trendGrouping,
                calendar: calendar,
                currencyCode: defaultCurrencyCode,
                adjustment: adjustment
            )

            let points = buckets.map { date, value in
                PanelViewModel.BarPoint(date: date, value: value)
            }.sorted { $0.date < $1.date }

            allSeries.append(
                AccountTrendSeries(
                    id: account.persistentModelID,
                    accountName: account.name,
                    color: accountColors[index % accountColors.count],
                    points: points
                )
            )
        }

        if allSeries != accountSeries { accountSeries = allSeries }

        // Calculate Y domain from all series
        let allValues = allSeries.flatMap { $0.points.map { $0.value } }
        if let minVal = allValues.min(), let maxVal = allValues.max() {
            let padding = (maxVal - minVal) * 0.1
            yDomain = (minVal - padding)...(maxVal + padding)
        } else {
            yDomain = 0...100
        }

        // Also update trendPoints for compatibility (use first series or sum)
        if let first = allSeries.first {
            trendPoints = first.points
            dataMetric = selectedMetric
        }
    }

    /// Los puntos de la curva de UNA cuenta, por fecha de bucket.
    ///
    /// Cada importe sale en `currencyCode` aunque la fila se guardara con otra divisa principal
    /// (`trends-aggregators-sum-stored-amounts-from-other-preferred-currencies`), con la misma regla
    /// que la vista agregada: ingreso y gasto con `CashFlowCalculator.resolvedAmount` y «mi parte»
    /// de los gastos de grupo; el saldo, la fila entera en su divisa nativa, valorado cada día a su tipo de
    /// cambio y hoy con la regla del saldo vivo (`BalanceValuation`, como la curva agregada). Sin
    /// esto, pasar de la vista agregada a la de cuentas cambiaba el número del mismo período.
    static func accountBuckets(
        metric: TrendMetric,
        accountTransactions: [TransactionItem],
        bucketDates: [Date],
        intervalStart: Date,
        grouping: TrendGrouping,
        calendar: Calendar,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        asOf now: Date = .now,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> [Date: Double] {
        var buckets: [Date: Double] = Dictionary(
            uniqueKeysWithValues: bucketDates.map { ($0, 0.0) })

        switch metric {
        case .balance:
            // El saldo llega hasta HOY, como la cifra y la curva agregada (`LiveBalanceCalculator.TodayCutoff`): un
            // movimiento con fecha futura no entra, y el día de mañana no tiene punto. Antes el bucle de días
            // incluía el de mañana y los movimientos de mañana salían como un punto por encima del saldo.
            let cutoff = LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar)
            let bucketDates = bucketDates.filter { cutoff.counts($0) }
            buckets = buckets.filter { cutoff.counts($0.key) }
            let accountTransactions = accountTransactions.filter { cutoff.counts($0.date) }
            // Initial balance is now a transaction, start from 0. Saldo NATIVO acumulado, valorado al cierre de
            // cada bucket con el tipo de cambio de ese día y hoy con la regla del saldo vivo (`BalanceValuation`):
            // la regla de la curva agregada (`TrendDataProcessor.fillBalanceBuckets`), así que la vista por cuenta
            // y la agregada siguen dando el mismo número.
            var native: [String: Decimal] = [:]
            let sortedBuckets = bucketDates.sorted()
            let closings = sortedBuckets.map {
                BalanceValuation.closingInstant(bucketStart: $0, grouping: grouping, cap: Date.now, calendar: calendar)
            }
            let valuation = BalanceValuation(
                currencies: Set(accountTransactions.map(\.currencyCode)),
                to: currencyCode,
                closingDates: closings,
                converter: converter,
                calendar: calendar
            )

            // Add transactions before interval
            for txn in accountTransactions where txn.date < intervalStart {
                LiveBalanceCalculator.addNative(txn, to: &native)
            }

            // Fill buckets
            let transactionsByBucket = Dictionary(grouping: accountTransactions) { txn in
                grouping.dateKey(for: txn.date, calendar: calendar)
            }

            for (index, date) in sortedBuckets.enumerated() {
                if let txns = transactionsByBucket[date] {
                    for txn in txns {
                        LiveBalanceCalculator.addNative(txn, to: &native)
                    }
                }
                buckets[date] = valuation.doubleValue(native, at: closings[index])
            }

        case .income:
            // Clasificación por categoría; signed (paridad con TrendDataProcessor).
            // `adjustment` proyecta el Caso A a "mi parte" y excluye patas de préstamo.
            for txn in accountTransactions
            where txn.balanceAdjustmentType == nil && !adjustment.isSuppressed(txn)
                && TransactionClassificationLogic.isIncome(txn) {
                let bucketDate = grouping.dateKey(for: txn.date, calendar: calendar)
                buckets[bucketDate, default: 0] += CashFlowCalculator.resolvedAmount(
                    txn, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                ).value
            }

        case .expense:
            // Signed: gasto (monto negativo) sube la curva; reembolso la baja.
            for txn in accountTransactions
            where txn.balanceAdjustmentType == nil && !adjustment.isSuppressed(txn)
                && !TransactionClassificationLogic.isIncome(txn) {
                let bucketDate = grouping.dateKey(for: txn.date, calendar: calendar)
                buckets[bucketDate, default: 0] -= CashFlowCalculator.resolvedAmount(
                    txn, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                ).value
            }
        }
        return buckets
    }

    // MARK: - Filter Actions

    /// Clear all filters
    /// Build filter context for RecordsListView navigation
    func buildRecordsContext() -> RecordsFilterContext {
        var transactionType: TransactionTypeFilter?
        switch selectedMetric {
        case .income:
            transactionType = .income
        case .expense:
            transactionType = .expense
        case .balance:
            transactionType = nil  // or .all, nil allows default behavior
        }

        return RecordsFilterContext(
            accountID: SessionState.shared.representativeAccountID(in: selectedAccounts),
            categoryID: selectedCategories.first,
            subcategoryName: nil,
            need: selectedNeeds.first,
            transactionType: transactionType,
            period: detailPeriod
        )
    }

}

// MARK: - Account Trend Series

/// Represents a trend series for a single account
struct AccountTrendSeries: Identifiable, Equatable {
    let id: PersistentIdentifier
    let accountName: String
    let color: Color
    let points: [PanelViewModel.BarPoint]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
            && lhs.accountName == rhs.accountName
            && lhs.points == rhs.points
    }
}
