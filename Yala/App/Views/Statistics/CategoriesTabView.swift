//
//  CategoriesTabView.swift
//  Yala
//
//  Categories tab content with carousel for Categories and Subcategories pie charts.
//

import Charts
import SwiftData
import SwiftUI

/// Categories tab content view.
/// Displays category and subcategory spending breakdown with carousel and filters.
struct CategoriesTabView: View {

    // MARK: - Environment

    @Environment(\.modelContext) private var modelContext
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(SessionState.self) private var sessionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    /// Tocar un segmento pregunta «Ver solo / Ocultar» (propuesta A, 2026-10-25). Lo monta `DetailContainerView`.
    @Environment(\.askSegmentFilter) private var askSegmentFilter

    // MARK: - Data (passed from parent)

    let accounts: [Account]
    let categories: [Category]
    let allSubcategories: [Subcategory]
    let tags: [Tag]
    let allTransactions: [TransactionItem]
    /// Recargas del store hechas por el contenedor (`DetailContainerViewModel.dataGeneration`). Todo lo que esta
    /// pestaña precalcula cuelga de él para enterarse de un alta, un borrado o una edición en sitio.
    let dataGeneration: Int

    // MARK: - Scheduled Payments (for Sankey "Planificados" branch)

    /// Loaded internally — the parent view doesn't pass these.
    @Query private var storedScheduledPayments: [ScheduledPayment]
    /// Sin el pago que espera su borrado con «Deshacer» (`ScheduledPaymentPendingDeletion`): no cuenta en Distribución.
    private var scheduledPayments: [ScheduledPayment] { ScheduledPaymentPendingDeletion.shared.visible(storedScheduledPayments) }
    /// Tags catalog for `TagSpendingCalculator` to resolve UUIDs from CSV mirror.
    @Query private var allTags: [Tag]

    /// Compound signature that triggers Sankey recompute when any active SP changes
    /// (create / delete / amount edit / nextDueDate edit / kind change / activation toggle / skip toggle).
    private var scheduledPaymentsSignature: Int {
        var hasher = Hasher()
        for sp in scheduledPayments where sp.isActive {
            hasher.combine(sp.id)
            hasher.combine(sp.amount)
            hasher.combine(sp.nextDueDate.timeIntervalSince1970)
            hasher.combine(sp.paymentCategory)
            hasher.combine(sp.transactionType)
            hasher.combine(sp.skippedDatesRaw)
        }
        return hasher.finalize()
    }

    // MARK: - External Dependencies

    @Bindable var viewModel: StatisticsViewModel
    @Bindable var insightsViewModel: InsightsViewModel
    let defaultCurrencyCode: String
    /// Tocar un registro del detalle de una categoría: abre su hoja, la misma del chip Registros (lo monta el contenedor).
    var onOpenRecord: ((TransactionItem) -> Void)? = nil
    /// «Ver en Registros» del detalle de una categoría: el contenedor pasa al chip Registros.
    var onShowRecordsTab: (() -> Void)? = nil

    // MARK: - State

    @State private var categorySpending: [CategorySpendingSummary] = []
    /// La página ya tiene su primer cálculo; hasta entonces, esqueleto (G1 de la decisión 28).
    @State private var pageCalculated = false
    @State private var firstCalculationTask: Task<Void, Never>?
    @State private var subcategorySpending: [SubcategorySpendingSummary] = []
    @State private var tagSpending: [TagSpendingSummary] = []
    /// El gasto por comercio y por cuenta (EST-43).
    @State private var reparto = RepartoPorComercioYCuenta()
    /// «≈» del total de cada tarta, medido sobre las mismas transacciones (`PieTotalApproximateMark`, ticket
    /// `pie-header-total-unmarked`).
    @State private var categoryPieIsApproximate = false
    @State private var subcategoryPieIsApproximate = false
    @State private var tagPieIsApproximate = false
    @State private var needTrendPoints: [NeedTrendPoint] = []
    @State private var chartsCarouselPosition: String? = "category"
    @State private var listViewType: ListViewType = .categories
    @State private var isListExpanded: Bool = false
    @State private var isSubcategoriesAutomatic: Bool = false  // Track if switch was automatic
    @State private var showCustomPeriodPicker: Bool = false  // Custom period picker sheet
    @Namespace private var listSelectorNamespace

    // Period Comparison State (comparisonMode is in SessionState for sync across tabs)
    @State private var previousCategoryTotal: Double? = nil
    @State private var previousSubcategoryTotal: Double? = nil
    @State private var previousTagTotal: Double? = nil
    @State private var previousNeedTotal: Double? = nil
    @State private var previousNeedAmounts: [SubcategoryNeed: Double] = [:]

    /// La categoría abierta en su detalle (decisión 25 de la revisión 2.3, B1). Tocar una categoría ya no filtra.
    @State private var openCategoryDetail: CategoryDetailRoute?
    /// Lo que el detalle necesita del último cálculo. Una clase sin observar: escribirla no repinta; el detalle se
    /// repinta con `categorySpending`, que cambia en la misma pasada.
    @State private var detailSource = CategoryDetailSource()

    /// Local pool-node selection for Sankey filtering. Single-select (tap toggles).
    /// Not persisted in SessionState — lives only within the tab's render lifecycle.
    @State private var selectedSankeyPoolNodeIDs: Set<String> = []

    // Distribution Insight Card (F9b)
    @State private var showUpgradeSheet: Bool = false
    @State private var showInsightsConsentAlert: Bool = false

    // Content mode pill — separa tablas (Detalle) de visualizaciones (Gráficas). Arranca en Detalle: es la lectura útil
    // al llegar, y las gráficas son exploración (Jürgen, 2026-09-17).
    @State private var contentMode: DistributionContentMode = .details

    @ScaledMetric(relativeTo: .largeTitle) private var summaryVerticalPadding: CGFloat = 12

    /// Total agregado del período (cache de `categorySpending.reduce`).
    /// Se actualiza en `calculateData()` para evitar O(N) por render del hero.
    @State private var totalAmount: Double = 0

    /// Métrica Balance, derivada con la MISMA regla que el Panel
    /// (`PanelViewModel.enforceTrendLock`): sin chips de naturaleza y sin el modo
    /// "solo gastos".
    ///
    /// Se deriva aquí en vez de leer `viewModel.selectedMetric` porque esa
    /// propiedad la refresca `enforceMetricLock`, que corre dentro de
    /// `calculateTrendData` — detrás del debounce de 150 ms del contenedor. Leerla
    /// dejaría al hero un frame largo con la métrica anterior.
    private var isBalanceMode: Bool {
        guard !sessionState.isExpensesOnlyMode else { return false }
        // Con una dimensión del pie filtrada, el número dejaría de ser un saldo:
        // sería "el neto histórico de las transacciones de esta categoría", bajo una
        // etiqueta que dice "Este mes". `enforceMetricLock` del propio
        // `StatisticsViewModel` ya declara esa condición para decidir la métrica de
        // esta pantalla (`!hasCategoryFilters`), así que aquí se reusa en vez de
        // inventar otra. Con filtro dimensional el hero vuelve al flujo del período,
        // que es lo que el gráfico de debajo está enseñando.
        guard !viewModel.hasCategoryFilters else { return false }
        // Ningún chip, o los DOS. El Panel trata la selección mixta con
        // `else { return }` — conserva la métrica, que sin intervención del usuario
        // es su default `.balance` (`PanelViewModel.swift:633`, `:1173`). Y tiene
        // sentido: marcar ingresos Y gastos no filtra nada, igual que no marcar
        // ninguno. Sin esta rama el hero volvía al flujo justo ahí, que es el bug
        // que este cambio venía a cerrar. Los dos chips son alcanzables desde el
        // sheet de filtros, que hace `insert` sin limpiar el set.
        let natures = viewModel.selectedTransactionNatures
        return natures.isEmpty || natures.count == TransactionNature.allCases.count
    }

    /// Effective category ID for subcategory filtering (uses first selected category or derives parent from subcategory)
    private var effectiveCategoryID: PersistentIdentifier? {
        if let catID = viewModel.selectedCategories.first {
            return catID
        }
        // Derive parent category from selected subcategories
        if let subID = viewModel.selectedSubcategories.first,
           let subcategory = allSubcategories.first(where: { $0.persistentModelID == subID }) {
            return subcategory.category?.persistentModelID
        }
        return nil
    }

    /// Category IDs to use for visual dimming (includes derived parent from subcategory selection)
    private var effectiveCategoryIDsForDim: Set<PersistentIdentifier> {
        if !viewModel.selectedCategories.isEmpty {
            return viewModel.selectedCategories
        }
        if let catID = effectiveCategoryID {
            return [catID]
        }
        return []
    }

    // MARK: - List View Type

    enum ListViewType: String, CaseIterable, Identifiable {
        case categories
        case subcategories
        case merchants
        case accounts

        var id: String { rawValue }

        /// La lista que queda al cambiar los filtros. Con el bloqueo (ingresos, o una categoría filtrada) «Categorías» pasa a
        /// «Subcategorías», y al quitarlo vuelve solo si nadie eligió otra. Comercios y Cuentas no se bloquean nunca.
        static func conBloqueo(_ actual: Self, bloqueada: Bool, automatica: Bool) -> (Self, Bool) {
            switch actual {
            case .categories where bloqueada: (.subcategories, true)
            case .subcategories where !bloqueada && automatica: (.categories, false)
            default: (actual, automatica)
            }
        }

        var title: String {
            switch self {
            case .categories: return L10n.ListViewType.categories
            case .subcategories: return L10n.ListViewType.subcategories
            case .merchants: return L10n.ListViewType.merchants
            case .accounts: return L10n.ListViewType.accounts
            }
        }

        var listTitle: String {
            switch self {
            case .categories: return L10n.Statistics.topCategories
            case .subcategories: return L10n.Statistics.topSubcategories
            case .merchants: return L10n.Statistics.topMerchants
            case .accounts: return L10n.Statistics.topAccounts
            }
        }

        var iconName: String {
            switch self {
            case .categories: return "square.grid.2x2.fill"
            case .subcategories: return "list.bullet.indent"
            case .merchants: return "storefront.fill"
            case .accounts: return "creditcard.fill"
            }
        }
    }

    // MARK: - Body

