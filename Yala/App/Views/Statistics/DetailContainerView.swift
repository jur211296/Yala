//
//  DetailContainerView.swift
//  Yala
//
//  Unified container for Trends, Categories, and Records with shared navigation.
//  Located in Statistics as it's the primary drill-down view from the Statistics tab.
//

import SwiftData
import SwiftUI

// MARK: - Detail Container View

/// Unified container view providing chip-based navigation between Trends, Categories, and Records.
/// Uses extracted TrendsTabView and CategoriesTabView components for their respective content.
struct DetailContainerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    /// `false` con Estadísticas montada detrás de otra pestaña: al volver a primer plano no calcula (lote 1 de eficiencia).
    @Environment(\.isRootPageShown) private var isRootPageShown
    /// Size class de la ventana: en ancha el chip Registros abre el registro en un panel al lado de la lista.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - ViewModels
    /// Las mismas claves que leen las guías de las cuatro pestañas (`ContextualGuideBanner.insights()`…), como hace
    /// PanelView con la suya: cerrar una tiene que animar también lo de debajo (card oxyr).
    @AppStorage("guide.insights.dismissed") private var insightsGuideDismissed = false
    @AppStorage("guide.trends.dismissed") private var trendsGuideDismissed = false
    @AppStorage("guide.categories.dismissed") private var categoriesGuideDismissed = false
    @AppStorage("guide.records.dismissed") private var recordsGuideDismissed = false

    /// Las cuatro juntas: así el valor cambia al cerrar una guía y no al cambiar de chip, que va en seco.
    private var statisticsGuidesDismissed: [Bool] {
        [insightsGuideDismissed, trendsGuideDismissed, categoriesGuideDismissed, recordsGuideDismissed]
    }

    @State private var dataViewModel = DetailContainerViewModel()
    @State private var recordsViewModel: RecordsViewModel
    @State private var trendsViewModel: StatisticsViewModel
    @State private var insightsViewModel = InsightsViewModel()
    /// «Tu dinero hoy» ya calculado, para los heros de las cuatro páginas (`StatsMoneyTodayMemory`).
    @State private var moneyTodayMemory = StatsMoneyTodayMemory()
    /// El filtrado que comparten las tarjetas de Tendencias y Distribución (YAL-912).
    @State private var filtrado = FiltradoDeEstadisticas()

    // MARK: - Navigation State

    /// Las pestañas montadas y la que se ve. Chip y página cambian juntos (`StagedTabPages`, card pjum): la nueva se
    /// monta invisible debajo y, ya montada, la fila y la página cambian en el mismo movimiento.
    @State private var pages = StagedTabSelection<DetailViewTab>(.records)
    private var selectedTab: DetailViewTab { pages.shown }

    // MARK: - UI State

    @State private var showDeleteConfirmation = false
    @State private var showBulkEditSheet = false
    @State private var isPresentingSettings = false
    /// La salida de lo que falta para registrar, pedida por la fila del hero o por el flotante (card 7jfp).
    @State private var missingStepExit: MissingStepExit?
    @State private var recalculateTask: Task<Void, Never>?
    @State private var pendingReload = false
    @State private var isInBackground = false
    /// La pasada de cálculo de las cuatro pestañas (y la firma de la Salud Financiera, que vive con ella).
    @State private var recalculation = StatisticsRecalculation()
    /// Ya hubo una pasada completa: hasta entonces las pestañas enseñan el esqueleto (G1 de la decisión 28).
    @State private var hasCalculatedOnce = false
    /// Lo que leyó la última pasada completa: entrar sin que nada cambie no recalcula (`StatisticsEntryFreshness`).
    @State private var lastCalculationStamp: StatisticsCalculationStamp?
    /// El período de las cifras que se ven: el de la última pasada completa. Mientras no coincide con el elegido, están
    /// pendientes (`StatsHeroPendingLogic`; barrido de la build 8).
    @State private var calculatedPeriod: StatsHeroPeriodKey?
    /// Lo que tardó la última pasada: si fue larga, al cambiar de período la cifra grande espera atenuada
    /// (`RelevoDePeriodo`).
    @State private var ultimaPasada: Duration?
    /// Hay una pasada pedida que aún no terminó (en su espera, a medias o cancelada al salir).
    @State private var calculationInFlight = false
    /// La persona ya entró alguna vez. La página está montada desde el arranque y sus observadores piden pasadas aunque
    /// nunca se haya abierto (cambiar el período en el Panel): sin entrar, esas pasadas no cargan el histórico.
    @State private var hasEnteredOnce = false
    /// La pasada que está corriendo ahora (su espera o sus tramos); `nil` en cuanto sale, por donde salga.
    @State private var liveCalculationID: UUID?
    /// Ancho del chip Registros: decide si lista y registro abierto caben lado a lado.
    @State private var recordsWidth: CGFloat = 0
    private let isFromSearch: Bool  // Skip session sync when coming from global search

    @Environment(AppPreferences.self) private var appPreferences

    @State private var showAIConsentAlert = false
    @State private var pendingAIInput: PendingAIInput = .voice

    /// Voice recording sheet
    @State private var showVoiceRecording = false

    /// Image selection sheet
    @State private var showImageSelection = false

    /// Upgrade prompt sheets for Pro features
    @State private var showUpgradeForVoice = false
    @State private var showUpgradeForImage = false

    /// Chat Assistant
    @State private var showChatSheet = false
    @State private var showUpgradeForChat = false
    @State private var showChatConsentAlert = false
    @State private var showYalaAIOnboarding = false
    @State private var pendingOpenChatAfterOnboarding = false

    // MARK: - Pro Feature Gates

    private var isVoiceLocked: Bool {
        !FeatureGateService.shared.canAccess(.voiceInput)
    }

    private var isImageLocked: Bool {
        !FeatureGateService.shared.canAccess(.imageInput)
    }

    /// Check if voice input can be used (requires accounts and subcategories)
    private var canUseVoiceInput: Bool {
        dataViewModel.canUseVoiceInput
    }

    /// El «+» flota siempre, salvo en modo selección, revisando repetidos (ahí se revisa, no se apunta) o con
    /// el registro abierto encima de la lista.
    private var showsFloatingActions: Bool {
        !recordsViewModel.isSelectionMode && !recordsViewModel.duplicateModeActive && !recordPaneCoversList
    }

    /// Lo que falta para registrar, desde el flotante: la misma salida que la fila (card 7jfp).
    private func resolveMissingStep() {
        switch dataViewModel.quickActionsState {
        case .needsAccount: missingStepExit = .createAccount
        case .needsCategories: createCategories()
        case .ready: break
        }
    }

    /// «Crear categorías»: crea las de siempre, o abre Ajustes › Categorías si ya hay propias (como el Panel).
    private func createCategories() {
        switch dataViewModel.createCategoriesAction() {
        case .seedDefaults: DS.Haptic.success()
        case .openCategoriesSettings: missingStepExit = .categoriesSettings
        }
    }

    // MARK: - Initialization

    /// El `RecordsViewModel` de Estadísticas. Fuera de una búsqueda arranca en «Este mes» y sin filtros; desde una
    /// búsqueda respeta su período (`.allTime`) y su texto.
    static func makeRecordsViewModel(context: RecordsFilterContext = .empty) -> RecordsViewModel {
        var cleanContext = context
        if !context.isFromSearch {
            cleanContext.period = .thisMonth
            cleanContext.accountID = nil
            cleanContext.categoryID = nil
            cleanContext.need = nil
        }
        return RecordsViewModel(context: cleanContext)
    }

    /// `recordsViewModel` lo pasa quien monta la pila (`StatisticsView`, con `makeRecordsViewModel(context:)`), y es
    /// quien presenta la hoja de «Nuevo registro» que su `showNewTransaction` pide: esta vista no la presenta
    /// (ticket `external-entry-panel-link-loses-the-typed-amount-intermittently`). Obligatorio a propósito: un
    /// llamador que creara aquí el suyo dejaría «Nuevo registro» sin hoja.
    init(
        context: RecordsFilterContext = .empty,
        initialTab: DetailViewTab = .insights,
        recordsViewModel: RecordsViewModel
    ) {
        self.isFromSearch = context.isFromSearch
        _recordsViewModel = State(initialValue: recordsViewModel)

        let initialMetric: TrendMetric = SessionState.shared.isExpensesOnlyMode ? .expense : .balance
        let trendsContext = StatisticsContext(
            initialMetric: initialMetric,
            period: .thisMonth,
            accountID: nil,
            categoryID: nil,
            subcategoryName: nil,
            need: nil,
            dateInterval: nil
        )
        _trendsViewModel = State(initialValue: StatisticsViewModel(context: trendsContext))
        _pages = State(initialValue: StagedTabSelection(initialTab))
    }

    // MARK: - Body

    var body: some View {
        mainContent
            .prefersToolbarItemsInVerticalBar()
            .toolbar {
                if recordsViewModel.isSelectionMode {
                    selectionModeToolbar
                } else {
                    normalModeToolbar
                }
            }
            .navigationBarBackButtonHidden(recordsViewModel.isSelectionMode)
            .tint(.primary)
            .modifier(
                DetailContainerSheets(
                    recordsViewModel: recordsViewModel,
                    trendsViewModel: trendsViewModel,
                    showDeleteConfirmation: $showDeleteConfirmation,
                    showBulkEditSheet: $showBulkEditSheet,
                    isPresentingSettings: $isPresentingSettings,
                    showVoiceRecording: $showVoiceRecording,
                    showImageSelection: $showImageSelection,
                    showUpgradeForVoice: $showUpgradeForVoice,
                    showUpgradeForImage: $showUpgradeForImage,
                    showChatSheet: $showChatSheet,
                    showUpgradeForChat: $showUpgradeForChat,
                    showChatConsentAlert: $showChatConsentAlert,
                    showYalaAIOnboarding: $showYalaAIOnboarding,
                    pendingOpenChatAfterOnboarding: $pendingOpenChatAfterOnboarding,
                    showAIConsentAlert: $showAIConsentAlert,
                    pendingAIInput: $pendingAIInput,
                    modelContext: modelContext,
                    recalculateData: recalculateData,
                    reloadAndRecalculate: reloadAndRecalculate
                )
            )
            // «Editar» del aviso tras guardar abre el registro con la hoja de editar de Estadísticas (UX 2.2 · L2-5).
            .environment(\.savedRecordEditorOpener, recordsViewModel.savedRecordEditorOpener)
            .appliesPendingRemoteChanges(sessionState)
            // Menú contextual de las filas de Registros: confirmación de borrado y selector de categoría.
            .modifier(RecordRowActionsPresenter(viewModel: recordsViewModel))
            // G1 de la decisión 28: entrar ya no calcula aquí. Con diez años de datos el cálculo síncrono del `onAppear`
            // dejaba el Panel congelado 7,5 s en el iPhone 14 sin señal de nada; ahora la pestaña se pinta en el acto
            // (con el esqueleto si aún no hay cifras) y la pasada corre una vuelta después, una sola vez.
            .onAppear { requestCalculationOnEntry() }
            .onDisappear {
                recalculateTask?.cancel()
                recordsViewModel.exitDuplicateMode()   // modo efímero
            }
            .onChange(of: scenePhase) { _, newPhase in
                UITestHooks.shared.traceLifecycle("fase \(newPhase)")
                switch newPhase {
                case .background, .inactive:
                    isInBackground = true
                    recalculateTask?.cancel()
                case .active:
                    // Volver no recalcula lo que no cambió (lote 1 de eficiencia, `VueltaAPrimerPlano`): a la vista, la
                    // firma de la entrada decide (`requestCalculationOnEntry`, que también ve una pasada cortada por el
                    // freno); oculta, no calcula y su `onAppear` lo hará al volver a ella.
                    VueltaAPrimerPlano.alVolver(
                        "estadisticas",
                        paginaVisible: isRootPageShown,
                        soltarFreno: { isInBackground = false },
                        comprobar: { requestCalculationOnEntry() }
                    )
                @unknown default:
                    break
                }
            }
            .task {
                if selectedTab != navigation.selectedDetailTab {
                    pages.jump(to: navigation.selectedDetailTab)
                }
            }
            .onChange(of: navigation.selectedDetailTab) { _, newValue in
                if selectedTab != newValue { pages.jump(to: newValue) }
            }
            .onChange(of: selectedTab) { _, newTab in
                if newTab != .records {
                    recordsViewModel.exitDuplicateMode()   // modo efímero: se apaga al salir del tab Registros
                    // El filtro por comercio del Resumen, igual: al volver, la lista entera.
                    if recordsViewModel.clearMerchantFilter() { recalculateData() }
                }
                if navigation.selectedDetailTab != newTab {
                    navigation.selectedDetailTab = newTab
                }
                // La pasada no mira qué chip se ve (`StatisticsRecalculation`): cambiar a Resumen o a Distribución solo
                // calcula si algo cambió desde la última (medido: repetía 2 s sobre los mismos datos).
                if newTab == .insights || newTab == .categories {
                    requestCalculationOnEntry()
                }
            }
            // Sin leer la pestaña en este `body`: leída aquí, cada cambio de pestaña repintaba Estadísticas entera aunque
            // estuviera oculta (tirones 2.3.1 · 8, `AlCambiarLaPestanaPrincipal`).
            .alCambiarLaPestanaPrincipal { _, newTab in
                // Sync filters when navigating to Statistics tab (view may already be mounted)
                if newTab == .statistics && !isFromSearch {
                    requestCalculationOnEntry()
                }
            }
            // Sin `onChange(of: dataViewModel.allTransactions)` (retirado el 2026-10-30, encargo
            // `eficiencia-carga-por-vista`): el array solo cambia en `setContext` (el `onAppear`, que calcula justo
            // después) y en `scheduleRecalculation` (que también). Pedía otro cálculo 150 ms después sobre los mismos
            // datos y comparaba el histórico entero en cada repintado.
            .onChange(of: sessionState.dataVersion) { _, _ in
                reloadAndRecalculate()
            }
            .onChange(of: sessionState.comparisonMode) { recalculateData() }
            .onChange(of: appPreferences.insightsTone) { recalculateData() }
            .onChange(of: appPreferences.insightsFocus) { recalculateData() }
            // Toggles globales de grupos (sheet del tab Grupos). Refrescan in-place
            // sin esperar a cambiar de período: includeGroupTransactionsInStats afecta
            // insightData + Financial Score + Tendencias/Distribución;
            // includeGroupTransactionsInFeed afecta la sub-pestaña Registros. También
            // cubre cambios que llegan vía sync cross-device con la vista ya montada.
            .onChange(of: appPreferences.includeGroupTransactionsInStats) { recalculateData() }
            .onChange(of: appPreferences.includeGroupTransactionsInFeed) { recalculateData() }
            .modifier(
                DetailContainerObservers(
                    sessionState: sessionState,
                    trendsViewModel: trendsViewModel,
                    recordsViewModel: recordsViewModel,
                    categories: dataViewModel.categories,
                    subcategories: dataViewModel.allSubcategories,
                    recalculateData: recalculateData
                ))
            .aiConsentAlert(isPresented: $showAIConsentAlert, pendingInput: $pendingAIInput) { input in
                switch input {
                case .voice: showVoiceRecording = true
                case .image: showImageSelection = true
                }
            }
            .modifier(StatsRecordsPaneObservers(
                recordsViewModel: recordsViewModel,
                horizontalSizeClass: horizontalSizeClass,
                pageSizeClass: recordsPageSizeClass,
                recordsTabIsShown: selectedTab == .records,
                allTransactions: dataViewModel.allTransactions))
            .modifier(StatsAIAutoRefreshTrigger(insights: insightsViewModel))
            .modifier(StatisticsExchangeRateObserver(recalculateData: recalculateData))
    }

    // MARK: - Main Content

    private static func quieta(_ transaction: inout Transaction) {
        transaction.animation = nil
        transaction.disablesAnimations = true
    }

    private var mainContent: some View {
        ZStack {
            // La guía de cada subpestaña va DENTRO de su scroll (`StatsGuideSlot`), no encima: fija arriba, las tarjetas
            // pasaban por debajo al desplazar y quedaban cortadas (ticket
            // `statistics-summary-guide-banner-stays-pinned-over-the-cards`). Como la del Panel, se va con el contenido.
            tabContent
                // Bajo el esqueleto nada se anima: se va sin fundido, y lo que entrara animado dejaba ver la página a medias.
                .transaction { if !hasCalculatedOnce { Self.quieta(&$0) } }
                .transaction(value: hasCalculatedOnce) { Self.quieta(&$0) }
                // Tapadas por el esqueleto, las páginas siguen montadas y en el árbol de accesibilidad: VoiceOver leería
                // cifras vacías y un toque las buscaría debajo. Hasta la primera pasada, fuera del árbol.
                .accessibilityHidden(!hasCalculatedOnce)
                // Hasta la primera pasada, el esqueleto encima de las páginas (G1 de la decisión 28). Bajo la barra de
                // chips, que sigue a la vista y se puede tocar.
                .overlay {
                    if !hasCalculatedOnce {
                        StatisticsLoadingSkeleton()
                            // Sin fundido: lleva el título grande en su scroll, y fundirlo borraba «Estadísticas» ~0,2 s
                            // hasta que lo recibía la página (YAL-912).
                            .transition(.identity)
                    }
                }
            // Implícita: en una pestaña el `withAnimation` de la guía no anima, ni a ella ni a lo de debajo (card oxyr).
            .animation(reduceMotion ? nil : DS.Animation.appear, value: statisticsGuidesDismissed)
            .navigationChipsInset {
                navigationChipsBar
            }

            // El «+» en las cuatro pestañas, no solo en Registros, y siempre a la vista: sin la fila bajo el hero
            // (variante B del análisis «flotante vs botones del hero», Jürgen 2-dic-2026). Decisión del 2026-10-03,
            // ticket `distribution-subviews-miss-the-new-panel-hero`.
            // Un contenedor propio para los flotantes: su animación no alcanza al resto de la página.
            ZStack {
                if showsFloatingActions {
                    FABStackView(
                        canUseVoiceInput: canUseVoiceInput,
                        isVoiceLocked: isVoiceLocked,
                        isImageLocked: isImageLocked,
                        isChatLocked: !FeatureGateService.shared.canAccess(.chatAssistant),
                        chatFABVisible: appPreferences.chatFABVisible,
                        missingStep: dataViewModel.visibleMissingStep,
                        onResolveMissingStep: { resolveMissingStep() },
                        onVoiceTap: { showVoiceRecording = true },
                        onImageTap: { showImageSelection = true },
                        onManualTap: { recordsViewModel.showNewTransaction = true },
                        onUpgradeVoice: { showUpgradeForVoice = true },
                        onUpgradeImage: { showUpgradeForImage = true },
                        onChatTap: {
                            switch YalaAIOnboardingLogic.nextScreen(
                                consentAccepted: appPreferences.aiChatConsentAccepted,
                                onboardingShown: appPreferences.hasShownYalaAIOnboarding
                            ) {
                            case .onboarding: showYalaAIOnboarding = true
                            case .chat:       showChatSheet = true
                            case .consent:    showChatConsentAlert = true
                            }
                        },
                        onUpgradeChat: { showUpgradeForChat = true }
                    )
                    // Con el registro abierto al lado, los flotantes van sobre la lista, como en la página Registros.
                    .frame(width: recordsListWidth)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                }
            }
            // Entran y salen fundiéndose al entrar y salir de la selección o del registro abierto. Implícita: dentro
            // de la pestaña un `withAnimation` no anima.
            .animation(reduceMotion ? nil : DS.Animation.appear, value: showsFloatingActions)

            // Modo selección: qué hacer y, con algo elegido, Eliminar y Editar (L8-12).
            if recordsViewModel.isSelectionMode {
                RecordsSelectionBar(
                    selectedCount: recordsViewModel.selectedRecordIDs.count,
                    onDelete: {
                        recordsViewModel.prepareBulkDelete(context: modelContext)
                        showDeleteConfirmation = true
                    },
                    onEdit: handleEditAction
                )
                .frame(width: recordsListWidth)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .yalaScreenBackground()
        .missingStepExitSheet(
            $missingStepExit,
            existingAccountNames: { dataViewModel.accounts.map(\.name) },
            onDismiss: { reloadAndRecalculate() }
        )
    }

    private var tabContent: some View {
        StagedTabPages(selection: $pages) { tab in
            page(for: tab)
                .environment(\.statsGuideTab, tab)
                .environment(\.statsMoneyTodayMemory, moneyTodayMemory)
                .environment(\.filtradoDeEstadisticas, filtrado)
                // Dos señales: la franja de salud de Resumen se tapa (una nota no rueda) y la cifra grande espera a la vista.
                .environment(\.statsHeroFiguresPending, figuresPending)
                .environment(\.statsHeroCifras, RelevoDePeriodo.cifras(
                    pendientes: figuresPending,
                    movimiento: Movimiento.activo(reduceMotion: reduceMotion),
                    ultimaPasada: ultimaPasada))
                // Registros no: es una lista larga, y solo rueda su hero.
                .environment(\.cifrasRuedan, tab != .records)
        }
    }

    /// Lo calculado es de otro período: el elegido aún no terminó su pasada.
    private var figuresPending: Bool {
        StatsHeroPendingLogic.isPending(
            hasCalculatedOnce: hasCalculatedOnce,
            calculated: calculatedPeriod,
            current: StatsHeroPeriodKey(period: sessionState.selectedPeriod, customRange: sessionState.customDateRange))
    }

    /// Con la lectura de los movimientos fallida, las páginas que calculan cifras (Resumen, Tendencias y Distribución)
    /// enseñan el error con «Reintentar» de Registros en vez de S/ 0.00 y «Sin datos aún» (YAL-440). Registros ya lo
    /// enseña dentro de su lista, con sus chips.
    @ViewBuilder
    private func page(for tab: DetailViewTab) -> some View {
        if tab != .records && dataViewModel.showsTransactionsLoadError {
            ScrollView {
                RecordsLoadErrorState(onRetry: { reloadAndRecalculate() })
                    .frame(maxWidth: .infinity)
                    .padding(.top, DS.Spacing.xxxl)
                    .padding(.horizontal, DS.Spacing.lg)
            }
        } else {
            pageContent(for: tab)
        }
    }

    @ViewBuilder
    private func pageContent(for tab: DetailViewTab) -> some View {
        switch tab {
        case .insights:
            InsightsTabView(
                accounts: dataViewModel.accounts,
                categories: dataViewModel.categories,
                allSubcategories: dataViewModel.allSubcategories,
                tags: dataViewModel.tags,
                allTransactions: dataViewModel.allTransactions,
                dataGeneration: dataViewModel.dataGeneration,
                budgets: dataViewModel.budgets,
                scheduledPayments: dataViewModel.scheduledPayments,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue,
                viewModel: insightsViewModel,
                trendsViewModel: trendsViewModel,
                // Opción B del Resumen: un gasto hormiga abre este chip Registros solo con sus registros.
                onShowMerchantRecords: { showMerchantRecords($0) }
            )
            .accessibilityIdentifier("stats_tab_insights")
        case .trends:
            TrendsTabView(
                accounts: dataViewModel.accounts,
                categories: dataViewModel.categories,
                allSubcategories: dataViewModel.allSubcategories,
                tags: dataViewModel.tags,
                allTransactions: dataViewModel.allTransactions,
                dataGeneration: dataViewModel.dataGeneration,
                trendsViewModel: trendsViewModel,
                insightsViewModel: insightsViewModel,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue
            )
            .accessibilityIdentifier("stats_tab_trends")
        case .categories:
            CategoriesTabView(
                accounts: dataViewModel.accounts,
                categories: dataViewModel.categories,
                allSubcategories: dataViewModel.allSubcategories,
                tags: dataViewModel.tags,
                allTransactions: dataViewModel.allTransactions,
                dataGeneration: dataViewModel.dataGeneration,
                viewModel: trendsViewModel,
                insightsViewModel: insightsViewModel,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue,
                // Detalle de una categoría (decisión 25 de 2.3): un registro abre su hoja, la del chip Registros, y
                // «Ver en Registros» pasa a ese chip como un toque en la fila.
                onOpenRecord: { record in openRecordInSheet(record) },
                onShowRecordsTab: { StagedTabSelection.select(.records, in: $pages, reduceMotion: reduceMotion) }
            )
            // Tocar un segmento pregunta «Ver solo / Ocultar» (propuesta A, 2026-10-25). Las categorías ya no: abren
            // su detalle; subcategorías, etiquetas y necesidades siguen preguntando.
            .segmentFilterChoiceHost()
            .accessibilityIdentifier("stats_tab_categories")
        case .records:
            recordsContent
        }
    }

    /// Registros de un comercio (opción B del Resumen): el filtro es de este chip y se quita al salir de él.
    private func showMerchantRecords(_ filter: RecordsMerchantFilter) {
        recordsViewModel.merchantFilter = filter
        StagedTabSelection.select(.records, in: $pages, reduceMotion: reduceMotion)
        recalculateData()
    }

    /// Un registro tocado fuera del chip Registros (el detalle de una categoría): siempre en hoja, también en ancha,
    /// porque el panel lateral solo existe en ese chip.
    private func openRecordInSheet(_ record: TransactionItem) {
        recordsViewModel.editingTransaction = record
        recordsViewModel.showTransactionDetail = true
    }

    // MARK: - Registros: lista y registro abierto

    /// Cómo se monta la página del chip: como la ventana, salvo con la vista calendario en una ventana ancha, que va a
    /// una columna (decisión 66 de 2.3, la de la página Registros; aquí desde el 17-nov).
    private var recordsPageSizeClass: UserInterfaceSizeClass? {
        RecordsCalendarPageLogic.pageSizeClass(window: horizontalSizeClass, viewMode: recordsViewModel.recordsViewMode)
    }

    /// Página ancha: tocar un registro lo abre en un panel, no en hoja (`RecordsViewModel.opensDetailInColumn`,
    /// el molde de la página Registros). Sin `NavigationSplitView`: este chip vive dentro de la pila de Estadísticas.
    private var recordsOpensInPane: Bool { recordsPageSizeClass == .regular }

    /// Anchos de la lista, los de `ListDetailSplit`: más ancha con texto de accesibilidad.
    private var recordsListWidths: DS.Adaptive.ListColumnWidths {
        DS.Adaptive.listColumnWidths(isAccessibilityText: dynamicTypeSize.isAccessibilitySize)
    }

    /// Lista y panel caben lado a lado: dos anchos de iPhone, la misma regla que `ListDetailSplit`.
    private var recordsSideBySide: Bool {
        recordsOpensInPane && recordsWidth >= 2 * recordsListWidths.min
    }

    /// Sin sitio para los dos, el registro abierto tapa la lista; su X la devuelve.
    private var recordPaneCoversList: Bool {
        selectedTab == .records && recordsOpensInPane && !recordsSideBySide && openPaneRecord != nil
    }

    /// Ancho de la lista cuando va al lado del panel; `nil` (todo) si no.
    private var recordsListWidth: CGFloat? {
        selectedTab == .records && recordsSideBySide ? recordsListWidths.ideal : nil
    }

    /// El registro abierto, resuelto contra lo cargado (nunca `model(for:)`, que fabrica un objeto aunque ya no
    /// exista).
    private var openPaneRecord: TransactionItem? {
        guard let id = recordsViewModel.openRecordID else { return nil }
        // Lo que espera su borrado con «Deshacer» ya no se enseña (UX 2.2 · L15-13).
        return dataViewModel.allTransactions.first {
            $0.persistentModelID == id && !RecordPendingDeletion.shared.hides(id, transferPairID: $0.transferPairID)
        }
    }

    /// Los mismos hijos en todos los tamaños —la lista siempre la primera— para que redimensionar no la
    /// reconstruya: lado a lado un `HStack`; sin sitio, un `ZStack` donde el panel tapa la lista; en compacta, la
    /// lista sola (la hoja de siempre).
    private var recordsContent: some View {
        let sideBySide = recordsSideBySide
        let layout = sideBySide ? AnyLayout(HStackLayout(spacing: DS.Spacing.none)) : AnyLayout(ZStackLayout())
        return layout {
            // La misma lista que la pestaña Registros (`Records/Compartida/`, decisión de Jürgen del 17-nov): chips
            // rápidos, lista y calendario.
            RecordsSharedList(
                viewModel: recordsViewModel,
                accounts: dataViewModel.accounts,
                categories: dataViewModel.categories,
                tags: dataViewModel.tags,
                subcategories: dataViewModel.allSubcategories,
                transactionDateRange: dataViewModel.computeTransactionDateRange(),
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue,
                allTransactions: dataViewModel.allTransactions,
                dataGeneration: dataViewModel.dataGeneration,
                onFilterChange: { recalculateData() },
                loadFailed: dataViewModel.transactionsLoadFailed,
                onRetryLoad: { reloadAndRecalculate() },
                keepsCalendarAtReadableWidth: horizontalSizeClass == .regular
            )
            .frame(width: sideBySide ? recordsListWidths.ideal : nil)
            .overlay(alignment: .trailing) {
                if sideBySide { Divider() }
            }
            .accessibilityIdentifier("stats_tab_records")

            if recordsOpensInPane, sideBySide || openPaneRecord != nil {
                recordPane
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { recordsWidth = $0 }
    }

    @ViewBuilder
    private var recordPane: some View {
        if let record = openPaneRecord {
            TransactionDetailSheet(
                transaction: record,
                presentation: .pane,
                onEdit: { recordsViewModel.editOpenRecord(record) },
                onClose: { recordsViewModel.openRecordID = nil },
                onDuplicate: { recordsViewModel.duplicateRecord(record) },
                onDelete: { recordsViewModel.deleteOpenRecord(
                    record, context: modelContext, alcance: $0,
                    undoName: RecordDeleteConfirmationText.undoName(for: record, preferences: appPreferences)) },
                deleteIsUndoable: true
            )
            .id(record.persistentModelID)
        } else {
            ContentUnavailableView(L10n.Records.detailPlaceholder, systemImage: ConfigurableTab.records.iconName)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("stats_records_detail_placeholder")
        }
    }

    // MARK: - Navigation Chips Bar

    private var navigationChipsBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.Spacing.sm) {
                    ForEach(DetailViewTab.allCases) { tab in
                        navigationChipButton(for: tab)
                            .id(tab)
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
            }
            .fadesTowardVerticalBar()
            // Al pulsar, el cristal interactivo del chip se hincha por encima de su cápsula; sin esto el scroll lo
            // recortaba en recto arriba y abajo (QA de Jürgen, 2026-10-27). Cabe en el aire de `navigationChipsInset`.
            // Grupos ya lo lleva.
            .scrollClipDisabled()
            // La cápsula cambia de ancho con la página, en el mismo movimiento. Implícita: un `withAnimation` no anima
            // dentro de una pestaña.
            .animation(reduceMotion ? nil : StagedTabSelection<DetailViewTab>.animation, value: selectedTab)
            .onAppear { revealSelectedChip(proxy) }
            .onChange(of: selectedTab) { _, _ in revealSelectedChip(proxy) }
        }
    }

    /// Con texto de accesibilidad el chip elegido («Distribución») no cabía y salía cortado contra el borde
    /// (lote 05 de 2.3, zona 35 P3): la fila se desplaza lo justo para enseñarlo entero. Ancla `nil` = el mínimo
    /// desplazamiento, ninguno si ya se ve; y solo a esos tamaños, para que el tamaño normal quede como estaba.
    private func revealSelectedChip(_ proxy: ScrollViewProxy) {
        guard dynamicTypeSize.isAccessibilitySize else { return }
        proxy.scrollTo(selectedTab, anchor: nil)
    }

    private func navigationChipButton(for tab: DetailViewTab) -> some View {
        // Cuatro chips con icono y solo el elegido con su nombre (UX 2.2 · L11-1, decisión de Jürgen del
        // 2026-10-15). Con los cuatro nombres, «Distribución» salía cortada y «Registros» quedaba entera fuera de
        // la pantalla de un iPhone 17 Pro, sin nada que dijera que la fila se desliza.
        NavigationChipButton(
            title: tab.title, icon: tab.icon, isSelected: selectedTab == tab, animatesSwitch: true
        ) {
            StagedTabSelection.select(tab, in: $pages, reduceMotion: reduceMotion)
        }
        .accessibilityIdentifier("detail_chip_\(tab.rawValue.lowercased())")
    }

    // MARK: - Normal Mode Toolbar

    @ToolbarContentBuilder
    private var normalModeToolbar: some ToolbarContent {
        if selectedTab == .records {
            // Tab Registros: «Seleccionar» a la vista y «···» (Seleccionar · Filtrar · Identificar duplicados), los mismos
            // de la pestaña Registros (`RecordsToolbarItems`, 17-nov).
            RecordsToolbarItems(viewModel: recordsViewModel, accent: theme.accentText)
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                // Tendencias / Categorías / Insights: solo botón Filtrar (→ trendsViewModel).
                Button {
                    trendsViewModel.showFiltersSheet = true
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(DS.Typography.body).fontWeight(.medium)
                        .foregroundStyle(.thToolbarIcon)
                }
                .accessibilityLabel(L10n.Accessibility.filters)
                .accessibilityIdentifier("filters_toolbar_button")
                .overlay(alignment: .topTrailing) {
                    if trendsViewModel.userFilterCount(isExpensesOnlyMode: sessionState.isExpensesOnlyMode) > 0 {
                        Circle()
                            .fill(Color.hotPink)
                            .frame(width: 8, height: 8)
                            .offset(x: 2, y: -2)
                            .accessibilityHidden(true)
                    }
                }
            }
        }

        // iOS 26 spacer creates separate glass groups
        ToolbarSpacer(.fixed, placement: .topBarTrailing)

        ProfileToolbarItem {
            isPresentingSettings = true
        }
    }

    // MARK: - Selection Mode Toolbar

    @ToolbarContentBuilder
    private var selectionModeToolbar: some ToolbarContent {
        RecordsSelectionToolbar(viewModel: recordsViewModel)
    }

    // MARK: - Actions

    /// Filter changes — recalculate from cache, NO DB fetch
    private func recalculateData() {
        scheduleRecalculation(reload: false)
    }

    /// Data mutations (dataVersion, sheet dismiss) — reload DB + recalculate
    private func reloadAndRecalculate() {
        scheduleRecalculation(reload: true)
    }

    /// Debounced recalculation (150ms). `pendingReload` ensures a reload request isn't lost
    /// if a subsequent calculate-only call arrives within the debounce window.
    /// Background guard: skip scheduling while scenePhase is background/inactive — pendingReload
    /// is preserved so the next foreground reloadAndRecalculate picks it up. The
    /// `applicationState` check mirrors PanelView and prevents work during snapshot time.
    private func scheduleRecalculation(reload: Bool, desdeLaEntrada: Bool = false) {
        if reload { pendingReload = true }
        // Pedida y no terminada: si el freno la descarta, la próxima entrada sabe que falta (`hasInterruptedWork`).
        calculationInFlight = true
        guard !isInBackground, UIApplication.shared.applicationState == .active else { return }
        // Tirones 2.3.1: con otra pestaña delante no se calcula; `calculationInFlight` deja el trabajo para la entrada.
        guard PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown, desdeLaEntrada: desdeLaEntrada) == .calcularAhora
        else { return }
        recalculateTask?.cancel()
        let calculationID = UUID()
        liveCalculationID = calculationID
        recalculateTask = Task { @MainActor in
            defer { if liveCalculationID == calculationID { liveCalculationID = nil } }
            do { try await Task.sleep(for: StatisticsEntryTiming.calculationDelay) } catch { return }
            // Card 7e60: con el almacén de esta pantalla ya soltado (cerrar sesión en la nube), ni recarga ni recalcula.
            guard !Task.isCancelled else { return }
            // Sin haber entrado nunca no se carga el histórico: la primera entrada lo pide (`calculationInFlight` sigue
            // en `true` y obliga). Antes la carga iba en el `onAppear`, así que estas pasadas corrían con todo vacío.
            guard hasEnteredOnce else { return }
            // Un contexto nuevo (la primera entrada, o tras cambiar de almacén) obliga a cargar. Una sola carga, por tramos
            // que ceden (tirones 2.3.1 · 8): antes `setContext` leía todo de una vez y, con la recarga pedida —la primera
            // entrada la pide—, `loadData` lo leía OTRA vez de una vez (~85-110 ms cada una en el iPhone 14 con 3.078
            // registros). Cortada, no publica nada y la recarga queda pedida para la próxima pasada.
            if dataViewModel.bindContext(modelContext) { pendingReload = true }
            guard !Task.isCancelled, !dataViewModel.isDetachedFromMountedStore else { return }
            if pendingReload {
                guard await dataViewModel.loadDataInSlices() else { return }
                pendingReload = false
            }
            guard !Task.isCancelled else { return }
            await performCalculation()
        }
    }

    /// Entrar en Estadísticas, o pasar a un chip que antes pedía una pasada: calcula solo si hace falta, y nunca en el
    /// acto (G1 de la decisión 28). Si la app aún no está activa (arranque en frío con Estadísticas delante, el iPad),
    /// espera a que lo esté en vez de perder la petición (`ForegroundResume`).
    private func requestCalculationOnEntry() {
        hasEnteredOnce = true
        // Una pasada viva ya traerá las cifras: pedir otra la reiniciaría desde cero (cambiar de chip mientras corre).
        if liveCalculationID != nil, recalculateTask?.isCancelled == false { return }
        let now = currentCalculationStamp()
        let needed = StatisticsEntryFreshness.needsCalculation(
            last: lastCalculationStamp,
            now: now,
            hasInterruptedWork: calculationInFlight || pendingReload
        )
        guard needed else { return }
        let reload = StatisticsEntryFreshness.needsReload(last: lastCalculationStamp, now: now)
        ForegroundResume.whenApplicationActive("estadisticas") {
            isInBackground = false
            scheduleRecalculation(reload: reload, desdeLaEntrada: true)
        }
    }

    /// Lo que lee la pasada y puede cambiar sin que un observador lo oiga.
    private func currentCalculationStamp() -> StatisticsCalculationStamp {
        StatisticsCalculationStamp(
            dataVersion: sessionState.dataVersion,
            storeSaves: StatisticsDataSaveCounter.shared.count,
            day: Calendar.current.startOfDay(for: .now),
            sessionFilters: PanelSessionFilterKey(sessionState),
            comparisonMode: sessionState.comparisonMode,
            currencyCode: appPreferences.defaultCurrencyCode.rawValue,
            includeGroupTransactionsInStats: appPreferences.includeGroupTransactionsInStats,
            includeGroupTransactionsInFeed: appPreferences.includeGroupTransactionsInFeed,
            insightsTone: appPreferences.insightsTone,
            insightsFocus: appPreferences.insightsFocus,
            firstWeekday: userConfiguredCalendar().firstWeekday
        )
    }

    /// Runs all calculations from cached ViewModel data (no SwiftData fetch). La primera, con el esqueleto delante, en
    /// tramos que ceden el hilo principal; las demás, de una vez: en tramos, con las cifras a la vista, Registros y
    /// Resumen enseñarían un rato períodos distintos en la misma pantalla. Salvo en Distribución al cambiar de período: su
    /// lista ya está cambiando con resorte, y una pasada de una vez la congela a medio camino.
    private func performCalculation() async {
        let inputs = calculationInputs()
        let inicio = ContinuousClock.now
        let finished: Bool
        if hasCalculatedOnce, !cambiaDePeriodoConMovimiento(inputs) {
            recalculation.run(
                inputs, records: recordsViewModel, trends: trendsViewModel, insights: insightsViewModel,
                context: modelContext)
            finished = true
        } else {
            finished = await recalculation.runInSteps(
                inputs, records: recordsViewModel, trends: trendsViewModel, insights: insightsViewModel,
                context: modelContext)
        }
        guard finished, !Task.isCancelled else { return }
        // La firma se toma al TERMINAR: lo que la propia pasada guarde (tasas, la Salud Financiera) ya cuenta.
        lastCalculationStamp = currentCalculationStamp()
        ultimaPasada = ContinuousClock.now - inicio
        let period = StatsHeroPeriodKey(period: inputs.period, customRange: inputs.customRange)
        if period != calculatedPeriod { calculatedPeriod = period }
        calculationInFlight = false
        if !hasCalculatedOnce { hasCalculatedOnce = true }
        LoadTimeMarks.ready(.statistics)
    }

    private func cambiaDePeriodoConMovimiento(_ inputs: StatisticsRecalculation.Inputs) -> Bool {
        // Con el período ya calculado, también: la segunda petición que deja el cambio caía de una vez en mitad del
        // movimiento (YAL-912).
        selectedTab == .categories && Movimiento.activo(reduceMotion: reduceMotion)
    }

    private func calculationInputs() -> StatisticsRecalculation.Inputs {
        StatisticsRecalculation.Inputs(
            transactions: dataViewModel.allTransactions,
            accounts: dataViewModel.accounts,
            categories: dataViewModel.categories,
            tags: dataViewModel.tags,
            budgets: dataViewModel.budgets,
            scheduledPayments: dataViewModel.scheduledPayments,
            period: sessionState.selectedPeriod,
            customRange: sessionState.customDateRange,
            comparisonMode: sessionState.comparisonMode,
            currencyCode: appPreferences.defaultCurrencyCode.rawValue,
            dataVersion: sessionState.dataVersion,
            includeGroupTransactionsInStats: appPreferences.includeGroupTransactionsInStats
        )
    }

    private func handleEditAction() {
        let flatTransactions = recordsViewModel.groupedRecords.flatMap { $0.records }
        let action = recordsViewModel.editSelectedRecords(transactions: flatTransactions)

        switch action {
        case .none:
            break
        case .single(let record):
            recordsViewModel.editingTransaction = record
            recordsViewModel.showEditTransaction = true
            recordsViewModel.exitSelectionMode()
        case .multiple:
            showBulkEditSheet = true
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        DetailContainerView(recordsViewModel: DetailContainerView.makeRecordsViewModel())
    }
    .environment(SceneNavigation())
    .previewAppPreferences()
}

