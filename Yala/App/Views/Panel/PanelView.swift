//
//  PanelView.swift
//  Yala
//
//  Created by Yala Refactoring.
//

import SwiftData
import SwiftUI
import UIKit

// MARK: - Panel (pantalla de inicio)

struct PanelView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// La página que se ve: la guía de «días después» no arranca con el Panel oculto.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    @Environment(ExchangeRateService.self) private var exchangeRateService
    @Environment(CurrencyConverter.self) private var currencyConverter

    let viewModel: PanelViewModel
    @Binding var sheets: PanelSheetState

    /// **El veredicto de App Attest de ESTE teléfono.** Es lo único del aviso que no se puede leer reactivamente:
    /// sale de `UserDefaults` y depende del reloj. Lo mantiene al día `cloudAttestVerdictWatcher`; las otras dos
    /// condiciones las lee `CloudAttestNotice.isShowing` vivas, en el body (ticket
    /// `cloud-tab-does-not-say-this-phone-cannot-sync-personal-data`).
    @State private var attestVerdictIsTerminal = false
    /// Card pz4v: el aviso de «inicia sesión», copiado del controller por `cloudSignInNoticeWatcher` (ver
    /// `CloudSignInNotice.current`). `nil` = no sale.
    @State private var syncSignInNotice: CloudSignInNotice.PanelValue?
    /// Solo para el punto del botón de filtros: lee los filtros de `SessionState`, no guarda nada.
    @State private var panelFilters = PanelSessionFilters()

    /// Periodic banner visibility
    @State private var showPeriodicBanner = false

    /// Nudge banner visibility (dormant/sporadic users)
    @State private var showNudgeBanner = false
    /// El aviso que se está enseñando de la cola (UX 2.2 · L3-8). `nil` = el primero.
    @State private var selectedNotice: PanelNotice?
    /// Card vbf9: el marcador de migración de otro dispositivo llegó por iCloud (`CloudMigrationController.markerDecision`).
    /// En un `@State` y no en el body: es un `fetchCount`, y el body del Panel se re-evalúa durante el scroll. Lo refrescan
    /// la aparición, cada cambio de datos (el marcador llega por el espejo) y cada vuelta a primer plano.
    @State private var cloudAdoptMarkerPresent = false
    /// La persona cerró el aviso en este arranque.
    @State private var cloudAdoptOfferDismissed = false
    /// La misma clave que lee `ContextualGuideBanner.panel()`: el Panel necesita saber si la guía sigue puesta para
    /// contarla en «1 de N».
    @AppStorage("guide.panel.dismissed") private var panelGuideDismissed = false

    @Environment(AppPreferences.self) private var appPreferences

    /// La cascada de abrir el Panel (`EntradaPanel.swift`): una vez, al terminar la carga.
    @State private var entrada = EntradaPanel()
    private var movimiento: Bool { Movimiento.activo(reduceMotion: reduceMotion) }
    private var cubiertoPorLaEntrada: Bool { movimiento && entrada.fase == .cubierto }

    @State private var showTodayFXCoachMark = false
    @State private var todayFXCoachMarkIndex = 0

    /// Controla si el título del navigation bar es visible. Solo aparece tras
    /// hacer scroll lo suficiente para que el saludo del hero desaparezca,
    /// evitando duplicar identidad ("Panel de X" arriba + "Hola, X" en hero).
    @State private var showInlineTitle = false

    /// Umbrales con histéresis para el título en el toolbar. El título
    /// aparece apenas el usuario scrollea por encima del `show`, y solo
    /// desaparece al volver al borde superior — evita oscilación con
    /// scroll inertial cerca del límite.
    private static let inlineTitleShowAt: CGFloat = 8
    private static let inlineTitleHideAt: CGFloat = 0


    /// Check if voice input is locked (Pro feature)
    private var isVoiceLocked: Bool {
        !FeatureGateService.shared.canAccess(.voiceInput)
    }

    /// Check if image input is locked (Pro feature)
    private var isImageLocked: Bool {
        !FeatureGateService.shared.canAccess(.imageInput)
    }

    /// Gate del coach mark "Today FX": primera vez en multi-currency con la
    /// métrica balance cubriendo hoy. Vive en PanelView para que
    /// el spotlight no se clipe al frame del card de Tendencias.
    private var shouldShowTodayFXCoachMark: Bool {
        guard !UITestHooks.isActive else { return false }
        guard viewModel.dataTrendType == .balance else { return false }
        guard viewModel.trendLiveAnchor != nil else { return false }
        guard (viewModel.trendLiveAnchorBreakdown?.count ?? 0) > 1 else { return false }
        guard !appPreferences.hasSeenTodayFXCoachMark else { return false }
        // Panel progresivo: ningún coach mark con Primeros pasos a medias (acuerdo del 19-nov-2026).
        guard panelGate.allowsCoachMarks else { return false }
        return true
    }

    // MARK: - Setup Checklist Navigation

    /// Primeros pasos se ve en el Panel. Bajo `-uitest` se calla, salvo `-uitest-show-setup-deck` (su XCUITest).
    private var showsSetupDeck: Bool {
        (!UITestHooks.isActive || UITestHooks.showsSetupDeck) && SetupChecklistManager.shared.showsDeck
    }

    /// La llegada tranquila (Y23-05): el mazo es la única acción del Panel.
    private var isQuietArrival: Bool {
        showsSetupDeck && SetupChecklistManager.shared.isQuietArrival
    }

    /// Con el esqueleto «con forma de datos» (tenía datos la última vez) no hay «+» ni salida a lo que falta: mientras
    /// carga, el Panel aún no sabe si hay cuenta, y ofrecer «Crea tu primera cuenta» a quien ya tenía datos es falso
    /// (lote nocturno A de 2.3.1). El esqueleto de primera vez sí la conserva.
    private var hidesFABForDataSkeleton: Bool {
        skeletonShowsDataShape && (!viewModel.isReady || PanelSkeletonMemory.holdsForUITest)
    }

    /// Lo que el Panel deja ver con Primeros pasos a medias (Panel progresivo, acuerdo de Jürgen del 19-nov-2026).
    private var panelGate: PrimerosPasosPanelGate {
        SetupChecklistManager.shared.panelGate()
    }

    /// Mientras se está en el paso 1 (sin cuenta), el mazo va centrado con «Hola, <nombre>» encima (opción B de Jürgen,
    /// 25-nov-2026). Al crear la cuenta el saludo se va y el mazo sube, con la animación del contenido del Panel.
    private var centersSetupDeck: Bool {
        PrimerosPasosGreetingLogic.centersDeck(
            showsDeck: showsSetupDeck,
            isAllComplete: SetupChecklistManager.shared.isAllComplete,
            accountStepResolved: panelGate.showsAccounts)
    }

    /// Lo que baja el bloque del saludo y el mazo para quedar en el centro de lo visible.
    private var setupDeckCenteringOffset: CGFloat {
        guard centersSetupDeck else { return 0 }
        return PrimerosPasosGreetingLogic.centeringOffset(
            visibleHeight: panelVisibleHeight,
            blockHeight: setupDeckBlockFrame.height,
            naturalTop: setupDeckBlockFrame.minY - setupDeckAppliedOffset + DS.Spacing.lg)
    }

    /// El título al bajar: con nombre propio, «Panel de <nombre>»; sin él, «Panel» en el idioma de la app.
    private var panelInlineTitle: String {
        let name = AppPreferences.panelTitleName(userName: appPreferences.userName,
                                                 placeholders: ["Usuario", L10n.Profile.defaultName])
        return name.map { L10n.Panel.title($0) } ?? L10n.Tab.panel
    }

    /// El saludo: el nombre que Yala sabe (el de Ajustes, que llena la bienvenida con Apple o Google), o solo «Hola».
    private var setupDeckGreeting: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(L10n.PrimerosPasos23.Greeting.title(name: PrimerosPasosGreetingLogic.greetingName(
                stored: appPreferences.userName,
                placeholders: ["Usuario", L10n.Profile.defaultName])))
                .font(DS.Typography.welcomeHeadline.weight(.bold))
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("setup_deck_greeting_title")
            Text(L10n.PrimerosPasos23.Greeting.subtitle)
                .font(DS.Typography.body)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("setup_deck_greeting_subtitle")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Con texto de accesibilidad el saludo se comía media pantalla y empujaba el mazo hacia abajo (barrido QA antes
        // de la build 11): crece hasta el mayor tamaño normal y ahí se queda. Sus fuentes son estilos de texto, así que
        // el tope las alcanza; a tamaño normal no cambia nada.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("setup_deck_greeting")
    }

    /// El mazo, también con «Solo gastos» (Jürgen, 19-nov-2026): los mismos siete pasos. Hasta entonces «Solo gastos»
    /// llegaba con un botón suelto «Anotar el primer gasto» en vez del mazo, y Primeros pasos no salía.
    private var setupDeckSlot: some View {
        SetupChecklistCard(
            manager: SetupChecklistManager.shared,
            onStepTapped: { step in handleSetupStep(step) }
        )
        // Telemetría del usuario nuevo (card 4b7h): vio Primeros pasos.
        .onAppear { MetricsService.used(.primerosPasosVe) }
    }

    /// Lo que cuenta para dar pasos por hechos; si cambia, se vuelve a mirar.
    private var setupDetectionKey: [Int] {
        [viewModel.accounts.count, viewModel.transactions.count, viewModel.budgets.count,
         viewModel.scheduledPayments.count]
    }

    /// ¿Apuntó algo la persona (sin el «Saldo inicial» ni los ajustes)? Quien lo pregunta solo mira si es cero, y el
    /// `body` lo pregunta en cada pasada: contarlos todos recorría la historia entera cada vez (YAL-913). Se para en el
    /// primero.
    private var userRecordCount: Int {
        viewModel.transactions.contains(where: {
            SetupChecklistManager.countsAsUserRecord(balanceAdjustmentType: $0.balanceAdjustmentType)
        }) ? 1 : 0
    }

    /// Lo que decide si «Empieza con tu último mes» se abre al llegar (Tutoriales y guías 2.4, parte 2).
    private var importar24Llegada: Importar24Logica.Llegada {
        Importar24Logica.Llegada(
            deckShown: showsSetupDeck,
            panelReady: viewModel.isReady,
            firstAccountPending: SetupChecklistManager.shared.currentStep?.id == .firstAccount,
            accountCount: viewModel.accounts.count(where: \.isBillableUserAccount),
            userRecordCount: userRecordCount,
            alreadyOffered: UserDefaults.standard.bool(forKey: Importar24Logica.Clave.ofrecido),
            uiTestBlocks: UITestHooks.isActive && !Importar24SemillaUITest.permiteLlegada)
    }

    /// El aviso del Panel vacío (I3): desde «Recuérdamelo mañana» hasta el primer registro.
    private var importar24AvisoDesde: Date? {
        let desde = Importar24Apertura.shared.recordatorioDesde
        guard Importar24Logica.muestraAviso(deckShown: showsSetupDeck, recordatorioDesde: desde,
                                            userRecordCount: userRecordCount) else { return nil }
        return desde
    }

    /// Da por hechos los pasos que los datos ya cumplen.
    private func detectSetupSteps() {
        SetupChecklistManager.shared.autoDetect(
            accountCount: viewModel.accounts.count(where: \.isBillableUserAccount),
            // Sin el «Saldo inicial» ni los ajustes: no los apuntó la persona (`countsAsUserRecord`).
            transactionCount: viewModel.transactions.count(where: {
                SetupChecklistManager.countsAsUserRecord(balanceAdjustmentType: $0.balanceAdjustmentType)
            }),
            budgetCount: viewModel.budgets.count,
            scheduledCount: viewModel.scheduledPayments.count,
            groupCount: setupGroupCount()
        )
    }

    /// Grupos en los que está la persona, para dar por hecho el paso 5.
    private func setupGroupCount() -> Int {
        do {
            return try modelContext.fetchCount(FetchDescriptor<SplitGroup>(predicate: #Predicate { !$0.isHiddenForAll }))
        } catch {
            #if DEBUG
            print("PanelView: Error contando grupos para Primeros pasos: \(error)")
            #endif
            return 0
        }
    }

    /// Paso 5 (Y23-13): si ya vio el onboarding de Grupos, el paso se da por hecho y un aviso lo dice; si no, su
    /// onboarding como página del tutorial.
    private func startGroupsStep() {
        switch GroupsTutorialLogic.entry(hasShownGroupsOnboarding: appPreferences.hasShownGroupsOnboarding) {
        case .alreadySeen:
            SetupChecklistManager.shared.markCompleted(.groups)
            SavedRecordNotice.showInfo(message: L10n.PrimerosPasos23.Groups.alreadySeen)
        case .showTutorial:
            sheets.showGroupsTutorial = true
        }
    }

    /// Paso 6 (Y23-14): abre «Más» solo y la guía enseña ahí dónde viven las gráficas, con «Entendido» (pulido del
    /// 2026-11-20; antes pedía tocar la pestaña y llevaba «Omitir»). Terminada, el paso queda hecho y el mazo pasa al 7.
    /// Irse a otra pestaña la cierra sin tocar el mazo. Sin «Más» en la barra (iPad a pantalla completa), las gráficas
    /// están en su propia pestaña: se abren y el paso queda hecho.
    /// Al terminarla vuelve al Panel, con el mazo ya en el paso 7 (observación del iPhone 14, 25-nov-2026: «mira dónde me
    /// dejó, tirado» en Más).
    private func startChartsStepGuide() {
        let markDone = { SetupChecklistManager.shared.markCompleted(.whereMoneyGoes) }
        guard sizeClass != .regular else {
            navigation.navigateToDetail(.insights)
            markDone()
            return
        }
        let navigation = self.navigation
        let finishAndReturn = {
            markDone()
            navigation.selectMainTab(.panel)
        }
        guard PlaceGuideCenter.shared.start(.chartsStep, onFinish: finishAndReturn,
                                            onSkip: { SetupChecklistManager.shared.markSkipped(.whereMoneyGoes) })
        else { return }
        navigation.selectMainTab(.more)
    }

    /// Lo que abre cada paso del mazo (Y23-05): los pasos 1 a 5 y el 7, su flujo guiado (Y23-07 a Y23-13 y Y23-16); el 6,
    /// la guía de Más (Y23-14).
    private func handleSetupStep(_ step: SetupStepID) {
        switch step {
        case .firstAccount:
            sheets.showFirstAccountFlow = true
        case .firstExpense:
            sheets.showRecordTutorial = true
        case .firstBudget:
            sheets.showFirstBudgetFlow = true
        case .scheduledPayment:
            sheets.showFirstScheduledPaymentFlow = true
        case .groups:
            startGroupsStep()
        case .whereMoneyGoes:
            startChartsStepGuide()
        case .homeScreen:
            sheets.showHomeScreenTutorial = true
        case .tryVoiceInput:
            FeatureGateService.shared.enableSetupTrial(for: .voiceInput)
            sheets.isVoiceSetupTrial = true
            if appPreferences.hasCurrentAIDataConsent {
                sheets.showVoiceRecording = true
            } else {
                sheets.pendingAIInput = .voice
                sheets.showAIConsentAlert = true
            }
        case .tryImageInput:
            FeatureGateService.shared.enableSetupTrial(for: .imageInput)
            sheets.isImageSetupTrial = true
            sheets.setupTrialExampleImages = loadExampleImages()
            if appPreferences.hasCurrentAIDataConsent {
                sheets.showImageSelection = true
            } else {
                sheets.pendingAIInput = .image
                sheets.showAIConsentAlert = true
            }
        }
    }

    private func loadExampleImages() -> [UIImage]? {
        let supportedLangs: Set<String> = ["de", "en", "es", "fr", "it", "pt"]
        let lang = LanguageManager.baseLanguageCode(of: Bundle.main.preferredLocalizations.first ?? "en")
        let suffix = supportedLangs.contains(lang) ? lang : "en"
        let images = [
            "ExampleImages/example-receipt-\(suffix)",
            "ExampleImages/example-bank-alert-\(suffix)",
            "ExampleImages/example-transaction-list-\(suffix)"
        ].compactMap { UIImage(named: $0) }
        return images.isEmpty ? nil : images
    }

    /// Chat: gate Pro → onboarding/consentimiento → chat. Reusa el pure-logic
    /// `YalaAIOnboardingLogic` en vez de reordenar los tres casos a mano.
    private func startChat() {
        guard FeatureGateService.shared.canAccess(.chatAssistant) else {
            sheets.showUpgradeForChat = true
            return
        }
        switch YalaAIOnboardingLogic.nextScreen(
            consentAccepted: appPreferences.aiChatConsentAccepted,
            onboardingShown: appPreferences.hasShownYalaAIOnboarding
        ) {
        case .onboarding: sheets.showYalaAIOnboarding = true
        case .chat:       sheets.showChatSheet = true
        case .consent:    sheets.showChatConsentAlert = true
        }
    }

    // MARK: - Nudge CTA Routing

    private func handleNudgeAction(_ nudge: NudgeType) {
        switch nudge.actionType {
        case .activateFullMode:
            RouterEntryGate.shared.submit(.presentFullModeActivation)
        case .openGroupDetail:
            navigation.navigateToGroups()
        case .openPanel, .dismiss:
            break
        }
    }

    // MARK: - Toolbar Buttons

    /// Filtros del Panel: la misma hoja que Estadísticas e Informes, con todas las cuentas que quieras a la vez. El
    /// punto dice que el usuario filtró algo (`hasUserFilters`).
    private var filtersToolbarButton: some View {
        Button {
            sheets.showFilters = true
        } label: {
            // Con título además del icono: si no cabe en la barra vertical del iPhone Duo se va al menú «···», que enseña
            // el título; con solo el icono desaparecía. En una barra se ve el icono, como antes.
            Label(L10n.Accessibility.filters, systemImage: "line.3.horizontal.decrease")
                .font(DS.Typography.body).fontWeight(.medium)
                .foregroundStyle(.thToolbarIcon)
        }
        .filterBadge(isActive: panelFilters.hasUserFilters)
        .accessibilityLabel(L10n.Accessibility.filters)
        .accessibilityIdentifier("panel_filters_button")
    }

    private var sectionsConfigButton: some View {
        Button {
            DS.Haptic.light()
            sheets.showSectionsConfig = true
        } label: {
            // Con título además del icono, como Filtros: si no cabe en la barra vertical del iPhone Duo, va al menú «···».
            Label(L10n.Accessibility.sectionsConfig, systemImage: "square.grid.2x2")
                .font(DS.Typography.body).fontWeight(.medium)
                .foregroundStyle(.thToolbarIcon)
        }
        .accessibilityLabel(L10n.Accessibility.sectionsConfig)
        .accessibilityIdentifier("panel_sections_config")
        // «Arma tu Panel» (Y23-15) apunta aquí: la barra es de UIKit y no lleva anclas de la página.
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { PlaceGuideFrames.shared.configureButton = $0 }
    }

    private var inboxToolbarButton: some View {
        Button {
            LoadTimeMarks.begin(.inbox)
            sheets.showInbox = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "tray.fill")
                    .font(DS.Typography.body).fontWeight(.medium)
                    .foregroundStyle(.thToolbarIcon)

                // Badge with count
                if viewModel.pendingDrafts.count > 0 {
                    Text("\(min(viewModel.pendingDrafts.count, 99))")
                        .font(DS.Typography.captionSmall).fontWeight(.bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, DS.Spacing.xs)
                        .padding(.vertical, DS.Spacing.xxs)
                        .background(
                            Capsule()
                                .fill(Color.hotPink)
                        )
                        .offset(x: DS.Spacing.sm, y: -(DS.Spacing.xs + 2))
                }
            }
        }
        .accessibilityLabel(L10n.Accessibility.inbox)
        .accessibilityIdentifier("panel_inbox_button")
        // «Lo que Yala anota solo» (Y23-10) apunta aquí: la barra es de UIKit y no lleva anclas de la página.
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { PlaceGuideFrames.shared.inboxButton = $0 }
    }


    var body: some View {
        NavigationStack {
            mainContent
                // Mantiene al día el veredicto del attest (los tres momentos, en el propio modifier). El
                // decisivo es el aviso del store: el 401 llega con el Panel delante.
                .cloudAttestVerdictWatcher($attestVerdictIsTerminal)
                // Card pz4v: mantiene al día el aviso de «inicia sesión» (los momentos, en el propio modifier).
                .cloudSignInNoticeWatcher($syncSignInNotice)
                // Con datos en la última carga, la forma de un Panel con filas; si no, el esqueleto de siempre
                // (`PanelSkeletonMemory`: el Panel vacío enseñaba «Crea tu primera cuenta» a quien ya tiene datos).
                // Con movimiento aguanta hasta que están las cifras (Planificación es la última etapa que llena tarjetas), y se va mientras entra la cascada (`EntradaPanel`).
                .panelLoadingSkeleton(!viewModel.isReady || PanelSkeletonMemory.holdsForUITest || cubiertoPorLaEntrada,
                                      showsDataShape: skeletonShowsDataShape)
                .animation(movimiento ? Movimiento.destape : nil, value: cubiertoPorLaEntrada)
                .task(id: EntradaPanel.Momento(cargado: viewModel.isReady, calculado: viewModel.hasCalculatedPlanning)) {
                    await entrada.avanzar(.init(cargado: viewModel.isReady, calculado: viewModel.hasCalculatedPlanning))
                }
                // Title aparece solo tras scrollear (ver `showInlineTitle`),
                // evitando duplicación con el saludo del hero al inicio.
                .navigationTitle(showInlineTitle ? panelInlineTitle : "")
                .navigationBarTitleDisplayMode(.inline)
                .prefersToolbarItemsInVerticalBar()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        inboxToolbarButton
                    }
                    // Vista propia (icono + contador): en el iPhone Duo cerrado no pasaba sola a la barra vertical y,
                    // en el primer arranque, se pintaba flotando abajo encima de la gráfica. Con contador, de lo último
                    // en irse a «···».
                    .joinsVerticalBar()
                    .overflowsLast()
                    ToolbarItem(placement: .topBarTrailing) {
                        filtersToolbarButton
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        sectionsConfigButton
                    }
                    // Si la barra vertical del Duo no da para todo, ordenar las secciones es lo que menos se toca: lo
                    // primero en irse a «···».
                    .overflowsFirst()
                    ProfileToolbarItem {
                        sheets.isPresentingSettings = true
                    }
                }
        }
        .coachMarkOverlay(
            steps: ProTourSteps.todayFXSteps,
            isPresented: $showTodayFXCoachMark,
            currentIndex: $todayFXCoachMarkIndex,
            onComplete: { appPreferences.hasSeenTodayFXCoachMark = true }
        )
        .task(id: shouldShowTodayFXCoachMark) {
            guard shouldShowTodayFXCoachMark, !showTodayFXCoachMark else { return }
            do { try await Task.sleep(for: .seconds(1.5)) } catch { return }
            guard !Task.isCancelled, shouldShowTodayFXCoachMark else { return }
            // En seco: el overlay no tiene transición y su entrada la hace `CoachMarkOverlay` (card oxyr).
            showTodayFXCoachMark = true
        }
        .appliesPendingRemoteChanges(sessionState)
        // Guías «dónde vive cada cosa» y «días después» (Y23-15) y el paso 5 (Y23-13). Con ellas, «¿está el Panel a la
        // vista?» y la fase de la escena se leen en su propio modificador (`PanelSegunLaPaginaVisible`): leídas en este
        // `body`, cada cambio de pestaña o de fase repintaba el Panel entero (tirones 2.3.1 · 8).
        .modifier(PanelSegunLaPaginaVisible(sheets: $sheets, handleScenePhase: handleScenePhase))
        // Panel progresivo: lo que el mazo abre o cierra cambia las secciones que se pintan, y los consejos de TipKit.
        .modifier(PrimerosPasosPanelGateObserver(gate: panelGate, viewModel: viewModel))
        // Tutoriales y guías 2.4, parte 2: «Empieza con tu último mes», al llegar de la bienvenida y desde el aviso.
        .modifier(Importar24PanelPresentacion(llegada: { importar24Llegada }, clave: importar24Llegada,
                                              alCerrar: { viewModel.reloadAndRecalculate() }))
        .onAppear {
            LoadTimeMarks.begin(.panel)
            viewModel.setPageShown(true)
            // Inject AppPreferences BEFORE setContext so the first performCalculation
            // sees per-widget visibility state (P20-03 guards).
            viewModel.setAppPreferences(appPreferences)
            viewModel.setContext(
                modelContext,
                exchangeRateService: exchangeRateService,
                currencyConverter: currencyConverter,
                defaultCurrencyCode: appPreferences.defaultCurrencyCode.rawValue,
                sessionState: sessionState
            )
            // Seed BEFORE the first calculation so hidden sections don't do
            // work on app launch.
            viewModel.hiddenSections = panelGate.hiddenSections(
                Self.parseHiddenSections(appPreferences.resolvedSectionsHidden))
            Task { TransferMigrationService.migratePositiveTransfersIfNeeded(in: modelContext) }
            viewModel.syncFromSessionState(sessionState)
            reconcileAccountsSortOrder()
            // Solo si algo cambió desde la última carga: con el Panel oculto sus observadores ya recalcularon
            // (card `tablero-volver-al-panel-lo-recarga-y-recalcula-e-zpgm`, `PanelReloadFreshness`).
            viewModel.reloadOnAppearIfStale()
            refreshCloudAdoptMarker()
        }
        .onChange(of: sessionState.dataVersion) { _, _ in refreshCloudAdoptMarker() }
        .onDisappear {
            viewModel.setPageShown(false)
            viewModel.cancelRecalculation()
        }
        .onChange(of: appPreferences.defaultCurrencyCode) { _, newValue in
            viewModel.updateDefaultCurrencyCode(newValue.rawValue)
            viewModel.recalculateData()
        }
        // Las dos preferencias de «Tu dinero hoy» (el interruptor de Grupos y lo que la persona cambió por cuenta): el
        // saldo y la cobertura de la nota las leen al calcular, y el Panel no las ve en su firma de recarga.
        .modifier(PanelMoneyScopeObserver(appPreferences: appPreferences) { viewModel.recalculateData() })
        .onChange(of: appPreferences.includeGroupTransactionsInStats) { _, _ in
            // Mismo sheet del tab Grupos: el Financial Score (calculateHealthWidget)
            // incluye/excluye TX bridgeadas según esta preferencia. Recalcular
            // in-place para que "Salud Financiera" no quede stale al volver o vía
            // sync cross-device con el Panel ya montado.
            viewModel.recalculateData()
        }
        // Observa el valor RESUELTO, no la lista cruda: así el disparo cubre los dos
        // eventos que cambian lo que se ve —que se escriba la lista, y que el
        // centinela de siembra se encienda—. Con la lista cruda, un usuario cuya
        // configuración remota resulte ser «ninguna sección oculta» no dispararía
        // nada (el `didSet` corta al comparar `[]` con `[]`) y se quedaría viendo el
        // curado hasta reiniciar la app.
        .onChange(of: appPreferences.resolvedSectionsHidden) { oldValue, newValue in
            let next = panelGate.hiddenSections(Self.parseHiddenSections(newValue))
            guard viewModel.hiddenSections != next else { return }
            let previous = viewModel.hiddenSections
            viewModel.hiddenSections = next
            // Only recompute when a section became visible — hiding alone
            // doesn't need fresh data (cached values simply stop rendering).
            if !next.isSuperset(of: previous) {
                viewModel.recalculateData()
            }
        }
        // También al pasar `isReady` a `true`: con cero cuentas el conteo no cambia, y la reconciliación de la primera
        // carga tiene que correr igual. Un solo `onChange` (el CI tipa peor las cadenas largas: `swiftui-ds.md`).
        .onChange(of: [viewModel.isReady ? 1 : 0, viewModel.accounts.count]) { _, _ in
            reconcileAccountsSortOrder()
        }
        .modifier(PanelKeyboardRequestObserver(sessionState: sessionState, open: openFromKeyboard))
        .modifier(PanelSettingsReturnOpening(
            isPresentingSettings: sheets.isPresentingSettings,
            open: { destination in
                sheets.settingsInitialDestination = destination
                sheets.isPresentingSettings = true
            },
            release: {
                sheets.isPresentingSettings = false
                sheets.settingsInitialDestination = nil
            }))
        .modifier(PanelAccountAlertOpening { sheets.accountDetail = AccountDetailPresentation(account: $0) })
    }

    /// ⇧⌘K y ⌘, (iPad con teclado): Yala IA por su camino de siempre (Pro → presentación → consentimiento) y Ajustes
    /// con la misma hoja que el botón de perfil.
    private func openFromKeyboard(_ request: KeyboardPanelRequest) {
        switch request {
        case .yalaAI: startChat()
        case .settings: sheets.isPresentingSettings = true
        }
    }

    /// Drops unknown raw values so a legacy/future preference string doesn't
    /// pollute the typed set.
    static func parseHiddenSections(_ raw: [String]) -> Set<PanelSectionKind> {
        Set(raw.compactMap(PanelSectionKind.init(rawValue:)))
    }

    /// Lo que hace el Panel al cambiar la fase de la escena (lo llama `PanelSegunLaPaginaVisible`, que lee la fase y si la
    /// página está a la vista fuera de este `body`).
    private func handleScenePhase(_ newPhase: ScenePhase, isRootPageShown: Bool) {
        switch newPhase {
        case .background, .inactive:
            viewModel.setBackground(true)
        case .active:
            // Volver no recalcula lo que no cambió (lote 1 de eficiencia, `VueltaAPrimerPlano`): con el Panel a la
            // vista, su firma decide (`reloadOnAppearIfStale`); oculto, no calcula y su `onAppear` lo hará al volver
            // a él. Recargar siempre costaba 7-16 s de hilo principal por vuelta con 16 k movimientos.
            VueltaAPrimerPlano.alVolver(
                "panel",
                paginaVisible: isRootPageShown,
                soltarFreno: { viewModel.setBackground(false) },
                comprobar: {
                    viewModel.reloadOnAppearIfStale()
                    refreshCloudAdoptMarker()
                }
            )
        @unknown default:
            break
        }
    }

    /// Sincroniza `appPreferences.accountsSortOrderNames` con las cuentas activas:
    /// agrega nombres nuevos al final y remueve los de cuentas eliminadas/archivadas.
    /// El guard evita writes no-op (que dispararían didSet + observer async redundante).
    private func reconcileAccountsSortOrder() {
        // Antes de la primera carga `viewModel.accounts` está vacío porque aún no se ha leído, no porque no haya
        // cuentas: reconciliar ahí guardaba un orden VACÍO en una preferencia sincronizada y, tras cargar, lo volvía a
        // escribir entero (dos escrituras y un repintado en cada arranque en frío; medido el 2026-10-30). Se reconcilia
        // cuando `isReady` pasa a `true` (ver el `onChange` de abajo), con las cuentas de verdad.
        guard viewModel.isReady else { return }
        let currentOrder = appPreferences.accountsSortOrderNames
        let newOrder = viewModel.ensureAccountsSortOrderConsistency(
            accounts: viewModel.accounts,
            currentOrder: currentOrder
        )
        if newOrder != currentOrder {
            appPreferences.accountsSortOrderNames = newOrder
        }
    }

    /// «Tus finanzas» (cuentas y salud) se pinta si alguna de sus dos secciones está a la vista. Misma regla que
    /// las secciones temáticas de `PanelFilterAndWidgetsSection`.
    private var panoramaVisibility: (accounts: Bool, health: Bool) {
        let visible = { (kind: PanelSectionKind) in
            viewModel.isSectionVisible(kind) && viewModel.hasAnyVisibleWidget(in: kind)
        }
        return (visible(.accounts), visible(.health))
    }

    /// Card vbf9: relee si el marcador de migración de otro dispositivo está en el iCloud de este.
    private func refreshCloudAdoptMarker() {
        // Desde el 2026-11-16, el marcador tiene que ser de la cuenta del faro: uno viejo de otra cuenta afirmaba datos que
        // esa cuenta no tenía (`CloudMigrationController.adoptOfferMarkerPresent`).
        let present = CloudMigrationController.shared?.adoptOfferMarkerPresent() ?? false
        if present != cloudAdoptMarkerPresent { cloudAdoptMarkerPresent = present }
    }

    // MARK: - Avisos (UX 2.2 · L3-8)

    /// Cada aviso con la MISMA condición con la que se pintaba suelto.
    /// La tarjeta «¡Primeros pasos completos!» está a la vista con la oferta del mes gratis dentro.
    private var finalCardCarriesOffer: Bool {
        let manager = SetupChecklistManager.shared
        return showsSetupDeck && manager.shouldShow && manager.isAllComplete
            && SetupCompleteTrialOfferLogic.showsOfferInCard(
                announcesFreeMonth: SetupCompleteTrialOfferLogic.announcesFreeMonthNow,
                declined: manager.isCompletedOfferDeclined)
    }

    private var noticeFlags: PanelNoticeQueueLogic.Flags {
        var flags = PanelNoticeQueueLogic.Flags()
        flags.cloudAdoptOffer = CloudAdoptOfferLogic.shows(
            markerFromAnotherDevice: cloudAdoptMarkerPresent,
            migrationIdle: (CloudMigrationController.shared?.uiState ?? .idle) == .idle,
            persistedMode: StorageModePersistence.read(),
            offersCloudEntry: StorageRowGateLogic.offersCloudMigrationEntry(
                remoteEnabled: CloudRemoteFlags.cloudModeEnabled,
                isEngaged: StorageRowGateLogic.isEngaged(
                    persistedMode: StorageModePersistence.read(),
                    uiState: CloudMigrationController.shared?.uiState ?? .idle),
                isAttestSupported: UITestHooks.fakeAttestSupport || AppAttestClient.canObtainSessionToken),
            hasPrivateSession: SessionState.shared.hasPrivateSession,
            dismissedThisSession: cloudAdoptOfferDismissed)
        flags.panelGuide = !UITestHooks.isActive && !panelGuideDismissed
        flags.updateAvailable = AppUpdateService.shared.shouldShowBanner && AppUpdateService.shared.latestVersion != nil
        // La prueba, solo sus últimos 5 días (UX 2.2 · L17-7); antes, los 30.
        flags.proOffer = ProPlanStatusLogic.showsTrialBanner(
            isInTrial: StoreKitManager.shared.isInTrial,
            daysRemaining: StoreKitManager.shared.trialDaysRemaining)
            || OfertasPro.shared.enElPanel != nil
            || (!FeatureGateService.shared.isProUser && showPeriodicBanner)
        // Opción C de Jürgen (25-nov-2026): mientras la tarjeta final lleva el mes gratis, la de Pro no lo repite.
        if finalCardCarriesOffer { flags.proOffer = false }
        flags.nudge = !UITestHooks.isActive && NudgeService.shared.currentNudge != nil && showNudgeBanner
        flags.siriTip = !UITestHooks.isActive && appPreferences.showSiriTip && viewModel.transactions.count >= 5
        // Panel progresivo: con Primeros pasos a medias solo siguen los avisos sobre los datos y la versión nueva.
        return panelGate.filtering(flags)
    }

    /// El flotante sin cuenta o sin categorías lleva a la misma salida que la fila del hero (card 7jfp).
    private func resolveMissingStepFromFAB() {
        switch viewModel.quickActionsState {
        case .needsAccount: sheets.accountFormSheet = AccountFormSheet(account: nil)
        case .needsCategories: createCategoriesFromPanel()
        case .ready: break
        }
    }

    /// «Crear categorías» de la fila (card omw5): sin categorías propias las crea aquí mismo y la fila vuelve; con
    /// categorías pero ninguna subcategoría visible, abre Ajustes › Categorías.
    private func createCategoriesFromPanel() {
        switch viewModel.createCategoriesAction() {
        case .seedDefaults:
            DS.Haptic.success()
        case .openCategoriesSettings:
            sheets.settingsInitialDestination = .categories
            sheets.isPresentingSettings = true
        }
    }

    @ViewBuilder
    private func noticeView(_ notice: PanelNotice) -> some View {
        switch notice {
        case .cloudAdoptOffer:
            CloudAdoptOfferBanner(
                onActivate: {
                    // La pantalla de almacenamiento arranca la activación al aparecer (un paso desde aquí).
                    CloudAdoptOfferRequest.pending = true
                    sheets.settingsInitialDestination = .storageMode
                    sheets.isPresentingSettings = true
                },
                onDismiss: {
                    // Lo anima la implícita de `notices` (card oxyr).
                    cloudAdoptOfferDismissed = true
                })
        case .panelGuide:
            ContextualGuideBanner.panel()
        case .updateAvailable:
            if let updateVersion = AppUpdateService.shared.latestVersion {
                UpdateAvailableBanner(
                    version: updateVersion,
                    appStoreURL: AppUpdateService.shared.appStoreURL,
                    onDismiss: { AppUpdateService.shared.dismissBanner() }
                )
            }
        case .proOffer:
            if StoreKitManager.shared.isInTrial {
                TrialBanner(daysRemaining: StoreKitManager.shared.trialDaysRemaining)
            } else if let oferta = OfertasPro.shared.enElPanel {
                ProUpgradeBanner(
                    oferta: oferta,
                    onUpgrade: {
                        sheets.subscriptionBannerSource = OfertasPro.origenAviso
                        sheets.showSubscriptionFromBanner = true
                    },
                    onDismiss: {
                        OfertasPro.shared.cerrarAviso(oferta)
                        // El de siempre no ocupa el sitio del que se acaba de cerrar.
                        showPeriodicBanner = false
                    }
                )
                .onAppear {
                    OfertasPro.shared.avisoEnsenado(oferta)
                    if !FeatureGateService.shared.isProUser {
                        ProUpsellService.shared.recordShown(source: OfertasPro.origenAviso)
                    }
                }
            } else {
                ProUpgradeBanner(
                    onUpgrade: {
                        sheets.subscriptionBannerSource = "periodicBanner"
                        sheets.showSubscriptionFromBanner = true
                    },
                    onDismiss: {
                        ProUpsellService.shared.recordDismissed()
                        showPeriodicBanner = false
                    }
                )
                .onAppear {
                    ProUpsellService.shared.recordShown(source: "periodicBanner")
                }
            }
        case .nudge:
            if let nudge = NudgeService.shared.currentNudge {
                GroupNudgeBanner(
                    nudge: nudge,
                    message: NudgeService.shared.currentNudgeMessage ?? "",
                    onAction: {
                        NudgeService.shared.recordInteracted(nudge)
                        // Lo anima la implícita de `notices` (card oxyr).
                        showNudgeBanner = false
                        handleNudgeAction(nudge)
                    },
                    onDismiss: {
                        NudgeService.shared.recordDismissed(nudge)
                        // Lo anima la implícita de `notices` (card oxyr).
                        showNudgeBanner = false
                    },
                    onAutoDismiss: {
                        NudgeService.shared.recordDismissed(nudge, autoDismissed: true)
                        // Lo anima la implícita de `notices` (card oxyr).
                        showNudgeBanner = false
                    }
                )
            }
        case .siriTip:
            SiriTipCard(isVisible: Binding(
                get: { appPreferences.showSiriTip },
                set: { appPreferences.showSiriTip = $0 }
            ))
        }
    }

    /// La cabecera del Panel. En compacta, la pila de siempre. En ancha, una banda de dos columnas —saldo y acciones
    /// a la izquierda, «Tus finanzas» a la derecha— con los avisos debajo: en horizontal la cabecera se comía un tercio
    /// de la pantalla (ticket `ipad-and-duo-panel-and-statistics-use-the-width`). Los mismos hijos en los dos casos,
    /// así redimensionar no cambia su identidad.
    /// El pliegue del iPhone Duo abierto en horizontal, medido sobre la cabecera: la banda pone una columna a cada lado.
    @State private var headerFold: ClosedRange<CGFloat>?

    /// El centrado del mazo del paso 1: el alto visible, el bloque del saludo y el mazo, y lo que ya se bajó.
    @State private var panelVisibleHeight: CGFloat = 0
    /// Leída una vez al montar el Panel: lo que dejó la última carga (`PanelSkeletonMemory`).
    @State private var skeletonShowsDataShape = PanelSkeletonMemory.read()
    @State private var setupDeckBlockFrame: CGRect = .zero
    @State private var setupDeckAppliedOffset: CGFloat = 0
    private static let panelContentSpace = "panelContent"

    private var headerLayout: AnyLayout {
        DS.Adaptive.isWideScreen(sizeClass)
            ? AnyLayout(HeaderBandLayout(spacing: DS.Spacing.lg, fold: headerFold))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.lg))
    }

    private var mainContent: some View {
        let panorama = panoramaVisibility
        let panoramaVisible = panorama.accounts || panorama.health
        let notices = PanelNoticeQueueLogic.visible(noticeFlags)
        let turnos = TurnosDeEntrada(hayAvisos: !notices.isEmpty, hayFinanzas: panoramaVisible)
        return ZStack {
            PanelBackgroundView()

            ScrollViewReader { scrollProxy in
                ScrollView(.vertical, showsIndicators: false) {
                    headerLayout {
                        // **Antes del hero, y el PRIMERO de la pila de banners.** Es el único aviso del Panel que no
                        // ofrece nada —los demás son novedades y ofertas— y dice que lo que la persona apunta aquí no
                        // está llegando a su cuenta. Hasta este ticket eso solo se leía al intentar cerrar sesión.
                        //
                        // Va DENTRO del scroll, no en un `safeAreaInset` como su hermano de Grupos: aquella pestaña no
                        // tiene pila de banners y ésta sí, y el inset roba altura permanente. Sin `UITestHooks.isActive`
                        // a propósito —al revés que el nudge y el checklist—: es el aviso que los XCUI vienen a medir.
                        if CloudAttestNotice.isShowing(verdictIsTerminal: attestVerdictIsTerminal) {
                            CloudAttestNoticeBanner(accessibilityID: "panel_attest_terminal_banner")
                                .padding(DS.Spacing.md)
                                .glassEffect(.regular)
                        } else if let syncSignInNotice {
                            // Card pz4v: la sesión de la nube caducó y hay cambios esperando. Mismo sitio que el del
                            // attest, y nunca a la vez: re-firmar no arregla un attest roto.
                            CloudSignInNoticeBanner(pendingCount: syncSignInNotice.pendingCount) {
                                SyncSignInRequest.pending = true
                                sheets.settingsInitialDestination = .storageMode
                                sheets.isPresentingSettings = true
                            }
                            .padding(DS.Spacing.md)
                            // Rectángulo y no la cápsula por defecto: con un botón dentro, la cápsula le come las esquinas.
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
                        }

                        // Gated on `heroWidget.data != nil` inside the section
                        // itself so the skeleton doesn't flash an empty card
                        // before the first `performCalculation()` lands.
                        // Panel progresivo: al entrar, solo los Primeros pasos; el saldo llega con la cuenta (decisión 137).
                        if panelGate.showsBalanceHero {
                        PanelHeroSection(
                            viewModel: viewModel,
                            sessionState: sessionState,
                            showCustomPeriodPicker: $sheets.showCustomPeriodPicker
                        )
                        .headerBandColumn(.leading)
                        }


                        // Primeros pasos (Y23-05): el mazo, debajo del saldo; en la llegada, la única acción.
                        if showsSetupDeck {
                            VStack(alignment: .leading, spacing: DS.Spacing.xl) {
                                if let desde = importar24AvisoDesde {
                                    Importar24AvisoPanel(desde: desde)
                                }
                                // Mascota, punto 2: Yala IA acompaña el paso en curso, encima de «Hola» o del mazo.
                                PrimerosPasosYalaIALinea(manager: SetupChecklistManager.shared)
                                if centersSetupDeck {
                                    setupDeckGreeting
                                        .transition(.opacity)
                                }
                                setupDeckSlot
                            }
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.panelContentSpace)) } action: {
                                setupDeckBlockFrame = $0
                            }
                            .padding(.top, setupDeckCenteringOffset)
                            .onChange(of: setupDeckCenteringOffset, initial: true) { _, offset in
                                setupDeckAppliedOffset = offset
                            }
                            // Lo que la persona crea con el Panel delante (la cuenta del paso 1, en su hoja) avanza
                            // el mazo sin esperar a volver a entrar.
                            .onChange(of: setupDetectionKey) { _, _ in detectSetupSteps() }
                            .headerBandColumn(.leading)
                        }

                        // Movimientos sin cuenta: el primero de los avisos tras la cabecera. No ofrece nada: dice que hay
                        // dinero fuera del saldo y de los gastos, y lleva a la única salida (darles una cuenta).
                        OrphanedRecordsNotice(count: viewModel.orphanedRecordCount) {
                            sheets.showOrphanedRecords = true
                        }

                        // Los avisos, de uno en uno con «1 de N» (UX 2.2 · L3-8): apilados empujaban las cuentas a dos
                        // pantallas. El orden lo decide `PanelNoticeQueueLogic`; cada aviso conserva su condición.
                        PanelNoticeCarousel(
                            notices: notices,
                            selected: $selectedNotice
                        ) { notice in
                            noticeView(notice)
                        }
                        .entradaDePanel(turno: turnos.avisos)

                        // Ganancia/pérdida cambiaria del saldo que el Panel suma. La condición vive
                        // DENTRO de la card, no aquí: con el `if` fuera, cruzar el umbral mientras
                        // el usuario lee el detalle destruía la hoja abierta, y leer la propiedad
                        // aquí invalidaba este body entero en cada gasto.
                        // Panel progresivo: es contenido del Panel, como un widget; espera a que termine Primeros pasos.
                        if panelGate.showsExchangeResultCard {
                            FXPnLCard(viewModel: viewModel)
                                .entradaDePanel(turno: turnos.finanzas)
                        }

                        // «Tus finanzas» (cuentas + salud). En compacta va aquí, tras los avisos, como siempre; en
                        // ancha, `HeaderBandLayout` la sube a la columna derecha de la cabecera.
                        if panoramaVisible {
                            PanelPanoramaSection(
                                viewModel: viewModel,
                                sessionState: sessionState,
                                accountsSortOrderNames: appPreferences.accountsSortOrderNames,
                                accountsVisible: panorama.accounts,
                                healthVisible: panorama.health,
                                accountFormSheet: $sheets.accountFormSheet,
                                accountDetail: $sheets.accountDetail,
                                cardDesignEditor: $sheets.cardDesignEditor,
                                showUpgradeForAccounts: $sheets.showUpgradeForAccounts
                            )
                            .entradaDePanel(turno: turnos.finanzas)
                            .headerBandColumn(.trailing)
                        }

                        // The filter bar (period + chips), then each thematic section. Auto-hide uses
                        // `viewModel.hasAnyVisibleWidget(in:)`. Entre «Tus finanzas» y la barra de filtros van los
                        // 32 pt que había entre sections cuando «Tus finanzas» vivía dentro de este bloque.
                        PanelFilterAndWidgetsSection(
                            viewModel: viewModel,
                            sessionState: sessionState,
                            defaultCurrencyCodeRaw: appPreferences.defaultCurrencyCode.rawValue,
                            // Días 1 y 2 de «Este mes»: como con la preferencia apagada, sin «vs S/ X» en las tarjetas
                            // (decisión 10 de 2.3). Los chips sueltos los apaga `hidesPeriodVariations`.
                            showVariations: appPreferences.showVariations && !PanelEarlyMonthLogic.hidesVariations(
                                period: sessionState.selectedPeriod, now: .now, calendar: .current
                            ),
                            sectionPrefsPresentation: $sheets.sectionPrefsPresentation,
                            showBudgetFavoritesSettings: $sheets.showBudgetFavoritesSettings,
                            showCustomPeriodPicker: $sheets.showCustomPeriodPicker,
                            onOpenFilters: { sheets.showFilters = true },
                            showsFilterBar: panelGate.showsFilterBar,
                            primerTurno: turnos.widgets
                        )
                        // Tocar un segmento de una tarta o un top pregunta «Ver solo / Ocultar» (propuesta A, 2026-10-25),
                        // como en Distribución: el mismo gesto no escribe distinto según la pantalla.
                        .segmentFilterChoiceHost()
                        .padding(.top, panoramaVisible ? DS.Spacing.xxl - DS.Spacing.lg : 0)
                    }
                    .environment(entrada)
                    .readsVerticalFold($headerFold)
                    .coordinateSpace(.named(Self.panelContentSpace))
                    // Al crear la cuenta del paso 1, el saludo se funde y el mazo sube a su sitio (opción B de Jürgen,
                    // 25-nov-2026). En el contenedor común: el saldo y «Tus finanzas» entran con él.
                    .animation(reduceMotion ? nil : DS.Animation.appear, value: centersSetupDeck)
                    // Cerrar un aviso (la oferta de la nube, el de grupos, la guía, la actualización…) lo funde y sube
                    // lo de debajo. Implícita y no `withAnimation`: `ContentView` apaga la animación de toda
                    // transacción que cruza las pestañas (card 8atf; regla de `swiftui-ds.md`).
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: notices)
                    // Igual al cerrar la tarjeta de tipo de cambio con su «X» (YAL-794).
                    .animation(
                        reduceMotion ? nil : .easeOut(duration: 0.25), value: FXPnLDismissalStore.shared.dismissal
                    )
                    // Plegar o desplegar «Tu panorama» abre o cierra su sitio y lo de debajo lo acompaña, en el mismo
                    // contenedor (card pjum). Antes las transiciones de la sección no tenían animación y la columna
                    // entera saltaba.
                    .animation(reduceMotion ? nil : DS.Animation.appear, value: appPreferences.panelAccountsCollapsed)
                    .padding(.top, DS.Spacing.lg)
                    // Tocar un registro de «Últimos registros» abre su detalle (UX 2.2 · L3-12).
                    .environment(\.openPanelRecord, OpenPanelRecordAction { record in
                        sheets.recordDetail = PanelRecordPresentation(record: record)
                    })
                    // El ojo del hero oculta las cifras de todo el contenido del Panel (`AmountPrivacy`). Las hojas que se
                    // abren desde aquí cuelgan fuera de este scroll y no lo heredan: abrir un detalle es pedir verlo.
                    .environment(\.amountsHidden, appPreferences.panelAmountsHidden)
                    // Los días 1 y 2 de «Este mes» no se compara con el período anterior: solo el monto (decisión 10 de
                    // 2.3). Lo leen `VariationChip` y los «vs» de las tarjetas, así no se escapa ninguno.
                    .environment(\.hidesPeriodVariations, PanelEarlyMonthLogic.hidesVariations(
                        period: sessionState.selectedPeriod, now: .now, calendar: .current
                    ))
                    // El «+» flota siempre (variante B, Jürgen 2-dic-2026): el último widget
                    // sube justo por encima de él.
                    .padding(.bottom, DS.Button.compactFabClearance)
                }
                .scrollViewGlassEdges(horizontalMargin: DS.Adaptive.horizontalPadding(sizeClass))
                // El alto entre las barras, para centrar el mazo del paso 1: el marco del scroll ya acaba en la barra de
                // arriba y en la de pestañas (medido en el iPhone 14: y=101, alto 660), y sus `safeAreaInsets` son los
                // que deja pasar por debajo, no los que le quitan alto. `onGeometryChange` y no
                // `onScrollGeometryChange`: éste no avisa al aparecer (regla de `swiftui-ds.md`).
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelVisibleHeight = $0 }
                .visorDelVuelo(en: navigation.id)
                .onScrollGeometryChange(for: CGFloat.self) { geom in
                    geom.contentOffset.y
                } action: { _, offsetY in
                    let shouldShowTitle = showInlineTitle
                        ? offsetY > Self.inlineTitleHideAt
                        : offsetY >= Self.inlineTitleShowAt
                    if showInlineTitle != shouldShowTitle {
                        // En seco: el título de la barra es de UIKit y ninguna implícita lo funde (card oxyr).
                        showInlineTitle = shouldShowTitle
                    }
                }
                .refreshable {
                    await refreshData()
                }
                // Card 3f57: «Tu saldo se mueve solo» señala la píldora de la tendencia; si queda bajo la barra de
                // pestañas, el Panel sube hasta ella, como con el tour Pro.
                .onChange(of: showTodayFXCoachMark) { _, showing in
                    if showing { scrollToTodayFXHint(scrollProxy) }
                }
                .onAppear {
                    showPeriodicBanner = ProUpsellService.shared.shouldShowPeriodicBanner()

                    // Evaluate nudge only if no Pro upsell showing
                    if !showPeriodicBanner {
                        NudgeService.shared.evaluate()
                        showNudgeBanner = NudgeService.shared.currentNudge != nil
                    }

                    detectSetupSteps()
                    // «¿Era de prueba?» lo enciende `PanelShell` detrás del candado del Panel (`drainPanelIfActive`).
                }
            }

            // El «+» flota siempre (variante B del análisis «flotante vs botones del hero», Jürgen 2-dic-2026):
            // sin la fila bajo el saldo, el Panel gana alto y el scroll deja de cambiar estado al cruzar un umbral. Solo
            // se esconden en la llegada callada de Primeros pasos, donde el mazo es la única acción.
            if !isQuietArrival && !hidesFABForDataSkeleton {
                FABStackView(
                    canUseVoiceInput: viewModel.canUseVoiceInput,
                    isVoiceLocked: isVoiceLocked,
                    isImageLocked: isImageLocked,
                    isChatLocked: !FeatureGateService.shared.canAccess(.chatAssistant),
                    chatFABVisible: appPreferences.chatFABVisible,
                    missingStep: viewModel.quickActionsState,
                    onResolveMissingStep: { resolveMissingStepFromFAB() },
                    onVoiceTap: { sheets.showVoiceRecording = true },
                    onImageTap: { sheets.showImageSelection = true },
                    onManualTap: { sheets.showNewTransaction = true },
                    onUpgradeVoice: { sheets.showUpgradeForVoice = true },
                    onUpgradeImage: { sheets.showUpgradeForImage = true },
                    // Misma decisión que la fila de acciones del hero, en
                    // un solo sitio: `FABStackView` ya gatea el Pro antes
                    // de llamar aquí y `startChat()` lo vuelve a comprobar
                    // sin efecto, para que la fila pueda usar el helper.
                    onChatTap: { startChat() },
                    onUpgradeChat: { sheets.showUpgradeForChat = true }
                )
                // Solo aquí la mascota cuenta que se la puede esconder, y no debajo de una guía (YAL-815).
                .environment(\.mascotaAvisaAqui, !showTodayFXCoachMark)
                .transition(.opacity)
            }
        }
        // Los flotantes entran fundiéndose al terminar la llegada callada. Implícita: un `withAnimation` no anima
        // dentro de una pestaña (card 8atf).
        .animation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.normal), value: isQuietArrival)
    }

    private func scrollToTodayFXHint(_ proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.normal)) {
            proxy.scrollTo(ProTourSteps.todayFXAnchor, anchor: .center)
        }
    }

    /// Pull-to-refresh: sync preferences + reload data. Solo recarga si cambió la firma del Panel (lote 3 de eficiencia):
    /// el recálculo entero, sin nada nuevo, eran ~7 s de hilo principal con 16 k movimientos.
    private func refreshData() async {
        PreferenceSyncService.shared.bootstrap()
        viewModel.refreshIfStale()
        try? await Task.sleep(for: .milliseconds(300))
        DS.Haptic.light()
    }

}

