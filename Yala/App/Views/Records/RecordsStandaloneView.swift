//
//  RecordsStandaloneView.swift
//  Yala
//
//  Standalone Records view accessible from "More" tab.
//  Provides full Records functionality with selection mode and filter sync. Desde la card 97gc (decisión de Jürgen del
//  2-nov) es idéntica a Estadísticas › Registros. Desde el 2-dic-2026 (variante B) sin fila de acciones bajo la cabecera:
//  el «+» flota siempre, salvo en modo selección y revisando repetidos.
//

import SwiftData
import SwiftUI

// MARK: - Records Standalone View

/// Standalone view for Records, accessible from "More" tab or as a promoted main tab.
/// Mirrors DetailContainerView functionality but only shows Records content.
struct RecordsStandaloneView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    /// Size class de la VENTANA (se lee fuera del split: dentro, la columna de lista es compacta).
    /// Decide si tocar un registro lo abre en la columna de detalle o en la hoja de siempre.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// El size class con el que se monta la página. En una ventana ancha con la vista calendario, compacto (decisión 66
    /// de 2.3): el calendario no se aprieta en la columna de la lista; la página va en una columna, como en el iPhone, y el
    /// calendario a ancho legible. Lo abierto, en la hoja de siempre.
    private var pageSizeClass: UserInterfaceSizeClass? {
        RecordsCalendarPageLogic.pageSizeClass(window: horizontalSizeClass, viewMode: recordsViewModel.recordsViewMode)
    }

    // MARK: - ViewModels

    @State private var dataViewModel = DetailContainerViewModel()
    @State private var recordsViewModel = RecordsViewModel()
    /// «Tu dinero hoy» del hero, guardado con su firma: volver a Registros no lo recalcula si nada cambió (fluidez,
    /// 2-dic-2026: ~0,4 s por entrada en el iPhone 14 con 16.004 movimientos). Lo mismo que hace Estadísticas.
    @State private var moneyTodayMemory = StatsMoneyTodayMemory()

    // MARK: - UI State

    @State private var showDeleteConfirmation = false
    @State private var showBulkEditSheet = false
    @State private var isPresentingSettings = false
    /// La salida de lo que falta para registrar, pedida por el flotante (card 7jfp).
    @State private var missingStepExit: MissingStepExit?
    @State private var recalculateTask: Task<Void, Never>?
    @State private var pendingReload = false
    @Environment(\.scenePhase) private var scenePhase
    /// `false` con Registros montado detrás de otra pestaña: al volver a primer plano no calcula (lote 1 de eficiencia).
    @Environment(\.isRootPageShown) private var isRootPageShown
    @State private var isInBackground = false
    /// Lo que tenía el mundo al irse la app: volver solo recarga si cambió (`FrescuraAlVolver`, lote 1 de eficiencia).
    @State private var frescura = FrescuraAlVolver()
    /// Hay una pasada pedida que aún no terminó (en su espera, cortada por el freno o descartada con la app fuera).
    @State private var calculationInFlight = false
    /// Qué columna enseña el split cuando está plegado (ventana compacta). `.detail` solo mientras hay
    /// un registro abierto en columna: al estrecharse la ventana, el registro sigue a la vista, empujado.
    @State private var compactColumn: NavigationSplitViewColumn = .sidebar

    // MARK: - FAB State

    @State private var showVoiceRecording = false
    @State private var showImageSelection = false
    @State private var showUpgradeForVoice = false
    @State private var showUpgradeForImage = false

    // MARK: - Chat Assistant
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

    @State private var showAIConsentAlert = false
    @State private var pendingAIInput: PendingAIInput = .voice

    /// Check if voice input can be used (requires accounts and subcategories)
    private var canUseVoiceInput: Bool {
        dataViewModel.canUseVoiceInput
    }

    // MARK: - Body

    var body: some View {
        mainContent
            // De la pantalla, no de la columna de lista: en el iPad la lista puede apartarse (`swiftui-ds.md`).
            .missingStepExitSheet(
                $missingStepExit,
                existingAccountNames: { dataViewModel.accounts.map(\.name) },
                onDismiss: { reloadAndRecalculate() }
            )
            .modifier(RecordsStandaloneSheets(
                recordsViewModel: recordsViewModel,
                showDeleteConfirmation: $showDeleteConfirmation,
                showBulkEditSheet: $showBulkEditSheet,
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
                isPresentingSettings: $isPresentingSettings,
                modelContext: modelContext,
                recalculateData: recalculateData,
                reloadAndRecalculate: { reloadAndRecalculate() }
            ))
            // «Editar» del aviso tras guardar abre el registro con la hoja de editar de Registros (UX 2.2 · L2-5).
            .environment(\.savedRecordEditorOpener, recordsViewModel.savedRecordEditorOpener)
            .modifier(RecordsStandaloneObservers(
                sessionState: sessionState,
                dataViewModel: dataViewModel,
                recalculateData: recalculateData
            ))
            .appliesPendingRemoteChanges(sessionState)
            // Menú contextual de las filas y ⌫: aquí y no en la lista, que en el iPad puede estar apartada.
            .modifier(RecordRowActionsPresenter(viewModel: recordsViewModel))
            .focusedSceneValue(\.recordCommands, recordCommands)
            .modifier(RecordsDetailColumnObservers(
                recordsViewModel: recordsViewModel,
                compactColumn: $compactColumn,
                horizontalSizeClass: pageSizeClass,
                allTransactions: dataViewModel.allTransactions
            ))
            // Una ventana abierta con «Abrir en una ventana nueva» desde un registro aterriza con él abierto.
            .modifier(RecordsPendingRecordObserver(
                recordsViewModel: recordsViewModel,
                horizontalSizeClass: pageSizeClass,
                allTransactions: dataViewModel.allTransactions
            ))
            .onAppear {
                // Tirones 2.3.1 · 6: atar el contexto no lee nada; la primera carga va por tramos en la tarea de la
                // aparición (`calculateOnAppear(reload:)`). Antes, `setContext` leía todo aquí, de una vez.
                appearAfterSetContext(isNewContext: dataViewModel.bindContext(modelContext))
            }
            .onDisappear {
                recalculateTask?.cancel()
                recordsViewModel.exitDuplicateMode()   // modo efímero: se apaga al salir de la vista
            }
            .onChange(of: recordsViewModel.duplicateModeActive) { _, _ in
                recalculateData()
            }
            .onChange(of: recordsViewModel.duplicateCriteria) { _, _ in
                recalculateData()
            }
            .onChange(of: sessionState.dataVersion) { _, _ in
                reloadAndRecalculate()
            }
            .onChange(of: scenePhase) { _, newPhase in handleScenePhase(newPhase) }
            .aiConsentAlert(isPresented: $showAIConsentAlert, pendingInput: $pendingAIInput) { input in
                switch input {
                case .voice: showVoiceRecording = true
                case .image: showImageSelection = true
                }
            }
    }

    // MARK: - Main Content

    /// El registro abierto en columna, resuelto contra lo cargado (nunca `model(for:)`, que fabrica un
    /// objeto aunque ya no exista).
    private var openRecord: TransactionItem? {
        guard let id = recordsViewModel.openRecordID else { return nil }
        // Lo que espera su borrado con «Deshacer» ya no se enseña (UX 2.2 · L15-13).
        return dataViewModel.allTransactions.first {
            $0.persistentModelID == id && !RecordPendingDeletion.shared.hides(id, transferPairID: $0.transferPairID)
        }
    }

    /// ⌘E, ⌫ y ↑↓ (iPad con teclado): solo con Registros delante, la ventana ancha y fuera del modo selección. Ahí el
    /// registro se abre en la columna de detalle; en compacta es una hoja y no hay «registro abierto» al que apuntar.
    private var recordCommands: RecordCommandActions? {
        guard navigation.selectedMainTab == .records,
              pageSizeClass == .regular,
              !recordsViewModel.isSelectionMode
        else { return nil }
        let record = openRecord
        let viewModel = recordsViewModel
        let navigation = navigation
        return RecordCommandActions(
            hasOpenRecord: record != nil,
            canDeleteOpenRecord: record.map { RecordContextActionLogic.actions(.init(record: $0)).canDelete } ?? false,
            openRecordIsFromGroup: record.map { RecordContextActionLogic.Shape(record: $0).isGroupRecord } ?? false,
            editOpenRecord: {
                guard let record, RootCommandPerformer.keyboardMayAct(navigation) else { return }
                viewModel.editOpenRecord(record)
            },
            deleteOpenRecord: {
                guard let record, RootCommandPerformer.keyboardMayAct(navigation),
                      RecordContextActionLogic.actions(.init(record: record)).canDelete
                else { return }
                viewModel.requestDelete(record)
            },
            move: { direction in
                guard RootCommandPerformer.keyboardMayAct(navigation) else { return }
                viewModel.openNeighbor(direction)
            }
        )
    }

    /// Lista y detalle (`ListDetailSplit`): en ventana ancha a la vez; en compacta se pliega solo a la
    /// pila de siempre (ADR «Yala se adapta por espacio, no por dispositivo»).
    private var mainContent: some View {
        ListDetailSplit(preferredCompactColumn: $compactColumn) {
            listColumn
        } detail: {
            detailColumn
        }
        .environment(\.horizontalSizeClass, pageSizeClass)
        // Al pasar a la vista calendario en una ventana ancha, lo abierto en la columna de detalle se cierra: la página
        // pasa a una columna y no tiene dónde enseñarlo al lado.
        .onChange(of: recordsViewModel.recordsViewMode) { _, mode in closeOpenRecordForCalendarPage(mode) }
    }

    private func closeOpenRecordForCalendarPage(_ mode: RecordsViewMode) {
        guard RecordsCalendarPageLogic.pageSizeClass(window: horizontalSizeClass, viewMode: mode) != horizontalSizeClass
        else { return }
        recordsViewModel.openRecordID = nil
    }

    @ViewBuilder
    private var detailColumn: some View {
        if let record = openRecord {
            TransactionDetailSheet(
                transaction: record,
                presentation: .column,
                onEdit: { recordsViewModel.editOpenRecord(record) },
                onDuplicate: { recordsViewModel.duplicateRecord(record) },
                onDelete: { recordsViewModel.deleteOpenRecord(
                    record, context: modelContext, alcance: $0,
                    undoName: RecordDeleteConfirmationText.undoName(for: record, preferences: appPreferences)) },
                deleteIsUndoable: true
            )
            .announcesShownInDetailColumn(id: record.persistentModelID)
            .id(record.persistentModelID)
        } else {
            ContentUnavailableView(L10n.Records.detailPlaceholder, systemImage: ConfigurableTab.records.iconName)
                .yalaScreenBackground(.panel)
                .accessibilityIdentifier("records_detail_placeholder")
                .marksEmptyDetailColumn()
        }
    }

    private var listColumn: some View {
            // La misma lista que Estadísticas › Registros (`Records/Compartida/`, decisión de Jürgen del 17-nov).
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
            .environment(\.statsMoneyTodayMemory, moneyTodayMemory)
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    // Un contenedor propio para los flotantes: su animación no alcanza a la barra de selección.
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
                                onChatTap: { startChat() },
                                onUpgradeChat: { showUpgradeForChat = true }
                            )
                            .transition(.opacity)
                        }
                    }
                    // Entran y salen fundiéndose con el modo selección y el de repetidos. Implícita: dentro de la
                    // pestaña un `withAnimation` no anima.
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
                    }
                }
            }
            .yalaScreenBackground(.panel)
            // La barra de selección entra y sale; con Reducir movimiento, en seco (card C6).
            .animation(reduceMotion ? nil : DS.Animation.appear, value: recordsViewModel.isSelectionMode)
            .animation(reduceMotion ? nil : DS.Animation.appear, value: recordsViewModel.selectedRecordIDs.isEmpty)
            .navigationTitle(L10n.Records.title)
            .prefersToolbarItemsInVerticalBar()
            .toolbar {
                if recordsViewModel.isSelectionMode {
                    selectionModeToolbar
                } else {
                    normalModeToolbar
                }
            }
            .navigationBarBackButtonHidden(recordsViewModel.isSelectionMode)
    }

    /// El «+» flota siempre (variante B del análisis «flotante vs botones del hero», Jürgen 2-dic-2026), salvo
    /// en modo selección y revisando repetidos: ahí se revisa, no se apunta.
    private var showsFloatingActions: Bool {
        !recordsViewModel.isSelectionMode && !recordsViewModel.duplicateModeActive
    }

    /// Yala IA: Pro → presentación, permiso o chat (`YalaAIOnboardingLogic`).
    private func startChat() {
        guard FeatureGateService.shared.canAccess(.chatAssistant) else {
            showUpgradeForChat = true
            return
        }
        switch YalaAIOnboardingLogic.nextScreen(
            consentAccepted: appPreferences.aiChatConsentAccepted,
            onboardingShown: appPreferences.hasShownYalaAIOnboarding
        ) {
        case .onboarding: showYalaAIOnboarding = true
        case .chat: showChatSheet = true
        case .consent: showChatConsentAlert = true
        }
    }

    /// Sin cuenta o sin categorías, la fila lleva a la salida, como la del Panel (card 7jfp).
    private func resolveMissingStep() {
        switch dataViewModel.quickActionsState {
        case .needsAccount:
            missingStepExit = .createAccount
        case .needsCategories:
            switch dataViewModel.createCategoriesAction() {
            case .seedDefaults: DS.Haptic.success()
            case .openCategoriesSettings: missingStepExit = .categoriesSettings
            }
        case .ready:
            break
        }
    }

    // MARK: - Normal Mode Toolbar

    @ToolbarContentBuilder
    private var normalModeToolbar: some ToolbarContent {
        // «Seleccionar» a la vista y «···», los mismos de Estadísticas › Registros (`RecordsToolbarItems`). En la columna
        // de la lista del iPad, «Seleccionar» con icono: con el texto, el título no cabía (decisión 67 de 2.3). La
        // columna de lista no tiene título grande (medido: `.large` no cambia nada ahí).
        RecordsToolbarItems(
            viewModel: recordsViewModel, accent: theme.accentText, selectIconOnly: pageSizeClass == .regular)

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
    private func reloadAndRecalculate(desdeLaEntrada: Bool = false) {
        scheduleRecalculation(reload: true, desdeLaEntrada: desdeLaEntrada)
    }

    private func scheduleRecalculation(reload: Bool, desdeLaEntrada: Bool = false) {
        if reload { pendingReload = true }
        // Pedida y no terminada: si el freno la descarta o la corta, la vuelta a primer plano la rehace.
        calculationInFlight = true
        guard !isInBackground else { return }
        // Tirones 2.3.1: con otra pestaña delante no se calcula; la aparición lo hace (`appearAfterSetContext`).
        guard PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown, desdeLaEntrada: desdeLaEntrada) == .calcularAhora
        else { return }
        recalculateTask?.cancel()
        recalculateTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            // Card 7e60: con el almacén de esta pantalla ya soltado (cerrar sesión en la nube), ni recarga ni recalcula.
            guard !Task.isCancelled, !dataViewModel.isDetachedFromMountedStore else { return }
            guard await reloadIfPending() else { return }
            // Cancelada o cortada a medias, `calculationInFlight` sigue en true: la vuelta o la aparición la rehacen.
            guard await performCalculationInSteps() else { return }
            calculationInFlight = false
        }
    }

    // MARK: - Vuelta a primer plano (lote 1 de eficiencia)

    /// Lo que puede cambiar la lista sin que Registros lo oiga mientras la app está fuera.
    private func currentFirma() -> FirmaAlVolver {
        FirmaAlVolver.tomar(
            dataVersion: sessionState.dataVersion, storeSaves: StoreSaveCounter.shared.count, now: .now, calendar: .current)
    }

    /// Irse pone el freno y apunta la firma; volver solo recarga si algo cambió, y oculta no calcula: lo hará al aparecer.
    /// Antes cada vuelta recargaba y recalculaba la lista entera, también con Registros detrás de otra pestaña.
    private func handleScenePhase(_ newPhase: ScenePhase) {
        switch newPhase {
        case .background, .inactive:
            frescura.alIrse(currentFirma())
            if recalculateTask != nil { recalculateTask?.cancel() }
            isInBackground = true
        case .active:
            guard isInBackground else { return }
            VueltaAPrimerPlano.alVolver(
                "registros",
                paginaVisible: isRootPageShown,
                soltarFreno: { isInBackground = false },
                comprobar: { reloadIfChangedWhileAway() },
                alQuedarOculta: { frescura.alVolverOculta() }
            )
        @unknown default:
            break
        }
    }

    private func reloadIfChangedWhileAway() {
        let reload = frescura.alVolverVisible(
            ahora: currentFirma(),
            trabajoSinTerminar: calculationInFlight || pendingReload,
            cambiosSinGuardar: modelContext.hasChanges
        )
        #if DEBUG
        print("RecordsStandaloneView: volver → \(reload ? "recarga" : "sin cambios, no recarga")")
        #endif
        if reload { reloadAndRecalculate(desdeLaEntrada: true) }
    }

    /// Aparecer tras una vuelta con la página oculta: recarga si algo cambió desde que la app se fue; si no, la pasada de
    /// siempre sobre lo cargado. Con un contexto nuevo (la primera entrada), la carga por tramos y la pasada, sin la
    /// espera de 150 ms.
    private func appearAfterSetContext(isNewContext: Bool) {
        let reload = frescura.alAparecer(
            ahora: currentFirma(),
            trabajoSinTerminar: calculationInFlight || pendingReload,
            cambiosSinGuardar: modelContext.hasChanges
        )
        if isNewContext {
            calculateOnAppear(reload: true)
        } else if reload == true || pendingReload {
            // Lo que se pidió con la página oculta y traía recarga (tirones 2.3.1) también recarga aquí.
            reloadAndRecalculate(desdeLaEntrada: true)
        } else {
            calculateOnAppear()
        }
    }

    /// La pasada de la aparición, sobre lo cargado (`setContext` ya leyó si el contexto era nuevo). Tirones 2.3.1: va en
    /// una tarea que cede el hilo, sin la espera de 150 ms, para que el esqueleto (o la lista de antes) se pinte primero.
    /// Antes corría entera dentro del `onAppear`. Con `reload`, lee antes por tramos (la primera entrada).
    private func calculateOnAppear(reload: Bool = false) {
        if reload { pendingReload = true }
        calculationInFlight = true
        recalculateTask?.cancel()
        recalculateTask = Task { @MainActor in
            guard await reloadIfPending() else { return }
            guard await performCalculationInSteps() else { return }
            calculationInFlight = false
        }
    }

    /// La recarga pendiente, por tramos que ceden el hilo (tirones 2.3.1 · 6). Si se corta no publica nada y la deja
    /// pendiente: la siguiente pasada (o la vuelta, o la aparición) la rehace. `false` si se cortó.
    private func reloadIfPending() async -> Bool {
        guard pendingReload else { return true }
        guard await dataViewModel.loadDataInSlices() else { return false }
        pendingReload = false
        return true
    }

    /// Filtra, agrupa y resume por tramos que ceden el hilo (`CesionDelHilo`, el molde del Panel). Devuelve false si se
    /// canceló o el almacén se soltó a medias: entonces no publica nada.
    private func performCalculationInSteps() async -> Bool {
        let cesion = CesionDelHilo(sigue: { !dataViewModel.isDetachedFromMountedStore })
        do {
            try await cesion.ceder()
            try await recordsViewModel.applyFiltersInSteps(
                transactions: dataViewModel.allTransactions,
                tags: dataViewModel.tags,
                context: modelContext,
                currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                cesion: cesion
            )
        } catch {
            #if DEBUG
            print("RecordsStandaloneView: cálculo por tramos cortado: \(error)")
            #endif
            return false
        }
        LoadTimeMarks.ready(.records)
        return true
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

// MARK: - Sheets Modifier

private struct RecordsStandaloneSheets: ViewModifier {
    @Environment(AppPreferences.self) private var appPreferences
    @Bindable var recordsViewModel: RecordsViewModel
    @Binding var showDeleteConfirmation: Bool
    @Binding var showBulkEditSheet: Bool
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
    @Binding var isPresentingSettings: Bool
    let modelContext: ModelContext
    let recalculateData: () -> Void
    let reloadAndRecalculate: () -> Void
    /// Lo escrito en «Nuevo registro» mientras su hoja siga abierta: si SwiftUI rehace el contenido de la hoja (entrada
    /// desde fuera con el formulario a medias), el formulario lo retoma. Se descarta al cerrarse la hoja.
    @State private var newRecordDraft = NewRecordDraft()

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $recordsViewModel.showFiltersSheet) {
                RecordsFiltersView(recordsViewModel: recordsViewModel, offersTransfers: true)
                    .onDisappear { recalculateData() }
            }
            .sheet(isPresented: $recordsViewModel.showNewTransaction, onDismiss: { newRecordDraft.discard() }) {
                NewTransactionView(draft: newRecordDraft)
                    .newRecordSheetIdentity()
                    .presentationDetents([.large])
                    .onDisappear { reloadAndRecalculate() }
            }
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
            .yalaAIChat(isPresented: $showChatSheet, onManualEntry: { recordsViewModel.showNewTransaction = true })
            .yalaAIOnboardingSheet(
                isPresented: $showYalaAIOnboarding,
                pendingOpenChat: $pendingOpenChatAfterOnboarding,
                showChatSheet: $showChatSheet,
                launcher: .records,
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

// MARK: - Observers Modifiers

/// La columna de detalle (ventana ancha): qué abre un toque, qué se ve con el split plegado y cuándo se cierra lo
/// abierto. Repartido en dos modificadores cortos, como los demás observadores de esta vista: el compilador de
/// Xcode 26.6 (CI) no tipa a tiempo una cadena de cinco `onChange` con cierres (medido dos veces el 2026-09-29).
private struct RecordsDetailColumnObservers: ViewModifier {
    let recordsViewModel: RecordsViewModel
    @Binding var compactColumn: NavigationSplitViewColumn
    let horizontalSizeClass: UserInterfaceSizeClass?
    let allTransactions: [TransactionItem]

    func body(content: Content) -> some View {
        content
            .onAppear { syncOpensInColumn(horizontalSizeClass) }
            .onChange(of: horizontalSizeClass) { _, newClass in syncOpensInColumn(newClass) }
            .modifier(RecordsOpenRecordObservers(
                recordsViewModel: recordsViewModel,
                compactColumn: $compactColumn,
                horizontalSizeClass: horizontalSizeClass,
                allTransactions: allTransactions))
    }

    private func syncOpensInColumn(_ sizeClass: UserInterfaceSizeClass?) {
        recordsViewModel.opensDetailInColumn = sizeClass == .regular
    }
}

private struct RecordsOpenRecordObservers: ViewModifier {
    let recordsViewModel: RecordsViewModel
    @Binding var compactColumn: NavigationSplitViewColumn
    let horizontalSizeClass: UserInterfaceSizeClass?
    let allTransactions: [TransactionItem]

    func body(content: Content) -> some View {
        content
            .onChange(of: recordsViewModel.openRecordID) { _, newID in followOpenRecord(newID) }
            .onChange(of: compactColumn) { _, newColumn in closeOnBack(newColumn) }
            .onChange(of: allTransactions) { closeIfTheRecordIsGone() }
    }

    /// Con un registro abierto, el split plegado lo enseña empujado; sin él, la lista.
    private func followOpenRecord(_ id: PersistentIdentifier?) {
        compactColumn = id == nil ? .sidebar : .detail
    }

    /// Atrás en el split plegado: el registro se cierra. En ancho el split no toca esta columna, así que solo la
    /// mueve el gesto del usuario.
    private func closeOnBack(_ column: NavigationSplitViewColumn) {
        guard column == .sidebar, recordsViewModel.openRecordID != nil, horizontalSizeClass != .regular else { return }
        recordsViewModel.openRecordID = nil
    }

    /// Registro abierto que ya no existe (borrado desde el editor u otro dispositivo): la columna vuelve al vacío
    /// en vez de sostener un objeto muerto.
    private func closeIfTheRecordIsGone() {
        guard let id = recordsViewModel.openRecordID else { return }
        guard !allTransactions.contains(where: { $0.persistentModelID == id }) else { return }
        #if DEBUG
        print("RecordsStandaloneView: el registro abierto ya no está, se cierra la columna")
        #endif
        recordsViewModel.openRecordID = nil
    }
}

/// El registro que la ventana trae pedido (`SceneNavigation.pendingRecordID`, fase 4 del carril adaptativo): se abre
/// en cuanto lo cargado lo contiene, por el MISMO camino que un toque en su fila (columna en ancha, hoja en compacta).
/// Si lo cargado ya no lo contiene, se olvida: lo borraron entre el gesto y la ventana nueva.
private struct RecordsPendingRecordObserver: ViewModifier {
    let recordsViewModel: RecordsViewModel
    let horizontalSizeClass: UserInterfaceSizeClass?
    let allTransactions: [TransactionItem]
    @Environment(SceneNavigation.self) private var navigation

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.pendingRecordID, initial: true) { openPendingRecord() }
            .onChange(of: allTransactions) { openPendingRecord() }
    }

    private func openPendingRecord() {
        guard let id = navigation.pendingRecordID, !allTransactions.isEmpty else { return }
        navigation.pendingRecordID = nil
        guard let record = allTransactions.first(where: { $0.persistentModelID == id }) else { return }
        // El tamaño se fija aquí y no se espera al `onAppear` de la columna: en el primer montaje los dos corren en la
        // misma pasada y el orden no está garantizado.
        recordsViewModel.opensDetailInColumn = horizontalSizeClass == .regular
        recordsViewModel.showRecordDetail(record)
    }
}