// MARK: - View Helpers

// MARK: - ViewModifiers to break up expression complexity

/// Encapsulates sheet presentations to reduce body complexity
/// El resumen con IA de Resumen y Distribución sale solo para Pro con la IA aceptada (encargo
/// `estadisticas-ia-automatica`): al abrir Estadísticas, al volver a primer plano y tras cada recálculo, que suben
/// `aiContextVersion`. Espera un momento de calma antes de decidir: una ráfaga de cambios (un import, varias ediciones)
/// cancela la tarea anterior y deja una sola decisión.
private struct StatsAIAutoRefreshTrigger: ViewModifier {
    let insights: InsightsViewModel

    static let settleDelay: Duration = .milliseconds(1200)

    func body(content: Content) -> some View {
        content.task(id: insights.aiContextVersion) { await decide() }
    }

    /// La petición va en una tarea propia: la del `.task` se cancela con el siguiente recálculo (cambiar de pestaña
    /// también recalcula), y cancelarla cortaría una llamada ya pagada.
    private func decide() async {
        do { try await Task.sleep(for: Self.settleDelay) } catch { return }
        Task { @MainActor in await insights.autoRefreshIfNeeded() }
        // Los gastos hormiga Pro deciden por su cuenta (su propia página y su propio techo).
        Task { @MainActor in await insights.autoRefreshAntAIIfNeeded() }
    }
}