    /// Check if income-only filter is active (need carousel not applicable)
    private var isIncomeMode: Bool {
        viewModel.selectedTransactionNatures == [.income]
    }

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
        scrollBody
            .navigationDestination(item: $openCategoryDetail) { route in categoryDetailDestination(route) }
            .sheet(isPresented: $showUpgradeSheet) {
                UpgradePromptSheet(feature: .smartInsightsAI, context: .proFeature)
            }
            .insightsConsentAlert(isPresented: $showInsightsConsentAlert) {
                Task { await insightsViewModel.triggerAIGeneration() }
            }
    }

    @ViewBuilder
    private var scrollBody: some View {
        scrollLifecycle(scrollView)
    }

    private var scrollView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            scrollContent
        }
        .scrollViewGlassEdges()
        // Los widgets de subcategorías abren Distribución con las subcategorías a la vista (UX 2.2 · L15-3).
        .modifier(StatisticsFocusHandler(focus: .subcategories) { showSubcategoriesFromLink() })
    }

    /// La gráfica y la lista pasan a subcategorías, como si la persona las hubiera elegido. El enlace promete la gráfica,
    /// así que pasa a Gráficas aunque Distribución arranque en Detalle.
    private func showSubcategoriesFromLink() {
        contentMode = .charts
        chartsCarouselPosition = "subcategory"
        setListViewManually(.subcategories)
    }

    /// Cadena de observers partida del `ScrollView` para que el type-checker
    /// resuelva cada tramo por separado (mismo molde que `ContentView.body`).
    private func scrollLifecycle(_ content: some View) -> some View {
        content
            // G1 de la decisión 28: el primer cálculo ya no va en el `onAppear`. Montándose debajo (`StagedTabPages`), el
            // chip no cambiaba hasta terminarlo; ahora la página se enseña en el acto con el esqueleto y las cifras
            // llegan una vuelta después.
            .onAppear { scheduleFirstCalculation() }
            .onDisappear { firstCalculationTask?.cancel() }
            .onChange(of: viewModel.sankeyInputKey) { recomputeSankey() }
            // Datos nuevos: cualquier mutador (alta, borrado, edición del importe, sync) acaba en una recarga del
            // contenedor, detrás de su debounce, y esa recarga avanza `dataGeneration`. Antes se miraba
            // `allTransactions.count`, que no ve una edición en sitio y solo recalculaba el Sankey: el hero (saldo y
            // flujo) seguía con el número viejo hasta tocar un filtro. Sustituye a aquel observador, no se suma: el
            // array solo cambia dentro de esa recarga, así que el contador cubre todo lo que cubría `.count`.
            .onChange(of: dataGeneration) { recalculateAfterDataReload() }
            .onChange(of: scheduledPaymentsSignature) { recomputeSankey() }
            // Filtros del VM que disparan recálculo, extraídos a un ViewModifier para no exceder el
            // presupuesto del type-checker de Swift (cadena larga de .onChange en este body).
            .modifier(CategoriesFilterRecalcObservers(viewModel: viewModel, onRecalc: { calculateData() }))
            .onChange(of: viewModel.selectedNeeds) { calculateData() }
            .onChange(of: allSubcategories) { calculateData() }
            .onChange(of: sessionState.customDateRange) { calculateData() }
            // `isBalanceMode` cuelga de este flag, así que sin este observer el hero
            // podía quedarse con un saldo rancio (o sin calcular) al apagar "solo
            // gastos" desde el sheet de Ajustes, que se presenta ENCIMA de esta
            // pestaña y la deja montada. El `didSet` de SessionState limpia
            // `selectedTransactionNatures` y suele salvarlo de rebote, pero no
            // cuando ya estaba vacío — que es justo el arranque de un usuario
            // "solo gastos". La regla de `swiftui-ds.md` pide que todo camino de
            // mutación llegue al recálculo, no que llegue de rebote.
            .onChange(of: sessionState.isExpensesOnlyMode) { calculateData() }
            .onChange(of: sessionState.comparisonMode) {
                // Recalcula el período actual para pasar las fuentes al recorte WTD/MTD.
                // El call site anterior (`calculatePreviousPeriodTotals()` sin args) quedó
                // inválido al exigir currentCategory/Tag/NeedSource y, dentro de este
                // ViewBuilder, el type-checker expiraba en vez de reportar el mismatch.
                calculateData()
            }
            .onChange(of: sessionState.selectedTransactionNatures) {
                viewModel.selectedTransactionNatures = sessionState.selectedTransactionNatures
                enforceListViewLock()
                chartsCarouselPosition = isIncomeMode ? "subcategory" : "category"
                calculateData()
            }
            .sheet(isPresented: $showCustomPeriodPicker) {
                CustomPeriodPickerSheet(
                    minDate: transactionDateRange.start,
                    maxDate: transactionDateRange.end,
                    currentRange: sessionState.customDateRange
                )
            }
    }

    /// Extraído de `scrollBody` para que el type-checker resuelva el árbol del
    /// `ScrollView` aparte de la cadena de modifiers. Con el VStack + `if`/`switch`
    /// inline, CI (Xcode 26.6) moría en `CategoriesTabView.swift:166` con
    /// «unable to type-check this expression in reasonable time».
    @ViewBuilder
    private var scrollContent: some View {
        VStack(spacing: DS.Spacing.md) {
            StatsGuideSlot()
            if pageCalculated {
                heroSummary
                filterBarPanel

                if hasNoData {
                    YalaEmptyState(
                        icon: "chart.pie",
                        title: expensesOnlyAwareEmptyTitle(L10n.Empty.noData)
                    )
                    .padding(.top, DS.Spacing.xxxxl)
                } else {
                    populatedScrollContent
                }
            } else {
                // El saldo de la cabecera también sale de este cálculo: hasta tenerlo, esqueleto en su sitio.
                StatisticsCardsSkeleton()
            }
        }
        .padding(.top, DS.Spacing.sm)
        // Ventana ancha: el contenido a 700 pt, centrado (decisión 7 de la revisión 2.3). En el iPhone no cambia nada.
        .readableColumn()
    }

    @ViewBuilder
    private var populatedScrollContent: some View {
        LazyVStack(spacing: DS.Spacing.xl) {
            contentModePill

            switch contentMode {
            case .charts:
                chartsSection
                sankeyWidget
                // Need bars no aplican en income mode (need classification es expense-only)
                if !isIncomeMode {
                    needsLargeSection
                }
            case .details:
                categoriesListSection
                if !isIncomeMode {
                    needsCompactSection
                }
            }

            distributionInsightCard
        }
        // El «+» flota encima en las cuatro pestañas de Estadísticas: al final del scroll, la última tarjeta sube
        // por encima de él (mismo margen que `RecordsTabView`).
        .padding(.bottom, DS.Button.compactFabClearance)
    }

    /// Date range of all transactions (for custom period picker limits)
    private var transactionDateRange: (start: Date, end: Date) {
        let sortedDates = allTransactions.map(\.date).sorted()
        let start = sortedDates.first ?? Date.now
        let end = sortedDates.last ?? Date.now
        return (start, end)
    }

    // MARK: - Hero Summary (el compartido de Estadísticas: `StatsHeroView`)
    //
    // Uno solo para todas las subvistas de Distribución —el carrusel categoría / subcategoría / etiquetas y el modo
    // Gráficas / Detalle—: va encima de las dos ramas de `populatedScrollContent`, y ninguna lo sustituye ni lo oculta.
    // Desde el 20-nov-2026 es el mismo que el de las otras pestañas (Jürgen: «igualarlo al resto, con sus flechas de
    // ingresos y gastos y todo»): «Tu dinero hoy» y debajo ingresos y gastos del período, los del resumen de Resumen.

    private var heroSummary: some View {
        // Fuera de `isBalanceMode` (filtro de categoría, «Solo gastos», un chip) la cifra es la suma de la tarta.
        let hasRecords = totalAmount != 0
        let summary = insightsViewModel.insightData?.periodSummary
        let caption = StatsHeroCaptionLogic.distribution(
            isBalanceMode: isBalanceMode,
            natures: viewModel.selectedTransactionNatures
        )
        return StatsHeroView(
            caption: caption,
            // La suma de las tajadas (`TopSpendingCategoriesCalculator`), que no acumula calidad de conversión
            // (`fx-category-totals-unmarked`). Cuando es el MISMO importe que la flecha de su lado, lleva su marca: si no,
            // la misma cifra salía con «≈» en la flecha y sin él arriba (revisor del 20-nov-2026).
            sideFigure: hasRecords
                ? StatsMoneyTodayLogic.Figure(
                    value: totalAmount,
                    isApproximate: StatsMoneyTodayLogic.sideMark(
                        caption: caption, shown: totalAmount, flow: summary.map { StatsHeroFlow($0) }))
                : nil,
            flow: summary.map { StatsHeroFlow($0) },
            // En «Solo gastos», la variación sale del mismo total anterior que enseña la tarjeta de la tarta.
            expensesOnlyVariation: sessionState.isExpensesOnlyMode && hasRecords
                ? .some(previousCategoryTotal.flatMap {
                    PreviousPeriodHelper.calculateVariation(currentAmount: totalAmount, previousAmount: $0)
                })
                : nil,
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
            viewModel: viewModel,
            accounts: accounts,
            categories: categories,
            allSubcategories: allSubcategories,
            tags: tags,
            animationValue: viewModel.detailPeriod,
            panelStyle: true,
            inlinePeriodSelector: false
        )
    }

    // MARK: - Empty Gating

    /// Empty tab cuando no hay data en ninguna sub-sección.
    private var hasNoData: Bool {
        categorySpending.isEmpty
            && subcategorySpending.isEmpty
            && tagSpending.isEmpty
            && !viewModel.sankeyData.hasFlow
            && needTrendPoints.allSatisfy { point in SubcategoryNeed.allCases.allSatisfy { point.amount(for: $0) == 0 } }
    }

    // MARK: - Analysis Header Section

    /// Header con title dinámico (gasto/ingreso según FilterControlBar global) +
    /// M/A selector. El (?) educativo vive dentro de cada pie via `headerInfoButton`.
    private var analysisHeaderSection: some View {
        // Con qué se compara, en una frase bajo el título (UX 2.2 · L11-4).
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Text(isIncomeMode ? L10n.Statistics.incomeAnalysis : L10n.Statistics.spendingAnalysis)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if showComparisonSelector {
                // Hasta hoy, como Resumen y Tendencias (decisión 29 de la revisión 2.3): sin `dataEnd`.
                ComparisonModeSelector(
                    period: viewModel.detailPeriod,
                    customRange: sessionState.customDateRange
                )
                // El mismo selector que Resumen y Tendencias, donde se quedaba con el chip o la frase viejos al elegir
                // (medido en XCUITest): atado al modo, se rehace con cada cambio. Causa sin aislar.
                .id(sessionState.comparisonMode)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Determines if comparison selector should be visible (only when appPreferences.showVariations is ON)
    private var showComparisonSelector: Bool {
        appPreferences.showVariations && PreviousPeriodHelper.isSelectorVisible(for: viewModel.detailPeriod)
    }

    // MARK: - Content Mode Pill (Gráficas / Detalle)

    private var contentModePill: some View {
        GenericSegmentedPill(
            options: DistributionContentMode.allCases,
            selection: $contentMode,
            labelProvider: { $0.label },
            selectedFillColorProvider: { _ in theme.accent }
        )
        // En el contenedor: los dos segmentos lo heredan, en el orden de `DistributionContentMode` (Detalle,
        // Gráficas). Lo usa `StatisticsHeroLikePanelUITests` para cambiar de modo sin depender del texto.
        .accessibilityIdentifier("distribution_content_mode")
    }

    // MARK: - Charts Section (analysisHeader + chartsCarousel)

    /// La sección Charts agrupa los 3 pies (carousel). El analysisHeaderSection
    /// arriba sirve de título — "Análisis del gasto/ingreso" + InfoHint + M/A
    /// selector que controla la comparativa de período mostrada en los pies.
    @ViewBuilder
    private var chartsSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            analysisHeaderSection
            chartsCarousel
        }
    }

    /// Number of pages in carousel (siempre 3 pages iPhone; iPad muestra cat+sub en 2-col)
    private var carouselPageCount: Int {
        let isWide = DS.Adaptive.isWideScreen(sizeClass)
        // En iPad: 2 pages (cat+sub side-by-side, luego tag con needs row).
        // En iPhone: 3 pages (cat, sub, tag).
        return isWide ? 2 : 3
    }

    @ViewBuilder
    private var chartsCarousel: some View {
        let isWide = DS.Adaptive.isWideScreen(sizeClass)

        VStack(spacing: DS.Spacing.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: DS.Spacing.md) {
                    // Cada página es un contenedor de accesibilidad con su id: puesto a pelo, el id de la página pisaba el de
                    // todo lo de dentro y el «?» de la torta salía como `distribution_page_*`, no como `widget_info_*`.
                    categoryChartCard
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("distribution_page_category")
                        .containerRelativeFrame(.horizontal, count: isWide ? 2 : 1, spacing: isWide ? DS.Spacing.md : 0)
                        .id("category")

                    subcategoryChartCard
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("distribution_page_subcategory")
                        .containerRelativeFrame(.horizontal, count: isWide ? 2 : 1, spacing: isWide ? DS.Spacing.md : 0)
                        .id("subcategory")

                    // Tags Chart - on iPad, tags moves next to need (needsLargeSection HStack)
                    if !isWide {
                        tagChartCard
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("distribution_page_tags")
                            .containerRelativeFrame(.horizontal)
                            .id("tags")
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $chartsCarouselPosition)
            .frame(height: 340)
            // iPhone Duo cerrado: lo que asoma de la página siguiente se funde contra la barra vertical, solo en el margen.
            .fadesTowardVerticalBar(fadeWidth: DS.Spacing.lg)

            // Page indicator capsule (TX-11) — hide on iPad (multiple charts already visible)
            if !isWide {
                HStack(spacing: DS.Spacing.xs) {
                    ForEach(0..<carouselPageCount, id: \.self) { page in
                        let pageId = carouselPageIds[page]
                        let isActive = chartsCarouselPosition == pageId
                        Capsule()
                            .fill(isActive ? theme.primaryText.opacity(0.6) : theme.secondaryText.opacity(0.25))
                            .frame(width: isActive ? 18 : 6, height: 3)
                            .contentShape(Rectangle().inset(by: -8))
                            .onTapGesture {
                                DS.Haptic.selection()
                                chartsCarouselPosition = pageId
                            }
                            .accessibilityLabel(L10n.Accessibility.pageIndicator(page + 1, carouselPageCount))
                    }
                }
                // La cápsula de la página a la vista se estira y la anterior encoge (card C2), también al deslizar.
                .dsAnimation(DS.Animation.selection, value: chartsCarouselPosition, reduceMotion: reduceMotion)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    /// IDs for carousel pages. iPad muestra cat+sub side-by-side (page 1) y tag en
    /// la HStack del needsLargeSection. iPhone tiene 3 pages independientes.
    private var carouselPageIds: [String] {
        let isWide = DS.Adaptive.isWideScreen(sizeClass)
        if isWide {
            return ["category", "subcategory"]
        }
        return ["category", "subcategory", "tags"]
    }

    // MARK: - Category Chart Card

    private var categoryChartCard: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.none) {
            if categorySpending.isEmpty {
                emptyState(
                    icon: "chart.pie",
                    title: L10n.Statistics.noCategoryData,
                    subtitle: L10n.Statistics.noExpensesInPeriod
                )
                .frame(height: 320)
            } else {
                CategoriesPieWidget(
                    categories: categorySpending,
                    currencyCode: defaultCurrencyCode,
                    selectedCategoryIDs: effectiveCategoryIDsForDim,
                    onSelectCategory: { categoryID in
                        openCategory(categoryID)
                    },
                    size: .large,
                    headerInfoButton: AnyView(WidgetInfoButton(kind: .categoriesPie)),
                    period: viewModel.detailPeriod,
                    customRange: sessionState.customDateRange,
                    previousTotalAmount: previousCategoryTotal,
                    comparisonMode: sessionState.comparisonMode,
                    showVariationHeader: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                    totalIsApproximate: categoryPieIsApproximate
                )
            }
        }
    }

    // MARK: - Subcategory Chart Card

    private var subcategoryChartCard: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.none) {
            if subcategorySpending.isEmpty {
                emptyState(
                    icon: "chart.pie",
                    title: L10n.Statistics.noSubcategoryData,
                    subtitle: L10n.Statistics.noExpensesInPeriod
                )
                .frame(height: 320)
            } else {
                SubcategoriesPieWidget(
                    subcategories: subcategorySpending,
                    currencyCode: defaultCurrencyCode,
                    selectedCategoryID: effectiveCategoryID,
                    selectedSubcategoryIDs: viewModel.selectedSubcategories,
                    onSelectSubcategory: { subcategoryID in
                        askAboutSubcategory(subcategoryID)
                    },
                    size: .large,
                    headerInfoButton: AnyView(WidgetInfoButton(kind: .subcategoriesPie)),
                    period: viewModel.detailPeriod,
                    customRange: sessionState.customDateRange,
                    previousTotalAmount: previousSubcategoryTotal,
                    comparisonMode: sessionState.comparisonMode,
                    showVariationHeader: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                    totalIsApproximate: subcategoryPieIsApproximate
                )
            }
        }
    }

    // MARK: - Tag Chart Card

    private var tagChartCard: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.none) {
            if tagSpending.isEmpty {
                emptyState(
                    icon: "tag",
                    // Lo que falta es movimiento etiquetado en el período, no etiquetas (lote 07 de 2.3).
                    title: L10n.Stats.Distribution.emptyNoTagMovementsTitle,
                    subtitle: L10n.Statistics.noDataToShow
                )
                .frame(height: 320)
            } else {
                TagsPieWidget(
                    tags: tagSpending,
                    currencyCode: defaultCurrencyCode,
                    selectedTagIDs: viewModel.selectedTags,
                    onSelectTag: { tagID in
                        askAboutTag(tagID)
                    },
                    size: .large,
                    headerInfoButton: AnyView(WidgetInfoButton(kind: .tagsPie)),
                    period: viewModel.detailPeriod,
                    customRange: sessionState.customDateRange,
                    previousTotalAmount: previousTagTotal,
                    comparisonMode: sessionState.comparisonMode,
                    showVariationHeader: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                    totalIsApproximate: tagPieIsApproximate
                )
            }
        }
    }

    // MARK: - Needs Sections (split en Gráficas/Detalle, sin carrusel)

    @ViewBuilder
    private var sankeyWidget: some View {
        if viewModel.sankeyData.hasFlow {
            @Bindable var prefs = appPreferences
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                // Title fuera del card + label mode toggle a la derecha (patrón Trends cashFlowWidget)
                HStack {
                    Text(L10n.Statistics.Sankey.title)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                    Spacer()
                    SankeyLabelModeToggle(mode: $prefs.sankeyLabelMode, currencyCode: defaultCurrencyCode)
                }
                sankeyCardBody.panelCard()
            }
        }
    }

    @ViewBuilder
    private var sankeyCardBody: some View {
        @Bindable var prefs = appPreferences
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                HStack(spacing: DS.Spacing.xs) {
                    Text(L10n.Stats.Sankey.subtitle)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thPrimaryText)

                    WidgetInfoButton(kind: .sankey)
                }
                AmountText(
                    value: viewModel.sankeyData.totalExpense,
                    currencyCode: defaultCurrencyCode,
                    font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                    isEstimate: viewModel.sankeyData.totalExpenseIsApproximate
                )
            }

            SankeyChartView(
                data: viewModel.sankeyData,
                currencyCode: defaultCurrencyCode,
                labelMode: $prefs.sankeyLabelMode,
                selectedCategoryIDs: viewModel.selectedCategories,
                selectedSubcategoryIDs: viewModel.selectedSubcategories,
                selectedPoolNodeIDs: selectedSankeyPoolNodeIDs,
                onTapCategory: { catID in
                    openCategory(catID)
                },
                onTapSubcategory: { subID in
                    askAboutSubcategory(subID)
                },
                onTapPoolNode: { nodeID in
                    toggleSankeyPoolNode(nodeID)
                }
            )
            // El nodo elegido se resalta y los demás se atenúan animados (card C2). Implícita: en una pestaña un
            // `withAnimation` no anima.
            .dsAnimation(DS.Animation.selection, value: selectedSankeyPoolNodeIDs, reduceMotion: reduceMotion)

            if viewModel.shouldShowPlannedHint && viewModel.sankeyData.hasPlannedBranch {
                Text(L10n.Statistics.Sankey.plannedHint)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// El primer cálculo de la página, una vuelta después de aparecer (G1 de la decisión 28).
    private func scheduleFirstCalculation() {
        firstCalculationTask?.cancel()
        // Volver a Distribución con lo mismo de antes (datos, período, filtros) enseña lo ya calculado sin repetirlo
        // (`StatisticsPageMemory`, encargo de fluidez del 24-nov-2026). El Sankey vive en el ViewModel y sobrevive al
        // desmontaje: solo se recalcula si cambió lo que lee.
        let restored = restoreDistributionFromMemory()
        let sankeyIsCurrent = viewModel.sankeyComputedFor == sankeyKey
        guard !(restored && sankeyIsCurrent) else { return }
        firstCalculationTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
            guard !Task.isCancelled else { return }
            if !restored { calculateData() }
            if !sankeyIsCurrent { recomputeSankey() }
            if !pageCalculated { pageCalculated = true }
        }
    }

    private func recomputeSankey() {
        // La firma se toma ANTES de calcular: es lo que el cálculo lee.
        let key = sankeyKey
        defer { viewModel.sankeyComputedFor = key }
        viewModel.calculateSankeyData(
            allTransactions: allTransactions,
            accounts: accounts,
            scheduledPayments: scheduledPayments,
            allTags: allTags,
            defaultCurrencyCode: defaultCurrencyCode,
            adjustment: GroupBridgeStatsAdjustment.build(from: allTransactions, context: modelContext)
        )
    }

    // MARK: - Tocar un segmento: «Ver solo» / «Ocultar» (propuesta A, 2026-10-25)

    // Tartas, lista de Detalle, Sankey y necesidades preguntan qué hacer con lo tocado. «Ver solo» hace lo que hacía el
    // toque de antes; «Ocultar» y «Quitar el filtro» van a `SessionState`. Sin host (una vista previa), ver solo.

    private func askAboutSegment(
        _ target: SegmentFilterTarget,
        name: String,
        amount: Double?,
        hide: (() -> Void)? = nil,
        showOnly: @escaping () -> Void
    ) {
        let choice = SegmentFilterChoice(
            target: target,
            name: name,
            amountText: amount.map { appPreferences.currency($0, currencyCode: defaultCurrencyCode) },
            membership: sessionState.membership(of: target),
            showOnly: showOnly,
            hide: hide
        )
        if let askSegmentFilter {
            askSegmentFilter(choice)
        } else {
            // En seco: es un filtro y reemplaza la página (card oxyr).
            showOnly()
        }
    }

    // MARK: - Tocar una categoría: abre su detalle (decisión 25 de la revisión 2.3, B1)

    /// Abre el detalle de la categoría. No escribe ningún filtro: «atrás» deja Distribución como estaba. «Sin
    /// categoría» no llega aquí (no tiene id).
    private func openCategory(_ categoryID: PersistentIdentifier) {
        guard categorySpending.contains(where: { $0.id == categoryID }) else { return }
        openCategoryDetail = CategoryDetailRoute(categoryID: categoryID)
    }

    @ViewBuilder
    private func categoryDetailDestination(_ route: CategoryDetailRoute) -> some View {
        if let summary = categorySpending.first(where: { $0.id == route.categoryID }),
           let detail = StatisticsCategoryDetailLogic.build(
               summary: summary,
               current: detailSource.current,
               previous: detailSource.previous,
               interval: detailSource.interval ?? viewModel.panelDateInterval,
               previousInterval: detailSource.previousInterval,
               currencyCode: defaultCurrencyCode,
               natures: detailSource.natures,
               adjustment: detailSource.adjustment
           ) {
            StatisticsCategoryDetailView(
                detail: detail,
                currencyCode: defaultCurrencyCode,
                amountTitle: categoryDetailAmountTitle,
                period: viewModel.detailPeriod,
                customRange: sessionState.customDateRange,
                comparisonMode: sessionState.comparisonMode,
                showsVariation: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                onSeeInRecords: { seeCategoryInRecords(route.categoryID) },
                onOpenRecord: { record in onOpenRecord?(record) }
            )
        } else {
            // La categoría ya no tiene movimientos con lo que se ve (un borrado, otro período): nada que enseñar.
            YalaEmptyState(icon: "chart.pie", title: L10n.Statistics.noDataToShow)
                .yalaScreenBackground()
        }
    }

    /// Qué es la cifra del detalle, según la naturaleza elegida en Distribución.
    private var categoryDetailAmountTitle: String {
        switch viewModel.selectedTransactionNatures {
        case [.income]: return L10n.TrendType.income
        case [], [.expense]: return L10n.Panel.spent
        default: return L10n.Widget.total
        }
    }

    /// «Ver en Registros»: el único gesto del detalle que filtra, y lo dice. Ve solo esa categoría y pasa al chip
    /// Registros, con el mismo período.
    private func seeCategoryInRecords(_ categoryID: PersistentIdentifier) {
        viewModel.selectedCategories = [categoryID]
        // Ver solo una categoría deja de lado las subcategorías que se veían solas; las ocultas siguen ocultas.
        viewModel.selectedSubcategories.removeAll()
        openCategoryDetail = nil
        onShowRecordsTab?()
    }

    private func askAboutSubcategory(_ subcategoryID: PersistentIdentifier) {
        let summary = subcategorySpending.first { $0.persistentID == subcategoryID }
        let name = summary?.subcategoryName
            ?? allSubcategories.first { $0.persistentModelID == subcategoryID }?.name ?? ""
        askAboutSegment(.subcategory(subcategoryID), name: name, amount: summary?.amount) {
            viewModel.selectedSubcategories = [subcategoryID]
            // La subcategoría es más concreta que la categoría que se veía sola.
            viewModel.selectedCategories.removeAll()
        }
    }

    private func askAboutTag(_ tagID: PersistentIdentifier) {
        let summary = tagSpending.first { $0.id == tagID }
        let name = summary?.tag.name ?? tags.first { $0.persistentModelID == tagID }?.name ?? ""
        askAboutSegment(.tag(tagID), name: name, amount: summary?.amount) {
            viewModel.selectedTags = [tagID]
        }
    }

    private func askAboutNeed(_ need: SubcategoryNeed) {
        let amount = NeedTrendHelper.netAmount(of: need, in: needTrendPoints)
        askAboutSegment(.need(need), name: need.displayName, amount: amount) {
            viewModel.selectedNeeds = [need]
        }
    }

    private func toggleSankeyPoolNode(_ nodeID: String) {
        if selectedSankeyPoolNodeIDs.contains(nodeID) {
            selectedSankeyPoolNodeIDs.remove(nodeID)
        } else {
            selectedSankeyPoolNodeIDs = [nodeID]
        }
    }

    /// Título "Necesidades" fuera del card (patrón consistente entre Large/Compact).
    private var needsHeader: some View {
        HStack {
            Text(L10n.WidgetType.expensesByNeed)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
            Spacer()
        }
    }

    /// Sección "Necesidades" en pestaña Gráficas — versión large con barras.
    /// iPad: tags pie + needLarge side-by-side (tag no entra al carousel iPad).
    /// iPhone: solo needLarge (tag vive en carousel iPhone).
    @ViewBuilder
    private var needsLargeSection: some View {
        let isWide = DS.Adaptive.isWideScreen(sizeClass)
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            needsHeader

            if isWide {
                HStack(alignment: .top, spacing: DS.Spacing.lg) {
                    tagChartCard
                        .frame(maxWidth: .infinity)
                    needWidgetLarge
                        .frame(maxWidth: .infinity)
                }
            } else {
                needWidgetLarge
            }
        }
    }

    /// Sección "Necesidades" en pestaña Detalle — versión compact con barras
    /// listadas. Complementa la lista de categorías arriba.
    private var needsCompactSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            needsHeader
            needWidgetCompact
        }
    }

    private var needWidgetLarge: some View {
        NeedTrendWidget(
            trendPoints: needTrendPoints,
            // El conjunto entero: con dos necesidades filtradas, las dos (card 2y7e).
            selectedNeeds: viewModel.selectedNeeds,
            currencyCode: defaultCurrencyCode,
            size: .large,
            grouping: needGrouping,
            interval: viewModel.panelDateInterval,
            onSelectNeed: { need in
                askAboutNeed(need)
            },
            onShowDetail: nil,
            period: viewModel.detailPeriod,
            previousTotalAmount: previousNeedTotal,
            previousAmountByNeed: previousNeedAmounts,
            showVariationHeader: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
            comparisonMode: sessionState.comparisonMode,
            isIncomeMode: viewModel.selectedTransactionNatures == [.income],
            headerInfoButton: AnyView(WidgetInfoButton(kind: .expensesByNeed))
        )
    }

    private var needWidgetCompact: some View {
        NeedTrendWidget(
            trendPoints: needTrendPoints,
            // El conjunto entero: con dos necesidades filtradas, las dos (card 2y7e).
            selectedNeeds: viewModel.selectedNeeds,
            currencyCode: defaultCurrencyCode,
            size: .medium,
            grouping: needGrouping,
            interval: viewModel.panelDateInterval,
            onSelectNeed: { need in
                askAboutNeed(need)
            },
            onShowDetail: nil,
            period: viewModel.detailPeriod,
            previousTotalAmount: previousNeedTotal,
            previousAmountByNeed: previousNeedAmounts,
            showVariationHeader: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
            comparisonMode: sessionState.comparisonMode,
            isIncomeMode: viewModel.selectedTransactionNatures == [.income],
            headerInfoButton: AnyView(WidgetInfoButton(kind: .expensesByNeed))
        )
    }

    /// Determine grouping for need widget based on selected period
    /// Matches PanelViewModel logic for consistent bar chart grouping
    private var needGrouping: TrendGrouping {
        switch viewModel.detailPeriod {
        case .thisWeek, .last7Days:
            return .day  // Daily bars for week
        case .thisMonth, .lastMonth, .payCycle, .lastPayCycle, .last30Days:
            return .day  // Daily bars for month
        case .thisYear, .lastYear, .allTime, .custom:
            return .month  // Monthly bars for year/all-time/custom
        }
    }

    // MARK: - Categories List Section

    private var categoriesListSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            // Header fuera del card (patrón panel-aligned)
            Text(listViewType.listTitle)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)

            listViewSelector

            listCardBody.panelCard()
        }
    }

    @ViewBuilder
    private var listCardBody: some View {
        switch listViewType {
        case .categories:
            if categorySpending.isEmpty {
                emptyState(
                    icon: "chart.bar.xaxis",
                    // Las categorías existen: lo que falta son movimientos del período (lote 07 de 2.3).
                    title: L10n.Stats.Distribution.emptyNoMovementsTitle,
                    subtitle: L10n.Statistics.noDataToShow
                )
                .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                AllCategoriesListContent(
                    categories: categorySpending,
                    currencyCode: defaultCurrencyCode,
                    selectedCategoryIDs: effectiveCategoryIDsForDim,
                    isExpanded: isListExpanded,
                    showVariation: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                    onToggleExpanded: { isListExpanded.toggle() },
                    onSelectCategory: { categoryID in
                        openCategory(categoryID)
                    }
                )
            }
        case .subcategories:
            if subcategorySpending.isEmpty {
                emptyState(
                    icon: "list.bullet.indent",
                    title: L10n.Stats.Distribution.emptyNoSubcategoryMovementsTitle,
                    subtitle: L10n.Statistics.noDataToShow
                )
                .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                AllSubcategoriesListContent(
                    subcategories: subcategorySpending,
                    currencyCode: defaultCurrencyCode,
                    selectedCategoryIDs: effectiveCategoryIDsForDim,
                    selectedSubcategoryIDs: viewModel.selectedSubcategories,
                    isExpanded: isListExpanded,
                    showVariation: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                    onToggleExpanded: { isListExpanded.toggle() },
                    onSelectSubcategory: { subcategoryID in
                        askAboutSubcategory(subcategoryID)
                    }
                )
            }
        case .merchants:
            repartoCardBody(reparto.comercios, row: "distribution_merchant_row", iconoSegunContraste: false)
        case .accounts:
            repartoCardBody(reparto.cuentas, row: "distribution_account_row", iconoSegunContraste: true)
        }
    }

    @ViewBuilder
    private func repartoCardBody(_ filas: [FilaDeReparto], row: String, iconoSegunContraste: Bool) -> some View {
        if filas.isEmpty {
            emptyState(
                icon: listViewType.iconName,
                title: L10n.Stats.Distribution.emptyNoMovementsTitle,
                subtitle: L10n.Statistics.noDataToShow
            )
            .frame(maxWidth: .infinity, minHeight: 200)
        } else {
            DistribucionRepartoList(
                filas: filas,
                currencyCode: defaultCurrencyCode,
                esDelGasto: !viewModel.selectedTransactionNatures.contains(.income),
                iconoSegunContraste: iconoSegunContraste,
                isExpanded: isListExpanded,
                showVariation: appPreferences.showVariations && viewModel.detailPeriod != .allTime,
                rowIdentifier: row,
                onToggleExpanded: { isListExpanded.toggle() }
            )
        }
    }

    /// Con cuatro listas, cada chip lleva su nombre: los círculos sin texto de antes no se distinguían.
    private var listViewSelector: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Spacing.sm) {
                    ForEach(ListViewType.allCases) { viewType in
                        listViewButton(for: viewType)
                    }
                }
                .padding(.vertical, DS.Spacing.xxs)
            }
            // La sombra de los chips no se corta en recto.
            .scrollClipDisabled()
            .fadesTowardVerticalBar()
            // El elegido, al centro: así la lista siguiente («Cuentas») siempre asoma.
            .onChange(of: listViewType) { _, elegida in proxy.scrollTo(elegida.id, anchor: .center) }
        }
        // La cápsula de la elegida se desliza (card C2); la lista cambia en seco.
        .dsAnimation(DS.Animation.selection, value: listViewType, reduceMotion: reduceMotion)
    }

    private func listViewButton(for viewType: ListViewType) -> some View {
        let isSelected = listViewType == viewType
        let isLocked = shouldLockToSubcategories && viewType == .categories

        return Button {
            guard !isLocked else { return }
            if !isSelected { DS.Haptic.selection() }
            setListViewManually(viewType)
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: viewType.iconName)
                    .font(DS.Typography.labelSmall)
                    .accessibilityHidden(true)
                Text(viewType.title)
                    .font(DS.Typography.label)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? theme.onAccent : theme.secondaryText)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background {
                if isSelected {
                    Capsule()
                        .fill(theme.accent)
                        .matchedGeometryEffect(id: "listSelector", in: listSelectorNamespace)
                }
            }
            .contentControlFill(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(viewType.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("distribution_list_chip_\(viewType.rawValue)")
        .opacity(isLocked ? 0.4 : 1.0)
        .disabled(isLocked)
        .accessibilityHint(isLocked ? L10n.Accessibility.categoriesLocked : "")
    }

    // MARK: - List View Auto-switching Logic

    /// Determines if list view should be locked to subcategories
    /// - When a category filter is applied (show only subcategories of that category)
    /// - When income mode is active (category breakdown not useful for income)
    private var shouldLockToSubcategories: Bool {
        if isIncomeMode { return true }
        return !viewModel.selectedCategories.isEmpty || !viewModel.selectedSubcategories.isEmpty
    }

    /// Enforce list view lock logic based on current category filter
    private func enforceListViewLock() {
        let (lista, automatica) = ListViewType.conBloqueo(
            listViewType, bloqueada: shouldLockToSubcategories, automatica: isSubcategoriesAutomatic
        )
        if lista != listViewType { listViewType = lista }
        if automatica != isSubcategoriesAutomatic { isSubcategoriesAutomatic = automatica }
    }

    /// Called when user manually selects a list view type
    private func setListViewManually(_ type: ListViewType) {
        listViewType = type
        // Mark as manual selection (not automatic)
        isSubcategoriesAutomatic = false
    }

    // MARK: - Empty State

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        YalaEmptyState(
            icon: icon,
            title: title,
            message: subtitle
        )
    }

    // MARK: - Distribution Insight Card (protagonista AL FINAL, paralelo Trends)
    //
    // V1 limitation documentada: aiInsights.heroText es shared con Trends + Insights
    // (mismo InsightsViewModel.triggerAIGeneration agnóstico a tab). El usuario puede
    // ver "el mismo análisis" cross-tab. V2 dedicará prompt específico de distribución.

    private var isProUser: Bool {
        FeatureGateService.shared.canAccess(.smartInsightsAI)
    }

    @ViewBuilder
    private var distributionInsightCard: some View {
        let txCount = insightsViewModel.insightData?.periodSummary.transactionCount ?? 0
        // Gate: aparece SOLO si tx en período actual >= 5
        if txCount >= 5 {
            if isProUser {
                proDistributionInsightCard
                    // Card C7: «Analizando…» → la tarjeta de la IA, fundiéndose. Es la última del scroll: no mueve a nadie.
                    .animation(reduceMotion ? nil : DS.Animation.appear, value: insightsViewModel.isLoadingAI)
            } else {
                freeDistributionInsightCard
            }
        }
    }

    @ViewBuilder
    private var freeDistributionInsightCard: some View {
        let finding = computeDistributionFinding()

        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "chart.pie")
                    .font(DS.Typography.body)
                    .foregroundStyle(theme.accentText)
                    .accessibilityHidden(true)
                Text(L10n.UXL11D.atAGlance(viewModel.detailPeriod))
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.primary)
            }

            Text(findingText(finding))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(3)

            Button { showUpgradeSheet = true } label: {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "sparkles").font(DS.Typography.caption)
                    Text(L10n.Stats.Trends.refineWithAI).font(DS.Typography.caption)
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
    private var proDistributionInsightCard: some View {
        if insightsViewModel.aiActivated {
            if insightsViewModel.isLoadingAI {
                AIInsightCardComponents.loadingPlaceholder(accentColor: theme.accent)
                    .transition(.loadingPlaceholder)
            } else if let aiHero = insightsViewModel.aiInsights?.heroText {
                proAIInsightCard(aiHero: aiHero)
            } else if let error = insightsViewModel.aiError {
                AIInsightCardComponents.errorCard(error) {
                    Task { await insightsViewModel.triggerAIGeneration() }
                }
            }
        } else {
            proPreAIInsightCard
        }
    }

    /// Header consistente entre pre-AI y post-AI (sparkles + título Pro).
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

    private var proInsightTitle: some View {
        Text(L10n.UXL11D.atAGlance(viewModel.detailPeriod))
            .font(DS.Typography.subheadlineEmphasized)
            .foregroundStyle(.primary)
    }

    @ViewBuilder
    private func proAIInsightCard(aiHero: String) -> some View {
        // Con la mascota, la Gota que decía «Analizando…» dice también el resumen (build 7 · lote 3, card YAL-679).
        GotaConGlobo(sitio: InsightCard.sitio) {
            proAIInsightContent(aiHero: aiHero, conGota: true)
        } sinGota: {
            proAIInsightContent(aiHero: aiHero, conGota: false)
                .frame(maxWidth: .infinity, alignment: .leading)
                .panelCard()
        }
    }

    @ViewBuilder
    private func proAIInsightContent(aiHero: String, conGota: Bool) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            if conGota {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    GotaFirma(identificador: "distribution_ai_gota")
                    proInsightTitle
                }
            } else {
                proInsightHeader
            }

            TextoConMontos(AIInsightCardComponents.markdownAttributed(aiHero))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            // El mismo texto que Observaciones: si se escribió con cifras que ya no son las de ahora, lo dice con su hora y
            // «Actualizar», como allí (lote B de hallazgos 2.3.1). Con las mismas cifras no sale.
            if let writtenAt = insightsViewModel.aiWrittenWithOlderDataAt {
                AIStaleMarkView(writtenAt: writtenAt, viewModel: insightsViewModel, horizontalPadding: 0)
            }

            // Footer balanceado: tag identitario izq + chip Regenerar der.
            HStack {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "sparkles")
                        .font(DS.Typography.captionSmall)
                    Text(L10n.Stats.Distribution.aiFootnote)
                        .font(DS.Typography.captionSmall)
                }
                .foregroundStyle(.secondary)

                Spacer()

                Button {
                    Task { await insightsViewModel.triggerAIGeneration() }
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
    private var proPreAIInsightCard: some View {
        let finding = computeDistributionFinding()

        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            proInsightHeader

            Text(findingText(finding))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(3)

            Button {
                if appPreferences.aiInsightsConsentAccepted {
                    Task { await insightsViewModel.triggerAIGeneration() }
                } else {
                    showInsightsConsentAlert = true
                }
            } label: {
                HStack(spacing: DS.Spacing.xs) {
                    Image(systemName: "sparkles").font(DS.Typography.caption)
                    Text(L10n.Stats.Trends.generateAI).font(DS.Typography.caption)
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

    private var periodDisplayName: String {
        viewModel.detailPeriod.displayName
    }

    /// Strip "vs " hardcoded por PreviousPeriodHelper.formatComparisonText.
    private func strippedComparisonLabel(_ label: String) -> String {
        label.hasPrefix("vs ") ? String(label.dropFirst(3)) : label
    }

    private func previousPeriodLabelForInsight() -> String? {
        guard viewModel.detailPeriod != .allTime else { return nil }
        let interval = PreviousPeriodHelper.previousInterval(
            for: viewModel.detailPeriod,
            mode: sessionState.comparisonMode,
            customRange: sessionState.customDateRange
        )
        let raw = PreviousPeriodHelper.formatComparisonText(
            previousInterval: interval,
            period: viewModel.detailPeriod,
            mode: sessionState.comparisonMode
        )
        return strippedComparisonLabel(raw)
    }

    private func computeDistributionFinding() -> DistributionInsightFinding {
        let prevLabel = previousPeriodLabelForInsight()
        // El hallazgo NOMBRA categorías: «Sin categoría» suma en la tarta pero no es una de ellas. Los porcentajes
        // siguen siendo del total del período.
        let cats: [DistributionCategoryInput] = categorySpending.filter { !$0.isUncategorized }.map {
            DistributionCategoryInput(
                name: $0.name,
                amount: $0.amount,
                percentage: $0.percentage,
                previousAmount: $0.previousAmount,
                variation: $0.variation
            )
        }
        let topSub: DistributionTopSubInput? = subcategorySpending.first(where: { !$0.isUncategorized && $0.amount > 0 }).map {
            DistributionTopSubInput(
                name: $0.subcategoryName,
                parent: $0.category?.name ?? "",
                percentageOfCategory: $0.percentageOfCategory
            )
        }
        return DistributionInsightLogic.finding(
            categories: cats,
            topSub: topSub,
            previousLabel: prevLabel,
            period: periodDisplayName
        )
    }

    private func findingText(_ finding: DistributionInsightFinding) -> String {
        switch finding {
        case .onset:
            return L10n.Stats.Distribution.Insight.onsetNoMovements
        case .newCategory(let name, _):
            // El nombre del período no entra en la frase: «este Este mes» (lote 07 de mejoras necesarias 2.3).
            return L10n.Stats.Distribution.Insight.newCategoryInPeriod(name)
        case .concentrated(let percent, let topCat):
            return L10n.Stats.Distribution.Insight.concentrated(percent, topCat)
        case .balanced(let maxPercent):
            return L10n.Stats.Distribution.Insight.balanced(maxPercent)
        case .shifted(let percent, let cat, .up, let prev):
            return L10n.Stats.Distribution.Insight.shiftedUp(percent, cat, prev)
        case .shifted(let percent, let cat, .down, let prev):
            return L10n.Stats.Distribution.Insight.shiftedDown(percent, cat, prev)
        case .topSubFallback(let percent, let sub, let parent):
            return L10n.Stats.Distribution.Insight.topSub(percent, sub, parent)
        }
    }

    // MARK: - Data Calculation

    /// Los datos cambiaron (alta, borrado, edición en sitio, sync): todo lo que la pestaña precalcula, una vez.
    private func recalculateAfterDataReload() {
        calculateData()
        recomputeSankey()
    }

    private func calculateData() {
        // La firma se toma ANTES de calcular: es lo que el cálculo lee. Lo calculado se recuerda al terminar
        // (`StatisticsPageMemory`); uno sin movimientos no, para no saltarse la carga al volver.
        let memoryKey = distributionKey
        defer {
            if !allTransactions.isEmpty { viewModel.distributionMemory.remember(distributionSnapshot, for: memoryKey) }
        }
        let interval = viewModel.panelDateInterval

        // Proyección "mi parte" (neto) de gastos de grupo bridgeados, desde el set AMPLIO
        // (`allTransactions`, con AMBAS hermanas) — cierra el edge account-filter.
        let adjustment = GroupBridgeStatsAdjustment.build(from: allTransactions, context: modelContext)

        // Build filter criteria for pie charts
        // Lo INCLUIDO de categoría/subcategoría no recorta: se ven todas y se atenúa el resto.
        // Lo OCULTO sí sale de los datos (`excludedCategories`/`excludedSubcategories`).
        var pieChartCriteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: [],
            selectedSubcategories: [],
            selectedTags: viewModel.selectedTags,
            selectedNeeds: viewModel.selectedNeeds,
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: interval
        )
        pieChartCriteria.populateTagUUIDs(fromCatalog: allTags)

        // Filter transactions for pie charts (show all categories/subcategories)
        let pieFiltered = FilterService.filterForTrends(
            transactions: allTransactions,
            accounts: accounts,
            criteria: pieChartCriteria
        )

        // Create criteria for need widget (respects cat/subcat filters, but NOT need filter - show all with dim)
        var needCriteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: viewModel.selectedCategories,
            selectedSubcategories: viewModel.selectedSubcategories,
            selectedTags: viewModel.selectedTags,
            selectedNeeds: [],  // Don't filter by need - show all with dim
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: interval
        )
        needCriteria.populateTagUUIDs(fromCatalog: allTags)

        // Filter transactions for need widget
        let needFiltered = FilterService.filterForTrends(
            transactions: allTransactions,
            accounts: accounts,
            criteria: needCriteria
        )

        // Calculate category spending (show ALL categories, dim applied in widget)
        // Pass transactionNatures filter - empty means show expenses only (default)
        let naturesFilter: Set<TransactionNature>? = viewModel.selectedTransactionNatures.isEmpty
            ? nil  // Default: expense only
            : viewModel.selectedTransactionNatures

        let newCategorySpending = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: pieFiltered,
            interval: interval,
            currencyCode: defaultCurrencyCode,
            transactionNatures: naturesFilter,
            adjustment: adjustment
        )
        if newCategorySpending != categorySpending { categorySpending = newCategorySpending }
        let newCategoryPieIsApproximate = PieTotalApproximateMark.marks(
            transactions: pieFiltered, interval: interval, currencyCode: defaultCurrencyCode,
            natures: naturesFilter, slices: .categories, adjustment: adjustment
        )
        if newCategoryPieIsApproximate != categoryPieIsApproximate { categoryPieIsApproximate = newCategoryPieIsApproximate }
        detailSource.current = pieFiltered
        detailSource.interval = interval
        detailSource.natures = naturesFilter
        detailSource.adjustment = adjustment
        let newTotal = newCategorySpending.reduce(0) { $0 + $1.amount }
        if newTotal != totalAmount { totalAmount = newTotal }

        // Calculate subcategory spending - filter by category if one is selected
        let subcategoryTransactions: [TransactionItem]
        if let categoryID = effectiveCategoryID {
            // Filter to only show subcategories of selected category
            subcategoryTransactions = pieFiltered.filter { $0.category?.persistentModelID == categoryID }
        } else {
            subcategoryTransactions = pieFiltered
        }

        let newSubcategorySpending = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: subcategoryTransactions,
            interval: interval,
            currencyCode: defaultCurrencyCode,
            categoryFilter: nil,
            transactionNatures: naturesFilter,
            adjustment: adjustment
        )
        if newSubcategorySpending != subcategorySpending { subcategorySpending = newSubcategorySpending }
        let newSubcategoryPieIsApproximate = PieTotalApproximateMark.marks(
            transactions: subcategoryTransactions, interval: interval, currencyCode: defaultCurrencyCode,
            natures: naturesFilter, slices: .subcategories, adjustment: adjustment
        )
        if newSubcategoryPieIsApproximate != subcategoryPieIsApproximate {
            subcategoryPieIsApproximate = newSubcategoryPieIsApproximate
        }

        // Calculate tag spending — respects category/subcategory filters but shows ALL tags
        // selectedTags=[] intentional → tagCriteria.selectedTagUUIDs stays empty (no tag filter applied).
        var tagCriteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: viewModel.selectedCategories,
            selectedSubcategories: viewModel.selectedSubcategories,
            selectedTags: [],  // Don't filter by tag — show all with dim
            selectedNeeds: viewModel.selectedNeeds,
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: interval
        )
        // Las etiquetas OCULTAS salen de la tarta de Etiquetas (las incluidas solo atenúan): sin el espejo de UUIDs el
        // filtro de etiquetas no recortaría nada.
        tagCriteria.populateTagUUIDs(fromCatalog: allTags)
        let tagFiltered = FilterService.filterForTrends(
            transactions: allTransactions, accounts: accounts, criteria: tagCriteria
        )
        let newTagSpending = TagSpendingCalculator.calculateTopSpending(
            transactions: tagFiltered,
            interval: interval,
            currencyCode: defaultCurrencyCode,
            transactionNatures: naturesFilter,
            allTags: allTags,
            adjustment: adjustment
        )
        if newTagSpending != tagSpending { tagSpending = newTagSpending }
        let newTagPieIsApproximate = PieTotalApproximateMark.marks(
            transactions: tagFiltered, interval: interval, currencyCode: defaultCurrencyCode,
            natures: naturesFilter, slices: .tags, adjustment: adjustment
        )
        if newTagPieIsApproximate != tagPieIsApproximate { tagPieIsApproximate = newTagPieIsApproximate }

        // Por comercio y por cuenta: TODOS los filtros recortan, también la categoría elegida (como Yala web). Sin una
        // categoría elegida es lo mismo que ya filtraron las tartas.
        let repartoFiltered = filtersByCategory
            ? FilterService.filterForTrends(
                transactions: allTransactions, accounts: accounts, criteria: repartoCriteria(interval: interval))
            : pieFiltered
        var newReparto = RepartoPorComercioYCuenta.calcular(
            transactions: repartoFiltered,
            interval: interval,
            currencyCode: defaultCurrencyCode,
            natures: naturesFilter,
            accounts: accounts,
            adjustment: adjustment
        )

        // Calculate need trend data with correct grouping based on period
        // Uses needFiltered (no need filter) so selection = visual dim, not data filter
        let preferredCurrency = CurrencyCode(rawValue: defaultCurrencyCode) ?? .pen
        let newNeedTrendPoints = NeedTrendHelper.calculateTrend(
            transactions: needFiltered,
            grouping: needGrouping,
            interval: interval,
            preferredCurrency: preferredCurrency,
            adjustment: adjustment
        )
        if newNeedTrendPoints != needTrendPoints { needTrendPoints = newNeedTrendPoints }

        // Apply list view lock logic after data calculation
        enforceListViewLock()

        // Calculate previous period totals for comparison
        calculatePreviousPeriodTotals(
            currentCategorySource: pieFiltered,
            currentTagSource: tagFiltered,
            currentNeedSource: needFiltered,
            reparto: &newReparto
        )
        if newReparto != reparto { reparto = newReparto }
    }

    /// Hay una categoría o subcategoría elegida: las tartas la ignoran (atenúan) y el reparto por comercio y cuenta no.
    private var filtersByCategory: Bool {
        !viewModel.selectedCategories.isEmpty || !viewModel.selectedSubcategories.isEmpty
    }

    /// Todos los filtros de la pantalla, para el reparto por comercio y por cuenta.
    private func repartoCriteria(interval: DateInterval) -> FilterCriteria {
        var criteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: viewModel.selectedCategories,
            selectedSubcategories: viewModel.selectedSubcategories,
            selectedTags: viewModel.selectedTags,
            selectedNeeds: viewModel.selectedNeeds,
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: interval
        )
        criteria.populateTagUUIDs(fromCatalog: allTags)
        return criteria
    }

    // MARK: - Lo calculado, entre cambios de chip (`StatisticsPageMemory`)

    /// Todo lo que `calculateData` lee. Cada `onChange` que la llama tiene su campo aquí (también los de
    /// `CategoriesFilterRecalcObservers`): lo que recalcula la página montada es lo que invalida lo guardado (lo fija
    /// `EstadisticasFluidezCableadoTests`).
    private var distributionKey: DistributionKey {
        DistributionKey(
            dataGeneration: dataGeneration,
            detailPeriod: viewModel.detailPeriod,
            interval: viewModel.panelDateInterval,
            customDateRange: sessionState.customDateRange,
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: viewModel.selectedCategories,
            selectedSubcategories: viewModel.selectedSubcategories,
            selectedTags: viewModel.selectedTags,
            selectedNeeds: viewModel.selectedNeeds,
            selectedCurrencies: viewModel.selectedCurrencies,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            excludedEntitiesKey: viewModel.excludedEntitiesKey,
            viewModelNatures: viewModel.selectedTransactionNatures,
            selectedTransactionNatures: sessionState.selectedTransactionNatures,
            isExpensesOnlyMode: sessionState.isExpensesOnlyMode,
            comparisonMode: sessionState.comparisonMode,
            allSubcategories: allSubcategories.map(\.persistentModelID),
            currencyCode: defaultCurrencyCode,
            includeGroupTransactionsInStats: appPreferences.includeGroupTransactionsInStats,
            firstWeekday: userConfiguredCalendar().firstWeekday
        )
    }

    /// Lo que lee el Sankey (`recomputeSankey`): su clave del ViewModel, los datos y los pagos planificados.
    private var sankeyKey: DistributionSankeyKey {
        DistributionSankeyKey(
            input: viewModel.sankeyInputKey,
            dataGeneration: dataGeneration,
            scheduledPaymentsSignature: scheduledPaymentsSignature,
            currencyCode: defaultCurrencyCode,
            includeGroupTransactionsInStats: appPreferences.includeGroupTransactionsInStats
        )
    }

    private var distributionSnapshot: DistributionSnapshot {
        DistributionSnapshot(
            categorySpending: categorySpending,
            subcategorySpending: subcategorySpending,
            tagSpending: tagSpending,
            reparto: reparto,
            categoryPieIsApproximate: categoryPieIsApproximate,
            subcategoryPieIsApproximate: subcategoryPieIsApproximate,
            tagPieIsApproximate: tagPieIsApproximate,
            needTrendPoints: needTrendPoints,
            previousCategoryTotal: previousCategoryTotal,
            previousSubcategoryTotal: previousSubcategoryTotal,
            previousTagTotal: previousTagTotal,
            previousNeedTotal: previousNeedTotal,
            previousNeedAmounts: previousNeedAmounts,
            totalAmount: totalAmount,
            detailSource: detailSource.copy()
        )
    }

    /// Enseña lo calculado la última vez si las entradas no cambiaron. `false` si no hay nada que valga: toca calcular.
    private func restoreDistributionFromMemory() -> Bool {
        guard let saved = viewModel.distributionMemory.recall(distributionKey) else { return false }
        categorySpending = saved.categorySpending
        subcategorySpending = saved.subcategorySpending
        tagSpending = saved.tagSpending
        reparto = saved.reparto
        categoryPieIsApproximate = saved.categoryPieIsApproximate
        subcategoryPieIsApproximate = saved.subcategoryPieIsApproximate
        tagPieIsApproximate = saved.tagPieIsApproximate
        needTrendPoints = saved.needTrendPoints
        previousCategoryTotal = saved.previousCategoryTotal
        previousSubcategoryTotal = saved.previousSubcategoryTotal
        previousTagTotal = saved.previousTagTotal
        previousNeedTotal = saved.previousNeedTotal
        previousNeedAmounts = saved.previousNeedAmounts
        totalAmount = saved.totalAmount
        detailSource.take(saved.detailSource)
        // Lo mismo que `calculateData` hace al terminar con la lista (bloqueo a subcategorías con un filtro de categoría).
        enforceListViewLock()
        pageCalculated = true
        return true
    }

    // MARK: - Previous Period Calculation

    private func calculatePreviousPeriodTotals(
        currentCategorySource: [TransactionItem],
        currentTagSource: [TransactionItem],
        currentNeedSource: [TransactionItem],
        reparto: inout RepartoPorComercioYCuenta
    ) {
        // Proyección "mi parte" (neto) desde el set AMPLIO (con AMBAS hermanas del bridge).
        let adjustment = GroupBridgeStatsAdjustment.build(from: allTransactions, context: modelContext)

        // Skip previous period calculation for "All Time" (no meaningful comparison)
        guard viewModel.detailPeriod != .allTime else {
            detailSource.previous = []
            detailSource.previousInterval = nil
            previousCategoryTotal = nil
            previousSubcategoryTotal = nil
            previousTagTotal = nil
            previousNeedTotal = nil
            previousNeedAmounts = [:]
            return
        }

        // Get previous period interval based on comparison mode
        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: viewModel.detailPeriod,
            mode: sessionState.comparisonMode,
            customRange: sessionState.customDateRange
        )
        let currentInterval = viewModel.panelDateInterval
        let naturesFilter: Set<TransactionNature>? = viewModel.selectedTransactionNatures.isEmpty
            ? nil
            : viewModel.selectedTransactionNatures

        // El anterior llega hasta el día equivalente a HOY (entero si el período ya cerró), con la regla de Resumen:
        // decisión 29 de la revisión 2.3. Hasta ese día se cortaba en el último día con movimientos del actual, y
        // Resumen y Distribución comparaban contra tramos distintos en la misma pantalla.
        let today = Date.now
        func alignedPrevious(
            _ previous: [TransactionItem],
            currentSource: [TransactionItem],
            natures: Set<TransactionNature>?
        ) -> [TransactionItem] {
            DateAlignmentHelper.previousItemsUntilToday(
                previous,
                currentInterval: currentInterval,
                previousInterval: previousInterval,
                period: viewModel.detailPeriod,
                comparisonMode: sessionState.comparisonMode,
                asOf: today
            ) { $0.date }
        }

        // Build filter criteria for previous period
        // Include mode: show all (no filter) for comparison
        // Lo oculto («Sin X») también sale del período anterior, para comparar lo mismo con lo mismo
        var criteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: [],
            selectedSubcategories: [],
            selectedTags: viewModel.selectedTags,
            selectedNeeds: viewModel.selectedNeeds,
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: previousInterval
        )
        criteria.populateTagUUIDs(fromCatalog: allTags)

        // Filter transactions for previous period, then WTD/MTD al weekday/día equivalente
        let previousFiltered = alignedPrevious(
            FilterService.filterForTrends(
                transactions: allTransactions,
                accounts: accounts,
                criteria: criteria
            ),
            currentSource: currentCategorySource,
            natures: naturesFilter
        )

        detailSource.previous = previousFiltered
        detailSource.previousInterval = previousInterval

        // Calculate previous period category spending
        // Use same need filter as current period for consistent comparison
        let previousCategorySpending = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: previousFiltered,
            interval: previousInterval,
            currencyCode: defaultCurrencyCode,
            transactionNatures: naturesFilter,
            adjustment: adjustment
        )
        previousCategoryTotal = previousCategorySpending.reduce(0) { $0 + $1.amount }

        // Populate previousAmount on each category item
        let prevCategoryAmounts = Dictionary(
            uniqueKeysWithValues: previousCategorySpending.map { ($0.id, $0.amount) }
        )
        for index in categorySpending.indices {
            categorySpending[index].previousAmount = prevCategoryAmounts[categorySpending[index].id]
        }

        // Calculate previous period subcategory spending (filter by category if selected)
        let prevSubcategoryTransactions: [TransactionItem]
        if let categoryID = effectiveCategoryID {
            prevSubcategoryTransactions = previousFiltered.filter { $0.category?.persistentModelID == categoryID }
        } else {
            prevSubcategoryTransactions = previousFiltered
        }

        let previousSubcategorySpending = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: prevSubcategoryTransactions,
            interval: previousInterval,
            currencyCode: defaultCurrencyCode,
            categoryFilter: nil,
            transactionNatures: naturesFilter,
            adjustment: adjustment
        )
        previousSubcategoryTotal = previousSubcategorySpending.reduce(0) { $0 + $1.amount }

        // Populate previousAmount on each subcategory item
        let prevSubcategoryAmounts = Dictionary(
            uniqueKeysWithValues: previousSubcategorySpending.compactMap { summary -> (PersistentIdentifier, Double)? in
                guard let id = summary.persistentID else { return nil }
                return (id, summary.amount)
            }
        )
        for index in subcategorySpending.indices {
            if let id = subcategorySpending[index].persistentID {
                subcategorySpending[index].previousAmount = prevSubcategoryAmounts[id]
            }
        }

        // Lo mismo por comercio y por cuenta, con todos los filtros.
        let previousRepartoFiltered = filtersByCategory
            ? alignedPrevious(
                FilterService.filterForTrends(
                    transactions: allTransactions, accounts: accounts,
                    criteria: repartoCriteria(interval: previousInterval)
                ),
                currentSource: currentCategorySource,
                natures: naturesFilter
            )
            : previousFiltered
        reparto.comparar(con: RepartoPorComercioYCuenta.calcular(
            transactions: previousRepartoFiltered,
            interval: previousInterval,
            currencyCode: defaultCurrencyCode,
            natures: naturesFilter,
            accounts: accounts,
            adjustment: adjustment
        ))

        // Calculate previous period tag spending — respects category/subcategory filters
        // El mismo criterio que la tarta actual (`tagCriteria`), con lo oculto incluido: si no, la variación compara un
        // período sin lo oculto contra otro con él.
        var prevTagCriteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: viewModel.selectedCategories,
            selectedSubcategories: viewModel.selectedSubcategories,
            selectedTags: [],  // Don't filter by tag — show all
            selectedNeeds: viewModel.selectedNeeds,
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: previousInterval
        )
        prevTagCriteria.populateTagUUIDs(fromCatalog: allTags)
        let prevTagFiltered = alignedPrevious(
            FilterService.filterForTrends(
                transactions: allTransactions, accounts: accounts, criteria: prevTagCriteria
            ),
            currentSource: currentTagSource,
            natures: naturesFilter
        )
        let previousTagSpending = TagSpendingCalculator.calculateTopSpending(
            transactions: prevTagFiltered,
            interval: previousInterval,
            currencyCode: defaultCurrencyCode,
            transactionNatures: naturesFilter,
            allTags: allTags,
            adjustment: adjustment
        )
        previousTagTotal = previousTagSpending.reduce(0) { $0 + $1.amount }

        // Populate previousAmount on each tag item
        let prevTagAmounts = Dictionary(
            uniqueKeysWithValues: previousTagSpending.map { ($0.tag.persistentModelID, $0.amount) }
        )
        for index in tagSpending.indices {
            tagSpending[index].previousAmount = prevTagAmounts[tagSpending[index].tag.persistentModelID]
        }

        // Calculate previous period need trend data
        // Use separate criteria WITHOUT nature filter for consistent comparison
        var prevNeedCriteria = FilterCriteria(
            selectedAccounts: viewModel.selectedAccounts,
            selectedCategories: [],
            selectedSubcategories: [],
            selectedTags: viewModel.selectedTags,
            selectedNeeds: [],  // Don't filter by nature
            selectedTransactionNatures: viewModel.selectedTransactionNatures,
            selectedCurrencies: viewModel.selectedCurrencies,
            excludedAccounts: viewModel.excludedAccounts,
            excludedCategories: viewModel.excludedCategories,
            excludedSubcategories: viewModel.excludedSubcategories,
            excludedTags: viewModel.excludedTags,
            excludedNeeds: viewModel.excludedNeeds,
            excludedCurrencies: viewModel.excludedCurrencies,
            transactionTypeFilter: .all,
            amountCondition: viewModel.amountCondition,
            searchText: viewModel.searchText,
            dateInterval: previousInterval
        )
        prevNeedCriteria.populateTagUUIDs(fromCatalog: allTags)
        // NeedTrendHelper cuenta solo gasto → corte gasto-only (igual que el Panel).
        let prevNeedFiltered = alignedPrevious(
            FilterService.filterForTrends(
                transactions: allTransactions,
                accounts: accounts,
                criteria: prevNeedCriteria
            ),
            currentSource: currentNeedSource,
            natures: [.expense]
        )

        let preferredCurrency = CurrencyCode(rawValue: defaultCurrencyCode) ?? .pen
        let previousNeedPoints = NeedTrendHelper.calculateTrend(
            transactions: prevNeedFiltered,
            grouping: needGrouping,
            interval: previousInterval,
            preferredCurrency: preferredCurrency,
            adjustment: adjustment
        )

        // Calculate totals by nature for previous period
        var prevNeedAmounts: [SubcategoryNeed: Double] = [:]
        var prevNeedTotal: Double = 0
        for point in previousNeedPoints {
            prevNeedAmounts[.essential, default: 0] += point.essential
            prevNeedAmounts[.priority, default: 0] += point.priority
            prevNeedAmounts[.optional, default: 0] += point.optional
            prevNeedAmounts[.unclassified, default: 0] += point.unclassified
            prevNeedTotal += point.total
        }
        previousNeedAmounts = prevNeedAmounts
        previousNeedTotal = prevNeedTotal > 0 ? prevNeedTotal : nil

        // Handle case where there's no data in previous period
        if previousCategoryTotal == 0 { previousCategoryTotal = nil }
        if previousSubcategoryTotal == 0 { previousSubcategoryTotal = nil }
        if previousTagTotal == 0 { previousTagTotal = nil }
    }
}

