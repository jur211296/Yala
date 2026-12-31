//
//  GroupDetailView.swift
//  Yala
//
//  Vista detalle de un grupo — fullScreenCover "app within app".
//  Navigation chips: Gastos / Saldos / Estadísticas.
//

import SwiftUI
import SwiftData
import UIKit

// MARK: - Detail Tab Enum

enum GroupDetailTab: String, CaseIterable, Identifiable {
    case records
    case balances
    case stats

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .records: return L10n.Groups.Detail.records
        case .balances: return L10n.Groups.Detail.balances
        case .stats: return L10n.Groups.Detail.stats
        }
    }

    var icon: String {
        switch self {
        case .records: return "list.bullet"
        case .balances: return "arrow.left.arrow.right"
        case .stats: return "chart.pie"
        }
    }
}

// MARK: - Group Detail View

struct GroupDetailView: View {

    // MARK: - Salida del rechazado

    /// Quita de ESTE teléfono un grupo del que te rechazaron.
    ///
    /// **Es local a propósito, y no por simplificar** (decisión del owner, 2026-09-03). La salida por
    /// servidor no está disponible: `leave_group` exige `status in ('active','pendingApproval')`, así que
    /// a un `rejected` le responde `yala_member_not_found`. Ampliarla sería una segunda migración de BD
    /// para un recorrido que hoy no ha usado nadie —cero membresías rechazadas en producción— y se
    /// descartó por desproporcionada.
    ///
    /// Efecto conocido y asumido: la fila sigue `rejected` en el servidor, así que si esta persona
    /// reinstala la app, el aviso le llega una vez más y vuelve a descartarlo. Es preferible a la
    /// alternativa de hoy, que es que el grupo se esfume sin decir nada.
    ///
    /// **Antes el botón no hacía nada útil**: abría Ajustes del grupo, donde el botón de salir tampoco
    /// habría funcionado. Sin esto, mostrar el aviso dejaría el grupo PEGADO en la lista para siempre —
    /// un zombi con cartel, peor que la desaparición silenciosa que se venía a arreglar.
    ///
    /// `dismiss()` va primero, siguiendo el molde dismiss-first del `onChange` de abajo: decidir cerrar
    /// antes de tocar el modelo evita recalcular sobre una vista que se está yendo.
    private func discardRejectedGroup() {
        let zoneID = group.cloudKitZoneID
        close()
        Task { await GroupService.shared.performRemovedSelfCleanup(zoneName: zoneID, context: modelContext) }
    }

    // MARK: - Vuelta a primer plano (lote 1 de eficiencia)

