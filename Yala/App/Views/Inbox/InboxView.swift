//
//  InboxView.swift
//  Yala
//
//  Bandeja de entrada para borradores de transacciones.
//  Fase 8: Registro Inteligente
//

import SwiftData
import SwiftUI

// MARK: - InboxView

struct InboxView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(DraftService.self) private var draftService
    @Environment(SessionState.self) private var sessionState
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation

    /// Callback for navigating to Records tab (bulk approve success)
    var onNavigateToRecords: (() -> Void)?

    @State private var viewModel = InboxViewModel()
    @State private var selectedFilter: InboxFilter = .pending
    /// El aviso para aceptar el permiso de IA (opción A del 4-dic-2026). Se mide al abrir la Bandeja; el aviso lo apaga al
    /// cerrarlo o al aceptar el permiso.
    @State private var showsAIConsentNotice = false
    /// «Conecta tu IA» desde la Bandeja vacía: la página de Ajustes › Tu IA, en una hoja.
    @State private var showsConectaTuIA = false
    /// Bandeja › Avisos (2.4): lo que Yala avisó, suene o no.
    @State private var avisos24 = Avisos24BandejaModelo()
    /// El texto que explica la Bandeja sale las tres primeras aperturas (encabezado B, card YAL-457); se decide una vez
    /// por apertura, al aparecer, y después vive detrás del (i) del título.
    @State private var muestraTextoExplicativo = false
    @State private var textoExplicativoDecidido = false
    /// Las fichas de la Bandeja vacía ya cayeron en esta visita (card YAL-725).
    @State private var fichasYaCayeron = false
    /// El toque de una notificación de algo de la Bandeja deja su fila a la vista y resaltada (YAL-364).
    @State private var filaALaVista = BandejaFilaALaVista()
    /// El movimiento del banco que se estaba buscando a la vista acaba de llegar: la Gota lo dice un momento (YAL-727).
    /// `seVioBuscarAviso` es el aviso cuya búsqueda se enseñó: si el que aparece es otro, no hay nada que celebrar.
    @State private var seVioBuscarAviso: String?
    @State private var avisoLlego = false
    @State private var selectedDraft: InboxDraft?
    /// El gasto de grupo en el que se tocó «Separar»: se separa al cerrarse su formulario (YAL-705).
    @State private var groupDraftToSeparate: InboxDraft?
    @State private var selectedTransaction: TransactionItem?

    // Selection mode
    @State private var isSelectionMode = false
    @State private var selectedDraftIDs: Set<PersistentIdentifier> = []
    @State private var showBulkActions = false

    // La pantalla de éxito de guardar deslizando. Un solo valor con los datos y el registro: con un flag
    // `isPresented:` y los datos en otro `@State`, la hoja salía vacía a ratos (ticket
    // `inbox-swipe-save-success-sheet-shows-blank`, regla de `swiftui-ds.md`).
    @State private var swipeSuccess: InboxSwipeSuccess?

    // Pending next draft (for "Approve Next" flow)
    @State private var pendingNextDraftID: PersistentIdentifier?

    // Auto-dismiss when last draft approved via edit sheet
    @State private var shouldDismissAfterApproval = false

    // Archived account alert
    @State private var showArchivedAccountAlert = false

    // «Guardar los N listos» (UX 2.2 · L4-7): confirmación y pantalla final.
    @State private var showSaveReadyConfirmation = false
    @State private var showSaveReadySuccess = false
    @State private var saveReadyCount = 0
    @State private var saveReadySummary = InboxBulkApproveSummaryLogic.Summary(total: nil, currencyCode: nil, accountName: nil)
    @State private var saveReadyLeftover: String?
    /// Lo que el lote dejó en la Bandeja por posible duplicado (lote 03 de las necesarias 2.3).
    @State private var saveReadyDuplicatesLine: String?
    /// Deslizar para guardar un borrador que se parece a un registro que ya existe: pregunta, como el borrador abierto.
    @State private var swipeDuplicateDraft: InboxDraft?
    /// El aviso ya con el gemelo nombrado: se lee al detectarlo, porque el registro puede borrarse con el aviso abierto.
    @State private var swipeDuplicateMessage = ""
    @State private var showSwipeDuplicateAlert = false

    // Group conversion flow (draft personal de gasto → SplitExpense de grupo). Approach A: el
    // edit sheet cierra y notifica; InboxView rutea. Un solo sheet activo a la vez (delays).
    @State private var pendingConversion: PendingConversion?
    /// UX 2.2 · L13-11: el grupo al que se acaba de mover un borrador; al volver a la Bandeja se avisa con «Ver».
    @State private var convertedToGroup: SplitGroup?
    @State private var conversionPicker: ConversionPickerData?
    @State private var conversionContext: ConversionContext?

    private var filteredDrafts: [InboxDraft] {
        viewModel.filteredDrafts(for: selectedFilter)
    }


    // MARK: - Group Scheduled Expense (F4)

    /// Carga el contexto (grupo + miembros + plantilla) para abrir el form de grupo prellenado
    /// desde un draft `.groupScheduledExpense`. Retorna nil si el grupo o el pago no están
    /// disponibles (borrados o sync pendiente) → el caller degrada al editor de draft personal.
    private func loadGroupScheduledContext(for draft: InboxDraft) -> (group: SplitGroup, members: [SplitMember], lookup: [String: String], template: GroupExpensePrefillTemplate)? {
        guard let zone = draft.splitGroupZoneID,
              let paymentIDString = draft.sourceScheduledPaymentID,
              let paymentUUID = UUID(uuidString: paymentIDString) else { return nil }

        let group: SplitGroup
        do {
            var d = FetchDescriptor<SplitGroup>(predicate: #Predicate { $0.cloudKitZoneID == zone })
            d.fetchLimit = 1
            guard let found = try modelContext.fetch(d).first else { return nil }
            group = found
        } catch {
            #if DEBUG
            print("InboxView: error fetching group for scheduled expense: \(error)")
            #endif
            return nil
        }

        let payment: ScheduledPayment
        do {
            var d = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == paymentUUID })
            d.fetchLimit = 1
            guard let found = try modelContext.fetch(d).first else { return nil }
            payment = found
        } catch {
            #if DEBUG
            print("InboxView: error fetching payment for scheduled expense: \(error)")
            #endif
            return nil
        }

        let members: [SplitMember]
        do {
            members = try GroupService.shared.fetchMembers(for: group, context: modelContext)
        } catch {
            #if DEBUG
            print("InboxView: error fetching members for scheduled expense: \(error)")
            #endif
            return nil
        }
        guard !members.isEmpty else { return nil }
        let lookup = Dictionary(members.map { ($0.id.uuidString, $0.resolvedDisplayName) }, uniquingKeysWith: { first, _ in first })

        // `effectiveDate` y no `date`: éste es opcional y su fallback (`createdAt`) es el que el resto
        // del Inbox ya usa para mostrar y ordenar. Por qué la del draft y no la del pago: en la lógica.
        // Si absorbió el cargo del banco, el total es el real y no el planificado (YAL-705).
        var realTotal: Double?
        if case .record(let record) = InboxJoinRecord.read(draft.joinRecordRaw) { realTotal = record.groupRealTotal }
        let template = GroupScheduledExpenseTemplateLogic.buildTemplate(
            payment: payment, draftDate: draft.effectiveDate, realTotal: realTotal, fallbackAccount: draft.account
        )
        return (group, members, lookup, template)
    }

    /// «Separar» desde el formulario de un gasto de grupo (YAL-705), ya cerrada la hoja: separar puede borrar el borrador
    /// que la hoja está leyendo.
    private func separateGroupDraftIfAsked() {
        guard let draft = groupDraftToSeparate else { return }
        groupDraftToSeparate = nil
        guard draft.isReadableInInbox else { return }
        let paymentID = draft.sourceScheduledPaymentID.flatMap(UUID.init(uuidString:))
        guard let separated = InboxArrivalJoin.separate(draft, context: modelContext) else {
            DS.Haptic.error()
            return
        }
        InboxSameExpenseDistinct.markDistinct([draft] + separated, viewModel.distinctDefaults)
        if let paymentID { InboxPlannedDistinct.markDistinct(separated, paymentID: paymentID, viewModel.distinctDefaults) }
        DS.Haptic.success()
        sessionState.incrementDataVersion()
    }

    private func finalizeGroupScheduledExpense(draft: InboxDraft, expenseID: String) {
        // Poda la fila del Inbox ANTES de que el service borre el @Model (crash iOS 27, misma
        // clase que la conversión; ver InboxRowPruneCoordinator). El service solo borra ESTE
        // draft (sin hermanos) y aún lo lee (date/sourceScheduledPaymentID) antes del delete, así
        // que podar el array ahora es seguro. Se poda aquí — no vía el coordinador en el service —
        // porque este finalizer tiene el VM a mano y el service vive fuera del subsistema Inbox.
        viewModel.removeDraft(draft)
        ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved(
            draft: draft, expenseID: expenseID, context: modelContext
        )
        shouldDismissAfterApproval = true
    }

    // MARK: - Convert Draft to Group Expense

    private struct PendingConversion {
        let draft: InboxDraft
        let groups: [SplitGroup]
    }
    private struct ConversionPickerData: Identifiable {
        let id = UUID()
        let draft: InboxDraft
        let groups: [SplitGroup]
        let memberCounts: [UUID: Int]
    }
    private struct ConversionContext: Identifiable {
        let id = UUID()
        let draft: InboxDraft
        let group: SplitGroup
        let members: [SplitMember]
        let lookup: [String: String]
        let template: GroupExpensePrefillTemplate
    }

    /// Arranca el flujo tras cerrarse el edit sheet: 1 grupo → form directo; >1 → picker.
    /// Delay para no apilar sobre la transición de cierre del edit sheet (patrón existente).
    private func startConversionFlow(_ pending: PendingConversion) {
        Task {
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
            if pending.groups.count == 1 {
                conversionContext = buildConversionContext(draft: pending.draft, group: pending.groups[0])
            } else {
                var counts: [UUID: Int] = [:]
                for group in pending.groups {
                    do {
                        counts[group.id] = try GroupService.shared.fetchMembers(for: group, context: modelContext)
                            .filter(\.isActive).count
                    } catch {
                        #if DEBUG
                        print("InboxView: error counting members for conversion picker: \(error)")
                        #endif
                        counts[group.id] = 0
                    }
                }
                conversionPicker = ConversionPickerData(draft: pending.draft, groups: pending.groups, memberCounts: counts)
            }
        }
    }

    /// Construye el contexto (miembros + lookup + plantilla) para abrir el form de grupo
    /// prellenado desde un draft personal (`DraftGroupConversion.context`, el mismo que usan imagen y voz). nil si el
    /// grupo no tiene miembros activos.
    private func buildConversionContext(draft: InboxDraft, group: SplitGroup) -> ConversionContext? {
        guard let ctx = DraftGroupConversion.context(draft: draft, group: group, modelContext: modelContext) else {
            return nil
        }
        return ConversionContext(
            draft: ctx.draft, group: ctx.group, members: ctx.members, lookup: ctx.lookup, template: ctx.template)
    }

    /// UX 2.2 · L13-11 (decisión B): el borrador desapareció de la Bandeja; el aviso dice adónde fue y «Ver» lleva al grupo.
    private func announceConvertedDraft() {
        guard let group = convertedToGroup else { return }
        convertedToGroup = nil
        let groupID = group.id.uuidString
        let navigation = navigation
        DraftDiscardUndoNotice.show(
            message: L10n.Inbox.movedToGroup(group.name),
            systemImage: "person.2",
            undoTitle: L10n.Inbox.movedToGroupView,
            noticeIdentifier: "inbox_moved_to_group_notice",
            undoIdentifier: "inbox_moved_to_group_view"
        ) {
            dismiss()
            navigation.pendingGroupID = groupID
            navigation.selectMainTab(.groups)
        }
    }

    /// Cierra el ciclo tras crear el SplitExpense desde un draft personal: borra el draft.
    /// (No usa el expenseID — a diferencia del scheduled, no hay pago recurrente que vincular.)
    private func finalizeConvertedDraft(draft: InboxDraft) {
        // El service poda la fila del Inbox antes de borrar el @Model (crash iOS 27, ver
        // InboxRowPruneCoordinator).
        draftService.handleDraftConvertedToGroupExpense(draft, context: modelContext)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: DS.Spacing.none) {
                    // A tamaño normal la cabecera queda fija sobre la lista; con texto de accesibilidad se desplaza con
                    // ella (card rrpx): en un iPhone SE a AX5 ocupaba la pantalla entera y no dejaba ver los borradores.
                    if !headerScrollsWithContent {
                        inboxHeader
                    }

                    // Content
                    if selectedFilter == .avisos {
                        Avisos24ChipLista(modelo: avisos24, onOpen: openAviso24) {
                            if headerScrollsWithContent {
                                inboxHeader
                            }
                        }
                    } else if filteredDrafts.isEmpty {
                        if headerScrollsWithContent || showsPorVencer {
                            ScrollView {
                                VStack(spacing: DS.Spacing.none) {
                                    if headerScrollsWithContent {
                                        inboxHeader
                                    }
                                    if showsPorVencer {
                                        Avisos24PorVencerBloque(modelo: avisos24, onOpen: openAviso24)
                                            .padding(.horizontal, DS.Spacing.lg)
                                    }
                                    emptyState
                                        .padding(.vertical, DS.Spacing.xxl)
                                }
                            }
                            .scrollBounceBehavior(.basedOnSize)
                        } else {
                            Spacer()
                            emptyState
                            Spacer()
                        }
                    } else {
                        draftsList
                    }
                }
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Inbox.title)
            // El título grande con su (i) al lado va en la primera fila del encabezado (encabezado B y punto 6, card
            // YAL-457), no en el sitio del título grande de la barra: lo que se pone ahí (`ToolbarItem(placement:
            // .largeTitle)`) no llega a VoiceOver ni a las pruebas (medido el 15-dic-2026, iOS 27.2). La barra va
            // compacta y sin título a la vista; el `navigationTitle` sigue nombrándola.
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
                }
                if isSelectionMode {
                    // Selection mode: Cancel left, Select All right
                    ToolbarItem(placement: .topBarLeading) {
                        YalaToolbarTextButton(L10n.Action.cancel) {
                            dsWithAnimation(reduceMotion) {
                                exitSelectionMode()
                            }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        let allSelected = allVisibleDraftsSelected
                        YalaToolbarTextButton(allSelected ? L10n.Export.deselectAll : L10n.Export.selectAll) {
                            dsWithAnimation(reduceMotion) {
                                if allSelected {
                                    selectedDraftIDs.removeAll()
                                } else {
                                    selectedDraftIDs = Set(filteredDrafts.map { $0.persistentModelID })
                                }
                            }
                        }
                    }
                } else {
                    // Normal mode: X left, selection icon right
                    ToolbarItem(placement: .topBarLeading) {
                        YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                            dismiss()
                        }
                        .accessibilityIdentifier("inbox_close")
                    }
                    if BandejaEncabezadoLogica.muestraSeleccionar(hayBorradores: !filteredDrafts.isEmpty,
                                                                  enAvisos: selectedFilter == .avisos) {
                        ToolbarItem(placement: .topBarTrailing) {
                            // «Seleccionar» con texto, en Primary, en lugar del ✓ (encabezado B, card YAL-457): entra
                            // en modo selección, no aprueba nada.
                            YalaToolbarTextButton(L10n.Common.select) {
                                dsWithAnimation(reduceMotion) {
                                    isSelectionMode = true
                                }
                            }
                            .accessibilityIdentifier("inbox_select")
                        }
                    }
                }
            }
            .tint(.primary)
            .sheet(item: $selectedDraft, onDismiss: {
                separateGroupDraftIfAsked()
                if shouldDismissAfterApproval {
                    shouldDismissAfterApproval = false
                    dismissIfNoPendingDrafts()
                } else {
                    viewModel.loadData()
                }
            }) { draft in
                // A0-Bridge V2.0 (P1-4): drafts de grupo usan sheets dedicadas que solo permiten
                // asignar lo que falta (subcat para groupExpense, cuenta para groupSettlement).
                // Drafts personales mantienen el flujo edit-completo existente.
                switch draft.sourceType {
                case .groupExpense:
                    // M6 + Enfoque B: route según qué falta. Account-only (sheet cuenta),
                    // account+subcategory (sheet combinado, Enfoque B), o subcategory-only
                    // (TX-puntero M5 heredado o fallback Caso A/B). El helper centraliza la
                    // decisión y la mantiene en sync con la intención del bridge.
                    let route = GroupDraftFinalizationLogic.route(
                        targetTransactionIDIsNil: draft.targetTransactionID == nil,
                        needsAccount: draft.needsUserInput.contains(DraftInputRequirement.account),
                        needsSubcategory: draft.needsUserInput.contains(DraftInputRequirement.subcategory)
                    )
                    switch route {
                    case .accountOnly:
                        GroupExpenseAccountFinalizationSheet(draft: draft) {
                            shouldDismissAfterApproval = true
                        }
                    case .accountAndSubcategory:
                        GroupExpenseAccountAndSubcategoryFinalizationSheet(draft: draft) {
                            shouldDismissAfterApproval = true
                        }
                    case .subcategoryOnly:
                        GroupExpenseDraftFinalizationSheet(draft: draft) {
                            shouldDismissAfterApproval = true
                        }
                    }
                case .groupSettlement:
                    // El aviso de importe cambiado de una liquidación ya aprobada tiene su hoja: ajustar o dejarla.
                    if draft.isSettlementAmountChangeNotice {
                        GroupSettlementAmountChangeSheet(draft: draft) {
                            shouldDismissAfterApproval = true
                        }
                    } else {
                        GroupSettlementDraftFinalizationSheet(draft: draft) {
                            shouldDismissAfterApproval = true
                        }
                    }
                case .groupScheduledExpense:
                    // F4: abre el form de gasto de grupo prellenado desde el pago planificado.
                    if let ctx = loadGroupScheduledContext(for: draft) {
                        GroupExpenseFormView(
                            group: ctx.group,
                            members: ctx.members,
                            memberNameLookup: ctx.lookup,
                            groupChip: .readOnly,
                            initialTemplate: ctx.template,
                            onSave: { shouldDismissAfterApproval = true },
                            onExpenseCreated: { expenseID in
                                finalizeGroupScheduledExpense(draft: draft, expenseID: expenseID)
                            },
                            presentsSuccessScreen: false,
                            joinedSources: draft.joinedSources?.map(\.name) ?? [],
                            onSeparate: {
                                groupDraftToSeparate = draft
                                selectedDraft = nil
                            }
                        )
                    } else {
                        // Grupo/pago no disponible (borrado o sync pendiente): degradar al editor
                        // de draft personal — mi parte ya está en el draft; aprobarlo cierra el
                        // ciclo vía el path genérico (handleDraftApproved).
                        InboxDraftEditSheet(
                            draft: draft,
                            onApproved: { shouldDismissAfterApproval = true },
                            onApproveNext: { _ in },
                            onEditTransaction: { _ in }
                        )
                    }
                default:
                    InboxDraftEditSheet(
                        draft: draft,
                        onApproved: { shouldDismissAfterApproval = true },
                        onApproveNext: { nextDraft in
                            // Store the ID and close sheet - onChange will open the next
                            pendingNextDraftID = nextDraft.persistentModelID
                        },
                        onEditTransaction: { transaction in
                            // Open transaction editor after sheet dismiss
                            Task {
                                do {
                                    try await Task.sleep(for: .milliseconds(300))
                                } catch { return }
                                selectedTransaction = transaction
                            }
                        },
                        onConvertToGroupExpense: { convertDraft, groups in
                            // El sheet ya hizo saveDraft() + dismiss(); onChange arranca el flujo.
                            pendingConversion = PendingConversion(draft: convertDraft, groups: groups)
                        }
                    )
                }
            }
            .onChange(of: selectedDraft) { oldValue, newValue in
                guard oldValue != nil, newValue == nil else { return }
                // Prioridad: conversión a grupo sobre "abrir siguiente draft". Son mutuamente
                // excluyentes en la práctica (convertir no setea pendingNextDraftID), pero explícito.
                if let pending = pendingConversion {
                    pendingConversion = nil
                    pendingNextDraftID = nil
                    startConversionFlow(pending)
                    return
                }
                // When sheet closes and we have a pending next draft, open it
                if let nextID = pendingNextDraftID {
                    pendingNextDraftID = nil
                    // Find the draft by ID and open it
                    if let nextDraft = viewModel.findPendingDraft(by: nextID) {
                        openDraftAfterDelay(nextDraft)
                    }
                }
            }
            .sheet(item: $selectedTransaction, onDismiss: { viewModel.loadData() }) { transaction in
                NewTransactionView(transactionToEdit: transaction)
                    .presentationDetents([.large])
            }
            .sheet(item: $conversionPicker, onDismiss: { viewModel.loadData() }) { data in
                // >1 grupo elegible: elegir cuál antes de abrir el form prellenado.
                GroupPickerSheet(
                    groups: data.groups,
                    selectedGroupID: nil,
                    memberCount: { data.memberCounts[$0.id] ?? 0 },
                    opensAtMediumHeight: true
                ) { picked in
                    let draft = data.draft
                    conversionPicker = nil
                    // Cerrar el picker y abrir el form con delay (evita apilar sheets).
                    Task {
                        do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
                        conversionContext = buildConversionContext(draft: draft, group: picked)
                    }
                }
            }
            .sheet(item: $conversionContext, onDismiss: {
                viewModel.loadData()
                announceConvertedDraft()
            }) { ctx in
                GroupExpenseFormView(
                    group: ctx.group,
                    members: ctx.members,
                    memberNameLookup: ctx.lookup,
                    groupChip: .readOnly,
                    initialTemplate: ctx.template,
                    onSave: {},
                    onExpenseCreated: { _ in
                        finalizeConvertedDraft(draft: ctx.draft)
                        convertedToGroup = ctx.group
                    },
                    presentsSuccessScreen: false
                )
            }
            .sheet(isPresented: $showBulkActions, onDismiss: { viewModel.loadData() }) {
                InboxBulkActionsSheet(
                    selectedDrafts: selectedDrafts,
                    filter: selectedFilter,
                    onComplete: {
                        exitSelectionMode()
                    },
                    onNavigateToRecords: {
                        // Call parent's navigation callback and dismiss
                        onNavigateToRecords?()
                        dismiss()
                    }
                )
            }
            .sheet(item: $swipeSuccess) { success in
                InboxApproveSuccessView(
                    data: success.data,
                    hasNextDraft: viewModel.hasPendingDrafts,
                    onEdit: {
                        swipeSuccess = nil
                        Task {
                            do {
                                try await Task.sleep(for: .milliseconds(300))
                            } catch { return }
                            selectedTransaction = success.transaction
                        }
                    },
                    onAccept: {
                        swipeSuccess = nil
                        dismissIfNoPendingDrafts()
                    },
                    onApproveNext: {
                        swipeSuccess = nil
                        if let next = viewModel.firstPendingDraft() {
                            openDraftAfterDelay(next)
                        }
                    }
                )
            }
            .alert(L10n.Inbox.cannotApprove, isPresented: $showArchivedAccountAlert) {
                Button(L10n.Common.ok, role: .cancel) {}
            } message: {
                Text(L10n.Inbox.errorArchivedAccount)
            }
            .modifier(InboxSaveReadyPresentations(
                showConfirmation: $showSaveReadyConfirmation,
                showSuccess: $showSaveReadySuccess,
                count: saveReadyCount,
                confirmCount: readyDrafts.count,
                summary: saveReadySummary,
                leftover: saveReadyLeftover,
                duplicatesLine: saveReadyDuplicatesLine,
                onConfirm: saveReadyDrafts,
                onViewRecords: {
                    showSaveReadySuccess = false
                    onNavigateToRecords?()
                    dismiss()
                },
                onBackToInbox: {
                    showSaveReadySuccess = false
                    dismissIfNoPendingDrafts()
                }
            ))
            .modifier(InboxSwipeDuplicatePresentation(
                isPresented: $showSwipeDuplicateAlert,
                draft: swipeDuplicateDraft,
                message: swipeDuplicateMessage,
                onSaveAnyway: saveSwipedDuplicateAnyway
            ))
            .safeAreaInset(edge: .bottom) {
                if isSelectionMode {
                    selectionBar
                }
            }
            // «Guardar los N listos» en una barra fija abajo, solo con listos (encabezado B, card YAL-457).
            .modifier(BandejaBarraGuardarListos(muestra: showsSaveReadyBar) { saveReadyButton })
            .onAppear { decideExplanatoryText() }
            // Note: NO .appliesPendingRemoteChanges here — InboxView is always
            // presented as a sheet, and mutating @Observable during sheet transition
            // causes watchdog 0x8BADF00D. Reacts to remote changes via .onChange below.
            .task {
                Avisos24Siembra.sembrarSiHaceFalta(context: modelContext)
                openRequestedChip()
                viewModel.setContext(modelContext)
                showsAIConsentNotice = BandejaIAAvisoLogic.showsNow()
                openRequestedBankEmailDraft()
                openRequestedAutoPaymentDraft()
            }
            .onChange(of: sessionState.dataVersion) { _, _ in
                viewModel.loadData()
                openRequestedBankEmailDraft()
                openRequestedAutoPaymentDraft()
            }
            .modifier(Avisos24InboxObservers(modelo: avisos24, onRequestedDraft: openRequestedAutoPaymentDraft,
                                             onRequestedChip: openRequestedChip))
            .onChange(of: AvisoBancoApertura.shared.pendiente) { _, _ in
                openRequestedBankEmailDraft()
            }
        }
    }

    /// Qué enseña la Bandeja del movimiento del banco cuya notificación se tocó: buscando, que no llegó, o nada.
    private var estadoAvisoBanco: BuscandoAvisoBancoView.Estado? {
        let busqueda = BusquedaAvisoBanco.shared
        return GotaDelAvisoLogica.estado(buscando: busqueda.buscando != nil, sinLlegar: busqueda.sinLlegar != nil,
                                         llego: avisoLlego)
    }

    /// La Gota del aviso del banco está en pantalla: la que explica la Bandeja se calla (nunca dos a la vez).
    private var avisoBancoConGotaALaVista: Bool {
        appPreferences.muestraMascota(en: BuscandoAvisoBancoView.sitio) && GotaDelAvisoLogica.seVe(
            hayAviso: estadoAvisoBanco != nil, listaVacia: filteredDrafts.isEmpty,
            vacioDePendientes: selectedFilter == .pending || selectedFilter == .fromAI, enSeleccion: isSelectionMode)
    }

    private func avisoDelBanco(_ forma: BuscandoAvisoBancoView.Forma, _ estado: BuscandoAvisoBancoView.Estado) -> some View {
        BuscandoAvisoBancoView(forma: forma, estado: estado) { BusquedaAvisoBanco.shared.reintentar() }
            .onChange(of: estado, initial: true) { _, nuevo in
                guard nuevo != .llego else { return }
                seVioBuscarAviso = BusquedaAvisoBanco.shared.buscando ?? BusquedaAvisoBanco.shared.sinLlegar
            }
            .task(id: avisoLlego) { await soltarLlegadaDelAviso() }
    }

    /// «¡Llegó!», solo si la búsqueda se llegó a ver y con la mascota encendida.
    private func celebrarLlegadaDelAviso(_ mailDraftID: String) {
        guard seVioBuscarAviso == mailDraftID else { return }
        seVioBuscarAviso = nil
        avisoLlego = appPreferences.muestraMascota(en: BuscandoAvisoBancoView.sitio)
    }

    private func soltarLlegadaDelAviso() async {
        guard avisoLlego else { return }
        do {
            try await Task.sleep(for: .seconds(GotaDelAvisoLogica.duracionLlego))
        } catch {
            return
        }
        dsWithAnimation(reduceMotion) { avisoLlego = false }
    }

    /// Tocar la notificación de un aviso del banco (2.3) deja ESE borrador a la vista en la Bandeja, resaltado, para poder
    /// unirlo a otro antes de aprobar (YAL-364; hasta el 15-dic abría la hoja del registro suelto). Si aún no llegó, la
    /// petición espera: lo trae la búsqueda del toque (`BusquedaAvisoBanco`) o la vuelta a primer plano, sube
    /// `dataVersion` y se vuelve a mirar. Se reconoce también si lo creó otro teléfono de la cuenta (por su identidad en
    /// la nube). Si llegó y ya no está pendiente (se unió a otro, se aprobó), la petición se suelta y queda la Bandeja.
    private func openRequestedBankEmailDraft() {
        guard let mailDraftID = AvisoBancoApertura.shared.pendiente,
              let estado = BorradorDeAvisoBanco.estado(mailDraftID: mailDraftID, in: modelContext) else { return }
        switch estado {
        case .noLlego:
            return
        case .resuelto:
            seVioBuscarAviso = nil
            AvisoBancoApertura.shared.consumir()
            BusquedaAvisoBanco.shared.olvidarSinLlegar(mailDraftID)
        case .pendiente(let id):
            AvisoBancoApertura.shared.consumir()
            BusquedaAvisoBanco.shared.olvidarSinLlegar(mailDraftID)
            celebrarLlegadaDelAviso(mailDraftID)
            filaALaVista.pedir(id)
        }
    }

    // MARK: - Bandeja › Avisos (2.4)

    /// La franja «Por vencer» (chip Avisos, variante B): en «Pendientes», fuera del modo selección y con algún
    /// vencimiento sin leer. Los demás avisos viven en su chip.
    private var showsPorVencer: Bool {
        selectedFilter == .pending && !isSelectionMode && !avisos24.porVencer.isEmpty
    }

    /// «Marcar todo como leído» del chip Avisos: bajo las pestañas, con algo sin leer. «Guardar los N listos» ya no
    /// comparte ese sitio: vive en la barra de abajo (encabezado B, card YAL-457).
    private var marcarAvisosLeidosButton: some View {
        Button {
            DS.Haptic.selection()
            AvisosGuardados24Almacen.marcarLeidos(avisos24.idsSinLeerDelChip)
        } label: {
            Text(Avisos24Text.Bandeja.marcarLeidos)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thAccentText)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("avisos24_marcar_leidos")
    }

    /// El toque de una notificación que abre la Bandeja elige su chip: un vencimiento o un borrador, Pendientes; otro
    /// aviso, Avisos (`Avisos24ChipPedido`).
    private func openRequestedChip() {
        guard let chip = Avisos24ChipPedido.consumir() else { return }
        let filtro: InboxFilter = chip == .avisos ? .avisos : .pending
        guard filtro != selectedFilter else { return }
        exitSelectionMode()
        selectedFilter = filtro
    }

    /// Tocar un aviso lo deja leído y lleva a su sitio. Si es de la Bandeja (el borrador de un pago automático), se
    /// queda aquí y lo abre; si es de otra pantalla, cierra la Bandeja y va.
    private func openAviso24(_ aviso: AvisoGuardado24) {
        AvisosGuardados24Almacen.marcarLeido(aviso.id)
        guard let destino = aviso.destino else { return }
        if let clave = Avisos24PagoAutomatico.clave(fromDeepLink: destino) {
            // Desde el chip Avisos se abre el borrador: no es la notificación del sistema (YAL-364 habla de esa).
            if let draft = Avisos24AperturaBorrador.borrador(clave: clave, in: modelContext) { openDraftAfterDelay(draft) }
            return
        }
        guard destino != "inbox" else { return }
        dismiss()
        NotificationService.routeTap(deepLink: destino, targetSessionID: nil)
    }

    /// La notificación del pago automático (2.4) deja ESE borrador a la vista en Pendientes, resaltado (YAL-364; antes
    /// abría la hoja del registro suelto). Si ya no está pendiente (se aprobó desde el aviso), la petición se suelta y
    /// queda la Bandeja.
    private func openRequestedAutoPaymentDraft() {
        guard let clave = Avisos24AperturaBorrador.shared.pendiente else { return }
        Avisos24AperturaBorrador.shared.consumir()
        guard let draft = Avisos24AperturaBorrador.borrador(clave: clave, in: modelContext) else { return }
        filaALaVista.pedir(draft.persistentModelID)
    }

    // MARK: - Selection Bar

    /// Con texto de accesibilidad «Editar» baja a su propia línea, a todo lo ancho: junto al contador se partía por
    /// sílabas («Edi-tar», «seleccio-nados»; lote 05 de 2.3, zona 38 P7). A tamaño normal, la barra de siempre.
    private var selectionBar: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    HStack(spacing: DS.Spacing.lg) {
                        selectAllButton
                        selectedCountText
                    }
                    bulkEditButton(fillsWidth: true)
                }
            } else {
                HStack(spacing: DS.Spacing.lg) {
                    selectAllButton

                    selectedCountText

                    Spacer()

                    bulkEditButton(fillsWidth: false)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.md)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
        )
    }

    /// Si todos los borradores del filtro visible están elegidos (pertenencia, no conteo).
    private var allVisibleDraftsSelected: Bool {
        InboxSelectAllLogic.allVisibleSelected(visible: filteredDrafts.map { $0.persistentModelID },
                                               selected: selectedDraftIDs)
    }

    /// Select all / Deselect all
    private var selectAllButton: some View {
        Button {
            DS.Haptic.selection()
            dsWithAnimation(reduceMotion) {
                if allVisibleDraftsSelected {
                    selectedDraftIDs.removeAll()
                } else {
                    selectedDraftIDs = Set(filteredDrafts.map { $0.persistentModelID })
                }
            }
        } label: {
            Image(systemName: allVisibleDraftsSelected ? "checkmark.circle.fill" : "circle")
                .font(DS.Typography.title)
                .foregroundStyle(theme.accentText)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(allVisibleDraftsSelected ? L10n.Filters.deselectAll : L10n.Filters.selectAll)
    }

    private var selectedCountText: some View {
        Text(L10n.Inbox.selectedCount(selectedDraftIDs.count))
            .font(DS.Typography.label)
            .accessibilityIdentifier("inbox_selected_count")
    }

    /// Actions button. `fillsWidth`: apilado, a todo lo ancho de la barra.
    private func bulkEditButton(fillsWidth: Bool) -> some View {
        Button {
            showBulkActions = true
        } label: {
            Text(L10n.Action.edit)
                .font(DS.Typography.headline)
                .foregroundStyle(.thOnAccent)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.sm)
                .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 44)
                .background(
                    Capsule()
                        .fill(selectedDraftIDs.isEmpty ? DS.Semantic.disabledForeground : theme.accent)
                )
        }
        .disabled(selectedDraftIDs.isEmpty)
        .accessibilityHint(selectedDraftIDs.isEmpty ? L10n.Accessibility.selectAtLeastOneDraft : "")
        .accessibilityIdentifier("inbox_bulk_edit")
    }

    private var selectedDrafts: [InboxDraft] {
        filteredDrafts.filter { selectedDraftIDs.contains($0.persistentModelID) }
    }

    private func exitSelectionMode() {
        isSelectionMode = false
        selectedDraftIDs.removeAll()
    }

    // MARK: - Cabecera

    /// Con texto de accesibilidad la cabecera entra en el scroll de la lista (card rrpx). Solo ahí: a tamaño normal se
    /// queda fija, como siempre.
    private var headerScrollsWithContent: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    /// El texto de las primeras veces, los filtros, los avisos y la guía: lo que va encima de los borradores. Encabezado
    /// compacto B (card YAL-457): sin el chip «N pendientes» (la cuenta va en la pestaña), sin «Toca ✓ para elegir
    /// varios» y sin «Guardar los N listos», que pasó a la barra de abajo.
    @ViewBuilder
    private var inboxHeader: some View {
        VStack(spacing: DS.Spacing.none) {
            BandejaTituloConInfo()
                .padding(.horizontal, DS.Spacing.lg)

            // Qué es la Bandeja: las tres primeras aperturas, aquí; después, tras el (i) del título.
            explanatoryText

            // Filter chips
            filterChips
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.sm)
                .padding(.bottom, DS.Spacing.md)

            // El movimiento del banco cuya notificación se tocó todavía no llegó: se dice encima de lo que ya hay, también
            // cuando la búsqueda se acabó sin encontrarlo (con «Reintentar»).
            if let estadoAviso = estadoAvisoBanco, !filteredDrafts.isEmpty && !isSelectionMode {
                avisoDelBanco(.aviso, estadoAviso)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }

            // La IA de la Bandeja encendida y sin el permiso de IA: los cargos que llegan se quedan sin ordenar. El aviso
            // lo dice y abre el permiso; se cierra por 30 días (opción A de Jürgen del 4-dic-2026).
            if !isSelectionMode && selectedFilter.isPendingList {
                BandejaIAAvisoView(isShown: $showsAIConsentNotice)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, showsAIConsentNotice ? DS.Spacing.sm : DS.Spacing.none)
            }

            // Gastos de grupo a los que les sobra un borrador o un préstamo (bug del 2026-11-09): se quitan aquí, viendo qué.
            if !isSelectionMode && selectedFilter.isPendingList {
                GroupBridgeLeftoversNotice(count: viewModel.groupLeftoverCount) { viewModel.loadData() }
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, viewModel.groupLeftoverCount > 0 ? DS.Spacing.sm : DS.Spacing.none)
            }

            // En el chip Avisos, «Marcar todo como leído» bajo las pestañas, solo con algo sin leer (chip Avisos, B).
            if !isSelectionMode && selectedFilter == .avisos && avisos24.noLeidosDelChip > 0 {
                marcarAvisosLeidosButton
                    .padding(.horizontal, DS.Spacing.lg)
            }

            // Contextual guide for new users
            ContextualGuideBanner.inbox()
                .padding(.horizontal, DS.Spacing.lg)
        }
    }

    // MARK: - Texto explicativo (las tres primeras veces)

    /// Con la mascota, Yala IA lo dice siempre, en primera persona: es su sitio en la pestaña (pieza 4 de la revisión de
    /// la mascota, opción 7A, card YAL-623). Se calla cuando habla el vacío, que dice lo mismo, para que no haya dos.
    /// Sin la mascota, «Aquí llega lo que Yala apuntó por ti…» las tres primeras aperturas (encabezado B, card YAL-457);
    /// después, el (i) del título lo abre. Oculto en modo selección, como el resumen de antes.
    @ViewBuilder
    private var explanatoryText: some View {
        if isSelectionMode {
            EmptyView()
        } else if appPreferences.muestraMascota(en: .ia) {
            if GotaDelAvisoLogica.explicaLaBandeja(avisoConGotaALaVista: avisoBancoConGotaALaVista, hablaElVacio: emptyStateSpeaks) {
                GotaQueHabla(sitio: .ia, dice: GotaDice(
                    id: "bandeja-explicacion", partes: [.texto(MascotaBandejaText.Pestanas.bandejaExplicacion)],
                    identificador: "inbox_explainer"))
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.xs)
                .padding(.bottom, DS.Spacing.xs)
            }
        } else if muestraTextoExplicativo {
            Text(L10n.Inbox.explainer)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.xs)
                .padding(.bottom, DS.Spacing.xs)
                .accessibilityIdentifier("inbox_explainer")
        }
    }

    /// La Bandeja al día la dice la Gota del vacío (`BandejaVaciaConMascota`): mismas condiciones que `emptyState`.
    private var emptyStateSpeaks: Bool {
        (selectedFilter == .pending || selectedFilter == .fromAI) && filteredDrafts.isEmpty && estadoAvisoBanco == nil
            && appPreferences.muestraMascota(en: BandejaVaciaConMascota.sitio)
    }

    /// Una vez por apertura: cuenta la visita y decide si el texto sale. La respuesta se guarda para toda la visita.
    private func decideExplanatoryText() {
        guard !textoExplicativoDecidido else { return }
        textoExplicativoDecidido = true
        muestraTextoExplicativo = BandejaEncabezadoLogica.registrarApertura()
    }

    /// La barra de abajo con «Guardar los N listos».
    private var showsSaveReadyBar: Bool {
        BandejaEncabezadoLogica.muestraBarraGuardar(esListaDePendientes: selectedFilter.isPendingList,
                                                    enSeleccion: isSelectionMode, listos: readyDrafts.count)
    }

    // MARK: - Filter Chips

    /// A tamaños de accesibilidad los dos filtros van uno debajo del otro: en fila, a AX5 se partían en sílabas
    /// («Pe / n…», punto 4 de `large-text-leftovers-outside-the-main-iphone-screens`).
    ///
    /// Con «De tu IA» son tres y no caben siempre a lo ancho: a tamaño normal en un iPhone 17 Pro partían «Pen-dientes» y
    /// «Archiva-dos» (medido el 23-nov). En fila van en un scroll horizontal y cada chip a su ancho; con dos, como antes.
    @ViewBuilder
    private var filterChips: some View {
        if headerScrollsWithContent {
            HStack(spacing: DS.Spacing.none) {
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    ForEach(visibleFilters, id: \.self) { filter in
                        filterChip(for: filter)
                    }
                }
                Spacer(minLength: DS.Spacing.none)
            }
        } else {
            // YAL-436 · Con avisos sin leer, la fila se desplaza lo justo para que «Avisos» y su número se vean: en el
            // iPhone SE con texto grande quedaba entero fuera de la pantalla.
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.Spacing.sm) {
                        ForEach(visibleFilters, id: \.self) { filter in
                            filterChip(for: filter)
                                .fixedSize()
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .scrollClipDisabled()
                .fadesTowardVerticalBar()
                .modifier(Avisos24ChipALaVista(noLeidos: avisos24.noLeidosDelChip, elegido: selectedFilter == .avisos,
                                               proxy: proxy, id: InboxFilter.avisos))
            }
        }
    }

    /// «De tu IA» solo cuando hay algo de una IA que filtrar, o si ya está elegido (decisión D9).
    private var visibleFilters: [InboxFilter] {
        InboxFilter.allCases.filter { filter in
            filter != .fromAI || ConectaTuIALogic.showsAIFilter(
                aiPendingCount: countForFilter(.fromAI), isSelected: selectedFilter == .fromAI)
        }
    }

    private func filterChip(for filter: InboxFilter) -> some View {
        let isSelected = selectedFilter == filter
        let count = countForFilter(filter)

        return Button {
            dsWithAnimation(reduceMotion, .easeInOut(duration: 0.2)) {
                // Avisos no tiene borradores que elegir: el modo selección se cierra al ir allí.
                if filter == .avisos { exitSelectionMode() }
                selectedFilter = filter
            }
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: filter.icon)
                    .font(DS.Typography.caption)
                Text(filter.displayName)
                    .font(DS.Typography.label)
                if count > 0 {
                    Text("\(count)")
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(isSelected ? theme.onAccent : .secondary)
                        .padding(.horizontal, DS.Chip.paddingV)
                        .padding(.vertical, DS.Spacing.xxs)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color.white.opacity(0.3) : Color.secondary.opacity(0.2))
                        )
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .frame(minHeight: 44)
            .foregroundStyle(isSelected ? theme.onAccent : .primary)
            .background(
                Capsule()
                    .fill(isSelected ? theme.accent : Color.clear)
            )
            .glassEffect(isSelected ? .clear : .regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inbox_filter_\(filter.rawValue)")
    }

    /// El número de cada chip. El de Avisos son sus avisos sin leer, sin los vencimientos; los de borradores, del modelo.
    private func countForFilter(_ filter: InboxFilter) -> Int {
        filter == .avisos ? avisos24.noLeidosDelChip : viewModel.countForFilter(filter)
    }

    // MARK: - Drafts List

    private var draftsList: some View {
        ScrollViewReader { proxy in
            draftsListContent
                .modifier(BandejaDesplazaALaFila(modelo: filaALaVista, items: listSections.flatMap(\.items),
                                                 proxy: proxy, reduceMotion: reduceMotion))
        }
    }

    private var draftsListContent: some View {
        List {
            if headerScrollsWithContent {
                Section {
                    inboxHeader
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
            if showsPorVencer {
                Avisos24SeccionLista(titulo: Avisos24ChipTexto.porVencer, identificador: "avisos24_por_vencer",
                                     avisos: avisos24.porVencer, ahora: avisos24.ahora, onOpen: openAviso24)
            }
            ForEach(listSections, id: \.date) { group in
                Section {
                    ForEach(group.items) { item in
                        listItem(item)
                            .modifier(BandejaFilaResaltada(activa: filaALaVista.resaltada == item.id,
                                                           reduceMotion: reduceMotion))
                    }
                } header: {
                    Text(formattedDate(group.date))
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    /// La lista por días. En «Pendientes» y fuera del modo selección, las parejas «¿Es el mismo gasto?» van juntas
    /// (Bandeja sin duplicados, lote 3).
    private var listSections: [InboxListSection] {
        viewModel.listSections(for: selectedFilter, pairsSameExpense: selectedFilter == .pending && !isSelectionMode)
    }

    @ViewBuilder
    private func listItem(_ item: InboxListItem) -> some View {
        switch item {
        case .draft(let draft):
            draftRow(for: draft)
        case .pair(let pair):
            sameExpensePairRow(pair)
        case .planned(let question):
            plannedQuestionRow(question)
        }
    }

    /// «¿Es tu pago X?» (Bandeja sin duplicados, lote 4).
    private func plannedQuestionRow(_ question: InboxPlannedQuestion) -> some View {
        InboxPlannedQuestionCard(
            question: question,
            currencyCode: { viewModel.displayCurrencyCode(for: $0, fallback: appPreferences.defaultCurrencyCode.rawValue) },
            onOpen: { handleDraftTap($0) },
            onConfirm: { confirmPlanned(question) },
            onDeny: { denyPlanned(question) }
        )
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: DS.Spacing.xs, leading: DS.Spacing.lg, bottom: DS.Spacing.xs, trailing: DS.Spacing.lg))
    }

    /// «Sí, es ese pago»: el pendiente se une al borrador del planificado (que toma el importe del banco) y su comercio
    /// queda aprendido; «Separar» en el borrador lo deshace.
    private func confirmPlanned(_ question: InboxPlannedQuestion) {
        guard InboxArrivalJoin.confirmPlanned(question.arriving, paymentID: question.paymentID, context: modelContext) else {
            DS.Haptic.error()
            viewModel.loadData()
            return
        }
        DS.Haptic.success()
        dsWithAnimation(reduceMotion) { viewModel.loadData() }
        sessionState.incrementDataVersion()
    }

    /// «No es ese pago»: queda como pendiente aparte y no se vuelve a preguntar en este teléfono.
    private func denyPlanned(_ question: InboxPlannedQuestion) {
        InboxPlannedDistinct.markDistinct([question.arriving], paymentID: question.paymentID, viewModel.distinctDefaults)
        DS.Haptic.selection()
        dsWithAnimation(reduceMotion) { viewModel.loadData() }
    }

    private func sameExpensePairRow(_ pair: InboxSameExpensePair) -> some View {
        InboxSameExpensePairCard(
            pair: pair,
            currencyCode: { viewModel.displayCurrencyCode(for: $0, fallback: appPreferences.defaultCurrencyCode.rawValue) },
            onOpen: { handleDraftTap($0) },
            onSame: { joinSameExpense(pair) },
            onDistinct: { markDistinct(pair) }
        )
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: DS.Spacing.xs, leading: DS.Spacing.lg, bottom: DS.Spacing.xs, trailing: DS.Spacing.lg))
    }

    /// «Es el mismo»: el más reciente se une al otro, con «Separar» en el borrador para deshacerlo.
    private func joinSameExpense(_ pair: InboxSameExpensePair) {
        // Las claves se leen antes de unir: el que llega se borra al unir (YAL-635).
        let liveCardKeys = Self.liveCardKeys(of: pair)
        guard InboxArrivalJoin.joinPending(pair.arriving, into: pair.holder, context: modelContext) else {
            DS.Haptic.error()
            viewModel.loadData()
            return
        }
        // Unidos, sus tarjetas (Apple Pay y correo) se cierran, su respaldo se cancela y el servidor se entera de los dos.
        LiveActivities24CierreBandeja.cerrar(deBorradores: liveCardKeys, aprobado: false)
        // Y sus notificaciones, entregadas y agendadas, se retiran ya, sin esperar al observador de la Bandeja (YAL-716).
        Task { await NotificationService.shared.limpiarAvisos(deBorradores: liveCardKeys) }
        DS.Haptic.success()
        dsWithAnimation(reduceMotion) { viewModel.loadData() }
        sessionState.incrementDataVersion()
    }

    /// Las claves de los dos borradores de «Es el mismo», el que llega y el que se queda (y de lo que ya tuviera unido),
    /// para cerrar sus tarjetas y retirar sus avisos.
    static func liveCardKeys(of pair: InboxSameExpensePair) -> Set<String> {
        DraftService.draftKeys([pair.arriving, pair.holder])
    }

    /// «Son distintos»: quedan como dos pendientes y no se vuelve a preguntar en este teléfono.
    private func markDistinct(_ pair: InboxSameExpensePair) {
        InboxSameExpenseDistinct.markDistinct([pair.holder, pair.arriving], viewModel.distinctDefaults)
        DS.Haptic.selection()
        dsWithAnimation(reduceMotion) { viewModel.loadData() }
    }

    /// «Guardar igual» de «Ya registrado»: guarda sin la pregunta del posible duplicado si está completo; si le falta
    /// algo, abre el borrador.
    private func saveRecordedAnyway(_ draft: InboxDraft) {
        guard draft.isReadyToApprove, !draft.requiresApprovalForm else {
            selectedDraft = draft
            return
        }
        approveDraft(draft, skipDuplicateCheck: true)
    }

    private static let sectionDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current
        formatter.setLocalizedDateFormatFromTemplate("d MMMM")
        return formatter
    }()

    private func formattedDate(_ date: Date) -> String {
        Self.sectionDateFormatter.string(from: date)
    }

    private func draftRow(for draft: InboxDraft) -> some View {
        InboxDraftRowView(
            draft: draft,
            currencyCode: viewModel.displayCurrencyCode(for: draft, fallback: appPreferences.defaultCurrencyCode.rawValue),
            isSelectionMode: isSelectionMode,
            isSelected: selectedDraftIDs.contains(draft.persistentModelID),
            alreadyRecorded: selectedFilter.isPendingList && !isSelectionMode ? viewModel.alreadyRecorded(for: draft) : nil,
            onDiscard: { rejectDraft(draft) },
            onSaveAnyway: { saveRecordedAnyway(draft) },
            onTap: {
                if isSelectionMode {
                    toggleSelection(draft)
                } else {
                    handleDraftTap(draft)
                }
            }
        )
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: DS.Spacing.xs, leading: DS.Spacing.lg, bottom: DS.Spacing.xs, trailing: DS.Spacing.lg))
        // «Quitar de aquí» no va con deslizamiento completo: no tiene «deshacer», y un gesto largo accidental lo escondería.
        // Deslizar del todo DESCARTA (va a Archivados, se puede deshacer); borrar para siempre es la segunda acción y
        // pide un toque a propósito (UX 2.2 · L4-6). En Archivados no hay deslizamiento completo: ahí la única acción
        // es borrar para siempre.
        .swipeActions(edge: .trailing, allowsFullSwipe: !isSelectionMode && selectedFilter.isPendingList
                      && !viewModel.canHideHere(draft)) {
            if !isSelectionMode {
                if selectedFilter.isPendingList && viewModel.canHideHere(draft) {
                    // Gasto de grupo sin su grupo en este teléfono: no se rechaza ni se borra (viajaría al otro
                    // dispositivo); se quita de la Bandeja solo aquí (`InboxGroupDraftsHiddenHere`).
                    Button {
                        hideDraftHere(draft)
                    } label: {
                        Label(L10n.Inbox.hideHere, systemImage: "eye.slash")
                    }
                    .tint(DS.Semantic.warningForeground)
                    .accessibilityHint(L10n.Inbox.hideHereHint)
                    .accessibilityIdentifier("inbox_hide_here")
                } else if selectedFilter.isPendingList {
                    // Pending: Descartar (primera: la del deslizamiento completo) + Eliminar. El aviso de importe
                    // cambiado no se borra (`DraftService.deleteDraft`): descartarlo es «dejarla como está».
                    Button {
                        rejectDraft(draft)
                    } label: {
                        Label(L10n.Inbox.reject, systemImage: "archivebox")
                    }
                    .tint(DS.Semantic.warningForeground)
                    .accessibilityIdentifier("inbox_swipe_reject")

                    if !draft.isSettlementAmountChangeNotice {
                        Button {
                            deleteDraftPermanently(draft)
                        } label: {
                            Label(L10n.Inbox.delete, systemImage: "trash")
                        }
                        .tint(DS.Semantic.errorForeground)
                        .accessibilityIdentifier("inbox_swipe_delete")
                    }
                } else if draft.status == .rejected && !draft.isSettlementAmountChangeNotice {
                    // Archived (rejected only): Delete
                    Button {
                        deleteDraftPermanently(draft)
                    } label: {
                        Label(L10n.Inbox.delete, systemImage: "trash")
                    }
                    .tint(DS.Semantic.errorForeground)
                }
                // Approved drafts in archived: no swipe actions
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: !isSelectionMode && draft.isReadyToApprove && !draft.requiresApprovalForm && selectedFilter.isPendingList) {
            if !isSelectionMode && draft.isReadyToApprove && !draft.requiresApprovalForm && selectedFilter.isPendingList {
                Button {
                    approveDraft(draft)
                } label: {
                    Label(L10n.Inbox.approve, systemImage: "checkmark.circle")
                }
                // Sin tinte la acción heredaba el blanco de la Bandeja y en oscuro salía una píldora vacía (YAL-593).
                .tint(Color.incomeFill)
            }
        }
    }

    private func toggleSelection(_ draft: InboxDraft) {
        DS.Haptic.selection()
        dsWithAnimation(reduceMotion) {
            if selectedDraftIDs.contains(draft.persistentModelID) {
                selectedDraftIDs.remove(draft.persistentModelID)
            } else {
                selectedDraftIDs.insert(draft.persistentModelID)
            }
        }
    }

    // MARK: - Empty State

    @ViewBuilder
    private var emptyState: some View {
        switch selectedFilter {
        case .pending, .fromAI:
            VStack(spacing: DS.Spacing.lg) {
                // Tras tocar la notificación de un movimiento del banco que aún no llegó: «Buscando…», no un vacío mudo; y si
                // la búsqueda se acaba sin encontrarlo, que no llegó, con «Reintentar».
                if let estadoAviso = estadoAvisoBanco {
                    avisoDelBanco(.vacio, estadoAviso)
                } else {
                    // Bandeja al día: «Todo cae en la alcancía» (card YAL-725).
                    BandejaVaciaConMascota(title: L10n.Inbox.noPending, message: L10n.Inbox.noPendingDescription,
                                           yaCayeron: $fichasYaCayeron)
                }
                // «Conecta tu IA» (decisión D8): la puerta en la Bandeja vacía, hasta que una IA apunte algo.
                if ConectaTuIALogic.showsInboxDoor(isPendingFilter: selectedFilter == .pending,
                                                   hasAnyAIDraft: viewModel.hasAnyAIDraft,
                                                   isSelectionMode: isSelectionMode) {
                    ConectaTuIAInboxCard { showsConectaTuIA = true }
                        .padding(.horizontal, DS.Spacing.lg)
                }
            }
            .sheet(isPresented: $showsConectaTuIA) {
                NavigationStack {
                    ConectaTuIAView(presentation: .sheet)
                }
            }
        case .archived:
            YalaEmptyState(
                icon: "archivebox",
                title: L10n.Inbox.noArchived,
                message: L10n.Inbox.noArchivedDescription
            )
        case .avisos:
            // El chip Avisos pinta su propio vacío («Todo al día», `Avisos24ChipLista`).
            EmptyView()
        }
    }

    // MARK: - Actions

    /// Descartar deslizando dice a dónde fue y deja deshacerlo (UX 2.2 · L4-6), con el mismo aviso que el editor.
    private func rejectDraft(_ draft: InboxDraft) {
        removeDraftWithAnimation(draft, onPersisted: { showDiscardedNotice(for: draft) }) { service, d in
            try service.rejectDraft(d)
        }
    }

    private func showDiscardedNotice(for draft: InboxDraft) {
        let draftService = draftService
        let context = modelContext
        let viewModel = viewModel
        DraftDiscardUndoNotice.show {
            guard !draft.isDeleted, draft.status == .rejected else { return }
            draftService.setContext(context)
            do {
                try draftService.returnToPending(draft)
                // Deshacer, solo si de verdad se deshizo (card C3; mapa de `DS.Haptic`).
                DS.Haptic.success()
            } catch {
                #if DEBUG
                print("InboxView: Error undoing discard: \(error)")
                #endif
            }
            viewModel.loadData()
        }
    }

    // MARK: - Guardar los listos (UX 2.2 · L4-7)

    /// Lo que se guarda de un toque: lo de la lista a la vista («Pendientes» o «De tu IA»).
    private var pendingListFilter: InboxFilter {
        selectedFilter.isPendingList ? selectedFilter : .pending
    }

    private var readyDrafts: [InboxDraft] {
        InboxSaveReadyLogic.ready(viewModel.filteredDrafts(for: pendingListFilter))
    }

    private var saveReadyButton: some View {
        Button {
            showSaveReadyConfirmation = true
        } label: {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                    .accessibilityHidden(true)
                Text(L10n.Inbox.saveReady(readyDrafts.count))
            }
            .font(DS.Typography.headline)
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, DS.Spacing.xs)
            .background(Capsule().fill(Color.selectedIndigoFill))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inbox_save_ready")
    }

    private func saveReadyDrafts() {
        let ready = readyDrafts
        guard !ready.isEmpty else { return }
        if ready.contains(where: { $0.account?.isArchived == true }) {
            showArchivedAccountAlert = true
            return
        }
        draftService.setContext(modelContext)
        do {
            let outcome = try draftService.bulkApproveOutcome(ready, currencyConverter: currencyConverter)
            let transactions = outcome.transactions
            viewModel.loadData()
            saveReadyDuplicatesLine = InboxBulkDuplicatesLogic.skippedLine(outcome.skippedAsPossibleDuplicate)
            saveReadyCount = transactions.count
            saveReadySummary = InboxBulkApproveSummaryLogic.summary(
                of: transactions.map {
                    .init(amount: $0.amount, currencyCode: $0.currencyCode, accountName: $0.account?.name)
                }
            )
            // Lo saltado por parecido tiene su propia línea: aquí contarlo otra vez se leía como dos borradores.
            let skippedIDs = Set(outcome.skippedPossibleDuplicates.map(\.persistentModelID))
            saveReadyLeftover = InboxSaveReadyLogic.leftoverLine(
                viewModel.filteredDrafts(for: pendingListFilter).filter { !skippedIDs.contains($0.persistentModelID) }
            )
            // Con nada guardado por parecido también sale la pantalla final, que lo dice: una segunda alerta pedida
            // mientras se cierra la confirmación puede no llegar a presentarse.
            guard InboxBulkDuplicatesLogic.showsSummary(saved: transactions.count, skipped: outcome.skippedAsPossibleDuplicate) else { return }
            if !transactions.isEmpty { DS.Haptic.success() }
            // La alerta de confirmación se está cerrando: la hoja de éxito espera a que termine (mismo anchor).
            Task {
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
                showSaveReadySuccess = true
            }
        } catch {
            #if DEBUG
            print("InboxView: Error saving ready drafts: \(error)")
            #endif
        }
    }

    /// Quita el gasto de grupo de la Bandeja SOLO en este teléfono. No toca la fila: nada viaja al otro dispositivo.
    private func hideDraftHere(_ draft: InboxDraft) {
        guard InboxGroupDraftsHiddenHere.hide(draft, context: modelContext) else {
            viewModel.loadData()
            return
        }
        // Ocultar aquí no borra nada: una acción sin resultado que deshacer, golpe ligero (mapa de `DS.Haptic`).
        DS.Haptic.light()
        dsWithAnimation(reduceMotion) {
            viewModel.removeDraft(draft)
        }
    }

    private func deleteDraftPermanently(_ draft: InboxDraft) {
        removeDraftWithAnimation(draft) { service, d in
            try service.deleteDraft(d)
        }
    }

    /// Lo que espera el borrado (o el descarte) de verdad tras quitar la fila: deja terminar la animación. Un XCUITest
    /// puede alargarlo (`UITestHooks.inboxRemovalDelaySeconds`).
    static let removalDelay: Duration = UITestHooks.inboxRemovalDelaySeconds.map { .milliseconds(Int($0 * 1000)) }
        ?? .milliseconds(400)

    /// Animate draft removal from UI, then persist after animation completes.
    /// Delay avoids accessing invalidated SwiftData relationships during animation.
    private func removeDraftWithAnimation(
        _ draft: InboxDraft,
        onPersisted: (() -> Void)? = nil,
        persist: @escaping (DraftService, InboxDraft) throws -> Void
    ) {
        // Descartar y borrar deslizando son el gesto de confirmar: golpe de borrado (card C4; mapa de `DS.Haptic`).
        DS.Haptic.warning()

        // `beginRemoval` y no `removeDraft`: hasta que el borrado termine, ninguna recarga devuelve la fila. Con dos
        // borrados seguidos, la recarga del primero volvía a montar el segundo justo antes de borrarlo (card f8rj).
        let draftID = draft.persistentModelID
        dsWithAnimation(reduceMotion) {
            viewModel.beginRemoval(draft)
        }

        Task {
            do {
                try await Task.sleep(for: Self.removalDelay)
            } catch {
                viewModel.endRemoval(id: draftID)
                viewModel.loadData()
                return
            }
            draftService.setContext(modelContext)
            do {
                try persist(draftService, draft)
                onPersisted?()
            } catch {
                #if DEBUG
                print("InboxView: Error persisting draft removal: \(error)")
                #endif
            }
            // Recargar SIEMPRE, también si guardó bien: la retirada optimista lo quitó de `allDrafts`, y sin recargar
            // un borrador recién rechazado no salía en Archivados hasta cerrar y volver a abrir la Bandeja.
            viewModel.endRemoval(id: draftID)
            viewModel.loadData()
        }
    }

    /// Reload data and dismiss InboxView if no pending drafts remain.
    private func dismissIfNoPendingDrafts() {
        viewModel.loadData()
        if !viewModel.hasPendingDrafts {
            dismiss()
        }
    }

    /// Open a draft sheet after a delay, guarding against concurrent sheet presentations.
    private func openDraftAfterDelay(_ draft: InboxDraft) {
        Task {
            do {
                try await Task.sleep(for: .milliseconds(500))
            } catch { return }
            guard selectedDraft == nil else { return }
            selectedDraft = draft
        }
    }

    private func approveDraft(_ draft: InboxDraft, skipDuplicateCheck: Bool = false) {
        // Gasto planificado de grupo: no se aprueba inline (crearía una TX personal por el path
        // genérico). Abre el form dedicado que crea el SplitExpense de grupo.
        if draft.requiresApprovalForm {
            selectedDraft = draft
            return
        }
        guard let account = draft.account,
              let amount = draft.amount,
              let subcategory = draft.subcategory else { return }

        // Block approval if account is archived
        if account.isArchived {
            showArchivedAccountAlert = true
            return
        }

        // Marcado como transferencia (YAL-362): sin la cuenta de enfrente en este teléfono, o con la otra pierna también
        // pendiente, se abre el borrador (ahí se elige o se pregunta); si no, se guarda directo como transferencia.
        draftService.setContext(modelContext)
        var transferCounterparty: Account?
        if subcategory.systemRole == .transfer {
            guard let other = draftService.transferCounterparty(of: draft), !other.isArchived,
                  let facts = DraftService.TransferLegFacts(draft),
                  draftService.transferPartner(for: facts, of: draft, counterparty: other) == nil else {
                selectedDraft = draft
                return
            }
            transferCounterparty = other
        }

        // Posible duplicado: pregunta antes de guardar, como el borrador abierto (lote 03 de las necesarias 2.3). Una
        // lectura que falla guarda, como el borrador abierto: el aviso diría «ya existe» sin saberlo.
        if !skipDuplicateCheck {
            do {
                if let twin = try InboxDuplicateCheck.possibleDuplicate(of: draft, in: modelContext)
                    ?? transferCounterLegTwin(of: draft, counterparty: transferCounterparty) {
                    swipeDuplicateMessage = InboxDuplicateCheck.warningMessage(naming: twin)
                    swipeDuplicateDraft = draft
                    showSwipeDuplicateAlert = true
                    return
                }
            } catch {
                #if DEBUG
                print("InboxView: Error checking duplicates: \(error)")
                #endif
            }
        }

        // DB work OUTSIDE animation — only animate UI state changes
        do {
            let transaction = try draftService.approveDraft(
                draft,
                currencyConverter: currencyConverter
            )
            // Éxito donde la aprobación ya salió bien, no al deslizar: antes vibraba también si fallaba (card C4).
            DS.Haptic.success()

            // Animate only the UI transition
            dsWithAnimation(reduceMotion) {
                swipeSuccess = InboxSwipeSuccess(
                    data: Self.swipeSuccessSummary(
                        draft: draft, account: account, amount: amount, subcategory: subcategory,
                        transferCounterparty: transferCounterparty),
                    transaction: transaction
                )
            }
        } catch {
            #if DEBUG
            print("InboxView: Error approving draft: \(error)")
            #endif
            // Card ouka: deslizando no hay hoja montada; el borrador cuyo gasto ya no está se retira en el acto.
            if case DraftServiceError.groupExpenseTargetMissing = error {
                draftService.retireStaleGroupExpenseDraftWithoutSheet(draft)
            }
        }
    }

    /// La pantalla de éxito de deslizar: la de siempre o, en una transferencia (YAL-362), «Origen → Destino» sin categoría.
    private static func swipeSuccessSummary(
        draft: InboxDraft, account: Account, amount: Double, subcategory: Subcategory, transferCounterparty: Account?
    ) -> InboxApproveSuccessData {
        guard let other = transferCounterparty else {
            return InboxApproveSuccessData(
                date: draft.effectiveDate,
                accountName: account.name,
                accountColorHex: account.colorHex,
                note: draft.note,
                amount: amount,
                currencyCode: account.currencyCode,
                subcategoryName: subcategory.name,
                categoryName: subcategory.safeCategory.name,
                categoryColorHex: subcategory.safeCategory.colorHex,
                isExpense: amount < 0
            )
        }
        let isOutflow = BandejaATransferenciaLogic.borradorEsSalida(importe: amount)
        let source = isOutflow ? account : other
        let destination = isOutflow ? other : account
        return InboxApproveSuccessData(
            date: draft.effectiveDate,
            accountName: "\(source.name) → \(destination.name)",
            accountColorHex: source.colorHex,
            note: draft.note,
            amount: abs(amount),
            currencyCode: account.currencyCode,
            subcategoryName: "",
            categoryName: "",
            categoryColorHex: "",
            isExpense: isOutflow,
            isTransfer: true
        )
    }

    /// La pata de enfrente de una transferencia que ya parece guardada en la otra cuenta. Una lectura fallida no encuentra
    /// nada, como el resto de la comprobación al deslizar.
    private func transferCounterLegTwin(of draft: InboxDraft, counterparty: Account?) -> TransactionItem? {
        guard let counterparty, let facts = DraftService.TransferLegFacts(draft) else { return nil }
        do {
            return try draftService.transferCounterLegDuplicate(for: facts, counterparty: counterparty)
        } catch {
            #if DEBUG
            print("InboxView: Error checking transfer duplicates: \(error)")
            #endif
            return nil
        }
    }

    /// «Guardar de todas formas» del aviso de deslizar. El aviso se está cerrando: la pantalla de éxito espera a que
    /// termine (mismo molde que «Guardar los listos»).
    private func saveSwipedDuplicateAnyway(_ draft: InboxDraft) {
        Task {
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            // Si en ese rato se abrió otra hoja, no se guarda: la pantalla de éxito no podría salir y el borrador sigue
            // en la Bandeja para volver a intentarlo.
            guard selectedDraft == nil, swipeSuccess == nil,
                  draft.isReadableInInbox, draft.status == .pending else { return }
            approveDraft(draft, skipDuplicateCheck: true)
        }
    }

    private func handleDraftTap(_ draft: InboxDraft) {
        switch draft.status {
        case .pending:
            // Show edit sheet for pending drafts
            selectedDraft = draft

        case .approved:
            // Check if we have a linked transaction
            if let transaction = draft.approvedTransaction {
                // Show the linked transaction
                selectedTransaction = transaction
            } else {
                // No linked transaction (old draft or transaction was deleted)
                // Allow re-approval by changing status to pending
                draftService.setContext(modelContext)
                do {
                    try draftService.returnToPending(draft)
                } catch {
                    #if DEBUG
                    print("InboxView: Error returning draft to pending: \(error)")
                    #endif
                }
                selectedDraft = draft
            }

        case .rejected:
            // Open editor for rejected drafts (status stays .rejected until user takes action)
            selectedDraft = draft
        }
    }

}