private struct DetailContainerSheets: ViewModifier {
    @Environment(AppPreferences.self) private var appPreferences
    @Bindable var recordsViewModel: RecordsViewModel
    @Bindable var trendsViewModel: StatisticsViewModel
    @Binding var showDeleteConfirmation: Bool
    @Binding var showBulkEditSheet: Bool
    @Binding var isPresentingSettings: Bool
    @Binding var showVoiceRecording: Bool
    @Binding var showImageSelection: Bool
    @Binding var showUpgradeForVoice: Bool
    @Binding var showUpgradeForImage: Bool
    @Binding var showChatSheet: Bool
    @Binding var showUpgradeForChat: Bool
    @Binding var showChatConsentAlert: Bool
    @Binding var showYalaAIOnboarding: Bool
    @Binding var pendingOpenChatAfterOnboarding: Bool
    /// Para pedir el consentimiento de datos al abrir voz o foto tras comprar Pro (UX 2.2 · L17-9).
    @Binding var showAIConsentAlert: Bool
    @Binding var pendingAIInput: PendingAIInput
    let modelContext: ModelContext
    let recalculateData: () -> Void
    let reloadAndRecalculate: () -> Void
    private func newTransactionPresentationChanged(_ isOpen: Bool) {
        if !isOpen { reloadAndRecalculate() }
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $recordsViewModel.showFiltersSheet) {
                RecordsFiltersView(recordsViewModel: recordsViewModel, offersTransfers: true)
                    .onDisappear { recalculateData() }
            }
            // La hoja de «Nuevo registro» NO cuelga de aquí: esta vista es el contenido raíz de la pila, y SwiftUI la
            // desmontaba y volvía a montar sin cerrarse al cambiar de pestaña por un enlace con la app volviendo a primer
            // plano, con el importe escrito perdido. La presenta `StatisticsView`, por fuera de la pila; aquí solo se
            // recarga al cerrarse (`swiftui-ds.md`, «Una hoja colgada del contenido RAÍZ de una NavigationStack»).
            .onChange(of: recordsViewModel.showNewTransaction) { _, isOpen in newTransactionPresentationChanged(isOpen) }
            .sheet(isPresented: $showVoiceRecording) {
                VoiceRecordingView()
            }
            .sheet(isPresented: $showImageSelection) {
                ImageSelectionView()
            }
            // Si se compra Pro en la hoja, al cerrarse se abre lo que se quería (UX 2.2 · L17-9).
            // «Apuntarlo a mano» abre Nuevo registro, como el «+» (mejoras necesarias 2.3 · V3).
            .proUpgradeSheet(
                isPresented: $showUpgradeForVoice, feature: .voiceInput, context: .proFeature,
                onManualEntry: { recordsViewModel.showNewTransaction = true }
            ) {
                openAIEntryAfterUnlock(.voice)
            }
            .proUpgradeSheet(
                isPresented: $showUpgradeForImage, feature: .imageInput, context: .proFeature,
                onManualEntry: { recordsViewModel.showNewTransaction = true }
            ) {
                openAIEntryAfterUnlock(.image)
            }
            // Yala IA: columna al lado en ventana ancha, la hoja de siempre en compacta.
            .yalaAIChat(
                isPresented: $showChatSheet, insideNavigationStack: true,
                onManualEntry: { recordsViewModel.showNewTransaction = true })
            .yalaAIOnboardingSheet(
                isPresented: $showYalaAIOnboarding,
                pendingOpenChat: $pendingOpenChatAfterOnboarding,
                showChatSheet: $showChatSheet,
                launcher: .stats,
                onPersistFlag: { appPreferences.hasShownYalaAIOnboarding = true }
            )
            .proUpgradeSheet(
                isPresented: $showUpgradeForChat, feature: .chatAssistant, context: .proFeature,
                onManualEntry: { recordsViewModel.showNewTransaction = true },
                onUnlocked: { openChatAfterUnlock() }
            )
            .chatConsentAlert(isPresented: $showChatConsentAlert) {
                switch YalaAIOnboardingLogic.nextScreen(
                    consentAccepted: true,
                    onboardingShown: appPreferences.hasShownYalaAIOnboarding
                ) {
                case .onboarding: showYalaAIOnboarding = true
                case .chat:       showChatSheet = true
                case .consent:    break
                }
            }
            .sheet(isPresented: $recordsViewModel.showEditTransaction) {
                if let transaction = recordsViewModel.editingTransaction {
                    NewTransactionView(
                        transactionToEdit: transaction,
                        startsAsDuplicate: recordsViewModel.editorStartsAsDuplicate)
                        .presentationDetents([.large])
                        .onDisappear {
                            recordsViewModel.editingTransaction = nil
                            recordsViewModel.editorStartsAsDuplicate = false
                            reloadAndRecalculate()
                        }
                }
            }
            .sheet(
                isPresented: $recordsViewModel.showTransactionDetail,
                onDismiss: {
                    // Reemplazo de sheet: si se pidió editar, presenta el editor
                    // (conserva la TX); si no, cierre normal (limpia + recalcula).
                    if recordsViewModel.consumePendingEditAfterDetail() {
                        recordsViewModel.showEditTransaction = true
                    } else {
                        // Eliminar desde el detalle: con la hoja ya cerrada (L8-4).
                        _ = recordsViewModel.consumePendingDeleteAfterDetail(context: modelContext)
                        recordsViewModel.editingTransaction = nil
                        reloadAndRecalculate()
                    }
                }
            ) {
                if let transaction = recordsViewModel.editingTransaction {
                    TransactionDetailSheet(
                        transaction: transaction,
                        onEdit: { recordsViewModel.requestEditFromDetail() },
                        onDuplicate: { recordsViewModel.requestDuplicateFromDetail() },
                        onDelete: { recordsViewModel.requestDeleteFromDetail(
                            transaction, alcance: $0,
                            undoName: RecordDeleteConfirmationText.undoName(for: transaction, preferences: appPreferences)) },
                        deleteIsUndoable: true
                    )
                }
            }
            .sheet(isPresented: $trendsViewModel.showFiltersSheet) {
                RecordsFiltersView(recordsViewModel: recordsViewModel)
                    .onDisappear { recalculateData() }
            }
            // Alerta centrada y con el registro nombrado, como el resto de borrados (L8-7).
            .modifier(RecordsBulkDeleteAlert(
                isPresented: $showDeleteConfirmation,
                viewModel: recordsViewModel
            ) { alcance, nameFor in
                recordsViewModel.deleteSelected(context: modelContext, alcance: alcance, nameFor: nameFor)
                reloadAndRecalculate()
            })
            .sheet(isPresented: $showBulkEditSheet) {
                BulkEditSheet(
                    viewModel: recordsViewModel,
                    selectedCount: recordsViewModel.selectedRecordIDs.count,
                    onComplete: reloadAndRecalculate
                )
            }
            .sheet(isPresented: $isPresentingSettings) {
                ProfileView()
            }
    }
}

