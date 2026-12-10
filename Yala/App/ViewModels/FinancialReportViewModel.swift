//
//  FinancialReportViewModel.swift
//  Yala
//
//  ViewModel for the Financial Report pivot table view.
//

import Foundation
import SwiftData

@MainActor
@Observable
final class FinancialReportViewModel: Filterable {

    // MARK: - Grouping State

    var groupingState = ReportGroupingState()

    /// Con la agrupación por cuenta, cómo sale una tarjeta con varias divisas (entrega 4, Paso 0 D1): entera, convertida
    /// a la divisa preferida, o línea a línea. Como el resto de la agrupación, no se guarda entre sesiones.
    var accountCardGrouping: AccountCardGrouping = .byCard

    /// Si alguna cuenta tiene líneas: sin ninguna, la pantalla no enseña el selector «Por tarjeta · Por línea».
    private(set) var hasAccountCards = false

    // MARK: - Sheet State

    var showFiltersSheet = false

    // MARK: - Filter State (SSOT: Read/Write from SessionState.shared)

    var selectedAccounts: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedAccountIDs }
        set { SessionState.shared.selectedAccountIDs = newValue }
    }

    var selectedCategories: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedCategoryIDs }
        set { SessionState.shared.selectedCategoryIDs = newValue }
    }

    var selectedSubcategories: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedSubcategoryIDs }
        set { SessionState.shared.selectedSubcategoryIDs = newValue }
    }

    var selectedTags: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedTags }
        set { SessionState.shared.selectedTags = newValue }
    }

    var selectedNeeds: Set<SubcategoryNeed> {
        get { SessionState.shared.selectedNeeds }
        set { SessionState.shared.selectedNeeds = newValue }
    }

    var selectedTransactionNatures: Set<TransactionNature> {
        get { SessionState.shared.selectedTransactionNatures }
        set { SessionState.shared.selectedTransactionNatures = newValue }
    }

    var selectedCurrencies: Set<CurrencyCode> {
        get { SessionState.shared.selectedCurrencies }
        set { SessionState.shared.selectedCurrencies = newValue }
    }

    var amountCondition: AmountFilterCondition {
        get { SessionState.shared.amountCondition }
        set { SessionState.shared.amountCondition = newValue }
    }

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

    var detailPeriod: DetailPeriod {
        get { SessionState.shared.selectedPeriod }
        set { SessionState.shared.selectedPeriod = newValue }
    }

    var customDateRange: DateInterval? {
        get { SessionState.shared.customDateRange }
        set { SessionState.shared.customDateRange = newValue }
    }

    // MARK: - Computed Filter Properties

    var hasActiveFilters: Bool { filterCriteria.hasActiveFilters }
    var activeFilterCount: Int { filterCriteria.activeFilterCount }

    func clearFilters() {
        clearFiltersDefault()
    }

    // MARK: - Computed Data

    /// Root pivot nodes for the current period
    private(set) var rootNodes: [PivotNode] = []

    /// Flattened rows for rendering
    private(set) var flattenedRows: [PivotFlatRow] = []

    /// Net flow data
    private(set) var netFlowCurrent: Double = 0
    private(set) var netFlowPrevious: Double?
    private(set) var netFlowVariation: Double?
    /// La marca «≈» de «Te quedó» y de la cifra del período anterior en su frase: la parte que salió de una tasa dudosa
    /// (los dos lados sumados) contra el neto que se pinta, que es una resta (`ApproximateMarkThreshold`, la misma
    /// regla que el neto del Flujo de caja en `CashFlowCalculator`). Ticket `financial-report-amounts-unmarked`.
    private(set) var netFlowCurrentIsApproximate: Bool = false
    private(set) var netFlowPreviousIsApproximate: Bool = false

    /// «Todo el tiempo» no tiene período anterior: `PreviousPeriodHelper` devuelve el mismo intervalo y la
    /// tabla se comparaba consigo misma («+0 %» en cada fila). Con `false` no hay columna anterior ni chip.
    private(set) var supportsComparison: Bool = true

    /// El último día con movimientos del período que se mira: el anterior se recorta a ese mismo día
    /// (`DateAlignmentHelper.alignedPreviousItems`), así que los nombres de la tabla (UX 2.2 · L18-3) lo necesitan para
    /// decir el tramo que de verdad entra.
    private(set) var currentDataEnd: Date?

    /// Whether there is data to display
    var hasData: Bool { !rootNodes.isEmpty }

    // MARK: - Period Interval

    var panelDateInterval: DateInterval {
        detailPeriod.dateInterval(customRange: customDateRange)
    }

    // MARK: - Data Calculation

    /// Filtro de tipo de transacción del pivot según el modo. En Solo Gastos fuerza
    /// `.expense` (paridad con `RecordsViewModel`): en arranque en frío
    /// `SessionState.selectedTransactionNatures` es `[]` (el `didSet` de
    /// `isExpensesOnlyMode` no corre en `init`), así que sin esto el pivot mostraría
    /// ingresos. Solo lógica → testeable.
    static func transactionTypeFilter(expensesOnly: Bool) -> TransactionTypeFilter {
        expensesOnly ? .expense : .all
    }

    func calculateReport(
        transactions: [TransactionItem],
        accounts: [Account],
        preferredCurrency: String,
        allTags: [Tag] = [],
        now: Date = .now,
        period: DetailPeriod? = nil,
        comparisonMode: ComparisonMode? = nil,
        expensesOnly: Bool? = nil,
        converter: CurrencyConverting = CurrencyConverter.shared,
        context: ModelContext? = nil
    ) {
        // Proyección "mi parte" (neto) desde el set AMPLIO (`transactions` completo, con AMBAS
        // hermanas del bridge, antes de cualquier filtro por cuenta/etiqueta).
        // Con `context` (lo pasa `FinancialReportView.recalculate`, fuera del body), el ajuste conoce además
        // los préstamos con personas (2.4): prestar y devolver no son gasto ni ingreso, igual que en el
        // Panel y en Estadísticas. Sin él (tests), `build(from:)` cubre los casos comunes.
        let adjustment = context.map { GroupBridgeStatsAdjustment.build(from: transactions, context: $0) }
            ?? GroupBridgeStatsAdjustment.build(from: transactions)
        let resolvedPeriod = period ?? detailPeriod
        let resolvedMode = comparisonMode ?? SessionState.shared.comparisonMode
        let resolvedExpensesOnly = expensesOnly ?? SessionState.shared.isExpensesOnlyMode
        let supportsComparison = resolvedPeriod != .allTime
        let interval = resolvedPeriod.dateInterval(customRange: customDateRange, now: now)
        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: resolvedPeriod,
            mode: resolvedMode,
            customRange: customDateRange,
            now: now
        )

        // Build filter criteria (shared base, only dateInterval differs)
        func makeCriteria(dateInterval: DateInterval) -> FilterCriteria {
            var criteria = FilterCriteria(
                selectedAccounts: selectedAccounts,
                selectedCategories: selectedCategories,
                selectedSubcategories: selectedSubcategories,
                selectedTags: selectedTags,
                selectedNeeds: selectedNeeds,
                selectedTransactionNatures: selectedTransactionNatures,
                selectedCurrencies: selectedCurrencies,
                excludedAccounts: excludedAccounts,
                excludedCategories: excludedCategories,
                excludedSubcategories: excludedSubcategories,
                excludedTags: excludedTags,
                excludedNeeds: excludedNeeds,
                excludedCurrencies: excludedCurrencies,
                transactionTypeFilter: Self.transactionTypeFilter(expensesOnly: resolvedExpensesOnly),
                amountCondition: amountCondition,
                searchText: searchText,
                dateInterval: dateInterval
            )
            criteria.populateTagUUIDs(fromCatalog: allTags)
            return criteria
        }

        let currentFiltered = FilterService.filterForTrends(
            transactions: transactions,
            accounts: accounts,
            criteria: makeCriteria(dateInterval: interval)
        )

        let previousFiltered = FilterService.filterForTrends(
            transactions: transactions,
            accounts: accounts,
            criteria: makeCriteria(dateInterval: previousInterval)
        )

        // Exclude balance adjustments and transfers from the report
        let currentTxns = currentFiltered.filter { $0.balanceAdjustmentType == nil }
        // WTD/MTD/YTD: recorta el previo al span de días del actual (p20-15).
        // No-op en modo año, cerrados y rodantes (`aggregatePreviousNeedsAlignment`).
        let previousTxns: [TransactionItem]
        if supportsComparison {
            previousTxns = DateAlignmentHelper.alignedPreviousItems(
                previousFiltered.filter { $0.balanceAdjustmentType == nil },
                currentDates: currentTxns.map(\.date),
                currentInterval: interval,
                previousInterval: previousInterval,
                period: resolvedPeriod,
                comparisonMode: resolvedMode
            ) { $0.date }
        } else {
            previousTxns = []
        }

        // Build pivot tree
        let hierarchy = groupingState.activeDimensions
        let cards = AccountCardIndex(accounts: accounts)
        hasAccountCards = cards.hasCards
        rootNodes = PivotTableCalculator.buildTree(
            currentTransactions: currentTxns,
            previousTransactions: previousTxns,
            hierarchy: hierarchy,
            preferredCurrency: preferredCurrency,
            allTags: allTags,
            adjustment: adjustment,
            converter: converter,
            accountGrouping: accountCardGrouping,
            cards: cards,
            sortsByChange: supportsComparison
        )

        // Flatten for rendering
        flattenedRows = PivotTableCalculator.flatten(nodes: rootNodes)

        // Calculate net flow from filtered transactions (always in preferred currency).
        // Income-aware: suprime las patas de préstamo derivadas y netea la pata real a `-myShare`.
        // Cada importe se resuelve con la misma regla que la tabla de debajo
        // (`CashFlowCalculator.resolvedAmount`): una fila guardada en otra divisa principal se
        // reconvierte, o el neto y las filas de la tabla (las agrupadas en divisa principal; por
        // divisa o por cuenta suman el nativo) darían números distintos.
        let net: ([TransactionItem]) -> (value: Double, isApproximate: Bool) = { txns in
            Self.netFlow(of: txns, currencyCode: preferredCurrency, adjustment: adjustment, converter: converter)
        }
        let currentNet = net(currentTxns)
        netFlowCurrent = currentNet.value
        netFlowCurrentIsApproximate = currentNet.isApproximate
        let previousNet = previousTxns.isEmpty ? nil : net(previousTxns)
        netFlowPrevious = previousNet?.value
        netFlowPreviousIsApproximate = previousNet?.isApproximate ?? false
        netFlowVariation = netFlowPrevious.flatMap {
            PreviousPeriodHelper.calculateVariation(currentAmount: netFlowCurrent, previousAmount: $0)
        }
        self.supportsComparison = supportsComparison
        currentDataEnd = currentTxns.map(\.date).max()
    }

    /// «Te quedó» de un conjunto de movimientos y su marca «≈»: la parte que salió de una tasa dudosa (los dos lados
    /// sumados, en magnitud) contra el neto que se pinta, que es una resta (`ApproximateMarkThreshold`; la misma regla
    /// que el neto del Flujo de caja, `CashFlowCalculator`). Ticket `financial-report-amounts-unmarked`.
    static func netFlow(
        of transactions: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> (value: Double, isApproximate: Bool) {
        var value = 0.0
        var approximate = 0.0
        for tx in transactions where !adjustment.isSuppressed(tx) {
            let resolved = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            value += resolved.value
            approximate += resolved.approximateMagnitude
        }
        return (value, ApproximateMarkThreshold.marks(approximate: approximate, total: value))
    }

}