// MARK: - Preview

#Preview {
    InboxView()
        .modelContainer(for: InboxDraft.self, inMemory: true)
        .previewAppPreferences()
}

// MARK: - Guardar los listos: confirmación y pantalla final (UX 2.2 · L4-7)

/// Aparte del cuerpo de `InboxView`, que ya está al límite de lo que el compilador del CI tipa.
private struct InboxSaveReadyPresentations: ViewModifier {
    @Binding var showConfirmation: Bool
    @Binding var showSuccess: Bool
    let count: Int
    let confirmCount: Int
    let summary: InboxBulkApproveSummaryLogic.Summary
    let leftover: String?
    let duplicatesLine: String?
    let onConfirm: () -> Void
    let onViewRecords: () -> Void
    let onBackToInbox: () -> Void

    func body(content: Content) -> some View {
        content
            .alert(L10n.Inbox.saveReadyConfirmTitle(confirmCount), isPresented: $showConfirmation) {
                Button(L10n.Inbox.saveReadyConfirmButton) { onConfirm() }
                    .accessibilityIdentifier("inbox_save_ready_confirm")
                Button(L10n.Action.cancel, role: .cancel) {}
            } message: {
                Text(L10n.Inbox.saveReadyConfirmMessage)
            }
            .sheet(isPresented: $showSuccess) {
                InboxBulkApproveSuccessView(
                    approvedCount: count,
                    summary: summary,
                    leftoverLine: leftover,
                    duplicatesLine: duplicatesLine,
                    onViewRecords: onViewRecords,
                    onBackToInbox: onBackToInbox
                )
            }
    }
}