/// Tasas nuevas en disco → Estadísticas recalcula, como el Panel (`PanelExchangeRateObserver`). Guardar tasas no toca
/// ninguna fila: basta la pasada sin recarga, que vuelve a convertir el saldo vivo con la caché del converter ya vaciada
/// por el aviso. Sin esto, con la pestaña a la vista el saldo de Distribución seguía con la tasa de antes y su «≈» hasta
/// el siguiente toque (lote L18, ticket `estadisticas-y-widget-no-se-enteran-de-tasas-nuevas`). Con la pestaña oculta,
/// `scheduleRecalculation` lo apunta y la entrada lo hace. En su propio modificador por la regla del compilador del CI.
private struct StatisticsExchangeRateObserver: ViewModifier {
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .yalaExchangeRatesUpdated)) { _ in recalculateData() }
    }
}

/// Encapsulates onChange observers to reduce body complexity
private struct DetailContainerObservers: ViewModifier {
    let sessionState: SessionState
    @Bindable var trendsViewModel: StatisticsViewModel
    @Bindable var recordsViewModel: RecordsViewModel
    let categories: [Category]
    let subcategories: [Subcategory]
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(SessionStateObservers(
                sessionState: sessionState,
                categories: categories,
                subcategories: subcategories,
                recalculateData: recalculateData
            ))
            // isAggregatedView is local to StatisticsViewModel (not a SessionState proxy)
            .onChange(of: trendsViewModel.isAggregatedView) { _, _ in recalculateData() }
            // "Identificar duplicados": recompute al togglear modo/criterios.
            .onChange(of: recordsViewModel.duplicateModeActive) { _, _ in
                recalculateData()
            }
            .onChange(of: recordsViewModel.duplicateCriteria) { _, _ in
                recalculateData()
            }
    }
}

