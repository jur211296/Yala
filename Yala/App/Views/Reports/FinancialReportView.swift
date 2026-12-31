//
//  FinancialReportView.swift
//  Yala
//
//  Main view for the Financial Report with tab-based navigation.
//

import SwiftData
import SwiftUI
import UIKit

struct FinancialReportView: View {

    // MARK: - State

    @State private var viewModel = FinancialReportViewModel()
    @State private var cashFlowViewModel = CashFlowPlanViewModel()
    @State private var showCustomDatePicker = false
    @State private var isPresentingSettings = false
    @State private var showResetConfirmation = false
    @State private var showHorizonConfig = false
    /// El CSV de la Comparativa, para la hoja de compartir.
    @State private var exportedFile: ExportedFile?
    @State private var recalculateTask: Task<Void, Never>?
    /// Whether the app is in background — suppresses recalculation to prevent 0x8BADF00D watchdog kill.
    @State private var isInBackground = false
    /// La Comparativa no calcula mientras no se ve (encargo de fluidez del 20-nov-2026): un cambio de filtro desde el
    /// Flujo de caja o desde otra pestaña la deja pendiente y calcula al aparecer (`FlujoFluidezLogica`).
    @State private var comparativaPendiente = true
    @State private var comparativaGuardadosVistos: Int?
    @State private var comparativaDiaVisto: Date?
    /// El alto de la página, para que el fondo de la cabecera de chips sea el mismo tramo del degradado de la pantalla.
    @State private var reportPageHeight: CGFloat = 0
    /// El ancho de la página, para saber si el título cabe en la barra de navegación (`ReportTitleLogic`).
    @State private var reportPageWidth: CGFloat = 0
    /// Dónde acaba la barra de navegación. Solo se mide con el título propio: con el del sistema cambia en cada fotograma del
    /// scroll y repintaría la página entera.
    @State private var reportPageTop: CGFloat = 0

    // MARK: - Environment

    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    /// `false` con Reportes montado detrás de otra pestaña (`MainTabView` monta las seis páginas).
    @Environment(\.isRootPageShown) private var isRootPageShown

    /// Anchos de las columnas de la tabla (UX 2.2 · L18-3), escalados con el tamaño de texto.
    @ScaledMetric(relativeTo: .caption) private var currentColumnWidth: CGFloat = 96
    @ScaledMetric(relativeTo: .caption) private var changeColumnWidth: CGFloat = 72
    /// La columna del período anterior en ventana ancha (Comparativa simple, 17-nov).
    @ScaledMetric(relativeTo: .caption) private var previousColumnWidth: CGFloat = 96
    /// Ventana ancha: el monto anterior va en su columna. Se lee aquí, fuera de la tabla.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Queries

    @Query(sort: \TransactionItem.date, order: .reverse) private var storedTransactions: [TransactionItem]
    /// Sin lo que espera su borrado con «Deshacer» (`RecordPendingDeletion`): el Informe cuenta lo mismo que el Panel.
    private var transactions: [TransactionItem] { RecordPendingDeletion.shared.visible(storedTransactions) }
    @Query private var accounts: [Account]
    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Query private var allSubcategories: [Subcategory]
    @Query private var tags: [Tag]
    @Query private var storedScheduledPayments: [ScheduledPayment]
    /// Sin el pago que espera su borrado con «Deshacer» (`ScheduledPaymentPendingDeletion`): ni en el Informe ni en el
    /// flujo de caja.
    private var scheduledPayments: [ScheduledPayment] { ScheduledPaymentPendingDeletion.shared.visible(storedScheduledPayments) }

    // MARK: - Preferences

    @Environment(AppPreferences.self) private var appPreferences

    /// Alias for `appPreferences.defaultCurrencyCode.rawValue` — minimizes diff across 7 callsites.
    private var preferredCurrencyCode: String { appPreferences.defaultCurrencyCode.rawValue }

    // MARK: - Tab Visibility

    /// Pestañas visibles: en Solo Gastos, Flujo de Caja se oculta (proyección income-dependiente).
    private var visibleReportTabs: [ReportTab] {
        ReportTab.visibleTabs(expensesOnly: sessionState.isExpensesOnlyMode)
    }