    /// Irse pone el freno y apunta la firma; volver solo recarga si algo cambió mientras la app estaba fuera (un guardado,
    /// `dataVersion`, el día, o un recálculo que el freno cortó). Con la pestaña de Grupos oculta no calcula: su
    /// `onAppear` carga al volver a ella. Antes cada vuelta recargaba gastos, repartos y liquidaciones del grupo.
    private func handleScenePhase(_ newPhase: ScenePhase) {
        switch newPhase {
        case .background, .inactive:
            frescura.alIrse(currentFirma())
            viewModel.setBackground(true)
        case .active:
            VueltaAPrimerPlano.alVolver(
                "detalle-grupo",
                paginaVisible: isRootPageShown,
                soltarFreno: { viewModel.setBackground(false) },
                comprobar: {
                    let reload = frescura.alVolverVisible(
                        ahora: currentFirma(),
                        trabajoSinTerminar: viewModel.hasUnfinishedRecalculation,
                        cambiosSinGuardar: modelContext.hasChanges)
                    if reload { viewModel.reloadAndRecalculate() }
                },
                // Su `onAppear` ya carga siempre: no hace falta apuntar nada, solo soltar la firma.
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

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionState.self) private var sessionState
    @Environment(\.yalaTheme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    /// `false` con la pestaña de Grupos detrás de otra: al volver a primer plano no calcula (lote 1 de eficiencia).
    @Environment(\.isRootPageShown) private var isRootPageShown
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var appPreferences

    // MARK: - Input

    let group: SplitGroup

    /// Cómo está montado el detalle. `.pushed`: empujado sobre la lista (iPhone, ventana compacta), inmersivo, sin
    /// barra de pestañas y con su chevron. `.column`: en la columna de detalle de `ListDetailSplit` (ventana ancha),
    /// junto a la lista; la navegación de la app sigue a la vista y no hay «volver» porque no hay adónde.
    enum Presentation { case pushed, column }
    var presentation: Presentation = .pushed
    /// En columna, cerrar el detalle es vaciar la selección de quien lo monta (vuelve «Elige un grupo…»).
    var onCloseColumn: (() -> Void)?

    // MARK: - State

    @State private var viewModel: GroupDetailViewModel
    /// Lo que tenía el mundo al irse la app: volver solo recarga si cambió (`FrescuraAlVolver`, lote 1 de eficiencia).
    @State private var frescura = FrescuraAlVolver()
    /// Las pestañas montadas y la que se ve. Chip y página cambian juntos (`StagedTabPages`, card pjum): la nueva se
    /// monta invisible debajo y, ya montada, la fila y la página cambian en el mismo movimiento.
    @State private var pages = StagedTabSelection<GroupDetailTab>(.records)
    private var selectedTab: GroupDetailTab { pages.shown }
    @State private var showNudgeBanner = false
    @State private var showShareSheet = false
    /// Voz y Foto bajo el saldo (2026-11-14).
    @State private var receiptRequest: GroupReceiptRequest?
    /// El «+» flotante sale cuando el scroll se lleva la fila de «Nuevo gasto» de arriba, como en Panel, Registros,
    /// Presupuestos y Pagos (`revealsFloatingActionWhenScrolledAway`, encargo del 2026-11-16).
    @State private var showFloatingNew = false
    @State private var wasArchivedOnAppear = false

    // MARK: - Init

    init(group: SplitGroup, presentation: Presentation = .pushed, onCloseColumn: (() -> Void)? = nil) {
        self.group = group
        self.presentation = presentation
        self.onCloseColumn = onCloseColumn
        self._viewModel = State(initialValue: GroupDetailViewModel(group: group))
    }

    // MARK: - Body

    /// El grupo se puede leer. Salir de él (y «Transferir y salir») lo borra del todo y sube `dataVersion`, y un borrado
    /// por sync hace lo mismo con el detalle abierto: el `body` se vuelve a evaluar ANTES de que el `onChange` de abajo
    /// lo cierre, y en iOS 27.x leer un modelo borrado aborta (ticket `group-detail-reads-the-group-after-leaving-it`).
    /// Molde de `GroupSettingsView.isGroupReadable`. Con él borrado, el detalle no pinta contenido mientras se va.
    private var isGroupReadable: Bool {
        !group.isDeleted && group.modelContext != nil
    }

    /// El título: con el grupo borrado, el nombre de la última carga (`viewModel.groupName`), sin leerlo.
    private var groupTitle: String {
        isGroupReadable ? group.name : viewModel.groupName
    }

    var body: some View {
        ZStack {
            // Con el grupo ya borrado no se pinta nada encima del fondo mientras la pantalla se cierra: los avisos, las
            // pestañas y el botón de nuevo gasto leen el grupo y sus miembros, que se borraron con él.
            if isGroupReadable {
                groupContent
            }
        }
        .yalaScreenBackground(.panel)
        .navigationChipsInset {
            navigationChipsBar
        }
        .navigationTitle(groupTitle)
        .navigationBarTitleDisplayMode(.large)
        // Empujado (compacta): push nativo con swipe-back desde el borde izquierdo + chevron custom, y tab bar
        // oculto para conservar el look inmersivo que tenía como fullScreenCover. En columna (ventana ancha)
        // nada de eso: la lista sigue al lado y la navegación de la app a la vista.
        .modifier(GroupDetailPushedChrome(isPushed: presentation == .pushed))
        .toolbar {
            if presentation == .pushed {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                    .accessibilityIdentifier("group_detail_back")
                }
            }

            // Miembros y Ajustes leen los miembros del grupo: con él borrado se van con el contenido.
            if isGroupReadable {
                groupToolbarItems
            }
        }
        .sheet(item: $viewModel.activeSheet, onDismiss: {
            // Al cerrarse Ajustes tras salir del grupo, el grupo ya está borrado: se suelta y no se recarga nada.
            guard isGroupReadable else {
                viewModel.releaseDeletedGroup()
                return
            }
            // Reemplazo de sheet: si el detalle pidió editar, sube el editor
            // (conserva el gasto); si no, cierre normal (recarga datos).
            if let expense = viewModel.consumePendingEditFromDetail() {
                viewModel.activeSheet = expense.isOpeningBalance ? .editOpeningBalance(expense) : .editExpense(expense)
            } else if let next = viewModel.consumeAfterSheetDismiss() {
                // L19-4/L19-10/L19-11: «Saldar primero» y «Ver los saldos» desde Ajustes o Miembros.
                viewModel.loadData()
                switch next {
                case .settle(let debt): viewModel.activeSheet = .settlement(debt)
                case .showBalances: selectPage(.balances)
                }
            } else {
                viewModel.loadData()
                // Card 6n1o: un rechazo del servidor que llegó con la hoja delante sale ahora, sin otra hoja detrás.
                OpeningBalanceServerRejectionObserver.present(viewModel, windowID: navigation.id)
            }
        }) { sheet in
            presentedSheet(for: sheet)
        }
        // Voz y Foto bajo el saldo: la hoja del recibo y, con «Usar este reparto», Nuevo gasto relleno (2026-11-14).
        .groupReceiptSplitFlow(
            request: $receiptRequest,
            activeMembers: { _ in viewModel.activeMembers },
            memberCount: { _ in viewModel.activeMembers.count },
            onReady: { _, template in viewModel.activeSheet = .addExpenseFromReceipt(template) },
            onManualEntry: { _ in viewModel.activeSheet = .addExpense }
        )
        .sheet(isPresented: $showShareSheet) {
            if let url = viewModel.shareURL {
                // L12-14 · el enlace viaja con un texto que dice qué es y qué hacer si aún no tiene Yala.
                ActivityView(activityItems: [GroupInviteShareMessage.text(
                    inviterName: UserDefaults.standard.string(forKey: AppPreferences.Keys.userName),
                    defaultName: L10n.Profile.defaultName,
                    groupName: groupTitle,
                    url: url)])
                }
        }
        .alert(viewModel.actionErrorTitle ?? L10n.Common.error, isPresented: $viewModel.showActionError) {
            Button(L10n.Common.ok) {}
        } message: {
            Text(viewModel.actionErrorMessage ?? L10n.Groups.Errors.actionFailed)
        }
        .modifier(OpeningBalanceServerRejectionObserver(viewModel: viewModel))
        .appliesPendingRemoteChanges(sessionState)
        .task { await openSettingsIfRequested() }
        .onAppear {
            wasArchivedOnAppear = group.isArchived
            // Card th4n: abierto desde su aviso, el grupo espera al cambio que avisa antes de enseñarse.
            let fromNotification = consumeNotificationEntry()
            if fromNotification { viewModel.beginNotificationEntry() }
            viewModel.setContext(modelContext)
            // Traer cambios remotos al abrir el grupo: los gastos de otros aún no sincronizados
            // aparecen sin depender del pull (el empty state de records no tiene pull-to-refresh).
            if fromNotification {
                viewModel.startNotificationEntry()
            } else {
                Task { await viewModel.refreshFromCloud(force: false) }
            }
            // Only evaluate if no nudge is already showing (avoid overriding GroupsContainer nudge)
            if NudgeService.shared.currentNudge == nil {
                NudgeService.shared.evaluate()
            }
            if NudgeService.shared.currentNudge != nil {
                // Lo anima la implícita de `showNudgeBanner` (card oxyr).
                showNudgeBanner = true
            }
        }
        .onDisappear {
            showNudgeBanner = false
            viewModel.cancelRecalculation()
        }
        .onChange(of: scenePhase) { _, newPhase in handleScenePhase(newPhase) }
        // Card th4n: el aviso de ESTE grupo con el detalle ya abierto (en segundo plano o delante) no lo vuelve a montar;
        // sin esto se quedaba con lo de antes hasta tirar para refrescar.
        .modifier(GroupNotificationEntryObserver(entry: navigation.groupOpenedFromNotification, onChange: {
            if consumeNotificationEntry() { viewModel.startNotificationEntry() }
        }))
        .onChange(of: sessionState.dataVersion) {
            // Dismiss-first: las condiciones leen el modelo `group` directo (no dependen de la
            // salida de loadData) → decidir cerrar ANTES, sin carrera con el reload debounced,
            // y sin programar un recálculo sobre una vista que se está cerrando.
            // Lógica pura en GroupDetailDismissDecision (testeada sin UI).
            if GroupDetailDismissDecision.shouldDismiss(
                contextIsNil: group.modelContext == nil,
                isDeleted: group.isDeleted,
                isHiddenForAll: group.isHiddenForAll,
                isArchived: group.isArchived,
                wasArchivedOnAppear: wasArchivedOnAppear
            ) {
                // Con el grupo borrado (salir de él, «Transferir y salir», un borrado por sync), el ViewModel lo suelta
                // antes de cerrar: ni la recarga con freno pendiente ni el cierre de la hoja de Ajustes vuelven a leerlo.
                if !isGroupReadable { viewModel.releaseDeletedGroup() }
                close()
                return
            }
            // Sync remoto: debounced para coalescer ráfagas de cambios de CloudKit. Tirones 2.3.1: con la pestaña de
            // Grupos oculta no recarga (cerrar un grupo borrado, arriba, sí); su `onAppear` carga siempre al volver.
            guard PaginaOcultaEspera.decidir(paginaVisible: isRootPageShown) == .calcularAhora else { return }
            viewModel.reloadAndRecalculate()
        }
    }

    /// `true` (y lo consume) si esta ventana acaba de abrir ESTE grupo desde su aviso (card th4n).
    private func consumeNotificationEntry() -> Bool {
        guard let entry = navigation.groupOpenedFromNotification, entry.groupID == group.id else { return false }
        navigation.groupOpenedFromNotification = nil
        return true
    }

    /// Lo que se ve del grupo: avisos, pestañas y el botón de nuevo gasto. Solo con el grupo vivo (`isGroupReadable`).
    @ViewBuilder
    private var groupContent: some View {
        VStack(spacing: 0) {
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
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
            }

            // banner pending/rejected/migrado. Refresh ya cubierto por onChange(dataVersion) abajo.
            // C-10: los tres estados congelados muestran banner. Un grupo congelado JAMÁS queda mudo.
            if group.migrationState == .frozenRejoinable {
                // G6-3: grupo congelado por migración → banner "se movió" + CTA re-join (la RED es el guard
                // service-level; esto es la UX primaria — los botones de escritura se ocultan abajo).
                MigratedGroupBanner(mode: .rejoin, onAction: { handleMigratedRejoin() })
            } else if group.migrationState == .frozenNeedsUpdate {
                // C-10: este build no puede volver a entrar nunca → la salida real es el App Store.
                MigratedGroupBanner(mode: .needsUpdate, onAction: { openAppStoreForRejoin() })
            } else if group.migrationState == .frozenPaused {
                // C-10: kill remoto del canal. Sin CTA: no hay nada que el usuario pueda hacer, y
                // decirle que actualice sería falso (su app está perfecta).
                MigratedGroupBanner(mode: .paused, onAction: nil)
            } else if viewModel.currentUserMember?.isPendingApproval == true {
                PendingApprovalBanner(state: .pending, onLeave: nil)
            } else if viewModel.currentUserMember?.isRejected == true {
                PendingApprovalBanner(state: .rejected, onLeave: { discardRejectedGroup() })
            }

            // UX 2.2 · L19-9 (decisión B de Jürgen, 18-oct): un grupo archivado lo dice dentro. Antes se veía igual que
            // uno activo y nada avisaba de que estaba en Archivados. Desarchivar es de administrador
            // (`GroupService.setArchived`); a un miembro se le dice quién puede.
            if group.isArchived && !group.isMigratedFrozen {
                ArchivedGroupBanner(
                    onUnarchive: viewModel.isCurrentUserAdmin ? { unarchiveFromBanner() } : nil
                )
            }

            // L19-1 · alguien pidió unirse: se ve sin abrir Miembros, y «Revisar» lleva a su tarjeta. Solo para quien
            // puede aceptar, y no en un grupo congelado (ahí aprobar no llega a ningún sitio).
            if let requestTitle = GroupJoinRequestsLogic.bannerTitle(
                pendingNames: viewModel.pendingApprovalMembers.map(\.resolvedDisplayName),
                canReview: viewModel.isCurrentUserAdmin && !group.isMigratedFrozen
            ) {
                GroupJoinRequestsBanner(
                    pendingNames: viewModel.pendingApprovalMembers.map(\.resolvedDisplayName),
                    title: requestTitle,
                    onReview: { viewModel.activeSheet = .members }
                )
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
            }

            // 2.3 · saldos traídos de Splitwise o Tricount que esperan a que su gente se una (dueño o admin).
            ImportarGrupoPendienteBanner(
                group: group,
                activeMembers: viewModel.activeMembers,
                canManage: viewModel.canManageOpeningBalances,
                onApplied: { viewModel.loadData() }
            )

            // Las pestañas se montan con la carga ya intentada (el `onAppear`, antes del primer cuadro): lo que está en el
            // teléfono entra sin esqueleto. El esqueleto queda para quien de verdad espera: el grupo abierto desde su
            // aviso, o sin almacén todavía (YAL-913).
            if viewModel.entradaIntentada {
                tabContent
                    .yalaSkeleton(!viewModel.isReady)
                    // Solo en XCUITest: el esqueleto es una copia redactada de las filas y está en el árbol de
                    // accesibilidad, así que un test no distingue «cargando» de «listo» por las filas (card th4n).
                    .overlay(alignment: .topLeading) {
                        if UITestHooks.isActive, viewModel.isReady {
                            Color.clear.frame(width: 1, height: 1)
                                .accessibilityElement()
                                .accessibilityIdentifier("group_detail_ready")
                        }
                    }
            } else {
                Color.clear
            }
        }
        // El aviso de grupos entra y se funde al cerrarlo. Implícita: el `withAnimation` del aviso no anima dentro
        // de una pestaña (card 8atf).
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: showNudgeBanner)
        // El flotante entra y sale fundiéndose al desplazar. Implícita: el `withAnimation` de quien lo enciende no anima
        // dentro de una pestaña (card 8atf), como la lista de Grupos.
        .animation(reduceMotion ? nil : .easeInOut(duration: DS.Animation.normal), value: showFloatingNew)

        // FAB — new expense (only on records tab). G6-3: oculto en grupos congelados (sin escrituras), y en los
        // archivados (ticket archived-group-still-allows-expenses-and-payments-from-inside). Y solo cuando el scroll se
        // lleva la fila de arriba: con las dos a la vista, «Nuevo gasto» saldría dos veces (encargo del 2026-11-16).
        if selectedTab == .records && viewModel.canRecordNewEntries && !group.isMigratedFrozen && showFloatingNew {
            newExpenseFAB
                .transition(.opacity)
        }
    }