// MARK: - DistributionContentMode

/// Pill selector entre visualizaciones (Gráficas) y tablas (Detalle).
/// Reusa `L10n.Stats.Insights.modeDetail` para "Detalle" (idéntico concepto cross-tab).
/// El orden de los `case` es el del selector: Detalle a la izquierda, porque es el modo con el que arranca.
enum DistributionContentMode: String, CaseIterable {
    case details
    case charts

    var label: String {
        switch self {
        case .charts:  return L10n.Stats.Distribution.modeCharts
        case .details: return L10n.Stats.Insights.modeDetail
        }
    }
}

// MARK: - All Categories List Content

/// Widget that displays all categories (not limited) in a list format
private struct AllCategoriesListContent: View {
    let categories: [CategorySpendingSummary]
    let currencyCode: String
    var selectedCategoryIDs: Set<PersistentIdentifier> = []
    var isExpanded: Bool
    var showVariation: Bool = true
    var onToggleExpanded: (() -> Void)?
    var onSelectCategory: ((PersistentIdentifier) -> Void)?
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Al cambiar de período, las filas se relevan con el resorte (`RelevoDeFilas`).
    private var movimiento: Bool { Movimiento.activo(reduceMotion: reduceMotion) }

    /// Lo oculto («Sin X») ya llega fuera de `categories`: lo recorta el cálculo de la pantalla.
    private var visibleCategories: [CategorySpendingSummary] {
        return categories
    }

