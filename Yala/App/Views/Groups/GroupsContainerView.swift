//
//  GroupsContainerView.swift
//  Yala
//
//  Vista principal del tab Grupos — lista de grupos compartidos.
//

import SwiftUI
import SwiftData
import UIKit

struct GroupsContainerView: View {

    // MARK: - Environment

    @Environment(SessionState.self) private var sessionState
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    /// Size class de la VENTANA (se lee fuera del split: dentro, la columna de lista es compacta). Decide si el grupo
    /// abierto va en la columna de detalle o empujado.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// La pestaña está a la vista (`MainTabView`): la intro que espera al primer tirón no sale con otra pestaña delante.
    @Environment(\.isRootPageShown) private var isRootPageShown

    // MARK: - State

    @State private var viewModel = GroupsViewModel()
    /// Lo que tenía el mundo al irse la app: volver solo recarga si cambió (`FrescuraAlVolver`, lote 1 de eficiencia).
    @State private var frescura = FrescuraAlVolver()
    /// La primera carga llegó en el `onAppear` de la pestaña, sin que el indicador se pintara: no se funde (card hsqm).
    @State private var firstLoadArrivedOnAppear = false
    @State private var isPresentingSettings = false
    @State private var isPresentingGroupsSettings = false
    @Environment(AppPreferences.self) private var appPreferences
    @State private var showNudgeBanner = false
    /// Sube al cerrar la tarjeta de avisos: el contenedor la anima a ella y a lo que sube detrás (card C2).
    @State private var notificationsCardDismissals = 0
    @State private var showGroupsOnboarding = false
    /// Card zkyg: la intro se aplazó al primer tirón de Grupos de esta entrada. Solo entonces se vuelve a decidir tras
    /// el tirón: sin esta marca, una intro aplazada con la X volvía a salir en cuanto el tirón terminaba.
    @State private var groupsOnboardingAwaitsPull = false
    // D2 (§3.3.3): banner one-shot de re-entrada tras "Cerrar sesión de grupos". Se arma con
    // `GroupsSignOutBannerMarker` (in-session, sobrevive el relaunch), se lee en la primera aparición del
    // tab (el `onAppear` no re-lee si ya está visible) y se quema en el `onAppear` del banner real.
    @State private var showGroupsSignOutReentryBanner = false
    /// Drives el alert "¿Salir del grupo?" cuando un current user `.rejected`
    /// toca su card. Single-modal global vs N alerts montados por card.
    @State private var rejectedGroupPendingLeave: SplitGroup?
    /// Drives el aviso «tu solicitud está en revisión» cuando un current user `.pendingApproval`
    /// toca su card (decisión owner 2026-09-06: la puerta se cierra en el cliente y en su lugar se
    /// explica). Un solo modal global, como su vecino `rejectedGroupPendingLeave`.
    ///
    /// Es un `Bool` y no un `SplitGroup?` a propósito: el aviso no nombra al grupo —no le hace falta,
    /// se acaba de tocar su tarjeta— así que no hay nada que transportar, y así el alert se ata con
    /// `$showPendingApprovalNotice` en vez de un `Binding(get:set:)` en el body, que la regla de área
    /// `swiftui-ds.md` prohíbe. El vecino sí lo usa; esto no lo arregla, pero no lo propaga.
    @State private var showPendingApprovalNotice = false
    /// G6-3 (C3): estado observable del uploader de migración (banner de progreso).
    @State private var leaveErrorMessage: String?
    /// Payload del composer "Nuevo gasto": captura los grupos elegibles AL MOMENTO del tap.
    /// Evita que un `loadData()` remoto entre el tap y la presentación deje el sheet en blanco.
    @State private var expenseComposerPayload: ExpenseComposerPayload?
    /// Voz y Foto de arriba: repartir un recibo con IA (2026-11-14).
    @State private var receiptRequest: GroupReceiptRequest?
    /// «Dividir una boleta» sin grupo (maqueta 1A, 26-nov-2026).
    @State private var showDividirBoleta = false
    /// Compartido (lote 1, 26-nov-2026): el chip elegido, «Grupos» o «Personas», y el pliegue de las liquidadas.
    @State private var compartidoChip: CompartidoChip = .groups
    /// Compartido (lote 2): la persona abierta desde su tarjeta.
    @State private var openedPerson: CompartidoPersonasLogic.Person?
    /// Compartido lote 3: dar de alta a una persona («Añadir persona», «¿Con quién?») y lo que sigue al crearla.
    @State private var personFlow = CompartidoPersonFlowState()
    @State private var showsSettledPeople = false
    /// El veredicto de App Attest de ESTE teléfono, y **solo el veredicto**. Es un `@State` porque
    /// `GroupsAttestStreakStore.isTerminal()` lee `UserDefaults` —que no repinta ninguna vista— y además depende
    /// del RELOJ: una racha de ayer se vuelve terminal sin que nadie escriba nada. Se recalcula en los CINCO
    /// momentos de `refreshAttestTerminalNotice`, el último de los cuales es el propio store avisando del cambio.
    ///
    /// **Las otras tres condiciones del aviso NO están aquí, y esa es la mitad que arregla dos huecos** (review
    /// adversarial, 2026-09-15): sesión, canal y consent se leen VIVOS en `showsAttestTerminalNotice`, igual que
    /// hacen sus vecinas del empty state. Congeladas en un `@State`, iniciar sesión desde el CTA de la lista no
    /// sacaba el aviso —ese sheet se cierra en sitio y no hay `onAppear`— y una sesión que el SDK borra en caliente
    /// lo dejaba puesto, culpando al attest de lo que ya era una sesión caducada.
    @State private var attestVerdictIsTerminal = false
    /// C4: el canal de Grupos sigue apagado tras el `refreshIfDue(force: true)` de `requestCreateGroup`.
    /// Antes de C4 este camino abría el form igual y acuñaba un grupo local irrecuperable.
    @State private var showChannelOffAlert = false
    /// Sube cuando el consent de Grupos cambia en disco (`GroupsConsentState.didChangeNotification`). El estado vacío lo
    /// lee para volver a decidirse: `GroupsConsentState.isAccepted` es `UserDefaults` y no repinta nada por sí solo.
    @State private var consentRevision = 0
    /// Card nve0 · sube con cada cambio de sesión (`CloudAuthService.sessionDidChangeNotification`). El estado vacío y el
    /// aviso del attest leen `CloudAuthService.shared.hasSession`, que no repinta nada por sí solo: sin esto, conectar la
    /// cuenta desde la hoja (que se cierra en sitio, sin `onAppear`) dejaba «Crea tu cuenta de Yala» en pantalla.
    @State private var sessionRevision = 0
    /// L12-10 · el grupo que el formulario acaba de crear, apuntado ANTES de que la hoja se cierre. Al cerrarse pasa a
    /// `groupReadyToInvite` (encadenado por su `onDismiss`: dos hojas del mismo ancla a la vez no se presentan).
    @State private var groupAwaitingInviteSheet: SplitGroup?
    /// Encargo del 17-nov · lo respondido en el asistente de «Nuevo grupo». Vive aquí, en quien presenta la hoja, y se
    /// vuelve a empezar cada vez que se abre: el contenido de la hoja puede rehacerse y perder su `@State`.
    @State private var newGroupWizard = AsistenteGrupoEstado()
    @State private var groupReadyToInvite: SplitGroup?
    #if DEBUG
    @State private var didPresentUITestCreatedSheet = false
    #endif

    // MARK: - Body

    /// Lista y detalle (`ListDetailSplit`): en ventana ancha, la lista de grupos y el grupo abierto a la vez; en
    /// compacta se pliega solo a la pila de siempre (ADR «Yala se adapta por espacio, no por dispositivo»). El
    /// `navigationDestination(item:)` de la columna de lista presenta en la de detalle; lo abierto vive en
    /// `viewModel.selectedGroup`, fuera del split, así que redimensionar no lo pierde.
    var body: some View {
        ListDetailSplit {
            listColumn
        } detail: {
            ContentUnavailableView(L10n.Groups.detailPlaceholder, systemImage: ConfigurableTab.groups.iconName)
                .yalaScreenBackground(.panel)
                .accessibilityIdentifier("groups_detail_placeholder")
                .marksEmptyDetailColumn()
        }
    }