    /// Pestaña efectiva a renderizar: coacciona una selección oculta (`.flujoDeCaja` tras
    /// activar Solo Gastos) a la primera visible → la pantalla nunca queda en blanco.
    private var effectiveReportTab: ReportTab {
        ReportTab.effectiveTab(selected: navigation.selectedReportTab, expensesOnly: sessionState.isExpensesOnlyMode)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            // El scroll de cada pestaña es la raíz, sin nada encima (encargo de fluidez del 20-nov-2026). Con la guía de la
            // Comparativa en un `VStack` por encima del scroll, al lanzar la lista hasta un borde la barra de pestañas
            // se encogía y se desplegaba sin parar y la lista rebotaba sola (medido en vídeo; el Panel, con el scroll de
            // raíz, no lo hacía). La guía va dentro del scroll, como `StatsGuideSlot` en Estadísticas.
            tabContentWithChips
                .yalaScreenBackground()
                .modifier(ReportNavigationTitle(isOwn: ownTitle != nil))
                .prefersToolbarItemsInVerticalBar()
                .toolbar {
                    reportToolbar
                }
        }
        .sheet(isPresented: $showCustomDatePicker) {
            CustomPeriodPickerSheet(
                minDate: transactionDateRange.start,
                maxDate: transactionDateRange.end,
                currentRange: sessionState.customDateRange
            )
        }
        .sheet(isPresented: $viewModel.showFiltersSheet) {
            RecordsFiltersView(recordsViewModel: viewModel)
        }
        .sheet(isPresented: $isPresentingSettings) {
            ProfileView()
        }
        .sheet(item: $exportedFile) { ShareSheet(activityItems: $0.urls) }
        .sheet(isPresented: $cashFlowViewModel.showChartsSheet) {
            if cashFlowViewModel.projection != nil {
                CashFlowChartsSheet(
                    viewModel: cashFlowViewModel,
                    currencyCode: preferredCurrencyCode
                )
            }
        }
        .sheet(isPresented: $showHorizonConfig) {
            CashFlowHorizonSheet(viewModel: cashFlowViewModel)
        }
        .appliesPendingRemoteChanges(sessionState)
        .cashFlowResetDialog(
            isPresented: $showResetConfirmation,
            onReset: { cashFlowViewModel.resetPlan() }
        )
        .onAppear {
            cashFlowViewModel.setContext(modelContext)
        }
        .onDisappear { recalculateTask?.cancel() }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .background, .inactive:
                isInBackground = true
                recalculateTask?.cancel()
                recalculateTask = nil
            case .active:
                // Volver no recalcula lo que no cambió (lote 1 de eficiencia, `VueltaAPrimerPlano`): con la Comparativa a
                // la vista, su frescura decide (pendiente, guardados, día); oculta, la calcula al aparecer.
                VueltaAPrimerPlano.alVolver(
                    "informes",
                    paginaVisible: isRootPageShown && effectiveReportTab == .comparativa,
                    soltarFreno: { isInBackground = false },
                    comprobar: { recalculateComparativaIfNeeded() }
                )
            @unknown default:
                break
            }
        }
        .onChange(of: sessionState.selectedPeriod) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.customDateRange) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.comparisonMode) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedAccountIDs) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedCategoryIDs) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedSubcategoryIDs) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedTags) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedNeeds) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedTransactionNatures) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.selectedCurrencies) { _, _ in scheduleRecalculate() }
        // Lo oculto («Sin X») también cambia el informe; antes vivía en los mismos conjuntos que lo incluido.
        .onChange(of: sessionState.excludedFilterSets) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.dataVersion) { _, _ in scheduleRecalculate() }
        .onChange(of: viewModel.groupingState.activeDimensions) { _, _ in scheduleRecalculate() }
        .onChange(of: transactions.count) { _, _ in scheduleRecalculate() }
        .onChange(of: appPreferences.defaultCurrencyCode) { _, _ in scheduleRecalculate() }
        .onChange(of: sessionState.formattingVersion) { _, _ in scheduleRecalculate() }
    }

    // MARK: - Navigation Chips

    /// Las pestañas con la barra de chips en su entorno: cada scroll la monta como cabecera fija con
    /// `ReportChipsHeaderStack` (encargo del 24-nov-2026). Ni `safeAreaBar` ni `safeAreaInset`: colgada bajo la barra de
    /// navegación, la barra de chips saltaba 52 pt con cada cambio entre título grande y compacto, y a mitad de camino
    /// el título y toda la parte de arriba entraban en un vaivén (vídeo de Jürgen del 23-nov, iPhone).
    private var tabContentWithChips: some View {
        tabContent
            .environment(\.reportChipsHeader, chipsHeader)
            .environment(\.reportOwnTitle, ownTitle)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { reportPageWidth = $0 }
            .onGeometryChange(for: CGFloat.self) { [isOwn = ownTitle != nil] proxy in
                isOwn ? proxy.frame(in: .global).minY : 0
            } action: { reportPageTop = $0 }
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.frame(in: .global).maxY + proxy.safeAreaInsets.bottom
            } action: { reportPageHeight = $0 }
    }

    /// El título, cuando no cabe en la línea que le da la barra de navegación; `nil` si cabe y lo pinta el sistema.
    private var ownTitle: ReportOwnTitle? {
        ReportTitleLogic.fontSize(title: L10n.Report.title, pageWidth: reportPageWidth, typeSize: dynamicTypeSize)
            .map { ReportOwnTitle(text: L10n.Report.title, fontSize: $0, pageTop: reportPageTop) }
    }

    /// Con una sola pestaña visible (Solo Gastos) no hay barra: el contenido arranca arriba, sin reservar sitio.
    private var chipsHeader: ReportChipsHeader? {
        guard visibleReportTabs.count > 1 else { return nil }
        return ReportChipsHeader(bar: AnyView(navigationChipsBar), pageHeight: reportPageHeight)
    }

    /// Con una sola pestaña visible (Solo Gastos) la barra de chips sobra → se omite
    /// (sin reservar espacio). El condicional vive aquí, no en el `body`, para no
    /// cargar el presupuesto del type-checker del `body`.
    @ViewBuilder
    private var navigationChipsBar: some View {
        if visibleReportTabs.count > 1 {
            VStack(spacing: DS.Spacing.sm) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.Spacing.sm) {
                        ForEach(visibleReportTabs) { tab in
                            navigationChipButton(for: tab)
                        }
                    }
                    .padding(.horizontal, DS.Spacing.lg)
                    .scrollTargetLayout()
                }
                .fadesTowardVerticalBar()
                .scrollTargetBehavior(.viewAligned)
                // El cristal del chip pulsado se hinchaba fuera del scroll y salía cortado en recto (card nawy). Cabe en
                // el `DS.Spacing.sm` de arriba y abajo, el mismo aire que `navigationChipsInset` da en Estadísticas.
                .scrollClipDisabled()
            }
            .padding(.vertical, DS.Spacing.sm)
        }
    }

    private func navigationChipButton(for tab: ReportTab) -> some View {
        NavigationChipButton(
            title: tab.title, icon: tab.icon, isSelected: effectiveReportTab == tab, showsTitleWhenUnselected: true
        ) {
            navigation.selectedReportTab = tab
        }
        .accessibilityIdentifier("report_chip_\(tab.rawValue)")
    }

    // MARK: - Tab Content

    @ViewBuilder
    private var tabContent: some View {
        switch effectiveReportTab {
        case .comparativa:
            comparativaContent
        case .flujoDeCaja:
            cashFlowContent
        }
    }

    // MARK: - Comparativa

    private var comparativaContent: some View {
        // Los dos nombres, una vez por pasada: la cabecera, la frase y cada fila los leían por su cuenta (YAL-913).
        let nombres = nombresDePeriodos
        return ScrollView(.vertical, showsIndicators: false) {
            // Los márgenes de `scrollViewGlassEdges` no van con la barra de chips, que pone los suyos.
            ReportChipsHeaderStack(horizontalBleed: DS.Spacing.lg) {
                VStack(spacing: DS.Spacing.xl) {
                    // La guía de primera visita, primera pieza del scroll: se va con el contenido al desplazar. El Flujo de
                    // caja no lleva guía (UX 2.2 · L5-6, opción A): ya trae su «¿Qué es el flujo de caja?».
                    ContextualGuideBanner.comparative()
                        .padding(.horizontal, DS.Spacing.lg)
                    filterBar
                    comparisonHeader(nombres)
                    GroupingChipsBar(state: $viewModel.groupingState)
                    accountCardGroupingPicker

                    if viewModel.hasData {
                        allTimeCard
                        pivotTable(nombres)

                        // «Te quedó» (= neto con signo) no aplica en Solo Gastos (sin ingresos);
                        // el comparativo de gasto ya está en la fila raíz "Gastos" del pivot.
                        if !sessionState.isExpensesOnlyMode {
                            NetFlowSummaryView(
                                currentAmount: viewModel.netFlowCurrent,
                                previousAmount: viewModel.netFlowPrevious,
                                variation: viewModel.netFlowVariation,
                                currencyCode: preferredCurrencyCode,
                                showsComparison: viewModel.supportsComparison,
                                previousPeriodName: nombres.comparado?.inSentence ?? "",
                                previousIsDayRange: nombres.comparado?.isDayRange ?? false,
                                currentIsApproximate: viewModel.netFlowCurrentIsApproximate,
                                previousIsApproximate: viewModel.netFlowPreviousIsApproximate
                            )
                        }
                    } else {
                        emptyState
                            .padding(.top, DS.Spacing.xxl)
                    }
                }
                .padding(.top, DS.Spacing.sm)
                .yalaSafeBottomPadding()
                // Ventana ancha: la Comparativa a 700 pt, centrada (decisión 7 de la revisión 2.3).
                .readableColumn()
            }
        }
        .scrollViewGlassEdges()
        // Al entrar (o volver desde el Flujo de caja o desde otra pestaña), calcula solo si quedó algo pendiente.
        .onAppear { recalculateComparativaIfNeeded() }
        .onChange(of: isRootPageShown) { _, shown in if shown { recalculateComparativaIfNeeded() } }
    }

    /// «Por tarjeta · Por línea» (entrega 4): solo con la agrupación por cuenta puesta y alguna tarjeta con líneas. El
    /// `onChange` cuelga de aquí y no del `body`, que está al límite del type-checker.
    @ViewBuilder
    private var accountCardGroupingPicker: some View {
        if viewModel.hasAccountCards && viewModel.groupingState.isActive(.cuenta) {
            AccountCardGroupingPicker(selection: $viewModel.accountCardGrouping)
                .onChange(of: viewModel.accountCardGrouping) { _, _ in recalculate() }
        }
    }

    private var pivotColumnWidths: PivotColumnWidths {
        PivotColumnWidths(current: currentColumnWidth, change: changeColumnWidth, previous: previousColumnWidth)
    }

    /// El período que se mira y el tramo con el que se compara, como se escriben en la Comparativa.
    private struct NombresDePeriodos {
        let actual: ComparativeLabelsLogic.Name
        let comparado: ComparativeLabelsLogic.Name?
    }

    private var nombresDePeriodos: NombresDePeriodos {
        NombresDePeriodos(actual: currentPeriodName, comparado: comparedPeriodName)
    }

    /// El nombre del período que se mira («Octubre»; en curso, el tramo que entra: «1–7 nov», decisión 32 de 2.3).
    private var currentPeriodName: ComparativeLabelsLogic.Name {
        ComparativeLabelsLogic.currentName(
            period: viewModel.detailPeriod,
            customRange: viewModel.customDateRange,
            mode: viewModel.supportsComparison ? sessionState.comparisonMode : nil
        )
    }

    /// El nombre del tramo con el que se compara («setiembre», «1–21 sept»); `nil` en «Todo el tiempo».
    private var comparedPeriodName: ComparativeLabelsLogic.Name? {
        guard viewModel.supportsComparison else { return nil }
        return ComparativeLabelsLogic.comparedName(
            period: viewModel.detailPeriod,
            mode: sessionState.comparisonMode,
            customRange: viewModel.customDateRange,
            dataEnd: nil // hasta hoy
        )
    }

    /// El monto anterior en su propia columna solo en ventana ancha; en el iPhone, debajo del actual.
    private var showsPreviousColumn: Bool { horizontalSizeClass == .regular }

    private func pivotTable(_ nombres: NombresDePeriodos) -> some View {
        LazyVStack(spacing: DS.Spacing.none) {
            if let comparado = nombres.comparado {
                PivotHeaderRow(
                    currentName: nombres.actual.column,
                    previousName: comparado.column,
                    widths: pivotColumnWidths,
                    showsPreviousColumn: showsPreviousColumn
                )
                Divider()
            }
            ForEach(viewModel.flattenedRows) { row in
                PivotRowView(
                    node: row.node,
                    level: row.level,
                    preferredCurrency: preferredCurrencyCode,
                    showsComparison: viewModel.supportsComparison,
                    widths: pivotColumnWidths,
                    showsPreviousColumn: showsPreviousColumn,
                    currentPeriodName: nombres.actual.inSentence,
                    previousPeriodName: nombres.comparado?.inSentence ?? "",
                    previousIsDayRange: nombres.comparado?.isDayRange ?? false,
                    previousPeriodColumnName: nombres.comparado?.column ?? ""
                )

                if row.id != viewModel.flattenedRows.last?.id {
                    Divider()
                        .padding(.leading, DS.Spacing.lg + CGFloat(max(0, row.level - 1)) * (DS.Spacing.lg / 2))
                }
            }
        }
        .solidCard()
    }

    // MARK: - Cash Flow

    @ViewBuilder
    private var cashFlowContent: some View {
        if transactions.isEmpty {
            ScrollView {
                ReportChipsHeaderStack {
                    // El flujo de caja no tiene período: su vacío no dice «en este período» (lote 08 de 2.3).
                    emptyState(message: L10n.Report.cashFlowNoDataDescription)
                        .padding(.top, DS.Spacing.xxl)
                }
            }
        } else if cashFlowViewModel.hasPlan {
            CashFlowTableView(
                viewModel: cashFlowViewModel,
                transactions: transactions,
                categories: categories,
                scheduledPayments: scheduledPayments,
                accounts: accounts,
                currencyCode: preferredCurrencyCode
            )
        } else {
            CashFlowSetupView(
                viewModel: cashFlowViewModel,
                transactions: transactions,
                scheduledPayments: scheduledPayments,
                categories: categories,
                accounts: accounts,
                currencyCode: preferredCurrencyCode
            )
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var reportToolbar: some ToolbarContent {
        // Lienzo «Una sola Yala» (Flujo de caja): las gráficas y «⋯» van cada uno en su botón, como en Registros, y no
        // juntos en una sola cápsula.
        if effectiveReportTab == .flujoDeCaja && cashFlowViewModel.hasPlan {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    cashFlowViewModel.showChartsSheet = true
                } label: {
                    Image(systemName: "chart.bar.xaxis")
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thToolbarIcon)
                }
                .accessibilityLabel(L10n.Accessibility.cashFlowChart)
                .accessibilityIdentifier("cashflow_charts_button")
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showHorizonConfig = true
                    } label: {
                        Label(L10n.CashFlowPlan.configureHorizon, systemImage: "calendar.badge.clock")
                    }
                    .accessibilityIdentifier("cashflow_configure_horizon")
                    Divider()
                    Button(role: .destructive) {
                        showResetConfirmation = true
                    } label: {
                        Label(L10n.CashFlowPlan.resetPlan, systemImage: "arrow.counterclockwise")
                    }
                    .accessibilityIdentifier("cashflow_reset_plan")
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thToolbarIcon)
                }
                .accessibilityIdentifier("cashflow_more_menu")
            }
        } else if effectiveReportTab == .comparativa {
            // Con título y no solo el icono: si no cabe en la barra vertical del Duo, pasa al menú «···».
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: shareComparison) {
                    Label(L10n.Export.exportToCSV, systemImage: "square.and.arrow.up")
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thToolbarIcon)
                }
                .disabled(!viewModel.hasData)
                .accessibilityIdentifier("report_share_csv")
            }
            .overflowsFirst()
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.showFiltersSheet = true
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thToolbarIcon)
                }
                .accessibilityLabel(L10n.Filters.title)
                .filterBadge(isActive: viewModel.userFilterCount(isExpensesOnlyMode: sessionState.isExpensesOnlyMode) > 0)
            }
        }

        ToolbarSpacer(.fixed, placement: .topBarTrailing)

        ProfileToolbarItem {
            isPresentingSettings = true
        }
    }

    /// La tabla tal como se ve, en un archivo que se abre en Excel o Numbers (EST-58, YAL-891).
    private func shareComparison() {
        let neto = sessionState.isExpensesOnlyMode ? nil : ComparativaCSV.Neto(
            actual: viewModel.netFlowCurrent, anterior: viewModel.netFlowPrevious,
            variacion: viewModel.netFlowVariation, divisa: preferredCurrencyCode)
        let texto = ComparativaCSV.texto(
            filas: viewModel.flattenedRows.map { ComparativaCSV.Fila($0, divisaPrincipal: preferredCurrencyCode) },
            neto: neto,
            periodo: currentPeriodName.column,
            periodoAnterior: comparedPeriodName?.column,
            textos: .deLaApp)
        do {
            exportedFile = ExportedFile(urls: [try ComparativaCSV.escribir(texto, nombre: ReportTab.comparativa.title)])
        } catch {
            #if DEBUG
            print("FinancialReportView: Error al exportar la Comparativa: \(error)")
            #endif
        }
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        FilterControlBar(
            periodSelector: TrendsPeriodMenu(
                selectedPeriod: viewModel.detailPeriod,
                customDateRange: viewModel.customDateRange,
                onSelect: { period in
                    viewModel.detailPeriod = period
                },
                onCustomTapped: {
                    showCustomDatePicker = true
                },
                offersPayCycle: true,
                showsPayCycleDates: true,
                datesAlignment: .leading
            ),
            viewModel: viewModel,
            accounts: accounts,
            categories: categories,
            allSubcategories: allSubcategories,
            tags: tags,
            animationValue: viewModel.detailPeriod,
            onFilterChange: { scheduleRecalculate() }
        ) {
            EmptyView()
        }
    }

    // MARK: - Con qué se compara (L18-3) y «Todo el tiempo» (L18-2)

    /// «Octubre comparado con setiembre» y los dos chips en palabras. En la Comparativa sustituye a la frase-menú de
    /// Estadísticas (decisión de la variante 3: frase arriba y chips).
    @ViewBuilder
    private func comparisonHeader(_ nombres: NombresDePeriodos) -> some View {
        if let compared = nombres.comparado {
            ReportComparisonHeader(
                heading: ComparativeLabelsLogic.heading(current: nombres.actual, compared: compared),
                // Con o sin «Mostrar variaciones»: en la Comparativa elegir con qué comparar no depende de ese ajuste.
                showsChips: PreviousPeriodHelper.isSelectorVisible(for: viewModel.detailPeriod),
                previousTitle: ComparativeLabelsLogic.previousChipTitle(for: viewModel.detailPeriod),
                yearAgoTitle: L10n.UXL18.chipYearAgo(
                    ComparativeLabelsLogic.yearAgoChipName(period: viewModel.detailPeriod, customRange: viewModel.customDateRange)
                )
            )
        }
    }

    /// En «Todo el tiempo» no hay nada con qué comparar: una tarjeta lleva en un toque a un mes que sí lo tiene.
    @ViewBuilder
    private var allTimeCard: some View {
        if viewModel.detailPeriod == .allTime {
            ReportAllTimeCompareCard { period in
                viewModel.detailPeriod = period
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        emptyState(message: L10n.Report.noDataDescription)
    }

    private func emptyState(message: String) -> some View {
        YalaEmptyState(
            icon: "tablecells",
            title: L10n.Report.noData,
            message: message
        )
    }

    // MARK: - Helpers

    private var transactionDateRange: (start: Date, end: Date) {
        let start = transactions.last?.date ?? Date.now
        let end = transactions.first?.date ?? Date.now
        return (start, end)
    }

    private func scheduleRecalculate() {
        // Sin la Comparativa a la vista no se calcula: queda pendiente para cuando aparezca.
        comparativaPendiente = true
        guard effectiveReportTab == .comparativa, isRootPageShown else { return }
        guard !isInBackground else { return }
        guard UIApplication.shared.applicationState == .active else { return }
        recalculateTask?.cancel()
        recalculateTask = Task {
            do {
                try await Task.sleep(for: .milliseconds(150))
            } catch { return }
            recalculate()
        }
    }

    /// Al aparecer la Comparativa: calcula si quedó pendiente, si se guardó algo desde la última vez o si cambió el día.
    private func recalculateComparativaIfNeeded() {
        let debe = FlujoFluidezLogica.comparativaDebeCalcular(
            pendiente: comparativaPendiente,
            guardadosVistos: comparativaGuardadosVistos,
            guardadosAhora: StoreSaveCounter.shared.count,
            diaVisto: comparativaDiaVisto,
            diaAhora: Calendar.current.startOfDay(for: .now)
        )
        guard debe else { return }
        recalculateTask?.cancel()
        recalculate()
    }

    private func recalculate() {
        comparativaPendiente = false
        comparativaGuardadosVistos = StoreSaveCounter.shared.count
        comparativaDiaVisto = Calendar.current.startOfDay(for: .now)
        FlujoFluidezMedida.medir(.comparativaCalcular) {
        viewModel.calculateReport(
            transactions: transactions,
            accounts: accounts,
            preferredCurrency: preferredCurrencyCode,
            allTags: tags,
            context: modelContext
        )
        }
    }
}

// MARK: - Cash Flow Reset Dialog Modifier

private struct CashFlowResetDialogModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onReset: () -> Void

    // Alerta y no `confirmationDialog`: en iOS 26 el diálogo salía como un globo anclado a media pantalla, sin
    // «Cancelar» a la vista (medido en el simulador, lote 18), y reiniciar borra todas las líneas y ajustes.
    func body(content: Content) -> some View {
        content
            .alert(
                L10n.CashFlowPlan.resetPlan,
                isPresented: $isPresented
            ) {
                Button(L10n.CashFlowPlan.resetPlan, role: .destructive) {
                    onReset()
                }
                .accessibilityIdentifier("cashflow_reset_confirm")
                Button(L10n.Action.cancel, role: .cancel) {}
                    .accessibilityIdentifier("cashflow_reset_cancel")
            } message: {
                Text(L10n.CashFlowPlan.resetConfirmation)
            }
    }
}