    private var displayedCategories: [CategorySpendingSummary] {
        isExpanded ? visibleCategories : Array(visibleCategories.prefix(10))
    }

    private var showExpandButton: Bool {
        visibleCategories.count > 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            if let maxAmount = displayedCategories.map(\.amount).max() {
                ForEach(RelevoDeFilas.conPuesto(displayedCategories, movimiento: movimiento)) { fila in
                    let summary = fila.fila
                    let isSelected = summary.isSelected(in: selectedCategoryIDs)
                    let isAnySelected = !selectedCategoryIDs.isEmpty
                    let shouldDim = isAnySelected && !isSelected

                    Button {
                        // «Sin categoría» no tiene categoría que filtrar: no hace nada.
                        if let categoryID = summary.id {
                            onSelectCategory?(categoryID)
                        }
                    } label: {
                        CategoryRowView(
                            summary: summary,
                            maxAmount: maxAmount,
                            currencyCode: currencyCode,
                            showVariation: showVariation,
                            // Abre su detalle: la fila lo dice con «›». «Sin categoría» no abre nada.
                            showsChevron: summary.id != nil
                        )
                        .opacity(shouldDim ? 0.3 : 1.0)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("distribution_category_row")
                    .transition(.relevoDeFila(puesto: fila.puesto, movimiento: movimiento))
                }

                if showExpandButton {
                    Button {
                        onToggleExpanded?()
                    } label: {
                        HStack {
                            Spacer()
                            Text(isExpanded ? L10n.Action.viewLess : L10n.Action.viewAll)
                                .font(DS.Typography.headline)
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(DS.Typography.caption)
                                .accessibilityHidden(true)
                            Spacer()
                        }
                        .padding(.vertical, DS.Spacing.md)
                        .foregroundStyle(theme.accentText)
                        .background((theme.accent).opacity(DS.Opacity.subtle))
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - All Subcategories List Content

/// Widget that displays all subcategories (not limited) in a list format
private struct AllSubcategoriesListContent: View {
    let subcategories: [SubcategorySpendingSummary]
    let currencyCode: String
    var selectedCategoryIDs: Set<PersistentIdentifier> = []
    var selectedSubcategoryIDs: Set<PersistentIdentifier> = []
    var isExpanded: Bool
    var showVariation: Bool = true
    var onToggleExpanded: (() -> Void)?
    var onSelectSubcategory: ((PersistentIdentifier) -> Void)?
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Al cambiar de período, las filas se relevan con el resorte (`RelevoDeFilas`).
    private var movimiento: Bool { Movimiento.activo(reduceMotion: reduceMotion) }

    /// Lo oculto («Sin X») ya llega fuera de `subcategories`: lo recorta el cálculo de la pantalla.
    private var visibleSubcategories: [SubcategorySpendingSummary] {
        return subcategories
    }

    private var displayedSubcategories: [SubcategorySpendingSummary] {
        isExpanded ? visibleSubcategories : Array(visibleSubcategories.prefix(10))
    }

    private var showExpandButton: Bool {
        visibleSubcategories.count > 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            if let maxAmount = displayedSubcategories.map(\.amount).max() {
                ForEach(RelevoDeFilas.conPuesto(displayedSubcategories, movimiento: movimiento)) { fila in
                    let summary = fila.fila
                    let isSelected = summary.persistentID.map { selectedSubcategoryIDs.contains($0) } ?? false
                    let isAnySelected = !selectedSubcategoryIDs.isEmpty

                    // Check if this subcategory belongs to a selected category
                    let belongsToSelectedCategory =
                        selectedCategoryIDs.isEmpty
                        || (summary.category?.persistentModelID).map { selectedCategoryIDs.contains($0) } ?? false

                    // Lo oculto ya llega fuera; se atenúa lo no incluido o lo de otra categoría
                    let shouldDim = (isAnySelected && !isSelected) || !belongsToSelectedCategory

                    Button {
                        if let persistentID = summary.persistentID {
                            onSelectSubcategory?(persistentID)
                        }
                    } label: {
                        SubcategoryRowView(
                            summary: summary,
                            maxAmount: maxAmount,
                            currencyCode: currencyCode,
                            showVariation: showVariation
                        )
                        .opacity(shouldDim ? 0.3 : 1.0)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("distribution_subcategory_row")
                    .transition(.relevoDeFila(puesto: fila.puesto, movimiento: movimiento))
                }

                if showExpandButton {
                    Button {
                        onToggleExpanded?()
                    } label: {
                        HStack {
                            Spacer()
                            Text(isExpanded ? L10n.Action.viewLess : L10n.Action.viewAll)
                                .font(DS.Typography.headline)
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(DS.Typography.caption)
                                .accessibilityHidden(true)
                            Spacer()
                        }
                        .padding(.vertical, DS.Spacing.md)
                        .foregroundStyle(theme.accentText)
                        .background((theme.accent).opacity(DS.Opacity.subtle))
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - Category Row Component

private struct CategoryRowView: View {
    private static let percentFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .percent
        f.maximumFractionDigits = 1
        return f
    }()

    @Environment(AppPreferences.self) private var appPreferences

    let summary: CategorySpendingSummary
    let maxAmount: Double
    let currencyCode: String
    var showVariation: Bool = true
    var showsChevron: Bool = false

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon Circle
            ZStack {
                Circle()
                    .fill(Color(hex: summary.colorHex))
                    .frame(width: 40, height: 40)

                Image(systemName: summary.iconName ?? "tag.fill")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Nombre e importe. Con texto de accesibilidad el importe baja a su línea: en la misma fila se cortaba
                // («S/2,3….00») y el nombre se partía por sílabas (lote 05 de 2.3, zona 35 P3).
                AdaptiveRowStack {
                    Text(summary.name)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                } trailing: {
                    AmountText(
                        value: summary.amount,
                        currencyCode: currencyCode,
                        font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                        isEstimate: summary.isApproximate
                    )
                }

                // Bar and Percentage
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    // Percentage Text + Variation Chip (inline, chip aligned right)
                    HStack(spacing: DS.Spacing.sm) {
                        Text("\(formattedPercentage(summary.percentage)) \(L10n.Statistics.ofExpense)")
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)

                        Spacer()

                        // Variation chip (aligned to right) - only show when showVariation is true
                        if showVariation {
                            VariationChip(variation: summary.variation, size: .small, showNAWhenNil: true)
                        }
                    }

                    // Bar
                    GeometryReader { geo in
                        let width =
                            maxAmount > 0 ? max(0, summary.amount / maxAmount) * geo.size.width : 0

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(DS.Semantic.neutralBackground)
                                .frame(height: 6)

                            Capsule()
                                .fill(Color(hex: summary.colorHex))
                                .frame(width: width, height: 6)
                                .barraViva(maxAmount > 0 ? summary.amount / maxAmount : 0)
                        }
                    }
                    .frame(height: 6)
                }
            }

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
    }

    private func formattedPercentage(_ value: Double) -> String {
        Self.percentFormatter.string(from: NSNumber(value: value / 100.0)) ?? "0%"
    }
}

// MARK: - Subcategory Row Component

/// También la usa el detalle de una categoría (`StatisticsCategoryDetailView`).
struct SubcategoryRowView: View {
    private static let percentFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .percent
        f.maximumFractionDigits = 1
        return f
    }()

    @Environment(AppPreferences.self) private var appPreferences

    let summary: SubcategorySpendingSummary
    let maxAmount: Double
    let currencyCode: String
    var showVariation: Bool = true

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon Circle
            ZStack {
                Circle()
                    .fill(Color(hex: summary.colorHex ?? AppConstants.defaultColorHex))
                    .frame(width: 40, height: 40)

                if let subcategory = summary.subcategory {
                    Image(systemName: subcategory.iconName ?? "list.bullet.indent")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.white)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: summary.isUncategorized ? AppConstants.uncategorizedIconName : "list.bullet.indent")
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.white)
                        .accessibilityHidden(true)
                }
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Nombre e importe. Con texto de accesibilidad el importe baja a su línea: en la misma fila se cortaba
                // («S/2,3….00») y el nombre se partía por sílabas (lote 05 de 2.3, zona 35 P3).
                AdaptiveRowStack {
                    Text(summary.subcategoryName)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                } trailing: {
                    AmountText(
                        value: summary.amount,
                        currencyCode: currencyCode,
                        font: DS.Typography.headline, secondaryFont: DS.Typography.caption
                    )
                }

                // Bar and Percentage
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    // Percentage Text + Variation Chip (inline, chip aligned right)
                    HStack(spacing: DS.Spacing.sm) {
                        Text("\(formattedPercentage(summary.percentageOfTotal)) \(L10n.Statistics.ofExpense)")
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)

                        Spacer()

                        // Variation chip (aligned to right) - only show when showVariation is true
                        if showVariation {
                            VariationChip(variation: summary.variation, size: .small, showNAWhenNil: true)
                        }
                    }

                    // Bar
                    GeometryReader { geo in
                        let width =
                            maxAmount > 0 ? max(0, summary.amount / maxAmount) * geo.size.width : 0

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(DS.Semantic.neutralBackground)
                                .frame(height: 6)

                            Capsule()
                                .fill(Color(hex: summary.colorHex ?? AppConstants.defaultColorHex))
                                .frame(width: width, height: 6)
                                .barraViva(maxAmount > 0 ? summary.amount / maxAmount : 0)
                        }
                    }
                    .frame(height: 6)
                }
            }
        }
    }

    private func formattedPercentage(_ value: Double) -> String {
        Self.percentFormatter.string(from: NSNumber(value: value / 100.0)) ?? "0%"
    }
}