    private var listColumn: some View {
            ZStack {
                if !viewModel.hasLoadedOnce {
                    // Cold launch de "Solo Grupos": el tab puede montar antes de que el bootstrap
                    // configure el contexto de GroupService. Mostramos spinner en vez del empty
                    // state hasta la primera carga con éxito (el bootstrap dispara loadData al terminar).
                    ProgressView()
                        .accessibilityIdentifier("groups_loading_spinner")
                        // Card C7: al cargar, el spinner se funde encima y lo que llega entra debajo ya opaco
                        // (`.identity`): el título grande vive en el scroll de la lista, y fundirla lo fundiría con ella.
                        .transition(.loadingPlaceholder)
                        .zIndex(1)
                } else if viewModel.activeGroups.isEmpty && viewModel.archivedGroups.isEmpty && showsFullEmptyView {
                    // Compartido lote 3 (maqueta v2, punto 6): sin grupos, la vista completa desde el primer día —chips,
                    // fila de captura y un vacío por chip—. La cuenta se pide al crear, no al entrar.
                    compartidoEmptyFullView
                        .transition(.identity)
                } else if viewModel.activeGroups.isEmpty && viewModel.archivedGroups.isEmpty {
                    // L12-2: la tarjeta con los pasos es más alta que el estado vacío de antes; con el texto grande o en
                    // un SE no cabe sin desplazarse. Cuando cabe, queda centrada y sin scroll.
                    GeometryReader { proxy in
                        ScrollView {
                            VStack(spacing: DS.Spacing.xl) {
                                emptyState(standardAccessibilityID: "groups_empty_state", hasArchivedGroups: false)
                                // «Dividir una boleta» no pide grupo ni cuenta: también sin grupos (QA guiado de la 2.3
                                // build 13, 30-nov-2026; en Free era la única entrada).
                                DividirBoletaEntryButton(identifier: "groups_dividir_boleta") { showDividirBoleta = true }
                                    .frame(maxWidth: DS.Adaptive.readableWidth)
                                    .padding(.horizontal, DS.Spacing.lg)
                            }
                            .frame(minHeight: proxy.size.height)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .transition(.identity)
                } else if viewModel.activeGroups.isEmpty {
                    // Only archived groups exist
                    VStack(spacing: DS.Spacing.xl) {
                        emptyState(standardAccessibilityID: nil, hasArchivedGroups: true)
                        DividirBoletaEntryButton(identifier: "groups_dividir_boleta") { showDividirBoleta = true }
                            .frame(maxWidth: DS.Adaptive.readableWidth)
                            .padding(.horizontal, DS.Spacing.lg)
                        if let archived = viewModel.archivedSummary {
                            ArchivedDebtLine(summary: archived)
                                .padding(.horizontal, DS.Spacing.lg)
                        }
                        archivedGroupsSection
                            .padding(.horizontal, DS.Spacing.lg)
                    }
                    .environment(\.amountsHidden, hidesAmounts)
                    .transition(.identity)
                } else {
                    ScrollView {
                        // xxl entre bloques (cabecera, acciones, lista); entre tarjetas sigue `lg` en su LazyVStack.
                        VStack(spacing: DS.Spacing.xxl) {
                            // Global summary
                            if let summary = viewModel.globalSummary {
                                VStack(spacing: DS.Spacing.xs) {
                                    GroupSummaryHeader(
                                        summary: summary,
                                        // El neto en tu moneda principal solo en Yala completo: en solo grupos no se
                                        // elige moneda principal.
                                        showsNetInMainCurrency: !sessionState.isGroupsFocusedShell,
                                        // Mascota Yala IA, punto 21: quién debe en cada grupo de la lista.
                                        gruposMascota: viewModel.listedActiveGroups.map {
                                            MascotaGruposFrase.Grupo(nombre: $0.name, deudas: viewModel.currentUserDebts(for: $0))
                                        })
                                    // L19-9: lo que se debe en los archivados, bajo el total, para que archivar no
                                    // parezca saldar.
                                    if let archived = viewModel.archivedSummary {
                                        ArchivedDebtLine(summary: archived)
                                    }
                                }
                            }

                            // «Dividir una boleta» bajo el resumen (maqueta 1A, 26-nov-2026): sin elegir grupo, con
                            // nombres al vuelo. La fila de acciones que iba encima se quitó (variante B, 2-dic-2026).
                            DividirBoletaEntryButton(identifier: "groups_dividir_boleta") { showDividirBoleta = true }

                            // Nudge banner
                            if let nudge = NudgeService.shared.currentNudge, showNudgeBanner {
                                GroupNudgeBanner(
                                    nudge: nudge,
                                    message: NudgeService.shared.currentNudgeMessage ?? "",
                                    onAction: {
                                        NudgeService.shared.recordInteracted(nudge)
                                        // Lo anima la implícita de `showNudgeBanner` (card oxyr).
                                        showNudgeBanner = false
                                        handleNudgeAction(nudge)
                                    },
                                    onDismiss: {
                                        NudgeService.shared.recordDismissed(nudge)
                                        // Lo anima la implícita de `showNudgeBanner` (card oxyr).
                                        showNudgeBanner = false
                                    },
                                    onAutoDismiss: {
                                        NudgeService.shared.recordDismissed(nudge, autoDismissed: true)
                                        // Lo anima la implícita de `showNudgeBanner` (card oxyr).
                                        showNudgeBanner = false
                                    }
                                )
                            }

                            // Card fptw (opción B de Jürgen, 2026-10-23): quien llegó a sus grupos sin pasar por «está
                            // listo», «Ya estás en» ni «Solicitud enviada» (sincronización, otro iPhone, «Está tardando»)
                            // ve la tarjeta de avisos una vez, aquí. La tarjeta decide si sale y se marca como vista.
                            if GroupNotificationsOptInLogic.listMountsCard(
                                isWelcomeGroupFormOpen: navigation.isWelcomeGroupFormOpen,
                                inviteSheetPending: groupAwaitingInviteSheet != nil || groupReadyToInvite != nil) {
                                // Sin margen propio (card rj3b, 2026-10-28): el del scroll (`scrollViewGlassEdges`) ya lo
                                // pone, y con los dos quedaba 16 pt más adentro que las tarjetas de grupo.
                                GroupNotificationsOptInCard(onlyIfNeverSeen: true) {
                                    notificationsCardDismissals += 1
                                }
                            }

                            // LazyVStack sólo alrededor de las TARJETAS: con VStack, SwiftUI
                            // construye la de todos los grupos aunque no quepan en pantalla, y las
                            // rehace enteras en cada invalidación del body.
                            //
                            // El resumen y el nudge se quedan FUERA a propósito, no por descuido:
                            // `GroupNudgeBanner` se auto-descarta con un `.task` de 10 s cuyo
                            // `catch` de cancelación es un noop (GroupNudgeBanner.swift:82-89).
                            // Dentro del contenedor perezoso, bajar por la lista antes de que
                            // venza descarta la fila, cancela ese task y `recordDismissed(...,
                            // autoDismissed: true)` no llega a correr: el aviso deja de retirarse
                            // solo y puede reaparecer. Eager, su reloj sigue siendo un reloj.
                            chipContent
                        }
                        // El ojo del Panel también calla las cifras de esta lista (YAL-698): total, tarjetas y frase. El
                        // detalle de un grupo o de una persona cuelga fuera y no lo hereda: abrirlo es pedir verlo.
                        .environment(\.amountsHidden, hidesAmounts)
                        .padding(.top, DS.Spacing.sm)
                        .padding(.bottom, DS.Button.compactFabClearance)
                        // El aviso de grupos se funde al cerrarlo y la lista sube. Implícita: el `withAnimation` del
                        // aviso no anima dentro de una pestaña (card 8atf).
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: showNudgeBanner)
                        // Los archivados se despliegan y la tarjeta de avisos se va con la lista subiendo detrás (card
                        // C2). Implícitas, en el contenedor de lo que aparece y de lo que se mueve por ello.
                        .animation(reduceMotion ? nil : DS.Animation.appear, value: viewModel.showArchived)
                        .animation(reduceMotion ? nil : DS.Animation.appear, value: notificationsCardDismissals)
                    }
                    .scrollViewGlassEdges()
                    // Compartido (lote 1, 26-nov-2026): los chips «Grupos | Personas» bajo el título grande, como los de
                    // Planificación. Solo con la lista: sin grupos la pestaña sigue con su tarjeta de pasos.
                    .navigationChipsInset { CompartidoChipsBar(selection: $compartidoChip) }
                    // Sin buscador propio (Jürgen, 2026-10-30): la búsqueda vive en la pestaña Buscar. Tampoco hay cajón
                    // en la barra, así que no vuelve el salto del resumen al entrar (el alto del cajón que se plegaba,
                    // PR #703). Lo fija `GroupsSearchDrawerWiringTests`.
                    // Pull-to-refresh SOLO en el ScrollView de la lista (no en el
                    // ZStack/NavigationStack): así su RefreshAction no se hereda por
                    // environment al detalle ni a los sheets — iOS 26 la captaba en el
                    // ScrollView horizontal de los chips del form de gasto (pull espurio).
                    // Fuerza un fetch real de CloudKit (no solo relee local) — force salta el debounce.
                    .refreshable {
                        await viewModel.refreshFromCloud(force: true)
                        // El pull es el gesto de «inténtalo otra vez»: el ciclo que acaba de correr pudo contar
                        // otro rechazo del attest o, con un 200, borrar la racha entera.
                        refreshAttestTerminalNotice()
                    }
                    .transition(.identity)
                }

                // El «+», siempre a la vista con la lista de grupos (variante B, Jürgen 2-dic-2026): hace lo que hacía la fila
                // de arriba, que se quitó; Yala IA va en su hoja.
                if !viewModel.activeGroups.isEmpty {
                    newGroupFAB
                }
            }
            // La primera carga: del spinner a la lista (o al vacío) fundiéndose, no de golpe (card C7).
            .animation(reduceMotion || firstLoadArrivedOnAppear ? nil : DS.Animation.appear, value: viewModel.hasLoadedOnce)
            .safeAreaInset(edge: .top) { joinIntentBanner }
            .safeAreaInset(edge: .top) { groupsSignOutReentryBanner }
            // El último `safeAreaInset` queda el MÁS ARRIBA, y ahí va: de los tres avisos del tab, este es el
            // único que no caduca solo ni se descarta.
            .safeAreaInset(edge: .top) { groupsAttestTerminalBanner }
            // El QUINTO momento, y el único que no es un gesto de la persona: el propio store avisa cuando la racha
            // cambia en disco. Sin él, el 401 que llega con este tab delante no se ve hasta salir y volver —medido
            // el 2026-09-15 en el simulador, con la racha escrita un segundo después del arranque.
            .onReceive(NotificationCenter.default.publisher(
                for: GroupsAttestStreakStore.didChangeNotification)) { _ in
                refreshAttestTerminalNotice()
            }
            // Aceptar el consent desde «Un último paso» y conectar la cuenta cierran su hoja en sitio: sin onAppear ni nada
            // observable que cambie. Los dos avisos, en un modificador propio por el presupuesto del type-checker del CI.
            .modifier(GroupsIdentityRevisionObservers(
                consentRevision: $consentRevision, sessionRevision: $sessionRevision))
            .yalaScreenBackground(.panel)
            .navigationTitle(L10n.Groups.title)
            .navigationBarTitleDisplayMode(.large)
            .prefersToolbarItemsInVerticalBar()
            .toolbar {
                // «Nuevo grupo» sale de la fila de arriba a la barra (Jürgen, 2026-11-14): la fila queda como la de
                // personal. El + flotante lo sigue ofreciendo.
                // Compartido: en el chip Personas, «Añadir persona» ocupa ese sitio.
                ToolbarItem(placement: .topBarTrailing) { primaryToolbarButton }
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingGroupsSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .accessibilityLabel(L10n.Groups.GlobalSettings.title)
                    }
                    .accessibilityIdentifier("groups_global_settings_button")
                }
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ProfileToolbarItem {
                    isPresentingSettings = true
                }
            }
            .sheet(isPresented: $isPresentingSettings) {
                ProfileView()
            }
            .sheet(isPresented: $isPresentingGroupsSettings) {
                GroupsGlobalSettingsView()
            }
            .sheet(isPresented: $viewModel.showCreateGroup, onDismiss: {
                viewModel.loadData()
                presentCreatedGroupInviteIfPending()
            }) {
                // Encargo del 17-nov · crear abre el asistente por pasos; «Usar formulario» cambia a este formulario en la
                // misma hoja, con lo respondido (por el entorno). Los dos avisan del grupo creado igual.
                NuevoGrupoHoja(
                    estado: newGroupWizard,
                    alCrear: { receiveCreatedGroup($0) },
                    alCerrar: { viewModel.showCreateGroup = false }
                ) {
                    GroupFormView(group: nil, onCreated: { receiveCreatedGroup($0) })
                }
            }
            // L12-8 · los avisos de grupo se piden DENTRO de esta hoja (y de «Ya estás en «X»»), con su porqué: ya no hay
            // alerta suelta en la lista al aparecer el primer grupo.
            .sheet(item: $groupReadyToInvite) { group in
                GroupCreatedInviteSheet(group: group, members: viewModel.activeMembers(for: group))
                    .yalaSheetDetents([.medium])
            }
            .sheet(item: $expenseComposerPayload) { payload in
                GroupExpenseComposerView(
                    groups: payload.groups,
                    initialGroup: payload.initialGroup,
                    activeMembers: { viewModel.activeMembers(for: $0) },
                    memberNameLookup: { viewModel.memberNameLookup(for: $0) },
                    memberCount: { viewModel.memberCount(for: $0) },
                    notice: payload.notice,
                    receiptSplit: payload.receiptSplit,
                    onSave: { viewModel.loadData() }
                )
                .yalaSheetDetents([.large])
            }
            .sheet(isPresented: $showDividirBoleta) {
                // En Yala completo se puede registrar mi parte; en «solo grupos», solo ver y compartir.
                DividirBoletaFlowView(
                    currencyCode: appPreferences.defaultCurrencyCode.rawValue,
                    allowsRegistering: !sessionState.isGroupsFocusedShell,
                    onFinished: {}
                )
            }
            .groupReceiptSplitFlow(
                request: $receiptRequest,
                activeMembers: { viewModel.activeMembers(for: $0) },
                memberCount: { viewModel.memberCount(for: $0) },
                onReady: { group, template in
                    expenseComposerPayload = ExpenseComposerPayload(groups: [group], initialGroup: group, receiptSplit: template)
                },
                onManualEntry: { group in
                    expenseComposerPayload = ExpenseComposerPayload(groups: [group], initialGroup: group, receiptSplit: nil)
                }
            )
            .modifier(CompartidoPersonFlowPresentations(
                flow: personFlow,
                knownGroups: viewModel.eligibleGroupsForExpense(),
                memberCount: { viewModel.memberCount(for: $0) },
                onCreate: { name, purpose in Task { await createPerson(name, then: purpose) } },
                onPick: { group, purpose in continueAfterPerson(group, purpose) },
                onInviteReady: { groupReadyToInvite = $0 }))
            .onChange(of: sessionRevision) { _, _ in resumePendingPerson() }
            .onChange(of: consentRevision) { _, _ in resumePendingPerson() }
            .navigationDestination(item: $viewModel.selectedGroup) { group in
                // En ventana ancha el grupo va en la columna de detalle, junto a la lista y sin tapar la barra de
                // navigación; en compacta, empujado como siempre.
                GroupDetailView(
                    group: group,
                    presentation: horizontalSizeClass == .regular ? .column : .pushed,
                    onCloseColumn: { viewModel.selectedGroup = nil })
                .announcesShownInDetailColumn()
                // En la columna de detalle SwiftUI REUTILIZA esta vista al cambiar de grupo, y el `@State` del
                // detalle (su view model, la pestaña, `wasArchivedOnAppear`) solo se inicia la primera vez: el título
                // pasaba al grupo nuevo y gastos, saldo y miembros seguían siendo del anterior (medido en el iPad el
                // 2026-10-12). La identidad del grupo hace de cada grupo una vista nueva, como en Registros.
                .id(group.persistentModelID)
            }
            .compartidoPersonDestination(
                person: $openedPerson, isWide: horizontalSizeClass == .regular, onClosed: { viewModel.loadData() })
            .onChange(of: viewModel.selectedGroup) { _, newValue in
                // Al volver del detalle (pop → nil) refrescamos la lista, igual que el
                // antiguo onDismiss del fullScreenCover.
                if newValue == nil { viewModel.loadData() }
            }
            .appliesPendingRemoteChanges(sessionState)
            .onAppear {
                // Si la primera carga entra en este mismo `onAppear`, no se funde (card hsqm, 2026-11-02): el indicador no
                // llegó a pintarse, y con la animación de C7 el aviso de cristal del neto («En tu moneda principal…»)
                // salía vacío ~0,15 s la primera vez que se entraba tras abrir la app. Solo esa animación: una
                // transacción sin animaciones viajaba a los `onChange` que presentan la hoja de invitar o empujan el
                // grupo pendiente (review del 2026-11-02). La carga tardía sigue fundiéndose.
                #if DEBUG
                CompartidoUITestSeed.plantIfRequested(context: modelContext)
                #endif
                let hadLoaded = viewModel.hasLoadedOnce
                viewModel.setContext(modelContext)
                if GroupsFirstLoadLogic.arrivedWithoutWaiting(
                    hadLoadedBefore: hadLoaded, hasLoadedNow: viewModel.hasLoadedOnce) {
                    firstLoadArrivedOnAppear = true
                }
                evaluateNudge()
                evaluateGroupsOnboarding()
                // D2 (§3.3.3): lee el marker en la primera aparición del tab. NO re-lee si el banner ya
                // está visible — el `onAppear` re-dispara en cada re-selección y el marker ya se quemó, lo
                // que pisaría un banner aún visible. El banner real quema el marker en su propio `onAppear`;
                // solo surge sobre el empty state H-7 (signInToView).
                if !showGroupsSignOutReentryBanner {
                    showGroupsSignOutReentryBanner = GroupsSignOutBannerMarker.isPending()
                }
                // C2 · el SEGUNDO armador del latch «tuvo sesión alguna vez», y no es un cinturón: es lo
                // único que cubre al parque que YA tenía sesión antes de esta versión —para quien no habrá
                // ningún evento de sign-in futuro— y a quien firmó por el camino de nube completo, que no
                // pasa por el closure de `GroupsSignInView`. Sin él, todos ellos leerían «crea una cuenta»
                // al cerrar sesión. Idempotente y monotónico: solo arma.
                if CloudAuthService.shared.hasSession {
                    GroupsSessionHistoryMarker.markSessionSeen()
                    // UX 2.2 · L12-4: un consentimiento aceptado en el educativo SIN sesión se sella al entrar por la hoja
                    // de Grupos y en cada arranque; quien inició sesión por otra puerta (Ajustes, el Welcome) y vuelve a
                    // Grupos lo sella aquí, con la cuenta con la que está usando Grupos, sin esperar a relanzar.
                    if GroupsConsentState.readSnapshot()?.userID == nil, GroupsConsentState.readSnapshot() != nil {
                        Task { @MainActor in await GroupsConsentRegistrar.shared.handleSignIn() }
                    }
                }
                // Arranca el canal si este proceso no lo arrancó: tras «Ya tengo una cuenta» con una cuenta
                // solo-grupos la sesión nace con la app abierta, el arranque en frío fue sin sesión y nada más lo
                // arranca hasta relanzar o volver a primer plano. Sin él, el pull de abajo no llega a la red (le
                // falta el `context`) y la pestaña se queda en «Sin grupos» (QA guiado del 2026-10-19, D5). Con
                // el loop vivo solo lo despierta; sin sesión o con el flag apagado no hace nada. Ni bajo `-uitest`
                // ni con un cierre de sesión o un desasociar en curso (`GroupsLoopRestartLogic.tabStartsChannel`).
                if GroupsLoopRestartLogic.tabStartsChannel(
                    isUITesting: UITestHooks.isActive,
                    exitInFlight: CloudSessionSignOut.shared.phase != .idle || CloudSessionSignOut.shared.isDetaching
                ) {
                    GroupsSyncClient.shared.startIfEligible(context: modelContext, trigger: "groups-tab")
                }
                // Traer cambios remotos de grupos al entrar al tab (el engine no auto-fetchea sin
                // push; debounced + gateado por quiescencia dentro de syncNow), luego recarga. Card zkyg: después, la intro
                // que esperaba a los grupos de la cuenta se decide, con la pestaña a la vista.
                Task {
                    await viewModel.refreshFromCloud(force: false)
                    refreshAttestTerminalNotice()
                    if groupsOnboardingAwaitsPull, isRootPageShown { evaluateGroupsOnboarding(afterFirstPull: true) }
                }
                refreshAttestTerminalNotice()
            }
            .groupsOnboardingSheet(
                isPresented: $showGroupsOnboarding,
                onPersistFlag: { markGroupsOnboardingSeen() },
                // La X aplaza una vez y la segunda la da por vista (Jürgen, 2026-11-06, opción B).
                onClose: { closeGroupsOnboardingWithX() },
                // A1 (D-A7): el CTA de sign-in del cierre reusa el MISMO camino que el del
                // empty state — un solo productor de `.presentGroupsSignIn`.
                onRequestSignIn: { requestGroupsSignIn() }
            )
            .onDisappear {
                showNudgeBanner = false
                viewModel.cancelRecalculation()
            }
            .onChange(of: scenePhase) { _, newPhase in handleScenePhase(newPhase) }
            .onChange(of: sessionState.dataVersion) {
                // Sync remoto: debounced para coalescer ráfagas de cambios de CloudKit. Tirones 2.3.1: con otra pestaña
                // delante no recarga; su `onAppear` carga siempre al volver (`setContext` → `loadData`).
                guard PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown) == .calcularAhora else { return }
                viewModel.reloadAndRecalculate()
            }
            // Deep link: open a specific group detail once the group list is available.
            .onChange(of: navigation.pendingGroupID, initial: true) { _, _ in
                openPendingGroupIfAvailable()
            }
            // El recordatorio de un préstamo abre la ficha de su persona (YAL-127).
            .modifier(PendingPersonObserver(
                navigation: navigation, people: viewModel.compartidoPeople,
                onChange: { openPendingPersonIfAvailable() }))
            // L19-13: «Abrir sus ajustes» desde el resultado de salir de varios grupos.
            .onChange(of: navigation.pendingGroupSettingsZoneID, initial: true) { _, _ in
                openPendingGroupSettingsIfAvailable()
            }
            // FAB del Panel ("Grupo"): abre el composer "Nuevo gasto" al llegar al tab.
            .onChange(of: navigation.pendingNewGroupExpense, initial: true) { _, _ in
                openExpenseComposerIfRequested()
            }
            // G3: último paso de la rama organizador del Welcome — el formulario de grupo, directo.
            .onChange(of: navigation.pendingNewGroupForm, initial: true) { _, _ in
                openGroupFormIfRequested()
            }
            .modifier(WelcomeCreatedGroupInviteObserver(
                navigation: navigation, onChange: { presentWelcomeCreatedGroupInviteIfPending() }))
            .onChange(of: viewModel.groups.count, initial: true) { _, _ in
                openPendingGroupIfAvailable()
                openPendingGroupSettingsIfAvailable()
                openExpenseComposerIfRequested()
                presentWelcomeCreatedGroupInviteIfPending()
                presentUITestCreatedSheetIfRequested()
            }
            .alert(
                L10n.Groups.Card.leaveGroupAlertTitle,
                isPresented: Binding(
                    get: { rejectedGroupPendingLeave != nil },
                    set: { if !$0 { rejectedGroupPendingLeave = nil } }
                )
            ) {
                Button(L10n.Groups.Settings.leaveGroup, role: .destructive) {
                    if let group = rejectedGroupPendingLeave {
                        Task { @MainActor in
                            do {
                                try await GroupService.shared.leaveGroup(group)
                                viewModel.loadData()
                            } catch {
                                // H1 review G5-A: el leave backend es RPC server-first — un fallo
                                // (sesión/red) deja el grupo local intacto y DEBE verse (cero silencios).
                                #if DEBUG
                                print("GroupsContainerView: leaveGroup failed: \(error)")
                                #endif
                                DS.Haptic.error()
                                // Mismo criterio que `GroupSettingsView`: el error crudo aquí era un
                                // número de discriminante. El copy lo elige `GroupLeaveErrorLogic`.
                                leaveErrorMessage = GroupLeaveErrorLogic.classify(
                                    error, attestUnavailable: GroupsAttestStreakStore.isTerminal()).localizedMessage
                            }
                            rejectedGroupPendingLeave = nil
                        }
                    }
                }
                Button(L10n.Action.cancel, role: .cancel) {
                    rejectedGroupPendingLeave = nil
                }
            } message: {
                Text(L10n.Groups.Card.leaveGroupAlertBody)
            }
            // La puerta del grupo para un miembro `.pendingApproval` (decisión owner 2026-09-06).
            // Es un aviso, no una pregunta: no hay nada que confirmar ni acción que ofrecer —cancelar
            // la propia solicitud no existe hoy, y el AC prohíbe prometer lo que la app no hace—, así
            // que un solo botón de cierre.
            .alert(
                L10n.Groups.Card.PendingNotice.title,
                isPresented: $showPendingApprovalNotice
            ) {
                Button(L10n.Common.understood, role: .cancel) {
                    showPendingApprovalNotice = false
                }
            } message: {
                Text(L10n.Groups.Card.PendingNotice.body)
            }
            .alert(
                L10n.Common.error,
                isPresented: Binding(
                    get: { leaveErrorMessage != nil },
                    set: { if !$0 { leaveErrorMessage = nil } }
                )
            ) {
                Button(L10n.Common.ok) { leaveErrorMessage = nil }
            } message: {
                Text(leaveErrorMessage ?? "")
            }
            .alert(
                L10n.Welcome.Groups.channelOffTitle,
                isPresented: $showChannelOffAlert
            ) {
                Button(L10n.Common.ok) { showChannelOffAlert = false }
            } message: {
                Text(L10n.Welcome.Groups.channelOffBody)
            }
    }

    // MARK: - Helpers

    /// ¿Se ocultan los montos de la lista? Lo que diga el ojo del Panel. En «solo grupos» no hay Panel ni ojo: quien los
    /// ocultó antes de cambiar no tendría cómo volver a verlos.
    private var hidesAmounts: Bool {
        appPreferences.panelAmountsHidden && !sessionState.isGroupsFocusedShell
    }

    /// C2 · ¿ya se le contó a esta persona qué es un grupo? La MISMA señal para el educativo del tab y para
    /// el empty state: si discreparan, el tab podría anunciar «ver cómo funciona» y no presentar nada.
    private var hasSeenGroupsEducational: Bool {
        GroupsOnboardingLogic.hasSeenAnyGroupsEducational(
            hasShownOnboarding: appPreferences.hasShownGroupsOnboarding,
            hasPrivateSession: sessionState.hasPrivateSession,
            // Hasta el 2026-09-12, el CAJÓN de la sesión, y con el MISMO dominio que su gemelo de
            // `ContentView` (el gate del
            // organizador): si discreparan, el tab anunciaría «ver cómo funciona» y el tap no presentaría
            // nada — la divergencia que este helper existe para impedir.
            hasCompletedSetup: UserDefaults.standard.bool(forKey: AppPreferences.Keys.hasCompletedOnboarding)
        )
    }

    /// Empty state del tab. Decide (pure-logic) QUÉ le falta al usuario y lo dice, con la MISMA precedencia
    /// que `GroupsGateLogic` usa para decidir qué le va a pedir el tap — lo anunciado y lo pedido no pueden
    /// divergir. Con `groupsBackendEnabled` OFF SIEMPRE `.standard` ⇒ byte-idéntico al camino actual.
    ///
    /// `standardAccessibilityID` preserva la identidad de accesibilidad exacta por rama (total =
    /// `groups_empty_state`, solo-archivados = ninguna); las cuatro variantes llevan la suya fija. **El id
    /// va en el CONTENEDOR y pisa el del botón interior** (regla medida en `testing.md`): un XCUITest que
    /// busque el id declarado en `YalaEmptyState` no lo encuentra en el árbol.
    @ViewBuilder
    private func emptyState(standardAccessibilityID: String?, hasArchivedGroups: Bool) -> some View {
        // Dependencia explícita del consent y de la sesión: sin estas lecturas el `switch` no se re-evalúa al aceptarlo
        // ni al conectar la cuenta.
        let _ = consentRevision
        let _ = sessionRevision
        // Una sola decisión del vacío, compartida con la vista completa de Compartido (lote 3).
        let kind = currentEmptyKind
        // L12-2: los cinco estados comparten la tarjeta; los del camino hacia el primer grupo marcan su paso.
        let card = GroupsEmptyStepsLogic.card(
            for: kind,
            flagOn: CloudSyncFlags.groupsBackendEnabled,
            hasArchivedGroups: hasArchivedGroups,
            hasSession: CloudAuthService.shared.hasSession,
            isConsented: GroupsConsentState.isAccepted
        )
        // L12-19 · con una unión en curso la pestaña no ofrece crear otro grupo: dice que el suyo está en camino, sin pasos
        // ni botón, y el chip de arriba cuenta en qué punto va. Gana a los cinco estados de abajo.
        if GroupsJoinOnTheWayLogic.showsOnTheWay(phase: GroupJoinIntentTracker.shared.phase) {
            GroupsEmptyStepsCard(
                card: GroupsEmptyStepsLogic.Card(currentStep: nil, action: .createGroup),
                title: L10n.UXD14.onTheWayTitle,
                message: L10n.UXD14.onTheWayMessage,
                actionTitle: nil
            ) {}
                .accessibilityIdentifier("groups_empty_state_on_the_way")
        } else {
        switch kind {
        case .standard:
            let base = GroupsEmptyStepsCard(
                card: card,
                title: L10n.Groups.Empty.title,
                message: L10n.Groups.Empty.message,
                actionTitle: L10n.Groups.Empty.action
            ) { Task { await requestCreateGroup() } }
            if let standardAccessibilityID {
                base.accessibilityIdentifier(standardAccessibilityID)
            } else {
                base
            }
        case .needsEducational:
            GroupsEmptyStepsCard(
                card: card,
                title: L10n.Groups.Empty.NeedsEducational.title,
                message: L10n.Groups.Empty.NeedsEducational.message,
                actionTitle: L10n.UXL12.stepsTellMe
            ) { showGroupsOnboarding = true }
                .accessibilityIdentifier("groups_empty_state_educational")
        case .signInToView:
            GroupsEmptyStepsCard(
                card: card,
                title: L10n.Groups.Empty.SignedOut.title,
                message: L10n.Groups.Empty.SignedOut.message,
                actionTitle: L10n.Groups.Empty.SignedOut.action
            ) { requestGroupsSignIn() }
                .accessibilityIdentifier("groups_empty_state_signin")
        case .createAccount:
            // Mismo intent que la re-entrada: `GroupsSignInView` es la pantalla que CREA la cuenta además
            // de recuperarla. Lo que cambia es el copy, que es justo lo que estaba mal.
            GroupsEmptyStepsCard(
                card: card,
                title: L10n.Groups.Empty.CreateAccount.title,
                message: L10n.Groups.Empty.CreateAccount.message,
                actionTitle: L10n.Groups.Empty.CreateAccount.action
            ) { requestGroupsSignIn() }
                .accessibilityIdentifier("groups_empty_state_create_account")
                #if DEBUG
                // Seam de la card nve0: el reloj de la sesión que llega tarde arranca con «Crea tu cuenta» delante.
                .onAppear { CloudAuthService.shared.armUITestDelayedFakeSession() }
                #endif
        case .needsConsent:
            GroupsEmptyStepsCard(
                card: card,
                title: L10n.Groups.Empty.NeedsConsent.title,
                message: L10n.Groups.Empty.NeedsConsent.message,
                // UX 2.2 · L12-3 (decisión B de Jürgen): el botón dice adónde lleva, «Ver y aceptar».
                actionTitle: L10n.Groups.Empty.NeedsConsent.action
            ) { requestGroupsConsent() }
                .accessibilityIdentifier("groups_empty_state_consent")
        }
        }
    }

    private func groupCardRow(group: SplitGroup) -> some View {
        let displayMode = GroupCardDisplayLogic.displayMode(
            memberStatus: viewModel.currentMemberStatus(for: group),
            migrationState: group.migrationState
        )
        return GroupCardView(
            group: group,
            memberCount: viewModel.memberCount(for: group),
            pendingCount: viewModel.pendingMemberCount(for: group),
            debts: viewModel.currentUserDebts(for: group),
            displayMode: displayMode,
            action: { viewModel.openDetail(for: group) },
            onRejectedTap: { rejectedGroupPendingLeave = group },
            onPendingTap: { showPendingApprovalNotice = true }
        )
        .accessibilityIdentifier("group_card")
        // Clic secundario en el iPad, pulsación larga en el iPhone: abrir y apuntar un gasto, por los caminos del
        // toque y del FAB. «Abrir» solo donde el toque abre el detalle (no en una solicitud en revisión ni en una
        // rechazada, que tienen su propia puerta); «Nuevo gasto» solo donde el composer deja apuntar.
        .contextMenu {
            if GroupContextActionLogic.offersOpen(displayMode) {
                Button(L10n.Keyboard.openGroup, systemImage: "arrow.up.right.square") {
                    viewModel.openDetail(for: group)
                }
                // Misma puerta que «Abrir»: la ventana nueva aterriza por `pendingGroupID`, que vuelve a pasar por
                // la de aprobación pendiente.
                OpenInNewWindowButton(route: .group(id: group.id.uuidString))
            }
            if let eligibles = expenseTargets(for: group) {
                Button(L10n.Groups.Expense.newExpense, systemImage: "plus") {
                    expenseComposerPayload = ExpenseComposerPayload(groups: eligibles, initialGroup: group)
                }
            }
        }
    }

    /// Los grupos elegibles para el composer si `group` es uno de ellos; si no, `nil` (el menú no ofrece el gasto).
    private func expenseTargets(for group: SplitGroup) -> [SplitGroup]? {
        let eligibles = viewModel.eligibleGroupsForExpense()
        return eligibles.contains(where: { $0.persistentModelID == group.persistentModelID }) ? eligibles : nil
    }

    // C-10: `handleMigratedRejoin(_:)` vivía aquí y se ELIMINÓ. Era la SEGUNDA entrada a la cadena de
    // re-entrada al backend (la buena es `GroupDetailView.handleMigratedRejoin`, que ahora gatea por
    // capacidad) y la ÚNICA de todo el flujo que no comprobaba el flag, a diferencia de sus vecinas de
    // este mismo archivo (`groupsEmptyState`, `requestCreateGroup`). Con el canal apagado disparaba
    // `GroupBackendInviteEntryHandler.handle`, que sin ningún guard escribía `groupsBetaUnlocked` de
    // forma PERMANENTE, persistía un join intent que caducaba a los 7 días disparando su canario de
    // expiración, emitía un canario falso de intent persistido, y acababa presentando un sign-in que
    // fallaba siempre en `CloudAuthError.notConfigured`. El tap de la card ahora abre el detalle.

    private func evaluateNudge() {
        NudgeService.shared.evaluate()
        if NudgeService.shared.currentNudge != nil {
            // Lo anima la implícita de `showNudgeBanner` (card oxyr).
            showNudgeBanner = true
        }
    }

    private func evaluateGroupsOnboarding(afterFirstPull: Bool = false) {
        #if DEBUG
        // F1c: en uitest no montar el onboarding informativo del tab (interceptaría taps).
        //
        // **C2 · el seam que invierte este early-return, y por qué existe.** Sin él, el educativo —que C2
        // convierte en el PRIMER escalón de las puertas de Grupos— nace sin ninguna red determinista: no hay
        // XCUITest posible porque esta línea lo desmonta, y `qa/coverage-index.json` ya anotaba el hueco.
        // `-uitest-groups-educativo` lo monta a propósito para las corridas que lo ejercitan; el resto de
        // la suite sigue con el early-return intacto (el arg no está en `launchForUITest` por defecto), así
        // que ningún test existente cambia de comportamiento.
        if UITestHooks.isActive && !UITestHooks.groupsEducativo { return }
        #endif
        // Card zkyg: quien ya tiene grupos no ve la intro; si aún pueden estar bajando, se decide tras el primer tirón.
        let hasGroups = !viewModel.activeGroups.isEmpty || !viewModel.archivedGroups.isEmpty
        groupsOnboardingAwaitsPull = !afterFirstPull && GroupsOnboardingLogic.decidesAfterFirstPull(
            hasGroups: hasGroups,
            channelCanBringGroups: CloudSyncFlags.groupsBackendEnabled && CloudAuthService.shared.hasSession)
        if groupsOnboardingAwaitsPull { return }
        let shouldShow = GroupsOnboardingLogic.shouldShow(
            hasSeenEducational: hasSeenGroupsEducational,
            // Un formulario pedido (la rama de la bienvenida, L13-8 «Crear grupo», L12-11) cuenta como un destino
            // pendiente igual que un deeplink: el educativo es una hoja del mismo anchor y se lo comería.
            hasPendingGroupDeeplink: navigation.pendingGroupID != nil || navigation.pendingNewGroupForm
                || navigation.pendingExpenseAfterNewGroup,
            hasGroups: hasGroups
        )
        if shouldShow {
            showGroupsOnboarding = true
        }
    }

    private func markGroupsOnboardingSeen() {
        seedSystemGroupCategoriesIfNeeded(in: modelContext)
        appPreferences.hasShownGroupsOnboarding = true
    }

    private func closeGroupsOnboardingWithX() {
        switch GroupsOnboardingLogic.closeOutcome(alreadyPostponed: appPreferences.groupsOnboardingPostponedOnce) {
        case .postponeOnce:
            appPreferences.groupsOnboardingPostponedOnce = true
        case .markSeen:
            markGroupsOnboardingSeen()
        }
    }

    private func openPendingGroupIfAvailable() {
        // El id local o el `group_id` del servidor: el push de Grupos trae el segundo (card `x6p9`).
        guard let groupID = navigation.pendingGroupID,
              let group = viewModel.activeGroups.first(where: {
                  GroupDeepLinkMatch.matches(pendingID: groupID, groupID: $0.id, zoneID: $0.cloudKitZoneID)
              })
        else { return }

        navigation.pendingGroupID = nil
        let fromNotification = GroupNotificationOpening.shared.consume(matching: groupID)

        // La puerta también se cierra aquí (decisión owner 2026-09-06). `activeGroups` filtra por
        // archivado/oculto y NO por el status del miembro, así que sin este gate un deep link de
        // notificación metía al pendiente en el detalle saltándose la tarjeta — la única puerta que
        // estaba cerrada. Se consume el intent igual (arriba) para que no quede reintentándose.
        guard viewModel.canOpenDetail(for: group) else {
            showPendingApprovalNotice = true
            return
        }
        // Card th4n: el detalle (nuevo o el que ya estaba abierto) recarga y espera al ciclo en vuelo.
        if fromNotification { navigation.groupOpenedFromNotification = GroupNotificationEntry(groupID: group.id) }
        viewModel.openDetail(for: group)
    }

    /// El recordatorio de un préstamo: abre la ficha de la persona, con el chip Personas detrás. La lista de personas se
    /// calcula después de cargar los grupos: si aún no está, se reintenta cuando cambie.
    private func openPendingPersonIfAvailable() {
        guard let personID = navigation.pendingPersonID, viewModel.hasLoadedOnce else { return }
        guard let group = viewModel.groups.first(where: { $0.id == personID }) else { return }
        guard let person = viewModel.compartidoPeople.person(groupKey: group.cloudKitZoneID) else { return }
        navigation.pendingPersonID = nil
        compartidoChip = .people
        viewModel.selectedGroup = nil
        // Una vuelta después: un empuje pedido en el primer `onAppear` de la pestaña se pierde sin aviso.
        Task { @MainActor in openedPerson = person }
    }

    /// L19-13 · abre el detalle del grupo cuyos ajustes se pidieron; el detalle abre la hoja (`pendingGroupSettingsZoneID`
    /// lo consume él). Archivados incluidos: un grupo que no se pudo dejar puede estar archivado.
    private func openPendingGroupSettingsIfAvailable() {
        guard let zoneID = navigation.pendingGroupSettingsZoneID,
              let group = viewModel.groups.first(where: { $0.cloudKitZoneID == zoneID && !$0.isHiddenForAll })
        else { return }
        guard viewModel.canOpenDetail(for: group) else {
            navigation.pendingGroupSettingsZoneID = nil
            showPendingApprovalNotice = true
            return
        }
        viewModel.openDetail(for: group)
    }

    /// Abre el composer "Nuevo gasto" pedido desde el FAB del Panel. Solo consume el
    /// flag cuando hay un grupo elegible: si los grupos aún no cargaron (o el usuario
    /// no tiene ninguno), el flag persiste y el `.onChange(of: groups.count)` reintenta
    /// al llegar el primero — abriendo el composer tras crear el primer grupo.
    private func openExpenseComposerIfRequested() {
        guard navigation.pendingNewGroupExpense else { return }
        var eligibles = viewModel.eligibleGroupsForExpense()

        // L12-18 · «Apuntar un gasto» al entrar en un grupo pide ESE grupo. La caché de miembros puede ir por detrás de la
        // aprobación que acaba de bajar (la recarga es diferida): una recarga síncrona antes de decidir. Sigue sin ser
        // elegible → si no admitirá gastos nunca (archivado, congelado), se retira la petición; si no, se espera al
        // siguiente intento en vez de abrir el formulario en otro grupo.
        var wantedGroup: SplitGroup?
        if let wanted = navigation.pendingNewGroupExpenseGroupID {
            if !eligibles.contains(where: { $0.id == wanted }) {
                viewModel.loadData()
                eligibles = viewModel.eligibleGroupsForExpense()
            }
            guard let match = eligibles.first(where: { $0.id == wanted }) else {
                if let known = viewModel.groups.first(where: { $0.id == wanted }),
                   known.isArchived || known.isMigratedFrozen {
                    navigation.pendingNewGroupExpense = false
                    navigation.pendingNewGroupExpenseGroupID = nil
                }
                return
            }
            wantedGroup = match
        }
        // k26u · «Grupo» del + sin grupo donde apuntar ya y con alguno esperando tu aprobación: se avisa con la misma
        // puerta que la tarjeta y se retira la petición. Antes aterrizaba aquí en silencio y el gasto saltaba solo
        // horas después, al llegar la aprobación. La recarga va primero: la aprobación pudo bajar hace un instante y
        // la caché de miembros ir por detrás. Sin pendientes (grupos aún sin cargar) se sigue esperando, como antes.
        if wantedGroup == nil, eligibles.isEmpty,
           viewModel.activeGroups.contains(where: { !viewModel.canOpenDetail(for: $0) }) {
            viewModel.loadData()
            eligibles = viewModel.eligibleGroupsForExpense()
            if eligibles.isEmpty,
               viewModel.activeGroups.contains(where: { !viewModel.canOpenDetail(for: $0) }) {
                navigation.pendingNewGroupExpense = false
                showPendingApprovalNotice = true
                return
            }
        }
        // Compartido lote 3: «Apuntarlo con una persona» de la hoja del + sin grupos llega aquí sin nadie elegible. Con
        // la lista ya cargada y nada pendiente de aprobar, «¿Con quién?» en vez de esperar a un grupo que no va a llegar.
        if wantedGroup == nil, eligibles.isEmpty, viewModel.hasLoadedOnce {
            navigation.pendingNewGroupExpense = false
            personFlow.ask(.newExpense)
            return
        }
        guard let initial = wantedGroup ?? lastUsedOrFirst(of: eligibles) else { return }
        navigation.pendingNewGroupExpense = false
        navigation.pendingNewGroupExpenseGroupID = nil
        expenseComposerPayload = ExpenseComposerPayload(groups: eligibles, initialGroup: initial)
    }

    /// G3 · abre el formulario de grupo pedido por la rama organizador del Welcome. **Se consume al
    /// primer intento y no espera a nada** —al contrario que su hermano `openExpenseComposerIfRequested`,
    /// que necesita un grupo elegible—: aquí el usuario acaba de darse de alta y todavía no tiene ninguno,
    /// que es justo el motivo de abrir el form. Si el sheet no llegara a presentarse, la red es el empty
    /// state estándar con su CTA «crear grupo», que ya existe.
    private func openGroupFormIfRequested() {
        guard navigation.pendingNewGroupForm else { return }
        navigation.pendingNewGroupForm = false
        Task { await requestCreateGroup() }
    }

    /// L12-10 · el formulario acaba de crear un grupo. Lo normal es que siga abierto (el grupo espera a su `onDismiss`);
    /// si la persona lo cerró mientras se guardaba, ese `onDismiss` ya pasó y la hoja se abre aquí.
    private func receiveCreatedGroup(_ group: SplitGroup) {
        // En los dos casos decide `presentCreatedGroupInviteIfPending`: la hoja de invitar o, si se vino a apuntar un
        // gasto (L13-8), el gasto.
        groupAwaitingInviteSheet = group
        if !viewModel.showCreateGroup {
            presentCreatedGroupInviteIfPending()
        }
    }

    /// L12-10 · al cerrarse el formulario: si creó un grupo, la hoja que propone invitar. Cancelar no dispara nada.
    private func presentCreatedGroupInviteIfPending() {
        guard let created = groupAwaitingInviteSheet else {
            // L13-8 · se canceló el formulario: el gasto que esperaba a este grupo se retira, para que no salte solo
            // horas después al crear otro.
            navigation.pendingExpenseAfterNewGroup = false
            return
        }
        groupAwaitingInviteSheet = nil
        // L13-8 (decisión B de Jürgen): se vino a apuntar un gasto, así que el gasto sigue, avisado. La hoja de
        // invitar (L12-10) se queda para cuando el grupo nace sin un gasto esperando.
        if navigation.pendingExpenseAfterNewGroup {
            navigation.pendingExpenseAfterNewGroup = false
            expenseComposerPayload = ExpenseComposerPayload(
                groups: [created], initialGroup: created, notice: L10n.GroupsCreate.expenseNowNotice)
            return
        }
        groupReadyToInvite = created
    }

    /// L12-12 · el formulario de la rama «Crear mi primer grupo» de la bienvenida creó un grupo antes de que esta
    /// pestaña existiera: al aterrizar, la hoja que propone invitar, como si se hubiera creado aquí (L12-10).
    private func presentWelcomeCreatedGroupInviteIfPending() {
        guard !navigation.isWelcomeGroupFormOpen, let id = navigation.pendingCreatedGroupInviteID else { return }
        guard let created = viewModel.groups.first(where: { $0.id.uuidString == id }) else { return }
        navigation.pendingCreatedGroupInviteID = nil
        groupReadyToInvite = created
    }

    private func presentUITestCreatedSheetIfRequested() {
        #if DEBUG
        guard UITestHooks.presentGroupCreatedSheet, !didPresentUITestCreatedSheet,
              let first = viewModel.activeGroups.first else { return }
        didPresentUITestCreatedSheet = true
        groupReadyToInvite = first
        #endif
    }

    private func handleNudgeAction(_ nudge: NudgeType) {
        switch nudge.actionType {
        case .activateFullMode:
            RouterEntryGate.shared.submit(.presentFullModeActivation)
        case .openPanel:
            navigation.selectMainTab(.panel)
        case .openGroupDetail:
            // Tercera puerta. `activeGroups.first` puede ser perfectamente el grupo en el que aún
            // estoy pendiente —si es el único que tengo, lo es siempre—, así que se elige el primero
            // que SÍ se puede abrir en vez del primero a secas. Si ninguno abre, el nudge no lleva a
            // un muro: explica por qué.
            if let group = viewModel.firstGroupOpenableInDetail() {
                viewModel.openDetail(for: group)
            } else if viewModel.activeGroups.contains(where: { !viewModel.canOpenDetail(for: $0) }) {
                showPendingApprovalNotice = true
            }
        case .dismiss:
            break
        }
    }

    // MARK: - Compartido (lote 1)

    /// Lo que va debajo de la fila de captura según el chip: la lista de grupos de siempre o la de Personas. Fuera del
    /// `body` por el presupuesto del type-checker del CI (`swiftui-ds.md`).
    @ViewBuilder
    private var chipContent: some View {
        if shownCompartidoChip == .people {
            // Lo de arriba igual en los dos chips; debajo, una tarjeta por persona.
            CompartidoPeopleList(people: viewModel.compartidoPeople, showsSettled: $showsSettledPeople,
                                 onOpen: { openedPerson = $0 })
        } else {
            // LazyVStack sólo alrededor de las TARJETAS (ver el comentario de arriba, en el `body`).
            LazyVStack(spacing: DS.Spacing.lg) {
                ForEach(viewModel.listedActiveGroups, id: \.id) { group in
                    groupCardRow(group: group)
                }
                if !viewModel.listedArchivedGroups.isEmpty {
                    archivedGroupsSection
                }
            }
        }
    }

    /// El primer botón de la barra: «Nuevo grupo» en Grupos, «Añadir persona» en Personas.
    @ViewBuilder
    private var primaryToolbarButton: some View {
        if shownCompartidoChip == .people {
            Button {
                addPerson()
            } label: {
                Label(L10n.Compartido.addPerson, systemImage: "person.badge.plus")
            }
            .accessibilityIdentifier("compartido_toolbar_add_person")
        } else {
            Button {
                Task { await requestCreateGroup() }
            } label: {
                Label(L10n.Groups.newGroup, systemImage: "person.2.badge.plus")
            }
            .accessibilityIdentifier("groups_toolbar_new_group")
        }
    }

    /// El chip que se ve: los chips solo están con la lista de grupos; sin ella (cargando, sin grupos o solo archivados)
    /// la pestaña es la de hoy y se porta como el chip Grupos.
    private var shownCompartidoChip: CompartidoChip {
        CompartidoChipLogic.shown(
            selected: compartidoChip, hasLoaded: viewModel.hasLoadedOnce,
            hasActiveGroups: !viewModel.activeGroups.isEmpty || showsFullEmptyView)
    }

    /// «Añadir persona» (lote 3): el nombre y, al crearla, la hoja de invitar con su texto de persona.
    private func addPerson() {
        personFlow.showAddPerson = true
    }

    // MARK: - Compartido (lote 3): persona nueva y entrada sin grupo

    /// La vista completa sin grupos: lo decide `CompartidoEntradaLogic` con el mismo estado que la tarjeta de pasos.
    private var showsFullEmptyView: Bool {
        let _ = consentRevision
        let _ = sessionRevision
        return CompartidoEntradaLogic.showsFullView(
            kind: currentEmptyKind,
            flagOn: CloudSyncFlags.groupsBackendEnabled,
            joinOnTheWay: GroupsJoinOnTheWayLogic.showsOnTheWay(phase: GroupJoinIntentTracker.shared.phase))
    }

    private var currentEmptyKind: GroupsEmptyStateLogic.Kind {
        GroupsEmptyStateLogic.decide(
            flagOn: CloudSyncFlags.groupsBackendEnabled,
            hasSeenEducational: hasSeenGroupsEducational,
            hadSessionEver: GroupsSessionHistoryMarker.hadSessionEver(),
            hasSession: CloudAuthService.shared.hasSession,
            isConsented: GroupsConsentState.isAccepted,
            hasAssociatedAccount: GroupsAccountAssociation.shared.hasAssociation
        )
    }

    /// Sin grupos ni personas: chips, la fila de captura de siempre y el vacío del chip elegido (maqueta v2, punto 6).
    private var compartidoEmptyFullView: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.xxl) {
                GroupQuickActionsRow(identifierPrefix: "groups", onNewExpense: startNewExpense, onReceipt: startReceiptSplit)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // Bajo la fila, como con grupos (maqueta 1A): sin grupos no salía, y en Free era la única entrada (QA
                // guiado de la 2.3 build 13, 30-nov-2026).
                DividirBoletaEntryButton(identifier: "groups_dividir_boleta") { showDividirBoleta = true }
                if compartidoChip == .people {
                    CompartidoEmptyChipCard(
                        systemImage: "person.fill", tint: .incomeFill,
                        title: L10n.Compartido.emptyPeopleTitle, message: L10n.Compartido.emptyPeopleMessage,
                        actionTitle: L10n.Compartido.emptyPeopleAction, actionIdentifier: "compartido_empty_people_action",
                        action: startNewExpense)
                } else {
                    let kind = currentEmptyKind
                    CompartidoEmptyChipCard(
                        systemImage: "person.2.fill", tint: .electricIndigo,
                        title: L10n.Compartido.emptyGroupsTitle, message: L10n.Compartido.emptyGroupsMessage,
                        actionTitle: L10n.Compartido.emptyGroupsAction,
                        actionIdentifier: CompartidoEntradaLogic.groupsCardIdentifier(kind: kind),
                        action: { emptyGroupsAction(kind: kind) })
                    #if DEBUG
                    // Seam de la card nve0 (como en la tarjeta de pasos): el reloj de la sesión que llega tarde arranca
                    // con «Crea tu cuenta» delante.
                    .onAppear { if kind == .createAccount { CloudAuthService.shared.armUITestDelayedFakeSession() } }
                    #endif
                }
            }
            .padding(.top, DS.Spacing.sm)
            .padding(.bottom, DS.Button.compactFabClearance)
        }
        .scrollViewGlassEdges()
        .navigationChipsInset { CompartidoChipsBar(selection: $compartidoChip) }
        .accessibilityIdentifier("compartido_empty_full")
    }

    /// «Crear grupo» del vacío: el mismo camino que «Nuevo grupo» (cuenta y consentimiento si faltan); sin haber visto
    /// nunca qué es un grupo, primero eso, como la tarjeta de antes.
    private func emptyGroupsAction(kind: GroupsEmptyStateLogic.Kind) {
        if kind == .needsEducational {
            showGroupsOnboarding = true
        } else {
            Task { await requestCreateGroup() }
        }
    }

    /// Da de alta a la persona. Con la cuenta y el consentimiento ya, la crea; si falta algo, lo pide (las mismas hojas
    /// que «Nuevo grupo») y la crea al volver (`resumePendingPerson`). Si dice que no, no se guarda nada.
    private func createPerson(_ name: String, then purpose: CompartidoPersonFlowState.Purpose) async {
        if !SwiftDataConfiguration.isUITesting {
            await RemoteConfigClient.shared.refreshIfDue(force: true)
        }
        switch CompartidoPersonaAltaLogic.route(
            flagOn: CloudSyncFlags.groupsBackendEnabled,
            hasSession: CloudAuthService.shared.hasSession,
            consentAccepted: GroupsConsentState.isAccepted
        ) {
        case .backend:
            personFlow.pendingAfterIdentity = nil
            personFlow.isCreating = true
            defer { personFlow.isCreating = false }
            do {
                let person = try await CompartidoPersonaAlta.crear(
                    nombre: name, moneda: appPreferences.defaultCurrencyCode.rawValue, contexto: modelContext)
                viewModel.loadData()
                DS.Haptic.success()
                if !personFlow.deferIfSheetOpen(person, purpose: purpose) { continueAfterPerson(person, purpose) }
            } catch {
                #if DEBUG
                print("GroupsContainerView: Error creating person: \(error)")
                #endif
                DS.Haptic.error()
                personFlow.errorMessage = GroupActionErrorLogic.message(for: error)
            }
        case .channelOff:
            DS.Haptic.error()
            personFlow.showAddPerson = false
            showChannelOffAlert = true
        case .needsConsent:
            personFlow.waitForIdentity(name: name, purpose: purpose)
            requestGroupsConsent()
        case .needsSignIn:
            personFlow.waitForIdentity(name: name, purpose: purpose)
            requestGroupsSignIn()
        }
    }

    /// Al volver de crear la cuenta o aceptar el consentimiento, la persona que se estaba añadiendo (si no caducó).
    private func resumePendingPerson() {
        guard let pending = personFlow.takePendingIfFresh() else { return }
        Task { await createPerson(pending.name, then: pending.purpose) }
    }

    /// Lo que sigue a tener a la persona: invitarla, o el gasto (Nuevo gasto, Voz, Foto o Yala IA) con ella.
    private func continueAfterPerson(_ person: SplitGroup, _ purpose: CompartidoPersonFlowState.Purpose) {
        switch purpose {
        case .invite:
            groupReadyToInvite = person
        case .newExpense:
            var eligibles = viewModel.eligibleGroupsForExpense()
            if !eligibles.contains(where: { $0.id == person.id }) { eligibles.append(person) }
            expenseComposerPayload = ExpenseComposerPayload(groups: eligibles, initialGroup: person)
        case .receipt(let source):
            receiptRequest = GroupReceiptRequest(groups: [person], preselected: person, source: source)
        }
    }

    // MARK: - Archived Groups

    private var archivedGroupsSection: some View {
        VStack(spacing: DS.Spacing.md) {
            Button {
                viewModel.showArchived.toggle()
            } label: {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: viewModel.showArchived ? "chevron.down" : "chevron.right")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                    Text(viewModel.showArchived
                         ? L10n.Groups.Settings.hideArchived
                         : L10n.Groups.Settings.showArchivedCount(viewModel.listedArchivedGroups.count))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        // En seco: fundido, «Ocultar archivados» quedaría encima de «Mostrar archivados (N)».
                        .transaction { $0.animation = nil }
                    Spacer()
                }
            }
            .buttonStyle(.plain)

            if viewModel.showArchived {
                ForEach(viewModel.listedArchivedGroups, id: \.id) { group in
                    groupCardRow(group: group)
                        .opacity(0.6)
                }
            }
        }
    }

    // MARK: - Join intent banner

    /// Continuidad visible del join intent a nivel tab: el onboarding puede
    /// cerrarse en "está tardando" y el reconciliador sigue trabajando detrás —
    /// esta strip informa el estado real (conectando / esperando aprobación /
    /// error con retry / expirado) alimentada por `GroupJoinIntentTracker`.
    @ViewBuilder
    private var joinIntentBanner: some View {
        let tracker = GroupJoinIntentTracker.shared
        switch tracker.phase {
        case .idle, .active:
            EmptyView()

        case .accepting, .waitingForZone, .creatingMember:
            joinBannerChip(accessibilityID: "invite_sync_banner") {
                ProgressView()
                    .controlSize(.small)
                Text(L10n.Groups.Invite.syncBanner)
                    .font(DS.Typography.caption)
            }

        case .pendingApproval:
            joinBannerChip(accessibilityID: "invite_pending_banner") {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(DS.Semantic.warningForeground)
                Text(L10n.Groups.Invite.waitingApprovalBanner)
                    .font(DS.Typography.caption)
            }

        case .failed(let reason):
            switch reason {
            case .acceptFailed(recoverable: true), .memberSaveFailed:
                joinBannerChip(accessibilityID: "invite_failed_banner") {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(DS.Semantic.warningForeground)
                    Text(L10n.Groups.Invite.errorTitle)
                        .font(DS.Typography.caption)
                    Button(L10n.Action.retry) {
                        Task { @MainActor in await tracker.retry() }
                    }
                    .font(DS.Typography.caption.weight(.semibold))
                }
            case .acceptFailed(recoverable: false), .expired:
                joinBannerChip(accessibilityID: "invite_expired_banner") {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(DS.Semantic.warningForeground)
                    Text(L10n.Groups.Invite.expiredBanner)
                        .font(DS.Typography.caption)
                    Button {
                        tracker.clear()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption)
                            .accessibilityLabel(L10n.Action.cancel)
                    }
                }
            }
        }
    }

    private func joinBannerChip(
        accessibilityID: String,
        @ViewBuilder content: () -> some View
    ) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            content()
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
        .glassEffect()
        .accessibilityIdentifier(accessibilityID)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.xs)
    }

    // MARK: - Re-entry banner (D2, §3.3.3)

    /// Banner one-shot sobre el empty state H-7 tras "Cerrar sesión de grupos". Solo se pinta cuando el
    /// empty state de re-entrada (signInToView) está activo — así NUNCA aparece sobre tarjetas de grupo.
    /// Se quema (limpia el marker) en su propio `onAppear` (regla de one-shots del repo — jamás en el
    /// productor ni en el drain); dismiss manual con la X. `@State showGroupsSignOutReentryBanner` da la
    /// visibilidad estable en la sesión (leído una vez en el `onAppear` del contenedor).
    @ViewBuilder
    private var groupsSignOutReentryBanner: some View {
        if showGroupsSignOutReentryBanner && isGroupsSignedOutEmptyState {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .foregroundStyle(theme.accentText)
                Text(L10n.Groups.Empty.SignedOut.reentryBanner)
                    .font(DS.Typography.caption)
                Spacer(minLength: 0)
                Button {
                    showGroupsSignOutReentryBanner = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption)
                        .accessibilityLabel(L10n.Action.cancel)
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .glassEffect()
            .accessibilityIdentifier("groups_signout_reentry_banner")
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.xs)
            .onAppear { GroupsSignOutBannerMarker.clear() }
        }
    }

    /// True cuando el tab muestra el empty state de re-entrada H-7 (signInToView): lista cargada y vacía,
    /// flag ON y sin sesión backend. Gatea el banner D2 para que jamás aparezca sobre tarjetas de grupo.
    private var isGroupsSignedOutEmptyState: Bool {
        viewModel.hasLoadedOnce
            && viewModel.activeGroups.isEmpty && viewModel.archivedGroups.isEmpty
            && GroupsEmptyStateLogic.decide(
                flagOn: CloudSyncFlags.groupsBackendEnabled,
                hasSeenEducational: hasSeenGroupsEducational,
                hadSessionEver: GroupsSessionHistoryMarker.hadSessionEver(),
                hasSession: CloudAuthService.shared.hasSession,
                isConsented: GroupsConsentState.isAccepted,
                hasAssociatedAccount: GroupsAccountAssociation.shared.hasAssociation) == .signInToView
    }

    // MARK: - Aviso de attest terminal (2026-09-15)

    /// **El aviso FIJO de que este teléfono no sincroniza grupos.** Hasta hoy el veredicto terminal solo salía al
    /// intentar cerrar sesión, desasociar la cuenta o salir de un grupo: quien se limitaba a editar gastos no se
    /// enteraba nunca de que nadie del grupo los veía (ticket `groups-tab-does-not-say-this-phone-cannot-sync-groups`,
    /// decisión de Jürgen del 2026-09-15, opción 1).
    ///
    /// **Sin X y sin botón, a propósito.** Es el único de los tres avisos del tab que describe un estado que sigue
    /// ahí después de leerlo, así que descartarlo solo serviría para ocultarlo; y no hay ninguna acción que lo
    /// arregle desde este teléfono —reintentar es lo que lleva un día fallando—, así que el copy ofrece lo único
    /// cierto: usar otro teléfono.
    ///
    /// Reusa el título de los gestos (`Groups.Errors.attestUnavailableTitle`) para que la avería se llame igual en
    /// todas partes. Quién decide, en `GroupsAttestTabNoticeLogic`; cuándo se vuelve a mirar, en
    /// `refreshAttestTerminalNotice`.
    @ViewBuilder
    private var groupsAttestTerminalBanner: some View {
        // La sesión es una de sus condiciones vivas: sin esta lectura, iniciar o cerrar sesión no lo re-evalúa (nve0).
        let _ = sessionRevision
        if showsAttestTerminalNotice {
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(DS.Semantic.warningForeground)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Groups.Errors.attestUnavailableTitle)
                        .font(DS.Typography.labelSmall)
                    Text(L10n.Groups.attestTerminalBanner)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .glassEffect()
            .accessibilityIdentifier("groups_attest_terminal_banner")
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.xs)
        }
    }

    // MARK: - Vuelta a primer plano (lote 1 de eficiencia)

    /// Irse pone el freno y apunta la firma; volver solo recarga si algo cambió mientras la app estaba fuera (un guardado
    /// —también las páginas que baja la nube de Grupos sin subir `dataVersion`—, `dataVersion`, el día, o un recálculo que
    /// el freno cortó). Oculta no calcula: su `onAppear` carga al volver a la pestaña. Antes cada vuelta recargaba todos
    /// los grupos con sus gastos, repartos y liquidaciones.
    private func handleScenePhase(_ newPhase: ScenePhase) {
        switch newPhase {
        case .background, .inactive:
            frescura.alIrse(currentFirma())
            viewModel.setBackground(true)
        case .active:
            VueltaAPrimerPlano.alVolver(
                "grupos",
                paginaVisible: isRootPageShown,
                // Volver de background es el salto de reloj que hace terminal a una racha de ayer: el aviso se relee
                // siempre, también con la pestaña oculta.
                soltarFreno: {
                    viewModel.setBackground(false)
                    refreshAttestTerminalNotice()
                },
                comprobar: {
                    let reload = frescura.alVolverVisible(
                        ahora: currentFirma(),
                        trabajoSinTerminar: viewModel.hasUnfinishedRecalculation,
                        cambiosSinGuardar: modelContext.hasChanges)
                    if reload { viewModel.reloadAndRecalculate() }
                },
                // Su `onAppear` ya carga siempre al volver a la pestaña: no hace falta apuntar nada, solo soltar la firma.
                alQuedarOculta: { frescura = FrescuraAlVolver() }
            )
        @unknown default:
            break
        }
    }

    private func currentFirma() -> FirmaAlVolver {
        FirmaAlVolver.tomar(
            dataVersion: sessionState.dataVersion, storeSaves: StoreSaveCounter.shared.count, now: .now, calendar: .current)
    }

    /// ¿Se enseña el aviso? El veredicto viene del `@State` —es lo único que no se puede leer reactivamente— y las
    /// otras tres condiciones se leen AQUÍ, vivas, para que el body las vuelva a mirar cada vez que se re-evalúa.
    ///
    /// **El canal es la capacidad COMPILADA y no el getter compuesto**, por lo mismo que los cuatro teardowns de
    /// `CloudSignOutFlowLogic.path`: el término remoto es fail-closed ante un snapshot ausente, así que el primer
    /// arranque de un teléfono restaurado —que hereda la racha y no la key de attest— se quedaba sin aviso mientras
    /// el cierre de sesión sí se lo enseñaba. El porqué largo, en `GroupsAttestTabNoticeLogic`.
    private var showsAttestTerminalNotice: Bool {
        GroupsAttestTabNoticeLogic.showsNotice(
            verdictIsTerminal: attestVerdictIsTerminal,
            channelIsCompiled: CloudSyncFlags.groupsBackendCompiledCapability,
            hasLiveSession: CloudAuthService.shared.hasSession,
            hasGroupsConsent: GroupsConsentState.isAccepted)
    }

    /// Relee el veredicto del attest. **Solo el veredicto**: las otras tres condiciones las lee el body en vivo.
    ///
    /// Se llama en los CINCO momentos en que el resultado puede haber cambiado sin que la vista se entere: al entrar
    /// al tab, al terminar el refresco que ese `onAppear` lanza, al volver de background, tras un pull-to-refresh y
    /// cuando el propio store avisa de que la racha cambió en disco (`GroupsAttestStreakStore.didChangeNotification`).
    ///
    /// Ese quinto es el que cierra el hueco de verdad y **el único que no depende de un gesto**: los cuatro primeros
    /// dejaban la pestaña muda mientras la persona la miraba, que es justo cuando llega el 401 —medido en el
    /// simulador el 2026-09-15, con la racha escrita un segundo después del arranque.
    private func refreshAttestTerminalNotice() {
        attestVerdictIsTerminal = GroupsAttestStreakStore.isTerminal()
    }

    // MARK: - Create-group routing (G5-A / C3 · C4)

    /// Gate canal/consent/sign-in ANTES de abrir el form, y **choke-point ÚNICO de las cuatro entradas**
    /// de creación del tab (empty state, FAB simple, FAB expandible y el `pendingNewGroupForm` que deja la
    /// rama organizador del Welcome). El form es sheet de ESTE anchor (GroupsContainerView), distinto del
    /// ContentView que posee `GroupsBackendInviteModifier` — emitir el intent con el form abierto lo dejaría
    /// RETENIDO por peek-first ("el save no haría nada"). Residual documentado: sin auto-continuación — tras
    /// la chain (consent/sign-in) el usuario re-tapea "crear grupo" — hasta UX 2.2 · L12-11: desde entonces la cadena
    /// recuerda la intención (`SceneNavigation.pendingCreateGroupAfterIdentity`) y vuelve a pedir el formulario.
    ///
    /// **C4 · el `force: true` va ANTES de leer el flag, y no es cosmético:** sin él `refreshIfDue` es un
    /// no-op exactamente en el caso del bug (min-interval de 6 h, ya gastada por el refresh fire-and-forget
    /// del arranque) y las cuatro entradas medirían un snapshot rancio. La regla —«la intención del usuario
    /// ES evidencia de que el canal debería estar encendido»— es la misma que aplica
    /// `GroupInviteChannelRoutingLogic` al recibir un link backend, y la que ya protegía el Welcome
    /// (`WelcomeGroupsGateView.evaluate`). El `force` vive AQUÍ y no replicado en los cuatro call-sites a
    /// propósito: un solo punto de decisión es lo que hace que añadir una quinta entrada no reabra el
    /// agujero. Lo fija `GroupCreateRoutingWiringTests` por source-scan — la lógica pura puede estar
    /// perfecta y verde mientras nadie la llame donde hace falta.
    ///
    /// **Con `.channelOff` no se escribe NADA** (ni preferencias, ni `SplitGroup`): solo se dice la verdad.
    private func requestCreateGroup() async {
        // Hermeticidad: bajo `-uitest` no se toca red, igual que la puerta del Welcome. Los getters ya
        // devuelven su default (ON bajo `Yala Dev`), así que el XCUITest recorre la rama buena.
        if !SwiftDataConfiguration.isUITesting {
            await RemoteConfigClient.shared.refreshIfDue(force: true)
        }

        switch GroupCreateRoutingLogic.route(
            flagOn: CloudSyncFlags.groupsBackendEnabled,
            hasSession: CloudAuthService.shared.hasSession,
            consentAccepted: GroupsConsentState.isAccepted
        ) {
        case .backend:
            // El anchor de ESTA vista abre el asistente (o, con «Usar formulario», el form); la creación la resuelven
            // `AsistenteGrupoView.crear` y `GroupFormView.saveAsync`.
            navigation.pendingCreateGroupAfterIdentity = false
            newGroupWizard.empezar(moneda: appPreferences.defaultCurrencyCode)
            viewModel.showCreateGroup = true
        case .channelOff:
            // El copy que YA existe para este hecho, el de la puerta del Welcome (`welcome.groups.channelOff*`):
            // estado transitorio, sin culpar al usuario y diciendo que no se guardó nada. Es el mismo
            // precedente por el que esa puerta reusa `welcome.cloud.blocked*`.
            DS.Haptic.error()
            navigation.pendingCreateGroupAfterIdentity = false
            navigation.pendingExpenseAfterNewGroup = false
            showChannelOffAlert = true
        case .needsConsent:
            // Ceder el anchor: ContentView (libre) presenta el consent de inmediato. Sentinel "" ⇒
            // `continueFlow` no-op (no hay PendingJoin para la creación — verificado en el handler).
            // L12-11: pero la cadena SÍ recuerda que se venía a crear, y al terminar vuelve a pedir el formulario.
            navigation.pendingCreateGroupAfterIdentity = true
            RouterEntryGate.shared.submit(.presentGroupsConsent(pendingJoin: ""))
        case .needsSignIn:
            navigation.pendingCreateGroupAfterIdentity = true
            RouterEntryGate.shared.submit(.presentGroupsSignIn(pendingJoin: ""))
        }
    }

    /// CTA del empty state de re-entrada (H-2026-07-18-7): cede el anchor a ContentView (dueño ÚNICO de
    /// `GroupsBackendInviteModifier`) para presentar el sign-in solo-grupos. Sentinel "" ⇒ sin PendingJoin.
    /// El arranque del canal post-sign-in ya está cableado (f1c79424: el closure de éxito de
    /// `GroupsSignInView` dentro de `GroupsBackendInviteModifier` llama `startIfEligible`), así que esta
    /// CTA solo presenta el sign-in y hereda ese arranque gratis.
    private func requestGroupsSignIn() {
        RouterEntryGate.shared.submit(.presentGroupsSignIn(pendingJoin: ""))
    }

    /// C2 · CTA del empty state `.needsConsent`. Cede el anchor igual que sus hermanas y reusa el MISMO
    /// intent que `requestCreateGroup` emite en su rama `.needsConsent` — un segundo productor duplicaría
    /// el dueño de esa cadena. Sentinel "" ⇒ `continueFlow` no-op (no hay PendingJoin aquí).
    private func requestGroupsConsent() {
        RouterEntryGate.shared.submit(.presentGroupsConsent(pendingJoin: ""))
    }

    // MARK: - Acciones

    /// «Nuevo gasto», del flotante: el composer con los grupos donde se puede apuntar.
    private func startNewExpense() {
        let eligibles = viewModel.eligibleGroupsForExpense()
        // Compartido lote 3: sin nadie con quien apuntar, «¿Con quién?» primero (con «Escribir un nombre»).
        if CompartidoEntradaLogic.start(eligibleCount: eligibles.count) == .askWho {
            personFlow.ask(.newExpense)
            return
        }
        if let initial = lastUsedOrFirst(of: eligibles) {
            expenseComposerPayload = ExpenseComposerPayload(groups: eligibles, initialGroup: initial)
        }
    }

    /// Voz, Foto o Yala IA del flotante: con un solo grupo elegible, directo a él; con varios, «¿En qué grupo?» con el último marcado.
    private func startReceiptSplit(_ source: GroupReceiptEntryKind) {
        let eligibles = viewModel.eligibleGroupsForExpense()
        if CompartidoEntradaLogic.start(eligibleCount: eligibles.count) == .askWho {
            personFlow.ask(.receipt(source))
            return
        }
        guard let initial = lastUsedOrFirst(of: eligibles) else { return }
        receiptRequest = GroupReceiptRequest(groups: eligibles, preselected: initial, source: source)
    }

    /// «Nuevo gasto» abre en el último grupo donde se apuntó un gasto; si ya no admite gastos, en el primero
    /// (decisión 39 de 2.3, F3).
    private func lastUsedOrFirst(of eligibles: [SplitGroup]) -> SplitGroup? {
        let id = LastExpenseGroupMark.initialGroupID(
            eligibleIDs: eligibles.map(\.id), lastID: LastExpenseGroupMark.lastGroupID())
        return eligibles.first { $0.id == id }
    }

    // MARK: - FAB

    /// El «+» de Compartido, el mismo de Panel y Registros (`BotonMas`): Gasto, Voz, Foto y Yala IA, sin candados (en
    /// Grupos la IA es gratis con cupo diario). «Nuevo grupo» va en la barra. Sin grupo donde apuntar, cada opción
    /// pregunta «¿Con quién?», como la fila de captura.
    private var newGroupFAB: some View {
        BotonMas(
            titulo: BotonMasText.groupTitle,
            opciones: [
                BotonMasOpcion(id: "groups_fab_new_expense", icono: "square.and.pencil",
                               texto: L10n.Transaction.TransactionType.expense, relleno: .electricIndigo),
                BotonMasOpcion(id: "groups_fab_voice", icono: "waveform", texto: L10n.Panel.fabVoice, relleno: .hotPink),
                BotonMasOpcion(id: "groups_fab_photo", icono: "camera.fill", texto: L10n.Panel.fabImage, relleno: .teal),
                BotonMasOpcion(id: "groups_fab_ai", icono: "sparkles", texto: L10n.Chat.assistantName,
                               relleno: .proGoldOnCard, iconoColor: .black.opacity(0.78), esYalaIA: true)
            ],
            idBoton: "groups_fab_new",
            anclaGuia: "groups_fab_new",
            etiqueta: L10n.Groups.Expense.newExpense
        ) { id in
            switch id {
            case "groups_fab_voice": startReceiptSplit(.voice)
            case "groups_fab_photo": startReceiptSplit(.photo)
            case "groups_fab_ai": startReceiptSplit(.text)
            default: startNewExpense()
            }
        }
    }
}