    /// L19-13 · «Abrir sus ajustes» desde el resultado de salir de varios grupos: el detalle llega empujado y abre su
    /// hoja de Ajustes. Espera a que se cierren las hojas de Ajustes de Grupos que lo pidieron: una hoja nueva pedida
    /// mientras otra se desmonta se puede perder.
    private func openSettingsIfRequested() async {
        guard navigation.pendingGroupSettingsZoneID == group.cloudKitZoneID else { return }
        navigation.pendingGroupSettingsZoneID = nil
        do {
            try await Task.sleep(for: .milliseconds(600))
        } catch {
            return
        }
        viewModel.activeSheet = .settings
    }

    /// L19-9 · «Desarchivar» del banner. Mismo servicio y mismo copy de error que la fila de Ajustes del grupo.
    private func unarchiveFromBanner() {
        do {
            try GroupService.shared.setArchived(group, isArchived: false)
            DS.Haptic.success()
            viewModel.loadData()
        } catch {
            viewModel.actionErrorMessage = GroupActionErrorLogic.message(for: error)
            viewModel.showActionError = true
        }
    }

    // MARK: - Sheet Content

    /// La hoja presentada. Con el grupo borrado, solo Ajustes se sigue construyendo (no lee el grupo borrado: card gxa9),
    /// porque es desde donde se sale y sigue presentada mientras se cierra. Las demás leen el grupo, sus miembros o sus
    /// gastos, borrados con él (un borrado por sync puede pillar cualquiera abierta): no pintan nada mientras bajan.
    @ViewBuilder
    private func presentedSheet(for sheet: GroupSheet) -> some View {
        if isGroupReadable || Self.isSettings(sheet) {
            sheetContent(for: sheet)
        }
    }