/// Encapsula los onChange de filtros del VM que disparan recálculo, para mantener el body de
/// CategoriesTabView dentro del presupuesto del type-checker de Swift (cadena larga de modifiers).
private struct CategoriesFilterRecalcObservers: ViewModifier {
    @Bindable var viewModel: StatisticsViewModel
    let onRecalc: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: viewModel.detailPeriod) { onRecalc() }
            .onChange(of: viewModel.selectedAccounts) { onRecalc() }
            .onChange(of: viewModel.selectedCategories) { onRecalc() }
            .onChange(of: viewModel.selectedSubcategories) { onRecalc() }
            .onChange(of: viewModel.selectedTags) { onRecalc() }
            .onChange(of: viewModel.selectedCurrencies) { onRecalc() }
            .onChange(of: viewModel.amountCondition) { onRecalc() }
            .onChange(of: viewModel.searchText) { onRecalc() }
            .onChange(of: viewModel.excludedEntitiesKey) { onRecalc() }
            // La naturaleza (ingresos / gastos) NO va aquí: `viewModel.selectedTransactionNatures` es un proxy de
            // `SessionState`, y el body ya la observa (`sessionState.selectedTransactionNatures`) para recolocar la
            // lista y el carrusel antes de recalcular. Observarla dos veces corría `calculateData()` dos veces por toque
            // (ticket `distribucion-recalcula-dos-veces-por-toque-y-sin-debounce`).
    }
}