/// Session state navigation observer
private struct RecordsNavObserver: ViewModifier {
    let sessionState: SessionState
    @Environment(SceneNavigation.self) private var navigation
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.selectedMainTab) { _, newTab in
                if newTab == .records { recalculateData() }
            }
    }
}

/// Session state filter observers - Part 1a
private struct RecordsSessionObservers1a: ViewModifier {
    let sessionState: SessionState
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: sessionState.selectedAccountIDs) { _, _ in recalculateData() }
            .onChange(of: sessionState.selectedCategoryIDs) { _, _ in recalculateData() }
            .onChange(of: sessionState.selectedSubcategoryIDs) { _, _ in recalculateData() }
    }
}

/// Session state filter observers - Part 1b
private struct RecordsSessionObservers1b: ViewModifier {
    let sessionState: SessionState
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: sessionState.selectedTags) { _, _ in recalculateData() }
            .onChange(of: sessionState.selectedPeriod) { _, _ in recalculateData() }
    }
}

/// Session state filter observers - Part 2a
private struct RecordsSessionObservers2a: ViewModifier {
    let sessionState: SessionState
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: sessionState.selectedNeeds) { _, _ in recalculateData() }
            .onChange(of: sessionState.selectedTransactionNatures) { _, _ in recalculateData() }
            .onChange(of: sessionState.selectedCurrencies) { _, _ in recalculateData() }
    }
}