/// SessionState onChange observers — split to reduce type-checker complexity.
private struct SessionStateObservers: ViewModifier {
    let sessionState: SessionState
    let categories: [Category]
    let subcategories: [Subcategory]
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: sessionState.selectedPeriod) { recalculateData() }
            .onChange(of: sessionState.selectedAccountIDs) { recalculateData() }
            .onChange(of: sessionState.selectedCategoryIDs) {
                if !sessionState.selectedCategoryIDs.isEmpty {
                    let selectedCats = categories.filter {
                        sessionState.selectedCategoryIDs.contains($0.persistentModelID)
                    }
                    if !selectedCats.isEmpty && selectedCats.allSatisfy({ !$0.isIncome }) {
                        sessionState.selectedTransactionNatures = [.expense]
                    }
                }
                recalculateData()
            }
            .onChange(of: sessionState.selectedNeeds) {
                if !sessionState.selectedNeeds.isEmpty {
                    sessionState.selectedTransactionNatures = [.expense]
                }
                recalculateData()
            }
            .onChange(of: sessionState.selectedSubcategoryIDs) {
                if !sessionState.selectedSubcategoryIDs.isEmpty {
                    let selectedSubs = subcategories.filter {
                        sessionState.selectedSubcategoryIDs.contains($0.persistentModelID)
                    }
                    if !selectedSubs.isEmpty && selectedSubs.allSatisfy({ !$0.safeCategory.isIncome }) {
                        sessionState.selectedTransactionNatures = [.expense]
                    }
                }
                recalculateData()
            }
            .onChange(of: sessionState.selectedTags) { recalculateData() }
            .onChange(of: sessionState.selectedCurrencies) { recalculateData() }
            .onChange(of: sessionState.selectedTransactionNatures) { recalculateData() }
            .onChange(of: sessionState.amountCondition) { recalculateData() }
            .onChange(of: sessionState.searchText) { recalculateData() }
            .onChange(of: sessionState.excludedFilterSets) { recalculateData() }
            .onChange(of: sessionState.selectedTrendMetric) { recalculateData() }
            .onChange(of: sessionState.customDateRange) { recalculateData() }
    }
}