/// Snapshot inmutable de los grupos elegibles + el inicial, capturado al tocar "Nuevo gasto".
/// Presentar el composer vía `.sheet(item:)` con este payload evita recomputar la lista en el
/// closure del sheet (donde un `loadData()` concurrente podría vaciarla → sheet en blanco).
private struct ExpenseComposerPayload: Identifiable {
    let id = UUID()
    let groups: [SplitGroup]
    let initialGroup: SplitGroup
    /// L13-8 · aviso arriba del gasto («Ahora apunta el gasto») cuando se abre justo después de crear el grupo.
    var notice: String? = nil
    /// El reparto que trae Voz o Foto: Nuevo gasto abre relleno.
    var receiptSplit: GroupExpensePrefillTemplate? = nil
}

/// Card nve0 · los dos avisos que re-deciden el estado vacío: el consentimiento que cambia en disco y la sesión que entra o
/// sale. Aparte del `body` por el presupuesto del type-checker del CI (`swiftui-ds.md`: como mucho tres modificadores por
/// `ViewModifier`, cierres de una línea).
private struct GroupsIdentityRevisionObservers: ViewModifier {
    @Binding var consentRevision: Int
    @Binding var sessionRevision: Int

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(
                for: GroupsConsentState.didChangeNotification)) { _ in consentRevision &+= 1 }
            .onReceive(NotificationCenter.default.publisher(
                for: CloudAuthService.sessionDidChangeNotification)) { _ in sessionRevision &+= 1 }
    }
}