    private static func isSettings(_ sheet: GroupSheet) -> Bool {
        if case .settings = sheet { return true }
        return false
    }

    @ViewBuilder
    private func sheetContent(for sheet: GroupSheet) -> some View {
        switch sheet {
        case .settings:
            GroupSettingsView(group: group, viewModel: viewModel)

        case .members:
            GroupMembersView(group: group, viewModel: viewModel)

        case .addExpense:
            // Detents `.large` + drag indicator: estabilizan el sheet y evitan
            // que el contenido "respire" con cambios de keyboard / state.
            GroupExpenseFormView(
                group: group,
                members: viewModel.activeMembers,
                memberNameLookup: viewModel.memberNameLookup,
                groupChip: .readOnly,
                onSave: {}
            )
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)

        case .addExpenseFromReceipt(let template):
            GroupExpenseFormView(
                group: group,
                members: viewModel.activeMembers,
                memberNameLookup: viewModel.memberNameLookup,
                groupChip: .readOnly,
                onSave: {},
                receiptSplit: template
            )
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)

        case .expenseDetail(let expense):
            // Fase 1: detalle read-only. El botón Editar sube el editor
            // (vía pendingEdit consumido en el onDismiss del sheet).
            GroupExpenseDetailSheet(
                expense: expense,
                share: viewModel.mySharesByExpense[expense.id],
                allShares: viewModel.sharesForExpense(expense),
                bridgeTransaction: viewModel.txBridgeMap[expense.id.uuidString],
                subcategoryNameLookup: viewModel.subcategoryNameLookup,
                memberNameLookup: viewModel.memberNameLookup,
                currentMemberID: viewModel.currentMemberID,
                onEdit: { viewModel.requestEditFromDetail(expense) }
            )