/// El panel del registro abierto en Estadísticas › Registros (ventana ancha): qué abre un toque, qué pasa al
/// estrechar con uno abierto y cuándo se cierra. En un modificador aparte por lo mismo que los otros observadores de
/// esta vista: el compilador de CI no tipa a tiempo una cadena larga de `onChange` con cierres.
private struct StatsRecordsPaneObservers: ViewModifier {
    let recordsViewModel: RecordsViewModel
    /// El de la ventana.
    let horizontalSizeClass: UserInterfaceSizeClass?
    /// El de la página del chip: la ventana, salvo el calendario en ancha, que va a una columna (decisión 66 de 2.3).
    let pageSizeClass: UserInterfaceSizeClass?
    /// El chip Registros está a la vista. Con otro chip delante, estrechar cierra lo abierto sin sacar una hoja
    /// encima del Resumen o de Tendencias.
    let recordsTabIsShown: Bool
    let allTransactions: [TransactionItem]

    func body(content: Content) -> some View {
        content
            .onChange(of: pageSizeClass, initial: true) { _, newClass in pageSizeClassChanged(newClass) }
            .onChange(of: allTransactions) { closeIfTheRecordIsGone() }
    }

    /// Página ancha: el toque abre el panel; si no, la hoja. Lo abierto en el panel cuando la página se estrecha
    /// (`RecordsOpenRecordOnNarrowing`): si se estrechó la ventana, pasa a la hoja y sigue a la vista; si se eligió el
    /// calendario en una ventana ancha, se cierra, como en la pestaña Registros.
    private func pageSizeClassChanged(_ newClass: UserInterfaceSizeClass?) {
        recordsViewModel.opensDetailInColumn = newClass == .regular
        let action = RecordsOpenRecordOnNarrowing.action(
            window: horizontalSizeClass, page: newClass, hasOpenRecord: recordsViewModel.openRecordID != nil)
        guard action != .keep, let id = recordsViewModel.openRecordID else { return }
        recordsViewModel.openRecordID = nil
        guard action == .moveToSheet, recordsTabIsShown,
              let record = allTransactions.first(where: { $0.persistentModelID == id }) else { return }
        recordsViewModel.editingTransaction = record
        recordsViewModel.showTransactionDetail = true
    }