// MARK: - Deslizar para guardar un posible duplicado (lote 03 de las necesarias 2.3)

/// El aviso «Posible duplicado» al deslizar, con las dos salidas del borrador abierto. Aparte del cuerpo de
/// `InboxView` por el mismo motivo que `InboxSaveReadyPresentations`.
private struct InboxSwipeDuplicatePresentation: ViewModifier {
    @Binding var isPresented: Bool
    let draft: InboxDraft?
    let message: String
    let onSaveAnyway: (InboxDraft) -> Void

    func body(content: Content) -> some View {
        content
            .alert(L10n.Inbox.duplicateWarningTitle, isPresented: $isPresented, presenting: draft) { pending in
                Button(L10n.Common.cancel, role: .cancel) {}
                    .accessibilityIdentifier("inbox_swipe_duplicate_cancel")
                Button(L10n.Inbox.createAnyway) { onSaveAnyway(pending) }
                    .accessibilityIdentifier("inbox_swipe_duplicate_save_anyway")
            } message: { _ in
                Text(message.isEmpty ? L10n.Inbox.duplicateWarningMessage : message)
            }
    }
}

/// Lo que presenta la pantalla de éxito tras guardar deslizando: el resumen y el registro guardado (lo abre «Editar»).
/// Cada guardado es un valor nuevo, así que `.sheet(item:)` lo presenta con SUS datos.
private struct InboxSwipeSuccess: Identifiable {
    let id = UUID()
    let data: InboxApproveSuccessData
    let transaction: TransactionItem
}

/// Qué dice el lote de lo que dejó por posible duplicado. Pura: la fija `InboxDuplicateCheckTests`.
enum InboxBulkDuplicatesLogic {
    static func skippedLine(_ skipped: Int) -> String? {
        skipped > 0 ? L10n.Inbox.bulkSkippedDuplicates(skipped) : nil
    }

    /// Cuándo sale la pantalla final: con algo guardado, como siempre, y también con nada guardado si algo se quedó
    /// por parecido, para decirlo. Sin nada guardado por otros motivos (fechas futuras) se queda como estaba.
    static func showsSummary(saved: Int, skipped: Int) -> Bool {
        saved > 0 || skipped > 0
    }
}