/// Recalcula el Panel cuando cambia qué cuentas suman en «Tu dinero hoy». El interruptor de Grupos vive en una hoja del
/// tab Grupos y el ajuste por cuenta en la hoja del «?» del hero (o en el formulario de la cuenta): los dos solo escriben
/// la preferencia, que `PanelReloadFreshness` no mira. Sin esto la nota de Compromisos seguía con la cobertura anterior
/// hasta la siguiente recarga (ticket `nota-no-recalcula-al-cambiar-tu-dinero-hoy`). Dos `onChange` en un modificador
/// propio: el CI tipa peor las cadenas largas (`swiftui-ds.md`).
struct PanelMoneyScopeObserver: ViewModifier {
    let appPreferences: AppPreferences
    let recalculate: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: appPreferences.includeGroupsInPanelTotal) { _, _ in recalculate() }
            .onChange(of: appPreferences.panelMoneyAccountOverrides) { _, _ in recalculate() }
    }
}

/// Consume la petición de un atajo (`SceneNavigation.pendingKeyboardPanelRequest`) cuando el Panel está delante. Se
/// mira también al cambiar de pestaña: si el Panel no estaba en la barra, `selectMainTab` lo elige 50 ms después.
private struct PanelKeyboardRequestObserver: ViewModifier {
    let sessionState: SessionState
    @Environment(SceneNavigation.self) private var navigation
    let open: (KeyboardPanelRequest) -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.pendingKeyboardPanelRequest) { _, _ in consumeIfFront() }
            .onChange(of: navigation.selectedMainTab) { _, _ in consumeIfFront() }
    }

    private func consumeIfFront() {
        guard navigation.selectedMainTab == .panel, let request = navigation.pendingKeyboardPanelRequest else { return }
        navigation.pendingKeyboardPanelRequest = nil
        open(request)
    }
}