extension View {
    func cashFlowResetDialog(isPresented: Binding<Bool>, onReset: @escaping () -> Void) -> some View {
        modifier(CashFlowResetDialogModifier(isPresented: isPresented, onReset: onReset))
    }
}

// MARK: - El título cuando no cabe en la barra

/// El título grande de la barra de navegación es de una línea: con texto de accesibilidad «Reportes financieros» salía
/// «Reportes fi…» (YAL-816). Si no cabe, lo pinta el contenido, arriba del todo y en las líneas que haga falta; si cabe, lo
/// sigue pintando la barra y no cambia nada.
enum ReportTitleLogic {
    /// El margen que la barra deja a cada lado del título: 16 pt, y 20 en los iPhone grandes.
    static func sideMargin(pageWidth: CGFloat) -> CGFloat { pageWidth < 414 ? 16 : 20 }

    /// El tamaño del título propio, o `nil` si cabe en la barra. Encoge solo si una palabra suelta no cabe a lo ancho
    /// («Finanzberichte» en un iPhone SE con el texto al máximo): partida por la mitad no se lee.
    static func fontSize(title: String, pageWidth: CGFloat, typeSize: DynamicTypeSize) -> CGFloat? {
        let room = pageWidth - sideMargin(pageWidth: pageWidth) * 2
        guard room > 0 else { return nil }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))
        let size = UIFont.preferredFont(forTextStyle: .largeTitle, compatibleWith: traits).pointSize
        guard width(of: title, size: size) > room else { return nil }
        let words = title.split(separator: " ").map(String.init)
        var fitting = size
        while fitting > 1, words.contains(where: { width(of: $0, size: fitting) > room }) { fitting -= 1 }
        return fitting
    }

    static func width(of text: String, size: CGFloat) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .bold)]).width
    }
}