        case .editExpense(let expense):
            GroupExpenseFormView(
                group: group,
                members: membersForExpenseForm(expense),
                memberNameLookup: viewModel.memberNameLookup,
                groupChip: .readOnly,
                expenseToEdit: expense,
                existingShares: sharesForExpenseSheet(expense),
                onSave: {},
                onDelete: viewModel.canCurrentUserParticipate ? { viewModel.deleteExpense($0) } : nil
            )
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)

        case .openingBalanceDetail(let expense):
            GroupOpeningBalanceDetailSheet(
                expense: expense,
                debtorMemberID: sharesForExpenseSheet(expense).first?.memberID,
                memberNameLookup: viewModel.memberNameLookup,
                canManage: viewModel.canManageOpeningBalances,
                onEdit: { viewModel.requestEditFromDetail(expense) },
                onDelete: { viewModel.removeOpeningBalance(expense) }
            )

        case .editOpeningBalance(let expense):
            GroupOpeningBalanceFormView(
                group: group,
                members: viewModel.activeMembers,
                memberNameLookup: viewModel.memberNameLookup,
                expenseToEdit: expense,
                existingDebtorMemberID: viewModel.sharesForExpense(expense).first?.memberID,
                onSave: {}
            )
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)

        case .newOpeningBalance:
            GroupOpeningBalanceFormView(
                group: group,
                members: viewModel.activeMembers,
                memberNameLookup: viewModel.memberNameLookup,
                onSave: {}
            )
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)

        case .settlement(let debt):
            SettlementFormView(
                group: group,
                debt: debt,
                memberNameLookup: viewModel.memberNameLookup,
                currentUserMemberID: viewModel.currentMemberID,
                onSave: { announceSavedSettlement($0, undoable: $1) }
            )
            .yalaSheetDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Decisión 37 de 2.3 · C3: el aviso al saldar

    /// Al guardar un pago: qué pasó y cómo queda la pareja, con «Deshacer» mientras dura el aviso. El aviso vive en su
    /// propia ventana (`DraftDiscardUndoNotice`): la hoja de «Saldar» se está cerrando cuando llega.
    /// `undoable == false` tras «Sí, registrar» en tus cuentas: lo que aprobaste en esa hoja ya es un movimiento de tu
    /// cuenta sin enlace al pago, y «Deshacer» solo borraría el pago (review adversarial del 2026-11-12).
    private func announceSavedSettlement(_ settlement: SplitSettlement, undoable: Bool) {
        viewModel.loadData()
        let me = viewModel.currentMemberID
        let converted = viewModel.debtsWereConverted
        // Espacio duro dentro de cada importe: el aviso es estrecho y partía «S/» de «30.00» en dos líneas.
        let keepTogether = { (text: String) in text.replacingOccurrences(of: " ", with: "\u{00A0}") }
        let message = SettlementSaldar23Logic.savedNotice(
            fromMemberID: settlement.fromMemberID,
            toMemberID: settlement.toMemberID,
            currentUserMemberID: me,
            isConfirmed: settlement.isConfirmed,
            amount: keepTogether(appPreferences.currency(settlement.amount, currencyCode: settlement.currencyCode)),
            remainder: SettlementSaldar23Logic.pairRemainder(
                debts: viewModel.debts, fromMemberID: settlement.fromMemberID, toMemberID: settlement.toMemberID),
            name: { id in id == me ? L10n.UXL13.you : viewModel.memberName(for: id) },
            format: { debts in
                debts.map {
                    keepTogether(appPreferences.currency($0.amount, currencyCode: $0.currencyCode, isEstimate: converted))
                }
                .joined(separator: " + ")
            }
        )
        let model = viewModel
        let undo: (@MainActor () -> Void)?
        if undoable {
            undo = { model.undoSettlement(settlement) }
        } else {
            undo = nil
        }
        DraftDiscardUndoNotice.show(
            message: message,
            systemImage: "checkmark.circle",
            undoTitle: L10n.UXL19.undo,
            noticeIdentifier: "settlement_saved_notice",
            undoIdentifier: "settlement_saved_undo",
            onUndo: undo
        )
    }

    /// YAL-892 (GRU-30): apunta los pagos de quienes te deben y lo dice, con «Deshacer» para todos a la vez.
    private func markAllPaid(_ debts: [Debt]) {
        let model = viewModel
        guard let saved = model.marcarTodoComoPagado(debts) else { return }
        DraftDiscardUndoNotice.show(
            message: L10n.SaldosDeGrupo.todoPagado,
            systemImage: "checkmark.circle",
            undoTitle: L10n.UXL19.undo,
            noticeIdentifier: "group_mark_all_notice",
            undoIdentifier: "group_mark_all_undo",
            onUndo: { model.deshacerMarcarTodo(saved) }
        )
    }

    // MARK: - Members Button

    /// Miembros y Ajustes del grupo, en la barra. Fuera del `body` para pintarlos solo con el grupo vivo (`isGroupReadable`).
    @ToolbarContentBuilder
    private var groupToolbarItems: some ToolbarContent {
        ToolbarSpacer(.fixed, placement: .topBarTrailing)

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                viewModel.activeSheet = .members
            } label: {
                ZStack(alignment: .topTrailing) {
                    HStack(spacing: DS.Spacing.xxs) {
                        Image(systemName: "person.2.fill")
                        Text("\(viewModel.activeMembers.count)")
                            .font(DS.Typography.subheadline)
                    }
                    .fontWeight(.medium)
                    .foregroundStyle(Color.primary)

                    // Badge de solicitudes pendientes — movido del engranaje: las solicitudes
                    // son de personas y se aprueban/rechazan en la sheet de Miembros.
                    if viewModel.isCurrentUserAdmin && !viewModel.pendingApprovalMembers.isEmpty {
                        Circle()
                            .fill(DS.Semantic.errorForeground)
                            .frame(width: 8, height: 8)
                            .offset(x: DS.Spacing.xxs, y: -DS.Spacing.xxs)
                    }
                }
            }
            .accessibilityLabel(membersButtonA11yLabel)
            .accessibilityIdentifier("group_members_button")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                viewModel.activeSheet = .settings
            } label: {
                Image(systemName: "gearshape")
                    .fontWeight(.medium)
                    .foregroundStyle(Color.primary)
            }
            .accessibilityLabel(L10n.Groups.Settings.title)
            // Sin identifier, la única forma de alcanzar Ajustes del grupo desde un XCUITest era
            // el label localizado, que está prohibido — así que ningún test llegaba a esa
            // pantalla. Lo añade el resumen compartible porque es lo que necesita para probar su
            // punto de entrada; el botón no cambia en nada más.
            .accessibilityIdentifier("group_settings_button")
            .buttonBorderShape(.circle)
        }
    }


    private var membersButtonA11yLabel: String {
        let base = L10n.Groups.Detail.memberCount(viewModel.activeMembers.count)
        if viewModel.isCurrentUserAdmin && !viewModel.pendingApprovalMembers.isEmpty {
            return "\(base), \(L10n.Groups.Member.pendingRequestsCount(viewModel.pendingApprovalMembers.count))"
        }
        return base
    }

    // MARK: - Navigation Chips Bar

    private var navigationChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.Spacing.sm) {
                ForEach(GroupDetailTab.allCases) { tab in
                    navigationChipButton(for: tab)
                }
            }
            .scrollTargetLayout()
        }
        .fadesTowardVerticalBar()
        .contentMargins(.horizontal, DS.Spacing.lg)
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
        // La cápsula cambia de ancho con la página, en el mismo movimiento. Implícita: un `withAnimation` no anima
        // dentro de una pestaña.
        .animation(reduceMotion ? nil : StagedTabSelection<GroupDetailTab>.animation, value: selectedTab)
    }

    private func navigationChipButton(for tab: GroupDetailTab) -> some View {
        // Icono en las tres y nombre solo en la elegida, como las pestañas de Estadísticas (UX 2.2 · L12-1, decisión
        // B de Jürgen del 2026-10-18: la solución de L11-1). Con los tres nombres «Estadísticas» salía cortada contra
        // el borde de un iPhone 17 Pro.
        // Chip y página cambian juntos (card pjum): la pestaña nueva se monta invisible debajo y, ya montada, la fila
        // y la página se animan a la vez. Antes (card yc6k) la fila se animaba primero y la página llegaba de golpe
        // después; animarlas a la vez sin montar antes dejaba el chip saltando de ancho en un fotograma.
        NavigationChipButton(
            title: tab.displayName, icon: tab.icon, isSelected: selectedTab == tab, animatesSwitch: true
        ) {
            selectPage(tab)
        }
        .accessibilityIdentifier("group_detail_tab_\(tab.rawValue)")
    }

    // MARK: - Tab Content

    /// Cambia de pestaña desde la fila o desde fuera de ella (tocar el saldo, «Ver los saldos»).
    private func selectPage(_ tab: GroupDetailTab) {
        // La página de gastos vuelve montada de nuevo y arriba: con el flotante encendido de antes se vería un instante
        // junto a la fila de «Nuevo gasto».
        if tab != selectedTab { showFloatingNew = false }
        StagedTabSelection.select(tab, in: $pages, reduceMotion: reduceMotion)
    }

    private var tabContent: some View {
        StagedTabPages(selection: $pages) { tab in
            page(for: tab)
        }
    }

    @ViewBuilder
    private func page(for tab: GroupDetailTab) -> some View {
        switch tab {
        case .records:
            GroupRecordsView(
                expenses: viewModel.expenses,
                shares: viewModel.shares,
                memberNameLookup: viewModel.memberNameLookup,
                currencyCode: group.currencyCode,
                txBridgeMap: viewModel.txBridgeMap,
                subcategoryNameLookup: viewModel.subcategoryNameLookup,
                mySharesByExpense: viewModel.mySharesByExpense,
                currentMemberID: viewModel.currentMemberID,
                settlements: viewModel.settlements,
                onTapExpense: viewModel.canCurrentUserParticipate ? { expense in
                    viewModel.activeSheet = expense.isOpeningBalance ? .openingBalanceDetail(expense) : .expenseDetail(expense)
                } : nil,
                onEditExpense: viewModel.canCurrentUserParticipate ? { viewModel.activeSheet = .editExpense($0) } : nil,
                onDeleteExpense: viewModel.canCurrentUserParticipate ? { viewModel.deleteExpense($0) } : nil,
                onInvite: group.isOwner && viewModel.isCurrentUserAdmin ? {
                    guard !viewModel.isCreatingShare else { return }
                    Task {
                        await viewModel.createShareLink()
                        if viewModel.shareURL != nil {
                            showShareSheet = true
                        }
                    }
                } : nil,
                onNewExpense: canAddHere ? { viewModel.activeSheet = .addExpense } : nil,
                onReceipt: canAddHere ? { source in
                    receiptRequest = GroupReceiptRequest(groups: [group], preselected: group, source: source)
                } : nil,
                headerBalance: viewModel.headerBalance,
                debtsWereConverted: viewModel.debtsWereConverted,
                headerDebts: viewModel.debts,
                onTapBalance: { selectPage(.balances) },
                onRefresh: { await viewModel.refreshFromCloud(force: true) },
                budgetProgress: viewModel.budgetProgress,
                budgetColorHex: group.colorHex,
                showsFloatingNew: $showFloatingNew,
                offersSearch: true,
                hablaMascota: true
            )

        case .balances:
            GroupBalancesView(
                balances: viewModel.balances,
                debts: viewModel.debts,
                pairDebts: viewModel.pairDebts,
                pairDebtsWereConverted: viewModel.pairDebtsWereConverted,
                simplifyDebts: group.simplifyDebts,
                settlements: viewModel.settlements,
                memberNameLookup: viewModel.memberNameLookup,
                currentUserMemberID: viewModel.currentUserMember?.id.uuidString,
                activeMemberIDs: Set(viewModel.activeMembers.map { $0.id.uuidString }),
                groupColorHex: group.colorHex,
                balancesWereConverted: viewModel.balancesWereConverted,
                debtsWereConverted: viewModel.debtsWereConverted,
                onSettleDebt: viewModel.canRecordNewEntries ? { viewModel.activeSheet = .settlement($0) } : nil,
                onConfirmSettlement: viewModel.canCurrentUserParticipate ? { viewModel.confirmSettlement($0) } : nil,
                onRejectSettlement: viewModel.canCurrentUserParticipate ? { viewModel.rejectSettlement($0) } : nil,
                onDeleteSettlement: viewModel.canCurrentUserParticipate ? { viewModel.deleteConfirmedSettlement($0) } : nil,
                // El dueño o un admin gestiona los saldos iniciales (card yd2w; el servicio decide igual).
                onAddOpeningBalance: viewModel.canManageOpeningBalances
                    ? { viewModel.activeSheet = .newOpeningBalance } : nil,
                hasExpenses: !viewModel.expenses.isEmpty,
                hasSettlements: !viewModel.settlements.isEmpty,
                // Mascota Yala IA, punto 22: «Cuentas claras» una vez por saldo, con el nombre del grupo.
                cuentasClarasGrupo: .init(id: group.cloudKitZoneID, nombre: group.name),
                groupName: group.name,
                onMarkAllPaid: viewModel.canRecordNewEntries ? { markAllPaid($0) } : nil
            )

        case .stats:
            GroupStatsView(
                expenses: viewModel.expenses,
                shares: viewModel.shares,
                members: viewModel.members,
                settlements: viewModel.settlements,
                currentUserMemberID: viewModel.currentUserMember?.id.uuidString,
                currencyCode: group.currencyCode,
                hablaMascota: true
            )
        }
    }

    /// Cierra el detalle: en pila, el `dismiss()` de siempre (pop); en columna, vaciar la selección de la lista, que
    /// deja la columna en «Elige un grupo…» sin depender de cómo interpreta el split un `dismiss`.
    private func close() {
        if presentation == .column, let onCloseColumn {
            onCloseColumn()
        } else {
            dismiss()
        }
    }

    // MARK: - Nudge CTA Routing

    private func handleNudgeAction(_ nudge: NudgeType) {
        switch nudge.actionType {
        case .activateFullMode:
            RouterEntryGate.shared.submit(.presentFullModeActivation)
        case .openPanel:
            close()
        case .openGroupDetail, .dismiss:
            break
        }
    }

    /// C-10: salida del estado `.frozenNeedsUpdate`. Es la ÚNICA acción que un build incapaz puede
    /// ofrecer con honestidad; sin ella el usuario quedaba mirando un grupo congelado sin nada que hacer.
    private func openAppStoreForRejoin() {
        guard let url = AppUpdateService.shared.appStoreURL else { return }
        UIApplication.shared.open(url)
    }

    /// G6-3 (C4, CTA re-join desde el detalle): dispara el flujo de re-entrada por el seam de G6-2 (token del
    /// marcador). Token nil → alert genérico vía el viewModel.
    ///
    /// C-10: el guard de capacidad va PRIMERO, como red. La UI ya no ofrece este CTA salvo en
    /// `.frozenRejoinable`, pero esta era la cadena que, con el canal apagado, escribía `groupsBetaUnlocked`
    /// de forma permanente y dejaba un join intent huérfano caducando a los 7 días.
    private func handleMigratedRejoin() {
        guard GroupBackendCapability.current == .canRejoin else { return }
        guard let token = group.backendReInviteToken, !token.isEmpty else {
            DS.Haptic.error()
            viewModel.actionErrorMessage = L10n.Groups.Errors.actionFailed
            viewModel.showActionError = true
            return
        }
        let groupID = group.cloudKitZoneID
        Task { @MainActor in
            await GroupBackendInviteEntryHandler.handle(groupID: groupID, token: token, source: .userAction)
        }
    }

    /// Quien puede apuntar gastos aquí, en un grupo ni congelado ni archivado: la misma condición que el + flotante. Desde
    /// el 2026-11-16 la fila de arriba es la que se ve primero (el + solo sale al desplazar), y con
    /// `canCurrentUserParticipate` a secas ofrecía «Nuevo gasto», Voz, Foto y Yala IA en un grupo archivado.
    private var canAddHere: Bool {
        viewModel.canRecordNewEntries && !group.isMigratedFrozen
    }

    // MARK: - FAB

    private var newExpenseFAB: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                CircularPlusFAB(
                    tint: theme.accent,
                    accessibilityLabel: L10n.Groups.Expense.newExpense,
                    accessibilityIdentifier: "group_detail_fab_new_expense"
                ) {
                    viewModel.activeSheet = .addExpense
                }
                .dsFloatingShadow()
            }
            .padding(.trailing, DS.Spacing.xl)
            .padding(.bottom, DS.Spacing.xxl)
        }
    }

    /// Los repartos del gasto de una hoja que lo borra: con él ya borrado, ninguno (se fueron con él). La hoja se vuelve a
    /// construir mientras se cierra, y leer `expense.id` de un modelo borrado puede abortar en iOS 27.x (card gxa9).
    private func sharesForExpenseSheet(_ expense: SplitExpense) -> [SplitShare] {
        guard !expense.isDeleted, expense.modelContext != nil else { return [] }
        return viewModel.sharesForExpense(expense)
    }

    private func membersForExpenseForm(_ expense: SplitExpense) -> [SplitMember] {
        // Con el gasto ya borrado (la hoja de edición se está cerrando tras «Eliminar»), los activos: leerlo aborta en
        // iOS 27.x (card 1w89).
        guard !expense.isDeleted, expense.modelContext != nil else { return viewModel.activeMembers }
        let referencedMemberIDs = Set([expense.paidByMemberID] + sharesForExpenseSheet(expense).map(\.memberID))
        return viewModel.members.filter { member in
            member.isActive || referencedMemberIDs.contains(member.id.uuidString)
        }
    }
}