/// Session state filter observers - Part 2b
private struct RecordsSessionObservers2b: ViewModifier {
    let sessionState: SessionState
    let dataViewModel: DetailContainerViewModel
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: sessionState.amountCondition) { _, _ in recalculateData() }
            .onChange(of: sessionState.searchText) { _, _ in recalculateData() }
            .onChange(of: sessionState.excludedFilterSets) { _, _ in recalculateData() }
            .onChange(of: sessionState.customDateRange) { _, _ in recalculateData() }
            // Sin `onChange(of: dataViewModel.allTransactions)` (retirado el 2026-10-30, encargo
            // `eficiencia-carga-por-vista`): el array solo cambia en `setContext` (el `onAppear`, que calcula justo
            // después) y en `scheduleRecalculation` (que también), así que pedía un segundo cálculo entero 150 ms más
            // tarde sobre los mismos datos, y comparaba el histórico entero en cada repintado para saberlo.
    }
}

/// Combined observers modifier - Part 1
private struct RecordsStandaloneObservers1: ViewModifier {
    let sessionState: SessionState
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(RecordsNavObserver(
                sessionState: sessionState,
                recalculateData: recalculateData
            ))
            .modifier(RecordsSessionObservers1a(
                sessionState: sessionState,
                recalculateData: recalculateData
            ))
            .modifier(RecordsSessionObservers1b(
                sessionState: sessionState,
                recalculateData: recalculateData
            ))
    }
}

/// Combined observers modifier - Part 2
private struct RecordsStandaloneObservers2: ViewModifier {
    let sessionState: SessionState
    let dataViewModel: DetailContainerViewModel
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(RecordsSessionObservers2a(
                sessionState: sessionState,
                recalculateData: recalculateData
            ))
            .modifier(RecordsSessionObservers2b(
                sessionState: sessionState,
                dataViewModel: dataViewModel,
                recalculateData: recalculateData
            ))
    }
}

/// Main combined observers modifier
private struct RecordsStandaloneObservers: ViewModifier {
    let sessionState: SessionState
    let dataViewModel: DetailContainerViewModel
    let recalculateData: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(RecordsStandaloneObservers1(
                sessionState: sessionState,
                recalculateData: recalculateData
            ))
            .modifier(RecordsStandaloneObservers2(
                sessionState: sessionState,
                dataViewModel: dataViewModel,
                recalculateData: recalculateData
            ))
    }
}

// MARK: - Preview

#Preview {
    RecordsStandaloneView()
        .environment(SceneNavigation())
        .environment(SessionState.shared)
}

// MARK: - Tras comprar Pro (UX 2.2 · L17-9)

extension RecordsStandaloneSheets {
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