// MARK: - Detalle de una categoría

/// Las entradas de las tartas, rankings y necesidades de Distribución (`CategoriesTabView.distributionKey`).
struct DistributionKey: Equatable {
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
    let excludedEntitiesKey: StatisticsViewModel.ExcludedEntitiesKey
    let viewModelNatures: Set<TransactionNature>
    let selectedTransactionNatures: Set<TransactionNature>
    let isExpensesOnlyMode: Bool
    let comparisonMode: ComparisonMode
    let allSubcategories: [PersistentIdentifier]
    let currencyCode: String
    let includeGroupTransactionsInStats: Bool
    let firstWeekday: Int
}

/// Las entradas del Sankey de Distribución (`CategoriesTabView.sankeyKey`).
struct DistributionSankeyKey: Equatable {
    let input: StatisticsViewModel.SankeyInputKey
    let dataGeneration: Int
    let scheduledPaymentsSignature: Int
    let currencyCode: String
    let includeGroupTransactionsInStats: Bool
}

/// Lo que Distribución pinta tras `calculateData`.
struct DistributionSnapshot {
    let categorySpending: [CategorySpendingSummary]
    let subcategorySpending: [SubcategorySpendingSummary]
    let tagSpending: [TagSpendingSummary]
    let reparto: RepartoPorComercioYCuenta
    let categoryPieIsApproximate: Bool
    let subcategoryPieIsApproximate: Bool
    let tagPieIsApproximate: Bool
    let needTrendPoints: [NeedTrendPoint]
    let previousCategoryTotal: Double?
    let previousSubcategoryTotal: Double?
    let previousTagTotal: Double?
    let previousNeedTotal: Double?
    let previousNeedAmounts: [SubcategoryNeed: Double]
    let totalAmount: Double
    /// Una copia de lo que el cálculo dejó para el detalle de una categoría: la página la vuelca en la suya al volver.
    let detailSource: CategoryDetailSource
}

/// La categoría abierta en su detalle desde Distribución.
struct CategoryDetailRoute: Hashable, Identifiable {
    let categoryID: PersistentIdentifier
    var id: PersistentIdentifier { categoryID }
}

/// Lo que el último cálculo de Distribución deja para el detalle: los movimientos de la tarta (con los filtros de la
/// pantalla) del período y del anterior. Clase y sin observar a propósito: guardarlos no repinta la pestaña.
final class CategoryDetailSource {
    var current: [TransactionItem] = []
    var previous: [TransactionItem] = []
    var interval: DateInterval?
    var previousInterval: DateInterval?
    var natures: Set<TransactionNature>?
    var adjustment: GroupBridgeStatsAdjustment = .none

    /// Otra instancia con lo mismo: lo que recuerda `StatisticsPageMemory` no puede ser la que el cálculo siguiente
    /// reescribe.
    func copy() -> CategoryDetailSource {
        let other = CategoryDetailSource()
        other.take(self)
        return other
    }

    func take(_ other: CategoryDetailSource) {
        current = other.current
        previous = other.previous
        interval = other.interval
        previousInterval = other.previousInterval
        natures = other.natures
        adjustment = other.adjustment
    }
}