struct ReportOwnTitle: Equatable {
    let text: String
    let fontSize: CGFloat
    /// Dónde acaba la barra de navegación, en coordenadas de la ventana.
    let pageTop: CGFloat
}

extension EnvironmentValues {
    /// `nil` fuera de Reportes o si el título cabe en la barra de navegación.
    @Entry var reportOwnTitle: ReportOwnTitle?
}

/// El título de la barra: grande, como siempre, o ninguno si lo pinta el contenido. Con el propio la barra tiene un alto
/// fijo, así que no hay umbral entre título grande y compacto en el que rebotar.
private struct ReportNavigationTitle: ViewModifier {
    let isOwn: Bool

    func body(content: Content) -> some View {
        content
            .navigationTitle(L10n.Report.title)
            .navigationBarTitleDisplayMode(isOwn ? .inline : .large)
            .toolbar(removing: isOwn ? .title : nil)
    }
}

private struct ReportOwnTitleView: View {
    let title: ReportOwnTitle

    var body: some View {
        Text(title.text)
            // A11Y-DT: el tamaño del título grande de la barra con este tamaño de texto, medido en `ReportTitleLogic`.
            .font(.system(size: title.fontSize, weight: .bold))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, DS.Spacing.sm)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("report_own_title")
            // Se apaga al llegar a la barra: ahí se fija la cabecera de chips, y su fondo la quitaría de golpe.
            .visualEffect { [top = title.pageTop] content, proxy in
                content.opacity(min(1, max(0, (proxy.frame(in: .global).maxY - top) / 48)))
            }
    }
}