// MARK: - A3: Pending Approval Banner

/// G6-3: banner del grupo CONGELADO por migración a backend.
///
/// C-10: habla por los TRES estados congelados, porque el detalle ahora es alcanzable en todos. La regla
/// que gobierna el diseño: **nunca un botón que este build no pueda cumplir**. En `.paused` no hay CTA a
/// propósito — ofrecer uno sería mentir dos veces (ni vuelve a entrar, ni actualizar arregla nada).
private struct MigratedGroupBanner: View {
    enum Mode {
        /// Este build puede volver a entrar → CTA "Volver a entrar" (comportamiento de G6-3, intacto).
        case rejoin
        /// C-10: build incapaz (canal no compilado / backend sin configurar) → CTA al App Store.
        case needsUpdate
        /// C-10: canal en pausa por kill remoto → sin CTA, solo explicación.
        case paused
    }

    var mode: Mode = .rejoin
    /// `nil` en `.paused` — el único modo sin acción posible.
    var onAction: (() -> Void)?

    private var iconName: String {
        mode == .needsUpdate ? "arrow.down.circle" : "icloud.and.arrow.up"
    }

    private var bodyText: String {
        switch mode {
        case .rejoin:      return L10n.Groups.Migrated.bannerBody
        case .needsUpdate: return L10n.Groups.Migrated.updateBody
        case .paused:      return L10n.Groups.Migrated.pausedBody
        }
    }