/// UX 2.2 · L16-5: tras cambiar el idioma con el selector de Yala, la app se reconstruye y la hoja de Ajustes se cierra;
/// este Panel, recién montado, la reabre en el ajuste de donde se salió (`SceneNavigation.pendingSettingsReturn`). Solo
/// al APARECER o al quedar delante: el Panel de antes del cambio ya está delante y con la hoja encima, así que no abre
/// una segunda. **Y solo con la ventana libre** (`SettingsReturnOpening`): al aparecer, Ajustes y el selector de antes
/// siguen cerrándose, y pedirla ahí hacía que UIKit la rechazara («already presenting») con el flag ya en `true`: el
/// botón de Ajustes quedaba muerto hasta cerrar la app (card 6d71, medido el 2026-10-24).
private struct PanelSettingsReturnOpening: ViewModifier {
    @Environment(SceneNavigation.self) private var navigation
    let isPresentingSettings: Bool
    let open: (ProfileDestination) -> Void
    let release: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear { openIfFront() }
            .onChange(of: navigation.selectedMainTab) { _, _ in openIfFront() }
    }

    private func openIfFront() {
        guard navigation.selectedMainTab == .panel, !isPresentingSettings,
              let destination = navigation.pendingSettingsReturn else { return }
        navigation.pendingSettingsReturn = nil
        let windowID = navigation.id
        Task { @MainActor in
            let outcome = await SettingsReturnOpening.run(
                isWindowPresenting: {
                    ModalPresentationProbe.isAnythingPresented(in: SceneRegistry.shared.windowScene(for: windowID))
                },
                open: { open(destination) },
                release: release,
                pause: {
                    do {
                        try await Task.sleep(for: SettingsReturnOpening.pollInterval)
                    } catch {
                        #if DEBUG
                        print("PanelSettingsReturnOpening: Error: \(error)")
                        #endif
                    }
                })
            #if DEBUG
            if outcome != .presented { print("PanelSettingsReturnOpening: Ajustes no se reabrió (\(outcome))") }
            #endif
        }
    }
}

