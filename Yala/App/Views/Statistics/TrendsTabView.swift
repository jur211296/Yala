//
//  TrendsTabView.swift
//  Yala
//
//  Trends tab content extracted from DetailContainerView.
//  Displays trend chart, metric selector, and recent records.
//

import Charts
import SwiftData
import SwiftUI

/// Trends tab content view.
/// This view displays the trend chart, control bar, and recent records section.
struct TrendsTabView: View {

    // MARK: - Environment

    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize


    // MARK: - Data (passed from parent)

    let accounts: [Account]
    let categories: [Category]
    let allSubcategories: [Subcategory]
    let tags: [Tag]
    let allTransactions: [TransactionItem]
    /// Recargas del store hechas por el contenedor (`DetailContainerViewModel.dataGeneration`). Las tres tarjetas que
    /// esta pestaña precalcula cuelgan de él para enterarse de un alta, un borrado o una edición en sitio.
    let dataGeneration: Int

    /// Sort accounts by user-defined order (from AccountsSettingsListView)
    private func sortedAccountIDs(_ ids: [PersistentIdentifier]) -> [PersistentIdentifier] {
        let order = appPreferences.accountsSortOrderNames
        let indexByName = Dictionary(order.enumerated().map { ($1, $0) },
                                     uniquingKeysWith: { first, _ in first })

        return ids.sorted { id1, id2 in
            let name1 = accounts.first(where: { $0.persistentModelID == id1 })?.name ?? ""
            let name2 = accounts.first(where: { $0.persistentModelID == id2 })?.name ?? ""

            let idx1 = indexByName[name1]
            let idx2 = indexByName[name2]

            switch (idx1, idx2) {
            case (let x?, let y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return name1 < name2
            }
        }
    }

    // MARK: - External Dependencies

    @Bindable var trendsViewModel: StatisticsViewModel
    @Bindable var insightsViewModel: InsightsViewModel
    let defaultCurrencyCode: String

    // MARK: - State

    @Namespace private var metricNamespace
    @Namespace private var cashFlowSelectorNamespace
    @State private var showFilterBlockedMessage: Bool = false
    @State private var cashFlowSummary: CashFlowSummary?
    @State private var cashFlowByAccount: [PersistentIdentifier: CashFlowSummary] = [:]
    @State private var cashFlowByCurrency: [String: CashFlowSummary] = [:]
    @State private var cashFlowViewType: CashFlowViewType = .total
    /// Lo que eligió `calculateCashFlowData` para «Entradas y salidas» (`cashFlowGrouping`).
    @State private var cashFlowGroupingChoice: TrendGrouping = .day
    /// «Ver el mes anterior» encendido: la tarjeta de saldo superpone la curva punteada del período anterior (UX 2.2 ·
    /// L11-10). Apagado por defecto: la tarjeta enseña lo de siempre.
    @State private var showsPreviousPeriod = false
    @State private var accountCarouselPosition: PersistentIdentifier?
    @State private var currencyCarouselPosition: String?
    /// La vista por cuenta con una tarjeta con varias divisas: entera o línea a línea (entrega 4, Paso 0 D1-D2).
    @State private var cashFlowAccountGrouping: AccountCardGrouping = .byCard
    @State private var hasAccountCards = false

    // Period Comparison State
    @State private var currentPeriodPoints: [BarPoint] = []
    @State private var previousPeriodPoints: [BarPoint] = []
    @State private var comparisonYDomain: ClosedRange<Double> = 0...1

    // Variation Totals (for VariationChip)
    @State private var currentPeriodTotal: Double = 0
    @State private var previousPeriodTotal: Double? = nil

    // CashFlow Previous Period (for VariationChip)
    @State private var previousCashFlowSummary: CashFlowSummary?
    @State private var previousCashFlowByAccount: [PersistentIdentifier: CashFlowSummary] = [:]
    @State private var previousCashFlowByCurrency: [String: CashFlowSummary] = [:]

    @State private var weekdaySpending: [WeekdaySpending] = []
    /// El primer registro de la persona, sin filtros: la tarjeta del día espera cuatro semanas de historia (F1 de la
    /// decisión 27 de 2.3). Sale del mismo cálculo que `weekdaySpending` y viaja en el snapshot.
    @State private var firstRecordDate: Date?

    // Custom period picker state
    @State private var showCustomPeriodPicker: Bool = false

    // Debounce task for cashflow + period comparison recalculation.
    // Coalesces rapid onChange bursts (filter changes, bulk transaction inserts).
    @State private var recalcTask: Task<Void, Never>?
    /// Las tarjetas ya tienen su primer cálculo; hasta entonces, esqueleto (G1 de la decisión 28).
    @State private var cardsCalculated = false

    // Trend Insight Card (F4)
    @State private var showUpgradeSheet = false
    @State private var showInsightsConsentAlert = false
    @State private var trendsAI = TrendsAIViewModel()
    /// Sube cuando lo que se ve está recalculado: la decisión automática de la IA cuelga de él
    /// (`TrendsAIAutoTrigger`, encargo `estadisticas-ia-automatica`).
    @State private var trendsAIContextVersion = 0

    @ScaledMetric(relativeTo: .largeTitle) private var summaryVerticalPadding: CGFloat = 12

    // MARK: - Cash Flow View Type

    enum CashFlowViewType: String, CaseIterable, Identifiable {
        case total
        case byAccount
        case byCurrency

        var id: String { rawValue }

        var title: String {
            switch self {
            case .total: return L10n.CashFlowViewType.total
            case .byAccount: return L10n.CashFlowViewType.byAccount
            case .byCurrency: return L10n.CashFlowViewType.byCurrency
            }
        }

        var iconName: String {
            switch self {
            case .total: return "chart.bar.fill"
            case .byAccount: return "building.columns.fill"
            case .byCurrency: return "dollarsign.circle.fill"
            }
        }
    }

    // MARK: - Body

    /// «Solo gastos» sin gastos: el cuerpo vacío dice lo mismo que el hero, «Sin gastos aún» o «Sin gastos en este
    /// período» (lote C de la auditoría «Solo gastos», 2026-12). Fuera del modo, el título de siempre.
    private func expensesOnlyAwareEmptyTitle(_ defaultTitle: String) -> String {
        SoloGastosEstadisticasLogic.pageEmptyTitle(
            isExpensesOnlyMode: sessionState.isExpensesOnlyMode,
            isClosed: PeriodTenseLogic.isClosed(
                period: sessionState.selectedPeriod, customRange: sessionState.customDateRange
            ),
            defaultTitle: defaultTitle
        )
    }

    var body: some View {
        // El lector del scroll deja «Entradas y salidas» a la vista cuando lo pide el widget (UX 2.2 · L15-3).
        ScrollViewReader { scrollProxy in
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: DS.Spacing.md) {
                StatsGuideSlot()
                heroSummary
                filterBarPanel

                // Hero siempre montado: period menu accesible incluso con 0 tx.
                if hasNoData {
                    YalaEmptyState(
                        icon: "chart.line.uptrend.xyaxis",
                        title: expensesOnlyAwareEmptyTitle(L10n.Empty.noData)
                    )
                    .padding(.top, DS.Spacing.xxxxl)
                } else {
                    // En ancha, todas las tarjetas en pares: con comparación [Tendencia | Comparación] como antes;
                    // sin ella, la tendencia ya no va sola a todo lo ancho, sino al lado del flujo de efectivo
                    // (ticket `ipad-and-duo-panel-and-statistics-use-the-width`).
                    // Hasta el primer cálculo de la página, el esqueleto en el sitio de las tarjetas: sin él se veían vacías.
                    Group {
                        if cardsCalculated {
                            PairedCardsStack(rowSpacing: DS.Spacing.xl) {
                                chartsLayout
                                cashFlowWidget
                                    .id(StatisticsDeepLink.Focus.inAndOut)
                                weekdayChartSection
                                trendInsightCard            // mueve al final: cierre narrativo
                            }
                            .frame(maxWidth: .infinity)
                        } else {
                            StatisticsCardsSkeleton()
                        }
                    }
                    // El «+» flota encima en las cuatro pestañas de Estadísticas: al final del scroll, la última tarjeta sube
                    // por encima de él (mismo margen que `RecordsTabView`).
                    .padding(.bottom, DS.Button.compactFabClearance)
                }
            }
            .padding(.top, DS.Spacing.sm)
        }
        .modifier(StatisticsFocusScroll(focus: .inAndOut, proxy: scrollProxy))
        }
        .scrollViewGlassEdges()
        .onAppear {
            // Volver a la pestaña con lo mismo de antes (datos, período, filtros) enseña las tarjetas que ya se
            // calcularon, sin repetir el cálculo (`StatisticsPageMemory`, encargo de fluidez del 24-nov-2026): cada vuelta
            // a Tendencias costaba ~1,4 s de hilo principal en el iPhone 14 y trababa el primer scroll.
            guard !restoreCardsFromMemory() else { return }
            // G1 de la decisión 28: el primer cálculo ya no va aquí. Con diez años tardaba 1,4 s en el iPhone 14, y con
            // la página montándose debajo (`StagedTabPages`) el chip no cambiaba hasta terminar. Ahora la página se
            // enseña en el acto, con el esqueleto en sus tarjetas, y las cifras llegan una vuelta después.
            scheduleTrendsRecalc(debounceMs: 30)
        }
        .onDisappear { recalcTask?.cancel() }
        .modifier(TrendsAIAutoTrigger(trendsAI: trendsAI, version: trendsAIContextVersion, request: makeTrendsAIAutoRequest))
        .onChange(of: trendsViewModel.detailPeriod)            { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedAccounts)        { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedCategories)      { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedSubcategories)   { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedTags)            { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedNeeds)           { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedCurrencies)      { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.amountCondition)         { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.searchText)              { scheduleTrendsRecalc() }
        .onChange(of: sessionState.excludedFilterSets)         { scheduleTrendsRecalc() }
        .onChange(of: trendsViewModel.selectedMetric)          { scheduleTrendsRecalc() }
        .onChange(of: sessionState.comparisonMode)             { scheduleTrendsRecalc() }
        .onChange(of: sessionState.selectedTransactionNatures) { scheduleTrendsRecalc() }
        // Datos nuevos: cualquier mutador (alta, borrado, edición del importe, sync) acaba en una recarga del
        // contenedor, y esa recarga avanza `dataGeneration`. Antes se miraba `allTransactions.count`, que no ve una
        // edición en sitio: con la pestaña montada, las tarjetas seguían con el importe viejo (ticket
        // `trends-cards-ignore-an-in-place-amount-edit`). Lo sustituye, no se suma: el array solo cambia dentro de esa
        // recarga. El debounce largo (300 ms) sigue tolerando las altas en bloque (importar, deduplicar borradores).
        .onChange(of: dataGeneration)                          { scheduleTrendsRecalc(debounceMs: 300) }
        .sheet(isPresented: $showCustomPeriodPicker) {
            CustomPeriodPickerSheet(
                minDate: transactionDateRange.start,
                maxDate: transactionDateRange.end,
                currentRange: sessionState.customDateRange
            )
        }
        .sheet(isPresented: $showUpgradeSheet) {
            UpgradePromptSheet(feature: .smartInsightsAI, context: .proFeature)
        }
        .insightsConsentAlert(isPresented: $showInsightsConsentAlert) {
            Task { await trendsAI.generate(input: trendsAIInput, regenerate: false, autoRequest: makeTrendsAIAutoRequest()) }
        }
    }

    /// Date range of all transactions (for custom period picker limits)
    private var transactionDateRange: (start: Date, end: Date) {
        let sortedDates = allTransactions.map(\.date).sorted()
        let start = sortedDates.first ?? Date.now
        let end = sortedDates.last ?? Date.now
        return (start, end)
    }

    // MARK: - Hero Summary (el compartido de Estadísticas: `StatsHeroView`)

    /// La cifra que eligió la persona (`CifraGrande`) con la métrica Saldo; con Ingresos o Gastos, ese lado del período. Debajo, ingresos y gastos.
    private var heroSummary: some View {
        let summary = insightsViewModel.insightData?.periodSummary
        let hasRecords = (summary?.transactionCount ?? 0) > 0
        let expensesOnly = sessionState.isExpensesOnlyMode
        return StatsHeroView(
            caption: StatsHeroCaptionLogic.trends(metric: trendsViewModel.selectedMetric),
            sideFigure: hasRecords ? summary.map {
                StatsMoneyTodayLogic.Figure(value: heroKPIValue(for: $0), isApproximate: heroKPIIsApproximate(for: $0))
            } : nil,
            flow: summary.map { StatsHeroFlow($0) },
            expensesOnlyVariation: expensesOnly && hasRecords ? .some(summary?.expenseVariation) : nil,
            money: StatsHeroMoneySource(accounts: accounts, transactions: allTransactions, dataGeneration: dataGeneration),
            currencyCode: defaultCurrencyCode,
            verticalPadding: summaryVerticalPadding
        ) {
            StatisticsPeriodControl(onCustomTapped: { showCustomPeriodPicker = true })
        }
    }

    // MARK: - Filter Bar (panel style)

    private var filterBarPanel: some View {
        FilterControlBar(
            periodSelector: EmptyView(),
            viewModel: trendsViewModel,
            accounts: accounts,
            categories: categories,
            allSubcategories: allSubcategories,
            tags: tags,
            animationValue: trendsViewModel.detailPeriod,
            panelStyle: true,
            inlinePeriodSelector: false
        )
    }

    // MARK: - Empty Gating

    /// Empty tab cuando no hay data en ninguna sub-sección (incluye cashFlow para
    /// no mostrar empty si solo hay flujo de efectivo agregado).
    private var hasNoData: Bool {
        !hasTrendData
            && !weekdaySpending.contains(where: { $0.average > 0 })
            && cashFlowSummary == nil
    }

    // MARK: - Charts Layout

    /// La tarjeta de tendencia. Hasta el 2026-10-18 había debajo una segunda, «Comparativa · vs Período anterior», con
    /// la misma cifra y el mismo porcentaje; ahora la comparación es «Ver el mes anterior» dentro de esta (UX 2.2 ·
    /// L11-10, decisión B de Jürgen).
    @ViewBuilder
    private var chartsLayout: some View {
        trendChartSection
    }

    /// Hay un período anterior con el que comparar: el mismo criterio con el que salía la tarjeta Comparativa.
    private var canShowPreviousPeriod: Bool {
        appPreferences.showVariations
            && PreviousPeriodHelper.isSelectorVisible(for: trendsViewModel.detailPeriod)
    }

    /// La curva anterior se dibuja: encendida, con período anterior y con datos.
    private var isShowingPreviousPeriod: Bool {
        showsPreviousPeriod && canShowPreviousPeriod && hasComparisonData
    }

    /// «Ver proyectado» tiene algo que enseñar: el período tiene días por delante (respuesta 3A).
    private var canShowProjection: Bool {
        trendsViewModel.projection != nil
    }

    /// La proyección se dibuja: encendida (preferencia compartida con el Panel), disponible y sin la curva del período
    /// anterior encima (respuesta 8A: son excluyentes).
    private var isShowingProjection: Bool {
        appPreferences.showsProjectedFlow && canShowProjection && !isShowingPreviousPeriod
    }

    /// La curva real que se pinta: con la proyección, cortada en hoy (los movimientos con fecha futura van en la línea
    /// punteada, respuesta 7A).
    private var displayedTrendPoints: [BarPoint] {
        guard isShowingProjection else { return trendsViewModel.trendPoints }
        return ProjectedFlowCalculator.pointsUpToToday(
            trendsViewModel.trendPoints, today: .now, grouping: trendsViewModel.trendGrouping, calendar: .current
        )
    }

    private var displayedRawTrendPoints: [BarPoint] {
        guard isShowingProjection else { return trendsViewModel.rawTrendPoints }
        return ProjectedFlowCalculator.pointsUpToToday(
            trendsViewModel.rawTrendPoints, today: .now, grouping: trendsViewModel.trendGrouping, calendar: .current
        )
    }

    /// Check if there's trend data to display
    private var hasTrendData: Bool {
        !trendsViewModel.trendPoints.isEmpty
    }

    /// Check if there's comparison data to display
    private var hasComparisonData: Bool {
        !currentPeriodPoints.isEmpty
    }

    // MARK: - Trend Chart Section (title + metric selector afuera; header interno simétrico a Comparativa)

    @ViewBuilder
    private var trendChartSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.xs) {
                Text(L10n.Trend.title)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)
                Spacer()
                if !sessionState.isExpensesOnlyMode {
                    metricSelector
                }
            }

            // Decisión 29 de la revisión 2.3 (A): el mismo selector que Resumen y Distribución, que dice contra qué
            // compara. Hasta ese día Tendencias no tenía ninguno y su comparación cambiaba sin avisar al elegir en otra
            // pestaña. Sin `dataEnd`: compara hasta hoy, como las otras dos.
            if canShowPreviousPeriod {
                ComparisonModeSelector(
                    period: trendsViewModel.detailPeriod,
                    customRange: sessionState.customDateRange
                )
                // Medido en XCUITest (2 de 3 corridas, iOS 27.2): aquí el toque cambiaba la comparación —la tarjeta y
                // la cifra de arriba pasaban al año anterior— y los chips y la frase se quedaban en «el mes anterior».
                // Atado al modo, el selector se rehace con cada cambio. Causa sin aislar.
                .id(sessionState.comparisonMode)
            }

            chartCardBody
                .panelCard()
        }
    }

    @ViewBuilder
    private var chartCardBody: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            // Header interno:
            //   left: trendType.displayName + KPI(.headline) + "vs S/ X" inline
            //   right: VariationChip(.medium) + "vs Abr 26" caption
            // Con texto de accesibilidad la cifra va sola a todo lo ancho y la variación debajo: al lado, el saldo se
            // cortaba («S/ 7…70»). A tamaño normal, la fila de siempre.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    chartCardKPIBlock(stacked: true)
                    chartCardVariationBlock(alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .top) {
                    chartCardKPIBlock(stacked: false)

                    Spacer()

                    chartCardVariationBlock(alignment: .trailing)
                }
            }

            if balanceIgnoresActiveFilter {
                Label {
                    Text(BalanceCurveFilterText.notice)
                } icon: {
                    Image(systemName: "info.circle").accessibilityHidden(true)
                }
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("trends_balance_filter_notice")
            }

            if hasTrendData, canShowPreviousPeriod || canShowProjection {
                TrendTogglesRow {
                    if canShowPreviousPeriod { showPreviousPeriodToggle }
                } trailing: {
                    if canShowProjection {
                        ProjectedFlowToggle(isOn: isShowingProjection) { toggleProjection() }
                    }
                }
            }

            if hasTrendData, isShowingPreviousPeriod {
                // La misma gráfica que tenía la tarjeta Comparativa: la curva de ahora y, punteada, la del período
                // anterior, alineadas día a día (`DateAlignmentHelper`), con su leyenda.
                AdaptiveChartHeight(base: 170) { chartHeight in
                PeriodComparisonChartView(
                    currentPeriodPoints: currentPeriodPoints,
                    previousPeriodPoints: previousPeriodPoints,
                    yDomain: comparisonYDomain,
                    grouping: .day,
                    currentInterval: trendsViewModel.currentInterval,
                    previousInterval: PreviousPeriodHelper.previousInterval(
                        for: trendsViewModel.detailPeriod,
                        mode: sessionState.comparisonMode,
                        customRange: sessionState.customDateRange
                    ),
                    currencyCode: defaultCurrencyCode,
                    trendType: mapMetricToTrendType(trendsViewModel.selectedMetric),
                    chartHeight: chartHeight,
                    period: trendsViewModel.detailPeriod,
                    comparisonMode: sessionState.comparisonMode,
                    untilToday: .now
                )
                }
                .accessibilityIdentifier("trends_previous_period_chart")
            } else if hasTrendData {
                // Más alta en los iPhone grandes, con la misma proporción que en el pequeño (`AdaptiveChartHeight`).
                AdaptiveChartHeight(base: 170) { chartHeight in
                TrendChartView(
                    trendPoints: displayedTrendPoints,
                    rawPoints: displayedRawTrendPoints,
                    yDomain: trendsViewModel.yDomain,
                    // Por mes con más de tres meses de datos (G2 de la decisión 28).
                    grouping: trendsViewModel.trendGrouping,
                    interval: trendsViewModel.currentInterval,
                    currencyCode: defaultCurrencyCode,
                    trendType: mapMetricToTrendType(trendsViewModel.selectedMetric),
                    focusedDate: $trendsViewModel.focusedDate,
                    period: trendsViewModel.detailPeriod,
                    chartHeight: chartHeight,
                    liveAnchor: trendsViewModel.trendLiveAnchor,
                    liveAnchorBreakdown: trendsViewModel.trendLiveAnchorBreakdown,
                    liveAnchorIsApproximate: trendsViewModel.trendLiveAnchorIsApproximate,
                    projectedPoints: isShowingProjection ? (trendsViewModel.projection?.points ?? []) : []
                )
                // Texto al máximo: las fechas del eje se pisaban («1 nov30 15 nov»). Las etiquetas de la gráfica se
                // quedan en el tamaño por defecto, que es el que mide el eje para repartir sus marcas; la
                // gráfica entera se lee con VoiceOver («Describir gráfica»).
                .dynamicTypeSize(...DynamicTypeSize.large)
                }
                balanceStartEndRow
                if isShowingProjection, let projection = trendsViewModel.projection {
                    ProjectedFlowCaption(projection: projection, currencyCode: defaultCurrencyCode)
                }
            } else {
                chartEmptyState
            }
        }
        // «Ver el mes anterior» funde una gráfica con la otra y la píldora se rellena (card C2). Implícita: en una
        // pestaña un `withAnimation` no anima.
        .animation(reduceMotion ? nil : DS.Animation.appear, value: showsPreviousPeriod)
        .animation(reduceMotion ? nil : DS.Animation.appear, value: appPreferences.showsProjectedFlow)
    }

    /// Con la métrica Saldo y un filtro que no es de cuenta puesto, la tarjeta avisa de que ese filtro no la cambia
    /// (decisión de Jürgen del 29-dic-2026, YAL-829).
    private var balanceIgnoresActiveFilter: Bool {
        trendsViewModel.selectedMetric == .balance && trendsViewModel.balanceIgnoresActiveFilter
    }

    /// Título, cifra y «vs S/ X» de la tarjeta de la gráfica. `stacked`: con texto de accesibilidad, «vs S/ X» baja bajo
    /// la cifra y la cifra no se corta.
    private func chartCardKPIBlock(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            HStack(spacing: DS.Spacing.xs) {
                Text(trendsViewModel.selectedMetric.displayName)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.thPrimaryText)

                WidgetInfoButton(kind: .trend)
            }

            if hasTrendData {
                let layout = stacked
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.xxs))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: DS.Spacing.xs))
                layout {
                    AmountText(
                        value: currentKPIValue,
                        currencyCode: defaultCurrencyCode,
                        font: DS.Typography.headline,
                        isEstimate: currentKPIIsApproximate
                    )
                    .fixedSize(horizontal: false, vertical: stacked)
                    .accessibilityIdentifier("trends_chart_kpi")

                    if appPreferences.showVariations
                        && trendsViewModel.detailPeriod != .allTime
                        && !kpiIsLiveBalance,
                       let prevTotal = previousPeriodTotal {
                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xxs) {
                            Text(L10n.Common.vs)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.thSecondaryText)
                            AmountText(
                                value: prevTotal,
                                currencyCode: defaultCurrencyCode,
                                font: DS.Typography.caption,
                                tint: .secondary
                            )
                        }
                    }
                }
            }
        }
    }

    /// La variación frente al período anterior y con qué se compara. Sin nada en el período anterior no hay comparación
    /// que enseñar: antes salía «N/A» (decisión 27, F2).
    @ViewBuilder
    private func chartCardVariationBlock(alignment: HorizontalAlignment) -> some View {
        if hasTrendData,
           appPreferences.showVariations
            && trendsViewModel.detailPeriod != .allTime,
           PreviousPeriodHelper.calculateVariation(
               currentAmount: currentPeriodTotal, previousAmount: previousPeriodTotal ?? 0) != nil {
            VStack(alignment: alignment, spacing: DS.Spacing.xxs) {
                VariationChip(
                    currentAmount: currentPeriodTotal,
                    previousAmount: previousPeriodTotal,
                    size: .medium,
                    isExpenseContext: trendsViewModel.selectedMetric == .expense
                )

                Text(comparisonPeriodText)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.thSecondaryText)
                    .lineLimit(alignment == .leading ? nil : 1)
                    .minimumScaleFactor(alignment == .leading ? 1 : 0.7)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("trends_chart_variation")
        }
    }

    /// F4 de la decisión 27 de 2.3: con la métrica Saldo, de dónde partió la curva y dónde está, con su %, la fila del
    /// Panel (decisión 11, opción B). El inicio es el primer punto de la curva: aquí el saldo sigue al filtro de cuentas y
    /// el «Empezaste con» del flujo de caja no.
    @ViewBuilder
    private var balanceStartEndRow: some View {
        if trendsViewModel.selectedMetric == .balance,
           let summary = PanelTrendSummaryLogic.startEnd(
               rawPoints: displayedRawTrendPoints,
               liveAnchor: trendsViewModel.trendLiveAnchor,
               today: .now,
               calendar: .current
           ) {
            TrendsBalanceStartEndRow(
                summary: summary,
                currencyCode: defaultCurrencyCode,
                // La marca del final es la del número que se pinta: con saldo vivo, la suya; en un período cerrado, la del
                // cierre (`trendFinalBalanceIsApproximate`, la misma que usa la fila del Panel y el KPI de esta tarjeta).
                endIsApproximate: trendsViewModel.trendFinalBalanceIsApproximate
            )
        }
    }

    /// Enciende o apaga «Ver proyectado»; encenderla apaga «Ver el mes anterior» (respuesta 8A).
    private func toggleProjection() {
        let turningOn = !isShowingProjection
        appPreferences.showsProjectedFlow = turningOn
        if turningOn { showsPreviousPeriod = false }
    }

    private var chartEmptyState: some View {
        YalaEmptyState(
            icon: "chart.line.uptrend.xyaxis",
            title: L10n.Empty.noData
        )
        .frame(height: 220)
    }

    /// «Ver el mes anterior»: enciende y apaga la curva punteada del período anterior dentro de la tarjeta. El rótulo
    /// sigue al período y al modo de comparación («Ver la semana anterior», «Ver el año anterior»).
    private var showPreviousPeriodToggle: some View {
        Button {
            // Excluyente con «Ver proyectado» (respuesta 8A) sin tocar su preferencia: es compartida con el Panel, y
            // mirar el mes anterior aquí no puede apagar la línea punteada allí. Mientras se ve el mes anterior, la
            // proyección no se pinta (`isShowingProjection`); al apagarlo, vuelve.
            showsPreviousPeriod.toggle()
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: showsPreviousPeriod ? "checkmark" : "chart.line.flattrend.xyaxis")
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
                Text(L10n.UXL11D.showPrevious(
                    period: trendsViewModel.detailPeriod, mode: sessionState.comparisonMode
                ))
                    .font(DS.Typography.caption)
                    .fontWeight(.medium)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)
            .foregroundStyle(showsPreviousPeriod ? theme.onAccent : theme.accentText)
            .background(
                Capsule().fill(showsPreviousPeriod ? theme.accent : theme.accent.opacity(0.12))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(showsPreviousPeriod ? .isSelected : [])
        .accessibilityIdentifier("trends_show_previous_toggle")
    }

    /// Short comparison period text (e.g., "vs Nov 25") for display below chips
    private var comparisonPeriodText: String {
        guard trendsViewModel.detailPeriod != .allTime else { return "" }

        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: trendsViewModel.detailPeriod,
            mode: sessionState.comparisonMode,
            customRange: sessionState.customDateRange
        )

        return PreviousPeriodHelper.formatComparisonText(
            previousInterval: previousInterval,
            period: trendsViewModel.detailPeriod,
            mode: sessionState.comparisonMode
        )
    }

    /// Check if any category/subcategory/need filters are active
    /// Solo lo INCLUIDO cuenta: ocultar una categoría quita cosas en vez de acotar a ellas,
    /// así que no implica un contexto de gasto o ingreso.
    private var hasCategoryFilters: Bool {
        return !sessionState.selectedCategoryIDs.isEmpty
            || !sessionState.selectedSubcategoryIDs.isEmpty
            || !sessionState.selectedNeeds.isEmpty
    }

    private var metricSelector: some View {
        HStack(spacing: DS.Spacing.sm) {
            ForEach(TrendMetric.allCases) { metric in
                metricButton(for: metric)
            }
        }
        .filterBlockedPopover(
            isPresented: $showFilterBlockedMessage,
            title: L10n.Trend.filterBlockedTitle,
            message: L10n.Trend.filterBlockedMessage
        )
    }

    private func metricButton(for metric: TrendMetric) -> some View {
        let isSelected = trendsViewModel.selectedMetric == metric
        let isBlocked: Bool = {
            // El saldo se puede ver con cualquier filtro: no lo cambia, y la tarjeta lo avisa (YAL-829).
            guard metric != .balance, hasCategoryFilters else { return false }
            guard let nature = sessionState.activeFilterNature else { return false }
            switch nature {
            case .expense: return metric != .expense
            case .income: return metric != .income
            }
        }()

        return Button {
            if isBlocked {
                showFilterBlockedMessage = true
            } else {
                switch metric {
                case .balance:
                    sessionState.selectedTransactionNatures.removeAll()
                    trendsViewModel.selectedTransactionNatures.removeAll()
                case .income:
                    sessionState.selectedTransactionNatures = [.income]
                    trendsViewModel.selectedTransactionNatures = [.income]
                case .expense:
                    sessionState.selectedTransactionNatures = [.expense]
                    trendsViewModel.selectedTransactionNatures = [.expense]
                }
            }
        } label: {
            Image(systemName: metric.iconName)
                .font(DS.Typography.labelSmall)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? .white : (isBlocked ? metric.color.opacity(0.4) : metric.color))
                .frame(width: 32, height: 32)
                .background {
                    if isSelected {
                        Circle()
                            .fill(metric.color)
                            .matchedGeometryEffect(id: "metricSelector", in: metricNamespace)
                    } else {
                        Circle()
                            .fill(.thSecondaryText.opacity(0.08))
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(metric == .balance ? L10n.Accessibility.metricBalance : metric == .income ? L10n.Accessibility.metricIncome : L10n.Accessibility.metricExpense)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Trend Insight Card (protagonista única, rule-based Free + AI Pro)

    private var isProUser: Bool {
        FeatureGateService.shared.canAccess(.smartInsightsAI)
    }

    /// Bullets rule-based de la card, uno por gráfica visible (V2, D1/D4).
    private var insightBullets: [TrendInsightBullet] {
        TrendInsightLogic.bullets(
            metric: trendsViewModel.selectedMetric,
            currentTotal: currentPeriodTotal,
            previousTotal: previousPeriodTotal,
            comparisonAvailable: trendsViewModel.detailPeriod != .allTime,
            history: trendsViewModel.historicalTotals,
            historyUnit: TrendHistoryLogic.unit(for: trendsViewModel.detailPeriod),
            cashFlowSummary: cashFlowSummary,
            weekdaySpending: weekdaySpending,
            currencyCode: defaultCurrencyCode,
            weekdayCardShown: weekdayWaiting == nil,
            periodInProgress: trendsViewModel.panelDateInterval.contains(.now),
            expensesOnly: sessionState.isExpensesOnlyMode
        )
    }

    @ViewBuilder
    private var trendInsightCard: some View {
        // Gate de V1: solo con ≥ 5 movimientos en el período (conteo propio de
        // Tendencias, no el de Resumen — ver `periodTransactionCount`).
        let bullets = insightBullets
        Group {
            if trendsViewModel.periodTransactionCount >= 5, !bullets.isEmpty {
                if isProUser {
                    proTrendInsightCard(ruleBullets: bullets)
                        // Card C7: «Analizando…» → la tarjeta de la IA, fundiéndose. Es la última del scroll.
                        .animation(reduceMotion ? nil : DS.Animation.appear, value: trendsAI.phase == .loading)
                } else {
                    freeTrendInsightCard(bullets: bullets)
                }
            }
        }
        // Dos cambios que no pasan por el `onChange` del período: otro rango personalizado
        // (el período sigue siendo `.custom`) y una edición que no cambia el número de
        // movimientos. Van aquí y no en la cadena del `body`, que ya va justa de tipado.
        // El rango recalcula las tarjetas (también resetea la IA): con solo el reset, «tu día más caro» se quedaba con
        // el rango anterior mientras Resumen ya usaba el nuevo (review del lote 02 de mejoras necesarias de 2.3).
        .onChange(of: sessionState.customDateRange) { scheduleTrendsRecalc() }
        .onChange(of: sessionState.dataVersion) { resetTrendsAI() }
    }

    @ViewBuilder
    private func freeTrendInsightCard(bullets: [TrendInsightBullet]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(DS.Typography.body)
                    .foregroundStyle(theme.accentText)
                    .accessibilityHidden(true)
                Text(L10n.UXL11D.inAFewWords(trendsViewModel.detailPeriod))
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("trends_insight_title")
            }

            ruleBulletList(bullets)

            Button {
                showUpgradeSheet = true
            } label: {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "sparkles")
                        .font(DS.Typography.caption)
                    Text(L10n.Stats.Trends.refineWithAI)
                        .font(DS.Typography.caption)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(theme.accent.opacity(0.12))
                .foregroundStyle(theme.accentText)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard()
    }

    @ViewBuilder
    private func proTrendInsightCard(ruleBullets: [TrendInsightBullet]) -> some View {
        switch trendsAI.phase {
        case .loading:
            AIInsightCardComponents.loadingPlaceholder(accentColor: theme.accent)
                .transition(.loadingPlaceholder)
        case .loaded(let aiBullets) where !aiBullets.isEmpty:
            proAIInsightCard(aiBullets: aiBullets)
        case .loaded, .idle:
            proPreAIInsightCard(ruleBullets: ruleBullets, failure: nil)
        case .failed(let failure):
            // V2-06: si la IA falla, vuelven los bullets de reglas con el CTA para reintentar.
            proPreAIInsightCard(ruleBullets: ruleBullets, failure: failure)
        }
    }

    /// Header consistente entre pre-AI y post-AI (sparkles + «Tu mes en pocas palabras»).
    @ViewBuilder
    private var proInsightHeader: some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "sparkles")
                .font(DS.Typography.body)
                .foregroundStyle(theme.accentText)
                .accessibilityHidden(true)
            proInsightTitle
        }
    }

    /// El mismo título que en gratis, con el sustantivo del período (UX 2.2 · L11-8): «Análisis del período» era el
    /// sexto nombre de la misma función.
    private var proInsightTitle: some View {
        Text(L10n.UXL11D.inAFewWords(trendsViewModel.detailPeriod))
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(.primary)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("trends_insight_title")
    }

    @ViewBuilder
    private func proAIInsightCard(aiBullets: [TrendsAIBullet]) -> some View {
        // Con la mascota, la Gota que decía «Analizando…» dice también el resumen (build 7 · lote 3, card YAL-679).
        GotaConGlobo(sitio: InsightCard.sitio) {
            proAIInsightContent(aiBullets: aiBullets, conGota: true)
        } sinGota: {
            proAIInsightContent(aiBullets: aiBullets, conGota: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                .panelCard()
        }
    }

    @ViewBuilder
    private func proAIInsightContent(aiBullets: [TrendsAIBullet], conGota: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if conGota {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    GotaFirma(identificador: "trends_ai_gota")
                    proInsightTitle
                }
            } else {
                proInsightHeader
            }

            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                ForEach(aiBullets) { bullet in
                    HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                        Image(systemName: bulletIcon(for: bullet.source))
                            .font(DS.Typography.caption)
                            .foregroundStyle(theme.accentText)
                            .frame(minWidth: 16)
                            .accessibilityHidden(true)
                        TextoConMontos(AIInsightCardComponents.markdownAttributed(bullet.text))
                            .font(DS.Typography.subheadline)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("trends_insight_ai_bullet")
                }
            }

            // Footer balanceado: tag identitario izquierda + chip "Regenerar" derecha.
            HStack {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "sparkles")
                        .font(DS.Typography.captionSmall)
                    Text(L10n.Stats.Trends.aiFootnote)
                        .font(DS.Typography.captionSmall)
                }
                .foregroundStyle(.secondary)

                Spacer()

                Button {
                    Task { await trendsAI.generate(input: trendsAIInput, regenerate: true, autoRequest: makeTrendsAIAutoRequest()) }
                } label: {
                    HStack(spacing: DS.Spacing.xs) {
                        Image(systemName: "arrow.clockwise")
                            .font(DS.Typography.caption)
                        Text(L10n.Stats.Trends.regenerate)
                            .font(DS.Typography.caption)
                    }
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.vertical, DS.Spacing.xs)
                    .background(theme.accent.opacity(0.12))
                    .foregroundStyle(theme.accentText)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func proPreAIInsightCard(ruleBullets: [TrendInsightBullet], failure: AIInsightFailure?) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            proInsightHeader

            ruleBulletList(ruleBullets)

            if let failure {
                Text(AIInsightCardComponents.message(for: failure))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                if appPreferences.aiInsightsConsentAccepted {
                    Task { await trendsAI.generate(input: trendsAIInput, regenerate: false, autoRequest: makeTrendsAIAutoRequest()) }
                } else {
                    showInsightsConsentAlert = true
                }
            } label: {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "sparkles")
                        .font(DS.Typography.caption)
                    Text(L10n.Stats.Trends.generateAI)
                        .font(DS.Typography.caption)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(theme.accent.opacity(0.12))
                .foregroundStyle(theme.accentText)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("trends_insight_generate_ai")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelCard()
    }

    /// Lista de bullets rule-based: viñeta neutra (D5), un elemento de
    /// VoiceOver por bullet (V2-10). Tres líneas como mucho a tamaño normal;
    /// con texto de accesibilidad, sin tope, para no cortar la frase.
    @ViewBuilder
    private func ruleBulletList(_ bullets: [TrendInsightBullet]) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            ForEach(bullets) { bullet in
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm) {
                    Text(verbatim: "•")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(findingText(bullet.finding))
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("trends_insight_bullet_\(bullet.id.rawValue)")
            }
        }
    }

    /// Icono contextual del bullet de IA, por gráfica (D5).
    private func bulletIcon(for source: TrendInsightBullet.Source?) -> String {
        switch source {
        case .trend: return "chart.line.uptrend.xyaxis"
        case .comparison: return "arrow.left.arrow.right"
        case .cashFlow: return "arrow.up.arrow.down"
        case .weekday: return "calendar"
        case nil: return "sparkle"
        }
    }

    /// Lo que pintan las cuatro gráficas, para el análisis con IA (D3).
    private var trendsAIInput: TrendsAIInput {
        let comparable = trendsViewModel.detailPeriod != .allTime
        return TrendsAIInput(
            metric: trendsViewModel.selectedMetric,
            periodLabel: periodDisplayName,
            comparisonLabel: comparable ? strippedComparisonLabel(comparisonPeriodText) : nil,
            currentTotal: currentPeriodTotal,
            previousTotal: comparable ? previousPeriodTotal : nil,
            history: trendsViewModel.historicalTotals,
            historyUnit: TrendHistoryLogic.unit(for: trendsViewModel.detailPeriod),
            // «Solo gastos»: la IA tampoco recibe ingresos frente a gastos (la misma frase que calla la versión gratis).
            cashFlow: sessionState.isExpensesOnlyMode ? nil : cashFlowSummary,
            weekdaySpending: weekdaySpending,
            weekdayNames: Dictionary(uniqueKeysWithValues: (1...7).map { ($0, weekdayName($0)) }),
            currencyCode: defaultCurrencyCode,
            currencyDisplay: appPreferences.currencyIdentifier(for: defaultCurrencyCode),
            locale: AppLocale.identifier,
            country: Locale.current.region?.identifier ?? "",
            filtersActive: trendsViewModel.hasActiveFilters
        )
    }

    /// Otro rango o datos nuevos: el análisis vuelve al CTA y la decisión automática se vuelve a tomar.
    private func resetTrendsAI() {
        trendsAI.reset()
        trendsAIContextVersion &+= 1
    }

    /// Lo que la decisión automática de la IA necesita de lo que se ve, o `nil` si la tarjeta no sale (pocos
    /// movimientos o nada que decir): ahí no se gasta una llamada.
    private func makeTrendsAIAutoRequest() -> TrendsAIViewModel.AutoRequest? {
        let count = trendsViewModel.periodTransactionCount
        guard !hasNoData, count >= StatsAIAutoRefreshLogic.minimumTransactions, !insightBullets.isEmpty else { return nil }
        var slotParts: [String: Any] = [
            "period": trendsViewModel.detailPeriod.rawValue,
            "comparison": sessionState.comparisonMode.rawValue,
            "filters": insightsViewModel.aiFilterIdentity(),
        ]
        if trendsViewModel.detailPeriod == .custom, let range = sessionState.customDateRange {
            slotParts["range"] = [range.start.timeIntervalSince1970, range.end.timeIntervalSince1970]
        }
        return TrendsAIViewModel.AutoRequest.make(
            input: trendsAIInput, transactionCount: count, slotParts: slotParts, tone: .current, focus: .current
        )
    }

    /// Nombre del día en el idioma de la app, tal como va dentro de una frase
    /// («sábado» en español, «Saturday» en inglés).
    private func weekdayName(_ weekday: Int) -> String {
        var calendar = Calendar.current
        calendar.locale = AppLocale.current
        let symbols = calendar.weekdaySymbols
        guard weekday >= 1, weekday <= symbols.count else { return "" }
        return symbols[weekday - 1]
    }

    /// Mapea TrendInsightFinding → string localizado. La localización vive en el
    /// callsite (helper pure-logic L10n-free).
    private func findingText(_ finding: TrendInsightFinding) -> String {
        let prev = strippedComparisonLabel(comparisonPeriodText)

        switch finding {
        case .onset:
            // Sin el nombre del período: salía «Este es tu primer Este mes con Yala» (lote 07 de 2.3).
            return L10n.Stats.Trends.Insight.onsetNoPrevious
        case .variationUp(let percent, let metric):
            switch metric {
            case .expense: return L10n.Stats.Trends.Insight.varUpExpense(percent, prev)
            case .income:  return L10n.Stats.Trends.Insight.varUpIncome(percent, prev)
            case .balance: return L10n.Stats.Trends.Insight.varUpBalance(percent, prev)
            }
        case .variationDown(let percent, let metric):
            switch metric {
            case .expense: return L10n.Stats.Trends.Insight.varDownExpense(percent, prev)
            case .income:  return L10n.Stats.Trends.Insight.varDownIncome(percent, prev)
            case .balance: return L10n.Stats.Trends.Insight.varDownBalance(percent, prev)
            }
        case .stable(let metric):
            switch metric {
            case .expense: return L10n.Stats.Trends.Insight.stableExpense
            case .income:  return L10n.Stats.Trends.Insight.stableIncome
            case .balance: return L10n.Stats.Trends.Insight.stableBalance
            }
        case .sustainedUp(let periods, let unit, let metric):
            let duration = durationText(periods, unit)
            switch metric {
            case .expense: return L10n.Stats.Trends.Insight.sustainedUpExpense(duration)
            case .income:  return L10n.Stats.Trends.Insight.sustainedUpIncome(duration)
            case .balance: return L10n.Stats.Trends.Insight.sustainedUpBalance(duration)
            }
        case .sustainedDown(let periods, let unit, let metric):
            let duration = durationText(periods, unit)
            switch metric {
            case .expense: return L10n.Stats.Trends.Insight.sustainedDownExpense(duration)
            case .income:  return L10n.Stats.Trends.Insight.sustainedDownIncome(duration)
            case .balance: return L10n.Stats.Trends.Insight.sustainedDownBalance(duration)
            }
        case .cashFlowSurplus(let ratio):
            return L10n.Stats.Trends.Insight.cashFlowSurplus(ratio)
        case .cashFlowDeficit(let ratio):
            return L10n.Stats.Trends.Insight.cashFlowDeficit(ratio)
        case .cashFlowSurplusSoFar(let ratio):
            return L10n.Finde23.cashFlowSurplusSoFar(ratio)
        case .cashFlowDeficitSoFar(let ratio):
            return L10n.Finde23.cashFlowDeficitSoFar(ratio)
        case .weekdayPeakOnce(let weekday, let amount, let currencyCode):
            return L10n.Finde23.priciestOnce(weekdayName(weekday), insightAmount(amount, currencyCode))
        case .weekdayPeakFew(let weekday, let average, let days, let currencyCode):
            return L10n.Finde23.priciestFew(weekdayName(weekday), insightAmount(average, currencyCode), days)
        case .cashFlowNoIncome:
            return L10n.Stats.Trends.Insight.cashFlowNoIncome
        case .weekdayPeak(let weekday, let average, let currencyCode):
            // Espacio duro entre el símbolo y la cifra: en el SE «gastas S/» quedaba al final de una línea y la cifra en
            // la siguiente (barrido antes de la build 7).
            return L10n.Stats.Trends.Insight.weekdayPeak(
                weekdayName(weekday),
                appPreferences.currency(average, currencyCode: currencyCode)
                    .replacingOccurrences(of: " ", with: "\u{00A0}")
            )
        }
    }

    /// Un monto dentro de una frase, con espacio duro entre el símbolo y la cifra (como `weekdayPeak`).
    private func insightAmount(_ value: Double, _ currencyCode: String) -> String {
        appPreferences.currency(value, currencyCode: currencyCode).replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    private func durationText(_ periods: Int, _ unit: TrendHistoryUnit) -> String {
        switch unit {
        case .weeks: return L10n.Stats.Trends.Insight.durationWeeks(periods)
        case .months: return L10n.Stats.Trends.Insight.durationMonths(periods)
        case .years: return L10n.Stats.Trends.Insight.durationYears(periods)
        }
    }

    private var periodDisplayName: String {
        trendsViewModel.detailPeriod.displayName
    }

    /// Strip "vs " hardcoded por `PreviousPeriodHelper.formatComparisonText` —
    /// las keys L10n ya escriben "vs %@" en su forma natural por idioma (JA/ZH
    /// reordenan posicional). El strip evita "vs vs".
    private func strippedComparisonLabel(_ label: String) -> String {
        label.hasPrefix("vs ") ? String(label.dropFirst(3)) : label
    }

    // MARK: - Cash Flow Widget (title + selector afuera, widget interno preserva su card)

    @ViewBuilder
    private var cashFlowWidget: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // «Entradas y salidas» y no «Flujo de Efectivo», que se confundía con el «Flujo de caja» de Reportes; y el
            // selector en texto, que los tres iconos no decían qué cambiaban (UX 2.2 · L11-10). El widget del Panel y
            // el de la pantalla de inicio se llaman igual desde L15-1.
            // Con «Solo gastos» no hay entradas: «Gasto por día/semana/mes/año», según la agrupación de la gráfica
            // (lote A de la auditoría 2.4).
            Text(sessionState.isExpensesOnlyMode
                 ? L10n.AsistenteCuenta.SoloGastos.gastoPor(cashFlowGrouping) : L10n.UXL11D.inAndOut)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)

            cashFlowViewSelector

            // Contenido NO envuelto — CashFlowWidget interno ya tiene su .solidCard(radius: DS.Panel.widgetRadius)
            Group {
            switch cashFlowViewType {
            case .total:
                if let summary = cashFlowSummary {
                    cashFlowCard(
                        summary: summary,
                        previousSummary: previousCashFlowSummary,
                        title: L10n.CashFlowViewType.total,
                        currencyCode: defaultCurrencyCode
                    )
                } else {
                    cashFlowEmptyState
                }

            case .byAccount:
                cashFlowAccountGroupingPicker
                if cashFlowByAccount.isEmpty {
                    cashFlowEmptyState
                } else {
                    cashFlowByAccountCarousel
                }

            case .byCurrency:
                if cashFlowByCurrency.isEmpty {
                    cashFlowEmptyState
                } else {
                    cashFlowByCurrencyCarousel
                }
            }
            }
            // Texto al máximo: las fechas del eje y las cifras de las barras se pisaban, y la cabecera de la tarjeta
            // quedaba en «S/…». La tarjeta se queda en el tamaño por defecto, que es el que mide el eje para repartir sus
            // fechas, como la gráfica de arriba (con el mayor tamaño que no es de accesibilidad, «22 nov» aún pisaba
            // «29 nov» en el iPhone SE). El título de la sección sigue creciendo y la gráfica se lee entera con VoiceOver.
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
    }

    /// «Por tarjeta · Por línea»: solo con alguna tarjeta con líneas. El `onChange` cuelga de aquí y no del `body`.
    @ViewBuilder
    private var cashFlowAccountGroupingPicker: some View {
        if hasAccountCards {
            AccountCardGroupingPicker(selection: $cashFlowAccountGrouping)
                .onChange(of: cashFlowAccountGrouping) { _, _ in regroupCashFlowByAccount() }
        }
    }

    /// Recalcula con la otra agrupación y vuelve a la primera página: la que estaba puede no existir en la otra.
    private func regroupCashFlowByAccount() {
        calculateCashFlowData()
        accountCarouselPosition = sortedAccountIDs(Array(cashFlowByAccount.keys)).first
    }

    private var cashFlowEmptyState: some View {
        YalaEmptyState(
            icon: "chart.bar.fill",
            title: L10n.Empty.noData
        )
        .frame(height: 200)
        .solidCard()
    }

    private var cashFlowViewSelector: some View {
        // Con texto de accesibilidad, uno debajo del otro: en fila no cabían y salía «To… · Po… · Po…». Los mismos
        // botones en las dos formas, así la cápsula elegida sigue deslizándose.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.sm))
            : AnyLayout(HStackLayout(spacing: DS.Spacing.sm))
        return layout {
            ForEach(CashFlowViewType.allCases) { viewType in
                cashFlowViewButton(for: viewType)
            }
        }
        // El segmento elegido se desliza (card C2); lo de debajo cambia en seco.
        .dsAnimation(DS.Animation.selection, value: cashFlowViewType, reduceMotion: reduceMotion)
    }

    private func cashFlowViewButton(for viewType: CashFlowViewType) -> some View {
        let isSelected = cashFlowViewType == viewType

        return Button {
            cashFlowViewType = viewType
            if viewType == .byAccount,
                let firstAccount = sortedAccountIDs(Array(cashFlowByAccount.keys)).first
            {
                accountCarouselPosition = firstAccount
            }
            if viewType == .byCurrency,
                let firstCurrency = cashFlowByCurrency.keys.sorted(by: { code1, code2 in
                    if code1 == defaultCurrencyCode { return true }
                    if code2 == defaultCurrencyCode { return false }
                    let total1 =
                        (cashFlowByCurrency[code1]?.totalIncome ?? 0)
                        + (cashFlowByCurrency[code1]?.totalExpense ?? 0)
                    let total2 =
                        (cashFlowByCurrency[code2]?.totalIncome ?? 0)
                        + (cashFlowByCurrency[code2]?.totalExpense ?? 0)
                    return total1 > total2
                }).first
            {
                currencyCarouselPosition = firstCurrency
            }
        } label: {
            Text(viewType.title)
                .font(DS.Typography.caption)
                .fontWeight(.semibold)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .foregroundStyle(isSelected ? theme.onAccent : theme.secondaryText)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(theme.accent)
                            .matchedGeometryEffect(id: "cashFlowSelector", in: cashFlowSelectorNamespace)
                    } else {
                        Capsule()
                            .fill(.thSecondaryText.opacity(0.08))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(viewType.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("cashflow_view_\(viewType.rawValue)")
    }

    @ViewBuilder
    private var cashFlowByAccountCarousel: some View {
        // Sort by user-defined order (same as Profile/Accounts view)
        let accountIDs = sortedAccountIDs(Array(cashFlowByAccount.keys))

        if !accountIDs.isEmpty {
            VStack(spacing: DS.Spacing.sm) {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: DS.Spacing.none) {
                        ForEach(accountIDs, id: \.self) { accountID in
                            if let account = accounts.first(where: {
                                $0.persistentModelID == accountID
                            }),
                                let summary = cashFlowByAccount[accountID]
                            {
                                cashFlowCard(
                                    summary: summary,
                                    previousSummary: previousCashFlowByAccount[accountID],
                                    title: account.name,
                                    currencyCode: summary.currencyCode
                                )
                                .containerRelativeFrame(.horizontal)
                            }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $accountCarouselPosition)
                // iPhone Duo cerrado: lo que asoma de la página siguiente se funde contra la barra vertical, solo en el margen.
                .fadesTowardVerticalBar(fadeWidth: DS.Spacing.lg)

                // Page indicator
                if accountIDs.count > 1 {
                    HStack(spacing: DS.Spacing.xs) {
                        ForEach(Array(accountIDs.enumerated()), id: \.element) { index, accountID in
                            Circle()
                                .fill(
                                    accountCarouselPosition == accountID
                                        ? theme.primaryText.opacity(0.3)
                                        : theme.secondaryText.opacity(0.2)
                                )
                                .frame(width: 6, height: 6)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, DS.Spacing.md)
                }
            }
            .onAppear {
                if accountCarouselPosition == nil, let first = accountIDs.first {
                    accountCarouselPosition = first
                }
            }
        }
    }

    @ViewBuilder
    private var cashFlowByCurrencyCarousel: some View {
        // Sort: preferred currency first, then by descending total amount
        let currencyCodes = Array(
            cashFlowByCurrency.keys.sorted(by: { code1, code2 in
                // Preferred currency always first
                if code1 == defaultCurrencyCode { return true }
                if code2 == defaultCurrencyCode { return false }
                // Then by descending total (income + expense)
                let total1 =
                    (cashFlowByCurrency[code1]?.totalIncome ?? 0)
                    + (cashFlowByCurrency[code1]?.totalExpense ?? 0)
                let total2 =
                    (cashFlowByCurrency[code2]?.totalIncome ?? 0)
                    + (cashFlowByCurrency[code2]?.totalExpense ?? 0)
                return total1 > total2
            }))

        if !currencyCodes.isEmpty {
            VStack(spacing: DS.Spacing.sm) {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: DS.Spacing.none) {
                        ForEach(currencyCodes, id: \.self) { currencyCode in
                            if let summary = cashFlowByCurrency[currencyCode] {
                                cashFlowCard(
                                    summary: summary,
                                    previousSummary: previousCashFlowByCurrency[currencyCode],
                                    title: Locale.current.localizedString(
                                        forCurrencyCode: currencyCode)?.capitalized ?? currencyCode,
                                    currencyCode: currencyCode
                                )
                                .containerRelativeFrame(.horizontal)
                            }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $currencyCarouselPosition)
                // iPhone Duo cerrado: lo que asoma de la página siguiente se funde contra la barra vertical, solo en el margen.
                .fadesTowardVerticalBar(fadeWidth: DS.Spacing.lg)

                // Page indicator
                if currencyCodes.count > 1 {
                    HStack(spacing: DS.Spacing.xs) {
                        ForEach(currencyCodes, id: \.self) { currencyCode in
                            Circle()
                                .fill(
                                    currencyCarouselPosition == currencyCode
                                        ? theme.primaryText.opacity(0.3)
                                        : theme.secondaryText.opacity(0.2)
                                )
                                .frame(width: 6, height: 6)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, DS.Spacing.md)
                }
            }
            .onAppear {
                if currencyCarouselPosition == nil, let first = currencyCodes.first {
                    currencyCarouselPosition = first
                }
            }
        }
    }

    private func cashFlowCard(
        summary: CashFlowSummary,
        previousSummary: CashFlowSummary?,
        title: String,
        currencyCode: String
    ) -> some View {
        // Calculate previous total based on selected metric (only when appPreferences.showVariations is ON)
        let previousTotal: Double? = {
            guard appPreferences.showVariations else { return nil }
            guard trendsViewModel.detailPeriod != .allTime else { return nil }
            guard let prev = previousSummary else { return nil }
            switch trendsViewModel.selectedMetric {
            case .balance:
                return prev.netFlow
            case .income:
                return prev.totalIncome > 0 ? prev.totalIncome : nil
            case .expense:
                return prev.totalExpense > 0 ? prev.totalExpense : nil
            }
        }()

        return CashFlowWidget(
            summary: summary,
            size: .large,
            period: trendsViewModel.detailPeriod.rawValue,
            grouping: cashFlowGrouping,
            interval: trendsViewModel.panelDateInterval,
            onShowDetail: nil,
            customTitle: title,
            displayMode: mapMetricToTrendType(trendsViewModel.selectedMetric),
            previousAmount: previousTotal,
            previousAmountIsApproximate: previousTotal != nil
                && previousSummary?.isApproximate(showing: mapMetricToTrendType(trendsViewModel.selectedMetric)) == true,
            comparisonPeriodText: appPreferences.showVariations && trendsViewModel.detailPeriod != .allTime ? comparisonPeriodText : nil,
            headerInfoButton: AnyView(WidgetInfoButton(kind: .cashFlow))
        )
    }

    /// Agrupación de «Entradas y salidas»: día en los períodos cortos, mes en los largos y año con más de tres años de
    /// datos (G2 de la decisión 28, `StatisticsChartGranularityLogic`). La decide `calculateCashFlowData`, que es quien
    /// sabe cuánto tiempo cubren los datos.
    private var cashFlowGrouping: TrendGrouping { cashFlowGroupingChoice }

    // MARK: - Helpers

    /// KPI period-specific para el hero (matches `InsightsTabView.heroSummary`).
    /// Distinto de `currentKPIValue` que para `.balance` retorna el running balance
    /// final del chart (global, no responde al período). El hero usa el agregado del
    /// período para que el largeTitle responda al filtro.
    ///
    /// **Ya no se justifica por "coherencia cross-tab"** (2026-09-07). Desde
    /// `distribution-balance-kpi-skips-fx` (2026-09-06) Distribución puede enseñar un
    /// SALDO en este mismo hueco visual, así que las cuatro pestañas dejaron de
    /// mostrar la misma magnitud. La coherencia nueva es otra: mismo hueco, cifra
    /// distinta, **rotulada** — el rótulo lo deriva `StatsHeroCaptionLogic`.
    private func heroKPIValue(for summary: PeriodSummary) -> Double {
        switch trendsViewModel.selectedMetric {
        // Con Saldo el hero enseña la cifra elegida (`StatsHeroView`) y no lee este valor.
        case .balance: return summary.netBalance
        case .income:  return summary.totalIncome
        case .expense: return summary.totalExpense
        }
    }

    /// La marca del hero tiene que ser la del número que el hero pinta, y `heroKPIValue` devuelve
    /// uno de tres según la métrica: con una señal común, un gasto mal convertido le ponía «≈» al
    /// total de INGRESOS, donde no hubo ninguna conversión.
    private func heroKPIIsApproximate(for summary: PeriodSummary) -> Bool {
        switch trendsViewModel.selectedMetric {
        case .balance: return summary.amountsAreApproximate
        case .income:  return summary.incomeAmountsAreApproximate
        case .expense: return summary.expenseAmountsAreApproximate
        }
    }

    /// La cifra es el saldo de hoy a la tasa de hoy (`liveAnchor`), no un punto de la curva. Entonces no lleva al lado el
    /// «vs S/ …» del período anterior, que es un punto de la curva valorado a las tasas de su día: puestos juntos,
    /// «S/ 75,945.25 vs S/ 75,774.00 · +6.1 %» no cuadraba. Igual que el Panel, que enseña la cifra y la variación de la
    /// curva sin el importe anterior (lote 11 · B5).
    /// La marca del KPI de saldo: la del número que se pinta, hoy (saldo vivo) o al cierre de un período pasado
    /// (`TrendDataProcessor.finalBalanceIsApproximate`, ticket `fx-historical-balance-curve-unmarked`). Al recorrer la
    /// curva con el dedo el número es otro punto y no se mide; ingresos y gastos no son este ticket.
    private var currentKPIIsApproximate: Bool {
        // Con el dedo sobre la gráfica la cifra es la de un punto, que no se mide: sin marca.
        guard trendsViewModel.focusedDate == nil else { return false }
        switch trendsViewModel.selectedMetric {
        case .balance: return trendsViewModel.trendFinalBalanceIsApproximate
        // Ingresos y gastos del período, con la marca de su lado (lote B de hallazgos 2.3.1).
        case .income: return trendsViewModel.totalIncomeIsApproximate
        case .expense: return trendsViewModel.totalExpenseIsApproximate
        }
    }

    private var kpiIsLiveBalance: Bool {
        trendsViewModel.selectedMetric == .balance
            && trendsViewModel.focusedDate == nil
            && trendsViewModel.trendLiveAnchor != nil
    }

    private var currentKPIValue: Double {
        // When scrubbing the chart, show the hovered point value (use RAW points)
        if let focusedDate = trendsViewModel.focusedDate,
            let point = trendsViewModel.rawTrendPoints.first(where: {
                Calendar.current.isDate($0.date, inSameDayAs: focusedDate)
            })
        {
            return point.value
        }

        // Otherwise, show metric-specific KPI
        switch trendsViewModel.selectedMetric {
        case .balance:
            // El saldo de hoy a la tasa de hoy (`liveAnchor`) cuando el período llega a hoy, como el Panel
            // (`TrendDataProcessor.Result.finalBalance`); si no, el último punto de la curva. Con solo el último punto,
            // Tendencias decía S/ 80,429.50 mientras el Panel, Distribución y «Tus finanzas» decían S/ 75,945.25: la
            // cuenta en dólares salía a la tasa de cada día y no a la de hoy (auditoría UX 2.2 · lote 11 · B5).
            return trendsViewModel.trendLiveAnchor?.value ?? trendsViewModel.rawTrendPoints.last?.value ?? 0
        case .income:
            // Income: show TOTAL income for the period
            return trendsViewModel.totalIncome
        case .expense:
            // Expense: show TOTAL expense for the period
            return trendsViewModel.totalExpense
        }
    }

    private func mapMetricToTrendType(_ metric: TrendMetric) -> TrendType {
        switch metric {
        case .balance: return .balance
        case .income: return .income
        case .expense: return .expense
        }
    }

    // MARK: - Debounced Recalculation

    /// Debounces `calculateCashFlowData` + `calculatePeriodComparisonData` so rapid onChange
    /// bursts (filter changes, bulk transaction inserts) collapse into a single pass.
    /// Default 200ms for filter changes; use 300ms for `dataGeneration` (datos nuevos) to tolerate imports.
    private func scheduleTrendsRecalc(debounceMs: Int = 200) {
        recalcTask?.cancel()
        // El análisis con IA describe lo que había: con otro período, filtro,
        // métrica o datos vuelve el CTA (mismo contrato que `resetAIState`).
        trendsAI.reset()
        recalcTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(debounceMs)) } catch { return }
            guard !Task.isCancelled else { return }
            // La firma se toma ANTES de calcular: es lo que el cálculo lee.
            let key = cardsKey
            calculateCashFlowData()
            calculatePeriodComparisonData()
            calculateWeekdayData()
            // Con los movimientos aún sin cargar (la primera entrada los trae después), el esqueleto se queda: si no, se
            // veía un momento «sin flujo» antes de las cifras.
            if !cardsCalculated, !allTransactions.isEmpty { cardsCalculated = true }
            // Solo se recuerda un cálculo con datos: uno vacío dejaría las tarjetas sin esqueleto al volver.
            if cardsCalculated { trendsViewModel.trendsCardsMemory.remember(cardsSnapshot, for: key) }
            // Y otra vez al terminar: un «Generar» tocado durante el debounce se
            // llevó los totales viejos con la etiqueta del período nuevo.
            trendsAI.reset()
            trendsAIContextVersion &+= 1
        }
    }

    // MARK: - Lo calculado, entre cambios de chip (`StatisticsPageMemory`)

    /// Todo lo que las tarjetas leen para calcularse. Cada `onChange` que llama a `scheduleTrendsRecalc` tiene su campo
    /// aquí: lo que recalcula la página montada es lo que invalida lo guardado (lo fija `EstadisticasFluidezCableadoTests`).
    private var cardsKey: TrendsCardsKey {
        TrendsCardsKey(
            dataGeneration: dataGeneration,
            detailPeriod: trendsViewModel.detailPeriod,
            interval: trendsViewModel.panelDateInterval,
            customDateRange: sessionState.customDateRange,
            selectedAccounts: trendsViewModel.selectedAccounts,
            selectedCategories: trendsViewModel.selectedCategories,
            selectedSubcategories: trendsViewModel.selectedSubcategories,
            selectedTags: trendsViewModel.selectedTags,
            selectedNeeds: trendsViewModel.selectedNeeds,
            selectedCurrencies: trendsViewModel.selectedCurrencies,
            amountCondition: trendsViewModel.amountCondition,
            searchText: trendsViewModel.searchText,
            excludedFilterSets: sessionState.excludedFilterSets,
            selectedMetric: trendsViewModel.selectedMetric,
            comparisonMode: sessionState.comparisonMode,
            selectedTransactionNatures: sessionState.selectedTransactionNatures,
            currencyCode: defaultCurrencyCode,
            includeGroupTransactionsInStats: appPreferences.includeGroupTransactionsInStats,
            firstWeekday: userConfiguredCalendar().firstWeekday,
            cashFlowAccountGrouping: cashFlowAccountGrouping
        )
    }

    private var cardsSnapshot: TrendsCardsSnapshot {
        TrendsCardsSnapshot(
            hasAccountCards: hasAccountCards,
            cashFlowGroupingChoice: cashFlowGroupingChoice,
            cashFlowSummary: cashFlowSummary,
            cashFlowByAccount: cashFlowByAccount,
            cashFlowByCurrency: cashFlowByCurrency,
            previousCashFlowSummary: previousCashFlowSummary,
            previousCashFlowByAccount: previousCashFlowByAccount,
            previousCashFlowByCurrency: previousCashFlowByCurrency,
            currentPeriodPoints: currentPeriodPoints,
            previousPeriodPoints: previousPeriodPoints,
            comparisonYDomain: comparisonYDomain,
            currentPeriodTotal: currentPeriodTotal,
            previousPeriodTotal: previousPeriodTotal,
            weekdaySpending: weekdaySpending,
            firstRecordDate: firstRecordDate
        )
    }

    /// Enseña lo calculado la última vez si las entradas no cambiaron. `false` si no hay nada que valga: toca calcular.
    private func restoreCardsFromMemory() -> Bool {
        guard let saved = trendsViewModel.trendsCardsMemory.recall(cardsKey) else { return false }
        hasAccountCards = saved.hasAccountCards
        cashFlowGroupingChoice = saved.cashFlowGroupingChoice
        cashFlowSummary = saved.cashFlowSummary
        cashFlowByAccount = saved.cashFlowByAccount
        cashFlowByCurrency = saved.cashFlowByCurrency
        previousCashFlowSummary = saved.previousCashFlowSummary
        previousCashFlowByAccount = saved.previousCashFlowByAccount
        previousCashFlowByCurrency = saved.previousCashFlowByCurrency
        currentPeriodPoints = saved.currentPeriodPoints
        previousPeriodPoints = saved.previousPeriodPoints
        comparisonYDomain = saved.comparisonYDomain
        currentPeriodTotal = saved.currentPeriodTotal
        previousPeriodTotal = saved.previousPeriodTotal
        weekdaySpending = saved.weekdaySpending
        firstRecordDate = saved.firstRecordDate
        cardsCalculated = true
        return true
    }

    // MARK: - Weekday Spending Calculation

    /// Calcula el promedio de gasto por día de la semana respetando los filtros activos. Con la misma entrada que
    /// «Día de más gasto» de Resumen (`WeekdaySpendingCalculator.forStatistics`): las dos pantallas nombran el mismo día.
    private func calculateWeekdayData() {
        guard !allTransactions.isEmpty else {
            weekdaySpending = []
            firstRecordDate = nil
            return
        }
        let first = allTransactions.lazy.map(\.date).min()
        if first != firstRecordDate { firstRecordDate = first }

        // Proyección "mi parte" (neto) desde el set AMPLIO (con AMBAS hermanas del bridge).
        let adjustment = GroupBridgeStatsAdjustment.build(from: allTransactions, context: modelContext)

        let result = WeekdaySpendingCalculator.forStatistics(
            transactions: allTransactions,
            accounts: accounts,
            criteria: trendsViewModel.filterCriteria(withTagCatalog: tags),
            period: trendsViewModel.detailPeriod,
            interval: trendsViewModel.panelDateInterval,
            currencyCode: defaultCurrencyCode,
            adjustment: adjustment
        )
        if result != weekdaySpending { weekdaySpending = result }
    }

    // MARK: - Weekday Chart Section (title afuera + header interno con KPI estilo Panel-Small)

    /// La tarjeta del día espera sus cuatro semanas de historia (F1): `nil` si ya puede salir.
    private var weekdayWaiting: WeekdayDataSufficiency.Waiting? {
        WeekdayDataSufficiency.waiting(firstRecordDate: firstRecordDate, today: .now)
    }

    @ViewBuilder
    private var weekdayChartSection: some View {
        if weekdaySpending.contains(where: { $0.average > 0 }) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                // Title de sección FUERA del card (consistencia con Tendencias/Comparativa). «Gasto por día de la
                // semana»: lo que se ve (UX 2.2 · L11-11). Antes «Gasto promedio por día», sobre una cifra semanal.
                HStack(spacing: DS.Spacing.xs) {
                    Text(L10n.UXL11.weekdayTitle)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                }

                Group {
                    if let waiting = weekdayWaiting {
                        WeekdayWaitingCard(waiting: waiting)
                    } else {
                        weekdayCardBody
                    }
                }
                .panelCard()
            }
        }
    }

    @ViewBuilder
    private var weekdayCardBody: some View {
        // Gasto de una semana tipo = suma del promedio de cada día (mismo cálculo que el widget del Panel).
        let weeklyAverage = weekdaySpending.reduce(0) { $0 + $1.average }
        // Con menos de cuatro semanas en el período no hay «semana tipo»: la cifra es lo gastado en esos días (F2).
        let shortDays = WeekdayDataSufficiency.shortPeriodDays(weekdaySpending)
        let headline = shortDays == nil ? weeklyAverage : WeekdayDataSufficiency.periodTotal(weekdaySpending)
        // Lote L19 (YAL-67): la cifra lleva la marca de lo que pinta, la semana tipo o el total de los días cortos.
        let headlineIsApproximate = shortDays == nil
            ? weekdaySpending.weeklyAverageIsApproximate
            : WeekdayDataSufficiency.periodTotalIsApproximate(weekdaySpending)

        // UX 2.2 · L11-11 (variante 1, decisión de Jürgen del 2026-10-15): «En una semana gastas S/ 2,425» en vez de
        // «Promedio diario S/ 2,425 /semana»; barras con su importe en moneda y sin decimales, el día más caro en rosa,
        // y la frase que lo dice. Antes, a la derecha, «Lunes S/ 1,184.50» sin decir qué era.
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(spacing: DS.Spacing.xs) {
                    Text(shortDays.map { L10n.Finde23.weekdayShortCaption($0) } ?? L10n.UXL11.weekdayWeeklyCaption)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)

                    WidgetInfoButton(kind: .weekdayBar)
                }

                AmountText(
                    value: headline,
                    currencyCode: defaultCurrencyCode,
                    font: DS.Typography.title, secondaryFont: DS.Typography.headline,
                    isEstimate: headlineIsApproximate
                )
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("weekday_headline")

            WeekdayBarChart(
                data: weekdaySpending,
                currencyCode: defaultCurrencyCode,
                showYAxis: false,
                // Texto al máximo: siete importes no caben sobre siete barras y se pisaban. Solo lleva cifra el día más
                // caro, que es el que cuenta la frase de debajo; VoiceOver lee los siete.
                annotationTopCount: dynamicTypeSize.isAccessibilitySize ? 1 : nil,
                chartHeight: 140,
                annotationStyle: .wholeCurrency
            )
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            if let priciest = WeekdayDataSufficiency.priciest(weekdaySpending) {
                Label(priciestText(priciest), systemImage: "flame.fill")
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(Color.emphasisPinkText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("weekday_priciest_line")
            }
        }
    }

    /// La frase del día más caro, con cuántas veces salió ese día en el período (F2): «Los jueves son tu día más caro»
    /// solo con cuatro o más.
    private func priciestText(_ priciest: WeekdayDataSufficiency.Priciest) -> String {
        switch priciest {
        case .usual(let weekday):
            return L10n.UXL11.priciestWeekday(weekday)
        case .once(let weekday, let amount):
            return L10n.Finde23.priciestOnce(weekdayName(weekday), insightAmount(amount, defaultCurrencyCode))
        case .few(let weekday, let average, let days):
            return L10n.Finde23.priciestFew(weekdayName(weekday), insightAmount(average, defaultCurrencyCode), days)
        }
    }

    // MARK: - Cash Flow Data Calculation

    private func calculateCashFlowData() {
        let cards = AccountCardIndex(accounts: accounts)
        if cards.hasCards != hasAccountCards { hasAccountCards = cards.hasCards }
        // Skip if no transactions (likely during data wipe)
        guard !allTransactions.isEmpty else {
            cashFlowSummary = nil
            cashFlowByAccount = [:]
            cashFlowByCurrency = [:]
            return
        }

        let baseInterval = trendsViewModel.panelDateInterval
        // Antes que nada de lo que agrupa: el año, el mes o el día según cuánto tiempo cubren los datos del período.
        let grouping = StatisticsChartGranularityLogic.cashFlowGrouping(
            period: trendsViewModel.detailPeriod,
            dataSpanDays: StatisticsChartGranularityLogic.dataSpanDays(
                earliestDate: StatisticsChartGranularityLogic.earliestDate(
                    of: allTransactions.lazy.map(\.date), in: baseInterval),
                interval: baseInterval
            )
        )
        if grouping != cashFlowGroupingChoice { cashFlowGroupingChoice = grouping }

        // For All Time, calculate effective interval based on actual transactions
        let fetchedTransactions = allTransactions
        // Proyección "mi parte" (neto) desde el set AMPLIO (con AMBAS hermanas del bridge).
        let adjustment = GroupBridgeStatsAdjustment.build(from: fetchedTransactions, context: modelContext)
        let effectiveInterval: DateInterval
        if trendsViewModel.detailPeriod == .allTime {
            let dates = fetchedTransactions.map(\.date)
            if let firstDate = dates.min(), let lastDate = dates.max() {
                let calendar = Calendar.current
                let start = calendar.startOfDay(for: firstDate)
                let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: lastDate)) ?? lastDate
                effectiveInterval = DateInterval(start: start, end: end)
            } else {
                effectiveInterval = baseInterval
            }
        } else {
            effectiveInterval = baseInterval
        }
        let interval = effectiveInterval

        // Build filter criteria
        var criteria = FilterCriteria(
            selectedAccounts: trendsViewModel.selectedAccounts,
            selectedCategories: trendsViewModel.selectedCategories,
            selectedSubcategories: trendsViewModel.selectedSubcategories,
            selectedTags: trendsViewModel.selectedTags,
            selectedNeeds: trendsViewModel.selectedNeeds,
            selectedCurrencies: trendsViewModel.selectedCurrencies,
            excludedAccounts: trendsViewModel.excludedAccounts,
            excludedCategories: trendsViewModel.excludedCategories,
            excludedSubcategories: trendsViewModel.excludedSubcategories,
            excludedTags: trendsViewModel.excludedTags,
            excludedNeeds: trendsViewModel.excludedNeeds,
            excludedCurrencies: trendsViewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: trendsViewModel.amountCondition,
            searchText: trendsViewModel.searchText,
            dateInterval: interval
        )
        criteria.populateTagUUIDs(fromCatalog: tags)

        // Filter transactions (reuse fetchedTransactions from above)
        let filtered = FilterService.filterForTrends(
            transactions: fetchedTransactions,
            accounts: accounts,
            criteria: criteria
        )

        // 1. Calculate TOTAL cash flow data
        let newCashFlow = CashFlowCalculator.calculateCashFlow(
            transactions: filtered,
            interval: interval,
            grouping: cashFlowGrouping,
            currencyCode: defaultCurrencyCode,
            adjustment: adjustment
        )
        if newCashFlow != cashFlowSummary { cashFlowSummary = newCashFlow }

        // 2. Calculate cash flow BY ACCOUNT (single-pass grouping: O(n) instead of O(a×n))
        let byAccount = cashFlowByAccountSummaries(filtered, interval: interval, adjustment: adjustment, cards: cards)
        if byAccount != cashFlowByAccount { cashFlowByAccount = byAccount }

        // 3. Calculate cash flow BY CURRENCY (single-pass grouping: O(n) instead of O(c×n))
        let groupedByCurrency = Dictionary(grouping: filtered) { $0.currencyCode }
        var byCurrency: [String: CashFlowSummary] = [:]
        for (currencyCode, currencyTransactions) in groupedByCurrency {
            let summary = CashFlowCalculator.calculateCashFlow(
                transactions: currencyTransactions,
                interval: interval,
                grouping: cashFlowGrouping,
                currencyCode: currencyCode,
                adjustment: adjustment
            )
            byCurrency[currencyCode] = summary
        }
        if byCurrency != cashFlowByCurrency { cashFlowByCurrency = byCurrency }

        // 4. Calculate PREVIOUS period cash flow for variation chip
        calculatePreviousCashFlow(
            fetchedTransactions: fetchedTransactions,
            currentFiltered: filtered,
            currentInterval: interval
        )
    }

    /// El flujo de caja de cada cuenta (`AccountCardReportLogic.cashFlowByAccount`): con «Por tarjeta», cada tarjeta con
    /// varias divisas una vez, convertida a la divisa preferida.
    private func cashFlowByAccountSummaries(
        _ transactions: [TransactionItem],
        interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment,
        cards: AccountCardIndex
    ) -> [PersistentIdentifier: CashFlowSummary] {
        AccountCardReportLogic.cashFlowByAccount(
            transactions: transactions,
            accounts: accounts,
            cards: cards,
            grouping: cashFlowAccountGrouping,
            preferredCurrency: defaultCurrencyCode,
            id: \.persistentModelID
        ) { accountTransactions, currencyCode in
            CashFlowCalculator.calculateCashFlow(
                transactions: accountTransactions,
                interval: interval,
                grouping: cashFlowGrouping,
                currencyCode: currencyCode,
                adjustment: adjustment
            )
        }
    }

    /// Calculate previous period cash flow summary for VariationChip.
    /// El previo se recorta al día equivalente del actual (p20-15) — mismo
    /// helper que el Flujo de Efectivo del Panel.
    private func calculatePreviousCashFlow(
        fetchedTransactions: [TransactionItem],
        currentFiltered: [TransactionItem],
        currentInterval: DateInterval
    ) {
        // Skip for All Time period
        guard trendsViewModel.detailPeriod != .allTime else {
            previousCashFlowSummary = nil
            previousCashFlowByAccount = [:]
            previousCashFlowByCurrency = [:]
            return
        }

        // Proyección "mi parte" (neto) desde el set AMPLIO (con AMBAS hermanas del bridge).
        let adjustment = GroupBridgeStatsAdjustment.build(from: fetchedTransactions, context: modelContext)

        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: trendsViewModel.detailPeriod,
            mode: sessionState.comparisonMode,
            customRange: sessionState.customDateRange
        )

        // Build filter criteria for previous period (same filters as current period)
        var previousCriteria = FilterCriteria(
            selectedAccounts: trendsViewModel.selectedAccounts,
            selectedCategories: trendsViewModel.selectedCategories,
            selectedSubcategories: trendsViewModel.selectedSubcategories,
            selectedTags: trendsViewModel.selectedTags,
            selectedNeeds: trendsViewModel.selectedNeeds,
            selectedCurrencies: trendsViewModel.selectedCurrencies,
            excludedAccounts: trendsViewModel.excludedAccounts,
            excludedCategories: trendsViewModel.excludedCategories,
            excludedSubcategories: trendsViewModel.excludedSubcategories,
            excludedTags: trendsViewModel.excludedTags,
            excludedNeeds: trendsViewModel.excludedNeeds,
            excludedCurrencies: trendsViewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: trendsViewModel.amountCondition,
            searchText: trendsViewModel.searchText,
            dateInterval: previousInterval
        )
        previousCriteria.populateTagUUIDs(fromCatalog: tags)

        // Filter transactions for previous period
        let previousFilteredRaw = FilterService.filterForTrends(
            transactions: fetchedTransactions,
            accounts: accounts,
            criteria: previousCriteria
        )
        // Hasta el día equivalente a hoy, como Resumen y Distribución (decisión 29 de la revisión 2.3); entero si el
        // período ya cerró.
        let previousFiltered = DateAlignmentHelper.previousItemsUntilToday(
            previousFilteredRaw,
            currentInterval: currentInterval,
            previousInterval: previousInterval,
            period: trendsViewModel.detailPeriod,
            comparisonMode: sessionState.comparisonMode,
            asOf: .now
        ) { $0.date }

        // 1. Calculate TOTAL previous period cash flow
        previousCashFlowSummary = CashFlowCalculator.calculateCashFlow(
            transactions: previousFiltered,
            interval: previousInterval,
            grouping: cashFlowGrouping,
            currencyCode: defaultCurrencyCode,
            adjustment: adjustment
        )

        // 2. Calculate previous period cash flow BY ACCOUNT (single-pass grouping)
        previousCashFlowByAccount = cashFlowByAccountSummaries(
            previousFiltered, interval: previousInterval, adjustment: adjustment, cards: AccountCardIndex(accounts: accounts))

        // 3. Calculate previous period cash flow BY CURRENCY (single-pass grouping)
        let prevGroupedByCurrency = Dictionary(grouping: previousFiltered) { $0.currencyCode }
        var byCurrency: [String: CashFlowSummary] = [:]
        for (currencyCode, currencyTransactions) in prevGroupedByCurrency {
            let summary = CashFlowCalculator.calculateCashFlow(
                transactions: currencyTransactions,
                interval: previousInterval,
                grouping: cashFlowGrouping,
                currencyCode: currencyCode,
                adjustment: adjustment
            )
            byCurrency[currencyCode] = summary
        }
        previousCashFlowByCurrency = byCurrency
    }

    // MARK: - Period Comparison Data Calculation

    private func calculatePeriodComparisonData() {
        // Skip calculation for All Time period
        guard trendsViewModel.detailPeriod != .allTime else {
            currentPeriodPoints = []
            previousPeriodPoints = []
            comparisonYDomain = 0...1
            currentPeriodTotal = 0
            previousPeriodTotal = nil
            return
        }

        let currentInterval = trendsViewModel.panelDateInterval
        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: trendsViewModel.detailPeriod,
            mode: sessionState.comparisonMode,
            customRange: sessionState.customDateRange
        )

        // Las cuentas cuyos movimientos se ven (`Account.keepsHistory`, como StatisticsViewModel): incluidas y ocultas.
        // La curva de saldo deja fuera las archivadas en `TrendDataProcessor.fillBalanceBuckets`.
        let accountFilter = EntityFilter(
            included: trendsViewModel.selectedAccounts, excluded: trendsViewModel.excludedAccounts
        )
        let eligibleAccounts = accounts.filter { account in
            account.keepsHistory && accountFilter.matches(account.persistentModelID)
        }

        // For balance: we need ALL transactions (no date filter) to calculate running balance
        // For income/expense: we only need transactions in the period
        let isBalanceMetric = trendsViewModel.selectedMetric == .balance

        // Base criteria WITHOUT date interval (for balance) or WITH date interval (for income/expense)
        var baseCriteria = FilterCriteria(
            selectedAccounts: trendsViewModel.selectedAccounts,
            selectedCategories: trendsViewModel.selectedCategories,
            selectedSubcategories: trendsViewModel.selectedSubcategories,
            selectedTags: trendsViewModel.selectedTags,
            selectedNeeds: trendsViewModel.selectedNeeds,
            selectedCurrencies: trendsViewModel.selectedCurrencies,
            excludedAccounts: trendsViewModel.excludedAccounts,
            excludedCategories: trendsViewModel.excludedCategories,
            excludedSubcategories: trendsViewModel.excludedSubcategories,
            excludedTags: trendsViewModel.excludedTags,
            excludedNeeds: trendsViewModel.excludedNeeds,
            excludedCurrencies: trendsViewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: trendsViewModel.amountCondition,
            searchText: trendsViewModel.searchText,
            dateInterval: isBalanceMetric ? nil : currentInterval
        )
        baseCriteria.populateTagUUIDs(fromCatalog: tags)
        // El saldo solo sigue a las cuentas, como la curva de `StatisticsViewModel`.
        if isBalanceMetric { baseCriteria = BalanceCurveFilter.onlyAccounts(baseCriteria) }

        // For balance: filter by account but NOT by date, pass ALL transactions
        // For income/expense: filter by date too
        let filteredTransactions = FilterService.filterForTrends(
            transactions: allTransactions,
            accounts: accounts,
            criteria: baseCriteria
        )

        // Proyección "mi parte" (neto) desde el set AMPLIO (con AMBAS hermanas del bridge).
        // NO afecta al metric `.balance` (TrendDataProcessor solo ajusta income/expense).
        let adjustment = GroupBridgeStatsAdjustment.build(from: allTransactions, context: modelContext)

        // Override solo en current; previous siempre histórico.
        let trendType = mapMetricToTrendType(trendsViewModel.selectedMetric)
        let liveBalanceOverride = LiveBalanceCalculator.liveBalanceOverride(
            for: trendType,
            interval: currentInterval,
            accounts: eligibleAccounts,
            transactions: allTransactions,
            preferredCurrencyCode: defaultCurrencyCode
        )

        // Calculate current period data
        let currentResult = TrendDataProcessor.processTrendData(
            transactions: filteredTransactions,
            accounts: eligibleAccounts,
            metric: trendType,
            period: trendsViewModel.detailPeriod,
            grouping: .day,
            interval: currentInterval,
            currencyCode: defaultCurrencyCode,
            adjustment: adjustment,
            liveBalanceOverride: liveBalanceOverride
        )

        // For previous period with income/expense, we need separate filtering
        let previousFiltered: [TransactionItem]
        if isBalanceMetric {
            // Same transactions, processor will use different interval
            previousFiltered = filteredTransactions
        } else {
            // Filter for previous period date range
            var previousCriteria = FilterCriteria(
                selectedAccounts: trendsViewModel.selectedAccounts,
                selectedCategories: trendsViewModel.selectedCategories,
                selectedSubcategories: trendsViewModel.selectedSubcategories,
                selectedTags: trendsViewModel.selectedTags,
                selectedNeeds: trendsViewModel.selectedNeeds,
                selectedCurrencies: trendsViewModel.selectedCurrencies,
                excludedAccounts: trendsViewModel.excludedAccounts,
                excludedCategories: trendsViewModel.excludedCategories,
                excludedSubcategories: trendsViewModel.excludedSubcategories,
                excludedTags: trendsViewModel.excludedTags,
                excludedNeeds: trendsViewModel.excludedNeeds,
                excludedCurrencies: trendsViewModel.excludedCurrencies,
                transactionTypeFilter: .all,
                amountCondition: trendsViewModel.amountCondition,
                searchText: trendsViewModel.searchText,
                dateInterval: previousInterval
            )
            previousCriteria.populateTagUUIDs(fromCatalog: tags)
            previousFiltered = FilterService.filterForTrends(
                transactions: allTransactions,
                accounts: accounts,
                criteria: previousCriteria
            )
        }

        // Calculate previous period data — siempre histórico, sin override.
        let previousResult = TrendDataProcessor.processTrendData(
            transactions: previousFiltered,
            accounts: eligibleAccounts,
            metric: trendType,
            period: trendsViewModel.detailPeriod,
            grouping: .day,
            interval: previousInterval,
            currencyCode: defaultCurrencyCode,
            adjustment: adjustment
        )

        // Update state with equality guards
        if currentResult.points != currentPeriodPoints { currentPeriodPoints = currentResult.points }
        if previousResult.points != previousPeriodPoints { previousPeriodPoints = previousResult.points }

        // Calculate totals for VariationChip
        let newCurrentTotal = currentResult.points.last?.value ?? 0
        if newCurrentTotal != currentPeriodTotal { currentPeriodTotal = newCurrentTotal }
        // Total del período anterior ALINEADO al día equivalente del último día con
        // datos del actual (MTD-vs-MTD, p20-15): == último punto VISIBLE de la curva
        // anterior, no el fin del período anterior COMPLETO. Antes usaba
        // `previousResult.points.last` (fin de mes) → descuadre KPI-vs-curva.
        // Decisión 29 de la revisión 2.3: hasta el día equivalente a HOY, no al último día con datos.
        let newPreviousTotal = DateAlignmentHelper.alignedPreviousTotal(
            previousPoints: previousResult.points,
            currentPoints: currentResult.points,
            currentInterval: currentInterval,
            previousInterval: previousInterval,
            period: trendsViewModel.detailPeriod,
            comparisonMode: sessionState.comparisonMode,
            untilToday: .now
        )
        if newPreviousTotal != previousPeriodTotal { previousPeriodTotal = newPreviousTotal }

        // Calculate combined Y domain
        let allValues =
            currentResult.points.map { $0.value } + previousResult.points.map { $0.value }
        if let minValue = allValues.min(), let maxValue = allValues.max() {
            let padding = (maxValue - minValue) * 0.1
            comparisonYDomain = (minValue - padding)...(maxValue + padding)
        } else {
            comparisonYDomain = 0...1
        }
    }

}