// MARK: - Cabecera de chips dentro del scroll

/// La barra «Comparativa / Flujo de caja» y el alto de la página, que `FinancialReportView` deja en el entorno de sus
/// pestañas.
struct ReportChipsHeader {
    let bar: AnyView
    let pageHeight: CGFloat
}

extension EnvironmentValues {
    /// `nil` fuera de Reportes o con una sola pestaña visible.
    @Entry var reportChipsHeader: ReportChipsHeader?
}

/// El contenido de una pestaña de Reportes con la barra de chips como cabecera fija DENTRO de su scroll (encargo del
/// 24-nov-2026). Se usa como primer hijo del `ScrollView` de cada pestaña.
///
/// Por qué no una barra de la pantalla: colgada bajo la barra de navegación (`safeAreaBar` o `safeAreaInset`), su sitio
/// depende de si el título está grande o compacto, y al moverse cambia el área segura del scroll, que es justo lo que
/// UIKit mira para decidir el título. Sostenido en ese umbral, el título y toda la parte de arriba saltaban 52 pt una y
/// otra vez. Dentro del scroll, el título se pliega como en el Panel y la barra no toca el área segura. El título que no
/// cabe en la barra de navegación va también aquí dentro, por lo mismo (`ReportTitleLogic`).
///
/// La cabecera lleva debajo el mismo tramo del fondo de la pantalla, desde arriba del todo: fija, tapa las filas que
/// pasan por detrás y por encima de ella (S2 del replanteo del flujo de caja, 18-nov-2026: no se leen detrás de las
/// cápsulas). El título grande y los botones se pintan por encima de ese fondo.
struct ReportChipsHeaderStack<Content: View>: View {
    /// Lo que el scroll mete de margen lateral y la barra no debe heredar (`scrollViewGlassEdges`).
    var horizontalBleed: CGFloat = 0
    @ViewBuilder let content: Content