/// Abre la ficha de la tarjeta cuyo aviso de pago se tocó (`SceneNavigation.pendingAccountID`, UX 2.2 · L10-14), con
/// el Panel delante. Busca la cuenta él mismo, al aparecer y cuando llega el id: no cuenta con el orden de los `onAppear`.
private struct PanelAccountAlertOpening: ViewModifier {
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.modelContext) private var modelContext
    let open: (Account) -> Void

    func body(content: Content) -> some View {
        content
            .onAppear { openIfFront() }
            .onChange(of: navigation.pendingAccountID) { _, _ in openIfFront() }
            .onChange(of: navigation.selectedMainTab) { _, _ in openIfFront() }
    }

    private func openIfFront() {
        guard navigation.selectedMainTab == .panel, let accountID = navigation.pendingAccountID else { return }
        navigation.pendingAccountID = nil
        do {
            let descriptor = FetchDescriptor<Account>(predicate: #Predicate { $0.shortcutID == accountID })
            if let account = try modelContext.fetch(descriptor).first {
                open(account)
            }
        } catch {
            #if DEBUG
            print("PanelAccountAlertOpening: Error: \(error)")
            #endif
        }
    }
}

/// «¿Está el Panel a la vista?» y la fase de la escena, leídos aquí y no en el `body` del Panel (tirones 2.3.1 · 8): un
/// `@Environment` declarado en la vista la invalida entera cuando cambia, aunque el `body` no lo lea, y el Panel se
/// repintaba en cada cambio de pestaña y al ir y volver de segundo plano. Este modificador se repinta solo.
private struct PanelSegunLaPaginaVisible: ViewModifier {
    @Environment(\.isRootPageShown) private var isRootPageShown
    @Environment(\.scenePhase) private var scenePhase
    @Binding var sheets: PanelSheetState
    let handleScenePhase: (_ fase: ScenePhase, _ isRootPageShown: Bool) -> Void

    func body(content: Content) -> some View {
        content
            // Guías «dónde vive cada cosa» y «días después» (Y23-15).
            .placeGuidePanelHost(isPageShown: isRootPageShown)
            .modifier(PrimerosPasosGroupsGuideObserver(sheets: $sheets, isPageShown: isRootPageShown))
            .onChange(of: scenePhase) { _, fase in handleScenePhase(fase, isRootPageShown) }
    }
}