/// Las entradas de las tarjetas de Tendencias (`TrendsTabView.cardsKey`).
struct TrendsCardsKey: Equatable {
    let dataGeneration: Int
    let detailPeriod: DetailPeriod
    /// El intervalo del período: cambia con el día aunque el período elegido sea el mismo.
    let interval: DateInterval
    let customDateRange: DateInterval?
    let selectedAccounts: Set<PersistentIdentifier>
    let selectedCategories: Set<PersistentIdentifier>
    let selectedSubcategories: Set<PersistentIdentifier>
    let selectedTags: Set<PersistentIdentifier>
    let selectedNeeds: Set<SubcategoryNeed>
    let selectedCurrencies: Set<CurrencyCode>
    let amountCondition: AmountFilterCondition
    let searchText: String
    let excludedFilterSets: SessionState.ExcludedFilterSets
    let selectedMetric: TrendMetric
    let comparisonMode: ComparisonMode
    let selectedTransactionNatures: Set<TransactionNature>
    let currencyCode: String
    let includeGroupTransactionsInStats: Bool
    let firstWeekday: Int
    let cashFlowAccountGrouping: AccountCardGrouping
}

/// Lo que las tarjetas de Tendencias pintan tras calcularse.
struct TrendsCardsSnapshot {
    let hasAccountCards: Bool
    let cashFlowGroupingChoice: TrendGrouping
    let cashFlowSummary: CashFlowSummary?
    let cashFlowByAccount: [PersistentIdentifier: CashFlowSummary]
    let cashFlowByCurrency: [String: CashFlowSummary]
    let previousCashFlowSummary: CashFlowSummary?
    let previousCashFlowByAccount: [PersistentIdentifier: CashFlowSummary]
    let previousCashFlowByCurrency: [String: CashFlowSummary]
    let currentPeriodPoints: [BarPoint]
    let previousPeriodPoints: [BarPoint]
    let comparisonYDomain: ClosedRange<Double>
    let currentPeriodTotal: Double
    let previousPeriodTotal: Double?
    let weekdaySpending: [WeekdaySpending]
    let firstRecordDate: Date?
}

/// El análisis con IA de Tendencias sale solo para Pro con la IA aceptada (encargo `estadisticas-ia-automatica`): al
/// abrir la página y tras cada recálculo. Lo guardado para lo que se ve sale en el acto; la decisión espera un momento
/// de calma, para que una ráfaga de cambios deje una sola. La petición va en una tarea propia: la del `.task` se cancela
/// con el siguiente recálculo, y cancelarla cortaría una llamada ya pagada.
private struct TrendsAIAutoTrigger: ViewModifier {
    let trendsAI: TrendsAIViewModel
    let version: Int
    let request: @MainActor () -> TrendsAIViewModel.AutoRequest?

    static let settleDelay: Duration = .milliseconds(1200)

    func body(content: Content) -> some View {
        content.task(id: version) { await decide() }
    }

    private func decide() async {
        if let initial = request() { trendsAI.restoreSaved(initial) }
        do { try await Task.sleep(for: Self.settleDelay) } catch { return }
        guard let current = request() else { return }
        Task { @MainActor in await trendsAI.autoRefresh(current) }
    }
}