    private var ctaTitle: String? {
        switch mode {
        case .rejoin:      return L10n.Groups.Migrated.rejoinCTA
        case .needsUpdate: return L10n.AppUpdate.updateButton
        case .paused:      return nil
        }
    }

    /// En `.needsUpdate` el botón depende de que el lookup del App Store haya poblado la URL. Si no la
    /// hay, se deshabilita en vez de fallar en silencio — el valor del banner es el TEXTO, que ya explica
    /// qué pasa aunque no haya red.
    private var isActionEnabled: Bool {
        guard mode == .needsUpdate else { return true }
        return AppUpdateService.shared.appStoreURL != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                Image(systemName: iconName)
                    .font(DS.Typography.title2)
                    .foregroundStyle(DS.Semantic.warningForeground)
                    .accessibilityHidden(true)

                if mode == .rejoin {
                    // UX 2.2 · L19-19 (decisión de Jürgen, 2026-10-18): una frase, no tres. «Se movió a la nube de
                    // Yala», «vuelve a entrar» y «lo que ves es la copia de cuando se movió» decían lo mismo en tres
                    // líneas que nadie leía; la copia vieja ya la cuenta «para verlo al día».
                    Text(L10n.UXCS.migratedRejoinSentence)
                        .font(DS.Typography.subheadlineEmphasized)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        Text(L10n.Groups.Migrated.bannerTitle)
                            .font(DS.Typography.subheadlineEmphasized)
                        Text(bodyText)
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                        // C-10: honestidad sobre datos stale. Lo que se ve es la foto de CloudKit del instante
                        // del freeze; la verdad ya vive en el backend y se separa cada día.
                        Text(L10n.Groups.Migrated.readOnlyNote)
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 0)
            }