/// YAL-127 · la persona que pidió el recordatorio de un préstamo: se mira al pedirla y cuando la lista de personas cambia.
/// Aparte del `body` por el presupuesto del type-checker del CI.
private struct PendingPersonObserver: ViewModifier {
    let navigation: SceneNavigation
    let people: CompartidoPersonasLogic.Result
    let onChange: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.pendingPersonID, initial: true) { _, _ in onChange() }
            .onChange(of: people) { _, _ in onChange() }
    }
}

/// L12-12 · los dos observadores de la hoja de invitar que pidió el formulario de la bienvenida, aparte del `body` por el
/// presupuesto del type-checker del CI (regla de `swiftui-ds.md`: como mucho tres modificadores por `ViewModifier`).
private struct WelcomeCreatedGroupInviteObserver: ViewModifier {
    let navigation: SceneNavigation
    let onChange: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: navigation.pendingCreatedGroupInviteID, initial: true) { _, _ in onChange() }
            .onChange(of: navigation.isWelcomeGroupFormOpen) { _, _ in onChange() }
    }
}

/// La primera carga de la lista de Grupos, la que entra en el `onAppear` de la pestaña (card hsqm, 2026-11-02).
enum GroupsFirstLoadLogic {
    /// La lista llegó en el mismo `onAppear` que la monta: el indicador de carga no llegó a pintarse, así que no hay nada
    /// que fundir y la lista tiene que salir entera desde el primer fotograma. Una carga que llega después (el arranque
    /// aún no había configurado el contexto, C7) sí se funde.
    static func arrivedWithoutWaiting(hadLoadedBefore: Bool, hasLoadedNow: Bool) -> Bool {
        !hadLoadedBefore && hasLoadedNow
    }
}