    @Environment(\.reportChipsHeader) private var header
    @Environment(\.reportOwnTitle) private var ownTitle

    var body: some View {
        VStack(spacing: DS.Spacing.none) {
            // Va fuera de la cabecera fija, así que se va con el contenido, y por encima de su fondo, que llega hasta arriba.
            if let ownTitle {
                ReportOwnTitleView(title: ownTitle)
                    .padding(.horizontal, DS.Spacing.lg - horizontalBleed)
                    .zIndex(1)
            }
            LazyVStack(spacing: DS.Spacing.none, pinnedViews: [.sectionHeaders]) {
                Section {
                    content
                } header: {
                    if let header {
                        header.bar
                            .padding(.horizontal, -horizontalBleed)
                            .background { ReportChipsHeaderBackground(pageHeight: header.pageHeight) }
                    }
                }
            }
        }
    }
}

/// El fondo de la pantalla entre su borde de arriba y el de abajo de la cabecera, colocado en su sitio: el mismo
/// degradado que `yalaScreenBackground`, así que en reposo no se ve y fija tapa lo que pasa por detrás.
private struct ReportChipsHeaderBackground: View {
    let pageHeight: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            // El degradado del tema claro acaba en un índigo al 10 %: la pantalla lo pinta sobre el fondo del sistema, y
            // aquí también, o las filas se leerían a través.
            PanelBackgroundView(ignoredEdges: [])
                .background(Color(uiColor: .systemBackground))
                .frame(width: frame.width, height: max(pageHeight, frame.maxY), alignment: .top)
                .frame(width: frame.width, height: max(frame.maxY, 0), alignment: .top)
                .clipped()
                .offset(y: -frame.minY)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