            // L19-19: el botón tenía forma de texto naranja y no se veía que se podía tocar. Ahora es el botón relleno
            // de la app, debajo de la frase. Es el mismo componente para las dos salidas («Volver a entrar» y
            // «Actualizar»): las dos tenían el mismo defecto.
            if let ctaTitle, let onAction {
                YalaPrimaryButton(ctaTitle, isDisabled: !isActionEnabled, action: onAction)
                    .accessibilityIdentifier("group_migrated_cta")
            }
        }
        .padding(DS.Spacing.md)
        .background(DS.Semantic.warningBackground, in: RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.sm)
        .task {
            // Molde de `ForceUpdateView`: si el lookup nunca corrió, dispararlo para que el botón
            // "Actualizar" funcione. Idempotente (cache de 24 h).
            guard mode == .needsUpdate, AppUpdateService.shared.appStoreURL == nil else { return }
            await AppUpdateService.shared.checkForUpdate()
        }
    }
}

/// L19-9 · «Grupo archivado · Desarchivar».
private struct ArchivedGroupBanner: View {
    /// `nil` para quien no administra: no puede desarchivar, y el banner lo dice en vez de enseñar un botón que fallaría.
    var onUnarchive: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: DS.Spacing.sm) {
            Image(systemName: "archivebox.fill")
                .font(DS.Typography.title3)
                .foregroundStyle(.thAccentText)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(L10n.UXL19.archivedBannerTitle)
                    .font(DS.Typography.subheadlineEmphasized)
                if onUnarchive == nil {
                    Text(L10n.UXL19.archivedBannerMemberHint)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: DS.Spacing.sm)

            if let onUnarchive {
                Button(L10n.UXL19.unarchive, action: onUnarchive)
                    .font(DS.Typography.label.weight(.semibold))
                    .foregroundStyle(.thAccentText)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("group_archived_unarchive")
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.sm)
        .background(.thAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.md))
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.sm)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("group_archived_banner")
    }
}

private struct PendingApprovalBanner: View {
    enum BannerState { case pending, rejected }
    let state: BannerState
    var onLeave: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            Image(systemName: state == .pending ? "clock.arrow.circlepath" : "xmark.circle.fill")
                .font(DS.Typography.title2)
                .foregroundStyle(state == .pending ? DS.Semantic.warningForeground : DS.Semantic.errorForeground)

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(state == .pending ? L10n.Groups.Invite.waitingApprovalBanner : L10n.Groups.Invite.rejectedTitle)
                    .font(DS.Typography.subheadlineEmphasized)
                if state == .rejected {
                    Text(L10n.Groups.Invite.rejectedBody)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if state == .rejected, let onLeave {
                Button(L10n.Groups.Settings.leaveGroup, action: onLeave)
                    .font(DS.Typography.label)
                    .foregroundStyle(DS.Semantic.errorForeground)
                    // Solo existe en el aviso de rechazo: su presencia es la prueba de que salió (perfil `grupos-rechazado`).
                    .accessibilityIdentifier("group_rejected_leave")
            }
        }
        .padding(DS.Spacing.md)
        .background(
            (state == .pending ? DS.Semantic.warningBackground : DS.Semantic.errorBackground),
            in: RoundedRectangle(cornerRadius: DS.Radius.md)
        )
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.sm)
    }
}

/// El envoltorio del detalle EMPUJADO (compacta): swipe-back y tab bar oculta. En columna no se aplica: ocultar la
/// barra de pestañas escondería la navegación de la app al lado de la lista, y `navigationBarBackButtonHidden` de
/// `swipeBack` se llevaría el botón del sistema que vuelve a sacar la lista superpuesta (iPad mini en vertical).
/// Sin `if` de vistas: al redimensionar el detalle pasa de un modo a otro y no debe cambiar de identidad.
private struct GroupDetailPushedChrome: ViewModifier {
    let isPushed: Bool

    func body(content: Content) -> some View {
        content
            .swipeBack(isEnabled: isPushed)
            .toolbar(isPushed ? .hidden : .automatic, for: .tabBar)
    }
}

/// Card th4n: el aviso de ESTE grupo con el detalle ya abierto. Aparte del `body` para no alargar su cadena de
/// modificadores (el compilador del CI se rinde antes; regla de `swiftui-ds.md`).
private struct GroupNotificationEntryObserver: ViewModifier {
    let entry: GroupNotificationEntry?
    let onChange: () -> Void

    func body(content: Content) -> some View {
        content.onChange(of: entry) { onChange() }
    }
}