    /// Registro abierto que ya no existe (borrado desde el editor u otro dispositivo): el panel vuelve al vacío.
    private func closeIfTheRecordIsGone() {
        guard let id = recordsViewModel.openRecordID else { return }
        guard !allTransactions.contains(where: { $0.persistentModelID == id }) else { return }
        #if DEBUG
        print("DetailContainerView: el registro abierto ya no está, se cierra el panel")
        #endif
        recordsViewModel.openRecordID = nil
    }
}

// MARK: - Tras comprar Pro (UX 2.2 · L17-9)

extension DetailContainerSheets {
    /// El mismo camino que tocar Voz o Foto siendo Pro, con su consentimiento de datos si aún no se dio.
    fileprivate func openAIEntryAfterUnlock(_ input: PendingAIInput) {
        guard appPreferences.hasCurrentAIDataConsent else {
            pendingAIInput = input
            showAIConsentAlert = true
            return
        }
        switch input {
        case .voice: showVoiceRecording = true
        case .image: showImageSelection = true
        }
    }

    /// El mismo camino que tocar Yala IA siendo Pro.
    fileprivate func openChatAfterUnlock() {
        switch YalaAIOnboardingLogic.nextScreen(
            consentAccepted: appPreferences.aiChatConsentAccepted,
            onboardingShown: appPreferences.hasShownYalaAIOnboarding
        ) {
        case .onboarding: showYalaAIOnboarding = true
        case .chat: showChatSheet = true
        case .consent: showChatConsentAlert = true
        }
    }
}
