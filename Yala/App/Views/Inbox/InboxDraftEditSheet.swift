//
//  InboxDraftEditSheet.swift
//  Yala
//
//  Sheet para editar un draft de la bandeja de entrada.
//  Mismo diseño que NewTransactionView pero prefilled desde el draft.
//  Fase 8: Registro Inteligente - Subfase 8.2
//

import SwiftData
import SwiftUI

struct InboxDraftEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(DraftService.self) private var draftService
    @Environment(SessionState.self) private var sessionState
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SceneNavigation.self) private var navigation: SceneNavigation?

    @Bindable var draft: InboxDraft

    // ViewModel for pending drafts (to enable "Approve Next")
    @State private var viewModel = InboxDraftEditViewModel()

    // MARK: - State

    @ScaledMetric(relativeTo: .largeTitle) private var baseAmountSize: CGFloat = 64 // A11Y-DT: @ScaledMetric

    @State private var note: String = ""
    @State private var amountString: String = ""
    @State private var transactionDate: Date = Date.now
    @State private var selectedAccount: Account?
    @State private var selectedSubcategory: Subcategory?
    /// El gasto del que este ingreso es devolución (propuesta E): ocupa el sitio de la subcategoría. Nada se une hasta
    /// «Guardar».
    @State private var gastoElegido: GastoElegidoEnBandeja?
    /// El buscador «Elige el gasto». Desde Categoría espera a que esa hoja se cierre: las dos cuelgan del editor.
    @State private var showsExpensePicker = false
    @State private var opensExpensePickerAfterSelector = false
    @State private var selectedTags: [Tag] = []
    @State private var isExpense: Bool = true
    /// Convertir en transferencia (YAL-362): el borrador se guarda como transferencia entre su cuenta y la de enfrente. La
    /// dirección la da el signo: un cargo sale de su cuenta (origen) y un abono entra en ella (destino).
    @State private var isTransfer = false
    @State private var counterpartyAccount: Account?
    @State private var showCounterpartySelector = false
    /// La otra pierna que también llegó a la Bandeja, mientras se pregunta si es la misma transferencia.
    @State private var transferPartnerCandidate: InboxDraft?
    @State private var showTransferPartnerAlert = false
    @State private var transferPartnerMessage = ""

    // Nature
    @State private var selectedNeed: SubcategoryNeed?

    // Sheet states
    @State private var showAccountSelector = false
    @State private var showSubcategorySelector = false
    @State private var showTagSelector = false
    @State private var showDatePicker = false
    @State private var showNeedSelector = false

    // Focus state
    @FocusState private var isNoteFieldFocused: Bool
    @FocusState private var isAmountFieldFocused: Bool
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var amountSelection: TextSelection?

    // Raw text expansion
    @State private var showRawText = false
    /// Se guardaron los 4 dígitos del aviso en la cuenta (2.3): la oferta pasa a confirmación.
    @State private var savedLast4 = false

    /// La tarjeta de la cuenta elegida, con sus líneas (la principal primero). Vacía si no tiene líneas. La cápsula de
    /// moneda las ofrece: elegir una moneda es elegir su línea (hoja B1; antes, las pastillas PEN · USD).
    @State private var cardMembers: [Account] = []
    /// Las cuentas activas de la persona, para la cápsula de moneda.
    @State private var currencyAccounts: [Account] = []

    // Alert states
    @State private var showApproveError = false
    @State private var approveErrorMessage = ""
    @State private var showDuplicateWarning = false
    @State private var duplicateTransaction: TransactionItem?
    /// El aviso ya con el gemelo nombrado: se lee al detectarlo, porque el registro puede borrarse con el aviso abierto.
    @State private var duplicateWarningMessage = ""
    @State private var shouldCreateDespiteDuplicate = false
    @State private var showDeleteConfirmation = false
    @State private var showDiscardChangesAlert = false

    // Track initial status to prevent toolbar flash on reject
    @State private var initialStatus: DraftStatus = .pending

    // Merchant Memory: track suggested subcategory to detect corrections
    @State private var merchantSuggestedSubcategory: Subcategory?

    // Sugerencia en vivo al escribir la descripción (lote L09, `InboxLiveSuggestionLogic`).
    @State private var lastSuggestedNote: String = ""
    @State private var subcategoryChosenByHand = false
    @State private var accountChosenByHand = false
    @State private var accountCameFromSuggestion = false
    @State private var subcategoryBeforeSelector: PersistentIdentifier?
    @State private var accountBeforeSelector: PersistentIdentifier?
    /// Cuentas de tus registros por descripción, del más reciente al más viejo. Se lee una vez al abrir, y solo si el
    /// pendiente llegó sin cuenta.
    @State private var accountHistory: [String: [PersistentIdentifier]] = [:]
    // Chips de descripciones anteriores, como en Nuevo registro (`InboxDescriptionChipsLogic`). Se arman al abrir.
    @State private var descriptionIndex: [DescriptionSuggestionEntry] = []
    @State private var subcategoryByDescription: [String: DescriptionAutofillConsensus<PersistentIdentifier>] = [:]
    @State private var subcategoriesByID: [PersistentIdentifier: Subcategory] = [:]
    @State private var pickedDescription: String?

    // «Ya lo apunté: elegir el registro» (lote L09): asociar el pendiente de un pago planificado a un registro guardado.
    @State private var linkExistingTarget: InboxLinkExistingTarget?
    @State private var linkExistingViewModel = ScheduledPaymentsViewModel()
    @State private var didLinkExisting = false

    // Track initial values to detect unsaved changes
    @State private var initialNote: String = ""
    @State private var initialAmountString: String = ""
    @State private var initialDate: Date = Date.now
    @State private var initialAccount: Account?
    @State private var initialSubcategory: Subcategory?
    @State private var initialGasto: PersistentIdentifier?
    @State private var initialTags: [Tag] = []
    @State private var initialIsExpense: Bool = true
    @State private var initialIsTransfer = false
    @State private var initialCounterparty: Account?
    /// El grupo con el que se abrió el borrador (guardado por «Dejar para después», decisión A del 4-dic-2026).
    @State private var initialChosenGroupID: UUID?

    // Success view state
    @State private var showSuccessView = false
    @State private var approvedTransaction: TransactionItem?
    @State private var successData: InboxApproveSuccessData?
    /// «Aprobar y hacer recurrente» (encargo del 15-nov): el aprobado sigue en el editor de recurrentes prellenado, en
    /// esta misma hoja, con el registro como primer pago.
    @State private var approvesIntoRecurring = false
    @State private var recurringRecord: TransactionItem?

    // Group conversion: grupos elegibles resueltos en .task (solo para gastos puntuales pendientes).
    // Vacío = no ofrecer la acción "Convertir a gasto compartido".
    @State private var eligibleGroups: [SplitGroup] = []
    /// El grupo elegido en el chip de grupo (22-nov-2026): con él, «Guardar» convierte el borrador en gasto de ese grupo.
    @State private var chosenGroupID: UUID?
    /// La hoja del botón «Compartido» (Compartido estándar, 29-nov-2026).
    @State private var showsSharedSheet = false
    /// Chip de cuotas (2A, 11-dic-2026): las cuotas elegidas antes de aprobar y su formulario abierto.
    @State private var cuotasElegidas: CuotasElegidas?
    /// Las que trajo la conciliación (`CuotasDelBorrador`), cómo las enseña el chip y, mientras la cuenta elegida no sea una
    /// tarjeta de crédito, las que esperan a que vuelva a serlo.
    @State private var cuotasGuardadas: CuotasDelBorrador?
    @State private var cuotasDeOrigen: CuotasElegidas?
    @State private var cuotasEnPausa: CuotasElegidas?
    @State private var initialCuotas: CuotasElegidas?
    @State private var cuotasPrevia: CompraEnCuotasEditorView.CuotasPrevia?

    // Callbacks
    var onApproved: (() -> Void)?
    var onApproveNext: ((InboxDraft) -> Void)?
    var onEditTransaction: ((TransactionItem) -> Void)?
    /// Redirige el draft (gasto personal puntual) a un gasto compartido de grupo en vez de
    /// aprobarlo como `TransactionItem`. `groups` = grupos elegibles ya resueltos (≥1). `InboxView`
    /// es dueño del ruteo (1 grupo → form directo; >1 → picker). Ver Approach A del feature.
    var onConvertToGroupExpense: ((InboxDraft, [SplitGroup]) -> Void)?
    /// Abierto desde un pago planificado para pagar una fecha concreta (UX 2.2 · L10-9, L10-11): el título dice qué fecha
    /// se paga («Pagar ahora el del 18 de octubre»), y al guardar vuelve al detalle del pago, sin la pantalla de éxito ni
    /// «Aprobar siguiente», que llevaban a otros borradores de la Bandeja.
    var payNowTitle: String?
    /// Abierto con «Ver todo» desde «Esto leí» (opción A, Jürgen 2026-11-22): va EMPUJADO dentro de la misma hoja de foto o
    /// de voz, no presentado. Arriba a la izquierda va ‹ (guarda lo editado en el borrador y vuelve a lo leído) en vez de
    /// la X, no hay «Aprobar luego» (cerrar la hoja ya lo deja en la Bandeja) y todo lo que cerraba el editor vuelve a lo
    /// leído: `dismiss()` cerraría la hoja entera.
    var onBack: (() -> Void)?

    // MARK: - Computed

    private var amount: Double? {
        let value = AmountInputHelper.parseDecimal(amountString)
        return value > 0 ? value : nil
    }

    private var isReadyToApprove: Bool {
        selectedAccount != nil && amount != nil && hasCategory
    }

    /// El gasto elegido, si este ingreso es su devolución y el gasto sigue existiendo.
    private var gastoDevuelto: TransactionItem? {
        isExpense || isTransfer ? nil : gastoElegido?.gasto
    }

    /// Una devolución no necesita subcategoría: la pone su gasto.
    private var hasCategory: Bool { selectedSubcategory != nil || gastoDevuelto != nil }

    /// Cualquier ingreso de la Bandeja que no venga de un grupo.
    private var offersRefund: Bool { !isExpense && !isTransfer && !draft.isFromGroup }

    /// El grupo del chip, si sigue entre los elegibles.
    private var chosenGroup: SplitGroup? {
        guard let chosenGroupID else { return nil }
        return eligibleGroups.first { $0.id == chosenGroupID }
    }

    /// «Guardar»: con grupo, solo el monto (la cuenta y la categoría se eligen en el gasto de grupo).
    private var canSave: Bool {
        if isTransfer { return transferIsReady }
        return InboxDraftGroupChipLogic.canSave(
            hasChosenGroup: chosenGroup != nil, hasAmount: amount != nil, isReadyToApprove: isReadyToApprove)
    }

    private var missingFieldsText: String? {
        var missing: [String] = []
        if isTransfer {
            if transferSource == nil { missing.append(L10n.Transaction.origin) }
            if transferDestination == nil { missing.append(L10n.Transaction.destination) }
            if amount == nil { missing.append(L10n.Transaction.amount) }
            guard !missing.isEmpty else { return nil }
            return "\(L10n.Inbox.missingLabel) \(missing.joined(separator: ", "))"
        }
        let hasGroup = chosenGroup != nil
        if !hasGroup, selectedAccount == nil { missing.append(L10n.Transaction.account) }
        if amount == nil { missing.append(L10n.Transaction.amount) }
        if !hasGroup, !hasCategory { missing.append(L10n.Transaction.subcategory) }
        guard !missing.isEmpty else { return nil }
        return "\(L10n.Inbox.missingLabel) \(missing.joined(separator: ", "))"
    }

    private var currencySymbol: String? {
        guard let code = selectedAccount?.currencyCode else { return nil }
        return appPreferences.currencyIdentifier(for: code)
    }

    private var amountFontSize: CGFloat {
        let length = amountString.count
        let ratio: CGFloat
        switch length {
        case 0...7: ratio = 1.0       // 64pt base
        case 8...9: ratio = 54.0 / 64.0
        case 10...11: ratio = 46.0 / 64.0
        case 12...13: ratio = 38.0 / 64.0
        default: ratio = 32.0 / 64.0
        }
        return baseAmountSize * ratio
    }

    /// El color del monto de los tres formularios de registro (registro unificado): rosa el gasto, turquesa el ingreso.
    /// Antes, el gasto salía en blanco aquí y en rosa en Nuevo registro. Sin monto, el «0.00» es el ejemplo gris del campo
    /// (`prompt`): el color de un campo con foco no cambia hasta salir de él (`swiftui-ds.md`).
    private var amountColor: Color {
        isTransfer ? TransactionType.transfer.color : Color.recordFormAmount(isIncome: !isExpense)
    }

    // MARK: - Transferencia (YAL-362)

    /// Transferencia lista para guardar: monto y dos cuentas distintas.
    private var transferIsReady: Bool {
        guard amount != nil, let account = selectedAccount, let other = counterpartyAccount else { return false }
        return account.persistentModelID != other.persistentModelID
    }

    /// La cuenta detectada es el origen de un cargo y el destino de un abono; la otra es la de enfrente.
    private var transferSource: Account? { isExpense ? selectedAccount : counterpartyAccount }
    private var transferDestination: Account? { isExpense ? counterpartyAccount : selectedAccount }

    /// «Transferencia» en el menú del tipo: un borrador personal pendiente, fuera de «solo gastos» y de «Pagar ahora».
    private var offersTransfer: Bool {
        initialStatus == .pending && !draft.isFromGroup && (!draft.requiresApprovalForm || draft.tieneGastoApuntado)
    }

    private var currentType: TransactionType {
        isTransfer ? .transfer : (isExpense ? .expense : .income)
    }

    private var typeMenuOptions: [TransactionType] {
        offersTransfer ? [.expense, .income, .transfer] : [.expense, .income]
    }

    /// Next pending draft (excluding current one)
    private var nextPendingDraft: InboxDraft? {
        viewModel.nextPendingDraft(excluding: draft)
    }

    // MARK: - Body

    var body: some View {
        Group {
            if let recurringRecord {
                RecurringFromRecordSheet(record: recurringRecord)
            } else if showSuccessView, let data = successData {
                InboxApproveSuccessView(
                    data: data,
                    hasNextDraft: nextPendingDraft != nil,
                    onEdit: {
                        if let transaction = approvedTransaction {
                            onEditTransaction?(transaction)
                        }
                        dismiss()
                    },
                    onAccept: {
                        onApproved?()
                        dismiss()
                    },
                    onApproveNext: {
                        if let next = nextPendingDraft {
                            onApproveNext?(next)
                        }
                        dismiss()
                    }
                )
            } else {
                mainNavigationStack
            }
        }
        .id(draft.persistentModelID)  // Force new view when draft changes

        .onAppear {
            viewModel.setContext(modelContext)
            // Reset success view state when appearing
            showSuccessView = false
            successData = nil
            approvedTransaction = nil
            prefillFromDraft()
        }
        .onChange(of: draft.persistentModelID) { _, _ in
            // Reset state if draft changes (shouldn't happen, but safety)
            showSuccessView = false
            successData = nil
            approvedTransaction = nil
            prefillFromDraft()
        }
        .task(id: draft.persistentModelID) {
            // Resuelve los grupos elegibles SOLO si el draft es un candidato barato (gasto
            // puntual pendiente): evita el fetch de grupos en ingresos/fuentes no convertibles.
            // El gate fino (isExpense vivo, monto) se evalúa en el botón, no aquí.
            guard DraftConversionEligibilityLogic.convertibleSources.contains(draft.sourceType),
                  draft.status == .pending else {
                eligibleGroups = []
                reconcileRestoredGroup()
                return
            }
            do {
                eligibleGroups = try GroupService.shared.eligibleGroupsForExpense(context: modelContext)
            } catch {
                #if DEBUG
                print("InboxDraftEditSheet: error fetching eligible groups for conversion: \(error)")
                #endif
                eligibleGroups = []
            }
            reconcileRestoredGroup()
        }
        .alert(L10n.Inbox.discardChangesTitle, isPresented: $showDiscardChangesAlert) {
            Button(L10n.Inbox.discardChanges, role: .destructive) {
                dismiss()
            }
            Button(L10n.Inbox.keepEditing, role: .cancel) {}
        } message: {
            Text(L10n.Inbox.discardChangesMessage)
        }
    }

    private var mainNavigationStack: some View {
        NavigationStack {
            mainContent
                .modifier(InboxLiveSuggestionObservers(
                    note: note, draftID: draft.persistentModelID,
                    onLoad: loadSuggestionMemory, onSettled: applyLiveSuggestion))
                .modifier(InboxLinkExistingSheet(
                    target: $linkExistingTarget, viewModel: linkExistingViewModel,
                    onAssociated: { didLinkExisting = true }, onDismiss: closeIfLinkedExisting))
                .navigationTitle(formTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .task(id: selectedAccount?.persistentModelID) { loadCardMembers() }
                .modifier(CuotasChipPresentacion(
                    previa: $cuotasPrevia,
                    cuentaID: selectedAccount?.persistentModelID,
                    alCambiarCuenta: accountChangedForInstallments
                ))
                .sheet(isPresented: $showAccountSelector) { accountSheet }
                .sheet(isPresented: $showSubcategorySelector, onDismiss: afterSubcategorySelector) { subcategorySheet }
                .fullScreenCover(isPresented: $showsExpensePicker) { expensePicker }
                .sheet(isPresented: $showTagSelector) { tagSheet }
                .sheet(isPresented: $showDatePicker) { dateSheet }
                .sheet(isPresented: $showNeedSelector) { needSheet }
                .onChange(of: showAccountSelector) { _, isPresenting in accountSelectorToggled(isPresenting) }
                .onChange(of: showSubcategorySelector) { _, isPresenting in subcategorySelectorToggled(isPresenting) }
                .onChange(of: showTagSelector) { _, isPresenting in
                    if isPresenting { dismissKeyboard() }
                }
                .onChange(of: showDatePicker) { _, isPresenting in
                    if isPresenting { dismissKeyboard() }
                }
                .onChange(of: showNeedSelector) { _, isPresenting in
                    if isPresenting { dismissKeyboard() }
                }
                .onChange(of: selectedSubcategory) { _, newSubcategory in
                    if let subcategory = newSubcategory {
                        gastoElegido = nil
                        selectedNeed = subcategory.need
                    } else {
                        selectedNeed = nil
                    }
                }
                .alert(L10n.Inbox.cannotApprove, isPresented: $showApproveError) {
                    Button(L10n.Common.ok, role: .cancel) {}
                } message: {
                    Text(approveErrorMessage)
                }
                .alert(L10n.Inbox.duplicateWarningTitle, isPresented: $showDuplicateWarning) {
                    Button(L10n.Common.cancel, role: .cancel) {
                        shouldCreateDespiteDuplicate = false
                    }
                    .accessibilityIdentifier("inbox_duplicate_cancel")
                    Button(L10n.Inbox.createAnyway, role: .destructive) {
                        shouldCreateDespiteDuplicate = true
                    }
                    .accessibilityIdentifier("inbox_duplicate_save_anyway")
                } message: {
                    Text(duplicateWarningMessage.isEmpty ? L10n.Inbox.duplicateWarningMessage : duplicateWarningMessage)
                }
                .onChange(of: showDuplicateWarning) { _, isShowing in
                    // Trigger creation after alert dismisses if user chose to proceed
                    if !isShowing && shouldCreateDespiteDuplicate {
                        shouldCreateDespiteDuplicate = false
                        createTransactionAndApprove(skipDuplicateCheck: true)
                    }
                }
                .alert(L10n.Inbox.deleteTitle, isPresented: $showDeleteConfirmation) {
                    Button(L10n.Common.cancel, role: .cancel) {}
                    Button(L10n.Inbox.delete, role: .destructive) {
                        deleteDraftPermanently()
                    }
                    .accessibilityIdentifier("draft_editor_delete_confirm")
                } message: {
                    Text(L10n.Inbox.deleteMessage)
                }
        }
    }

    private var mainContent: some View {
        // Con los selectores en dos filas (registro unificado) la pantalla crece: va en el molde del scroll con alto mínimo
        // de Nuevo registro (`swiftui-ds.md`), que cuando cabe reparte igual con los `Spacer`s y no desplaza.
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: DS.Spacing.none) {
                    // Sin el segmentado Gasto | Ingreso: el tipo se cambia en el título, como en Nuevo registro (B1).
                    Spacer()
                    centralContent
                    Spacer()
                    bottomChips
                        .padding(.bottom, DS.Spacing.lg)
                    actionButtons
                        .padding(.horizontal, DS.Spacing.xl)
                        .padding(.bottom, DS.Spacing.xxl)
                }
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .dismissKeyboardOnTap()
        }
        // Sheet full-height (presentado sin detents desde InboxView) → .subtle.
        // El `.partialSheet` (subtle solo si la ventana fuerza `.large`) es solo para
        // detents parciales; aquí dejaba ver el gris de sistema del sheet en iPhone.
        .yalaScreenBackground(.subtle)
    }

    // MARK: - Título con el tipo (hoja B1)

    /// «Editar gasto» / «Editar ingreso»; desde «Pagar ahora», el título de esa fecha.
    private var formTitle: String {
        payNowTitle ?? NewRecordTitleLogic.title(type: currentType, mode: .edit)
    }

    /// El título abre el menú Gasto | Ingreso, como en Nuevo registro: no en «solo gastos» ni desde «Pagar ahora».
    private var opensTypeMenu: Bool {
        payNowTitle == nil && !sessionState.isExpensesOnlyMode
    }

    @ViewBuilder
    private var typeTitle: some View {
        let label = HStack(spacing: DS.Spacing.xs) {
            Text(formTitle)
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if opensTypeMenu {
                Image(systemName: "chevron.down")
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        if opensTypeMenu {
            Menu {
                ForEach(typeMenuOptions, id: \.self) { type in
                    Button {
                        chooseType(type)
                    } label: {
                        if type == currentType {
                            Label(type.displayName, systemImage: "checkmark")
                        } else {
                            Label(type.displayName, systemImage: type.iconName)
                        }
                    }
                    .accessibilityIdentifier("draft_editor_type_\(type.rawValue)")
                }
            } label: {
                label
                    .padding(.horizontal, DS.Spacing.sm)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // En la barra un `Menu` toma el tinte índigo del tema: primary, como en Nuevo registro (Jürgen, 20-nov).
            .tint(Color.primary)
            .accessibilityLabel(NuevoRegistroB1Text.string("title.a11yChangeType"))
            .accessibilityValue(formTitle)
            .accessibilityIdentifier("draft_editor_type_menu")
        } else {
            label
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// Lo que hacía el segmentado: otro tipo vacía la subcategoría (la de un gasto no vale para un ingreso).
    private func chooseType(_ type: TransactionType) {
        guard type != currentType else { return }
        DS.Haptic.selection()
        // Transferencia: se queda el signo del borrador (dice qué lado es su cuenta) y se suelta lo que no lleva.
        if type == .transfer {
            dsWithAnimation(reduceMotion) {
                isTransfer = true
                gastoElegido = nil
                chosenGroupID = nil
                cuotasElegidas = nil
            }
            return
        }
        let wantsExpense = type == .expense
        dsWithAnimation(reduceMotion) {
            let changesSide = wantsExpense != isExpense
            isTransfer = false
            isExpense = wantsExpense
            if changesSide {
                selectedSubcategory = nil
                gastoElegido = nil
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            if onBack != nil {
                YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back, action: goBack)
                    .accessibilityIdentifier("draft_editor_back")
            } else {
                YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                    if hasUnsavedChanges() {
                        showDiscardChangesAlert = true
                    } else {
                        dismiss()
                    }
                }
            }
        }
        ToolbarItem(placement: .principal) {
            typeTitle
        }
        ToolbarItem(placement: .topBarTrailing) {
            if initialStatus == .rejected {
                // Rejected drafts: delete button
                Button {
                    showDeleteConfirmation = true
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(DS.Semantic.errorForeground)
                }
                .accessibilityLabel(L10n.Action.delete)
            } else if payNowTitle == nil, offersRecurringInMenu || canDiscard || canDeleteForever {
                // Pendiente: lo que destruye va en un menú «⋯» con texto, y arriba queda una sola X, la que cierra
                // (UX 2.2 · L4-5, variante 2). Antes era una ⓧ roja sin texto que se leía como «cerrar» o «borrar».
                // «Guardar y hacer recurrente» vive aquí desde el 22-nov-2026 (antes, un enlace bajo «Guardar»).
                Menu {
                    if offersRecurringInMenu {
                        Button {
                            approvesIntoRecurring = true
                            approveDraft()
                        } label: {
                            Label(L10n.RecurringFromRecord.approveAndMakeRecurring, systemImage: "repeat")
                        }
                        .disabled(!isReadyToApprove)
                        .accessibilityHint(!isReadyToApprove ? L10n.Accessibility.approveCompleteHint : "")
                        .accessibilityIdentifier("inbox_approve_and_make_recurring_button")
                    }
                    if canDiscard {
                        Button {
                            rejectDraft()
                        } label: {
                            Label(L10n.Inbox.discardToArchived, systemImage: "archivebox")
                        }
                        .accessibilityIdentifier("draft_editor_discard")
                    }
                    if canDeleteForever {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label(L10n.Inbox.deleteForever, systemImage: "trash")
                        }
                        .accessibilityIdentifier("draft_editor_delete_forever")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                // «···» en primary, como en Nuevo registro (Jürgen, 20-nov).
                .tint(Color.primary)
                .accessibilityLabel(L10n.Common.moreOptions)
                .accessibilityIdentifier("draft_editor_more")
            }
        }
    }

    /// Lo que el servicio deja hacer con este borrador: el menú no ofrece lo que `DraftService` rechazaría sin decir
    /// nada (un gasto de grupo solo se quita desde su grupo; la marca viva de una liquidación y el aviso de importe
    /// cambiado no se borran). Mismas condiciones que `rejectDraft` y `deleteDraft`.
    private var canDiscard: Bool { !draft.sourceType.blocksInboxDismissal }

    /// «Guardar y hacer recurrente» (encargo del 15-nov): aprueba como siempre y sigue en el editor de recurrentes con el
    /// registro como primer pago. No en lo que ya viene de un recurrente, desde «Pagar ahora» ni con un grupo elegido.
    private var offersRecurringInMenu: Bool {
        InboxDraftGroupChipLogic.offersRecurringInMenu(
            offersRecurring: payNowTitle == nil && RecurringFromRecordLogic.offersApproveAndMakeRecurring(
                sourceType: draft.sourceType,
                sourceScheduledPaymentID: draft.sourceScheduledPaymentID,
                isPending: initialStatus == .pending
            ),
            hasChosenGroup: chosenGroup != nil
        ) && !isTransfer && gastoDevuelto == nil   // Una devolución es de un gasto concreto: no se repite.
    }

    private var canDeleteForever: Bool {
        !draft.sourceType.blocksInboxDismissal && !draft.isLiveSettlementApprovalMark
            && !draft.isSettlementAmountChangeNotice
    }

    private var plainAccountSheet: some View {
        AccountSelectorSheet(
            selectedAccount: $selectedAccount,
            title: L10n.Transaction.account,
            // Elegir otra tarjeta conserva la divisa que ya tenía el borrador (entrega 3); la tarjeta de la propia línea
            // vuelve a su principal (card y1z6, `AccountSelectorViewModel.selection`).
            routingCurrency: selectedAccount?.currencyCode,
            // Solo las cuentas de la moneda junto al monto, y a media altura como en Nuevo registro (Jürgen, 23-nov-2026).
            currencyScope: displayCurrencyCode,
            sizing: .mediumFirst
        )
    }

    @ViewBuilder
    private var accountSheet: some View {
        if isTransfer {
            AccountSelectorSheet(
                selectedAccount: $selectedAccount,
                title: isExpense ? L10n.Transaction.sourceAccount : L10n.Transaction.destinationAccount,
                excludeAccount: counterpartyAccount,
                sizing: .mediumFirst
            )
        } else {
            plainAccountSheet
        }
    }

    /// La cuenta de enfrente de una transferencia: la misma hoja que el otro lado en Nuevo registro.
    private var counterpartySheet: some View {
        AccountSelectorSheet(
            selectedAccount: $counterpartyAccount,
            title: isExpense ? L10n.Transaction.destinationAccount : L10n.Transaction.sourceAccount,
            excludeAccount: selectedAccount,
            sizing: .mediumFirst
        )
    }

    private var subcategorySheet: some View {
        SubcategorySelectorSheet(
            selectedSubcategory: $selectedSubcategory,
            transactionType: isExpense ? .expense : .income,
            onDevolucion: offersRefund ? { opensExpensePickerAfterSelector = true } : nil
        )
    }

    private func afterSubcategorySelector() {
        guard opensExpensePickerAfterSelector else { return }
        opensExpensePickerAfterSelector = false
        showsExpensePicker = true
    }

    private var expensePicker: some View {
        ElegirGastoView(ingreso: .init(
            nombre: note, importe: amount, divisa: displayCurrencyCode, fecha: transactionDate)) { gasto in
            selectedSubcategory = nil
            gastoElegido = GastoElegidoEnBandeja(gasto, context: modelContext)
        }
    }

    private var tagSheet: some View {
        TagSelectorSheet(selectedTags: $selectedTags)
    }

    /// La misma hoja de fecha que Nuevo registro, con los atajos Hoy / Ayer / Anteayer (registro unificado).
    private var dateSheet: some View {
        DatePickerSheet(selectedDate: $transactionDate, quickPick: true)
    }

    private var needSheet: some View {
        NeedSelectorSheet(
            selectedNeed: Binding(
                get: {
                    selectedNeed ?? selectedSubcategory?.need ?? .unclassified
                },
                set: { selectedNeed = $0 }
            )
        )
        .yalaSheetDetents([.medium])
    }

    // MARK: - Central Content

    /// Como la hoja B1 de Nuevo registro: la descripción, el monto con la cápsula de moneda a su izquierda, la subcategoría
    /// bajo el monto con «● Categoría · ● Necesidad ▾» y, debajo, de dónde viene el borrador. La fecha baja a la fila de
    /// abajo, con la cuenta y el «#».
    private var centralContent: some View {
        VStack(spacing: DS.Spacing.xl) {
            // «Compartido» arriba de la descripción (Jürgen, 29-nov-2026, opción B): «Yo» o lo elegido.
            if showsInstallmentsChip {
                installmentsRow
            } else if showsGroupChip { groupChip }
            // En una transferencia la fecha va arriba, como en Nuevo registro: abajo van origen y destino.
            if isTransfer {
                RecordDateValueChip(text: dateChipText) {
                    dismissKeyboard()
                    showDatePicker = true
                }
                .accessibilityIdentifier("draft_editor_date_chip")
            }
            TextField(L10n.Transaction.description, text: $note)
                .recordDescriptionStyle()
                .autocorrectionDisabled(false)
                .focused($isNoteFieldFocused)
                .accessibilityIdentifier("draft_editor_note")

            // Las descripciones que ya usaste, como en Nuevo registro: mientras escribes la descripción.
            if isNoteFieldFocused, !descriptionChips.isEmpty {
                DescriptionSuggestionChipsRow(
                    suggestions: descriptionChips,
                    rowIdentifier: "draft_editor_description_suggestions",
                    chipIdentifier: "draft_editor_description_suggestion",
                    onPick: pickDescription)
            }

            amountDisplay
                .padding(.horizontal, DS.Spacing.lg)

            if let gasto = gastoDevuelto {
                refundBlock(gasto)
            } else if !isTransfer {
                subcategoryBlock
            }

            // Source indicator
            sourceIndicator

            // «Ya lo apunté: elegir el registro» en un pago planificado (lote L09).
            linkExistingButton

            // Aviso del banco (2.3): la cuenta puesta no tenía los 4 dígitos del aviso; se ofrece guardarlos.
            last4Offer
        }
    }

    /// «¿Guardar la terminación ••9523 en BCP Crédito?» con un botón: así el próximo aviso de esa tarjeta elige la cuenta
    /// solo (paso de los 4 dígitos de `CuentaSolaAlLeer`). Solo en un borrador del correo, con cuenta puesta y sin
    /// «Número de cuenta» guardado en ella (`AvisoBancoIALogica.digitosParaGuardar`).
    @ViewBuilder
    private var last4Offer: some View {
        if savedLast4 {
            Text(L10n.AvisoBanco.Digitos.guardado)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, DS.Spacing.xl)
                .accessibilityIdentifier("draft_editor_last4_saved")
        } else if draft.sourceType == .emailAlert, let account = selectedAccount,
                  let digits = AvisoBancoIALogica.digitosParaGuardar(evidencia: draft.evidence, numeroDeCuenta: account.accountNumber) {
            VStack(spacing: DS.Spacing.sm) {
                Text(L10n.AvisoBanco.Digitos.titulo(digits, account.name))
                    .font(DS.Typography.label)
                    .multilineTextAlignment(.center)
                Text(L10n.AvisoBanco.Digitos.detalle)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button {
                    saveLast4(digits, in: account)
                } label: {
                    Text(L10n.AvisoBanco.Digitos.guardar)
                        .font(DS.Typography.label)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.xs)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("draft_editor_last4_save")
            }
            .padding(.horizontal, DS.Spacing.xl)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("draft_editor_last4_offer")
        }
    }

    private func saveLast4(_ digits: String, in account: Account) {
        let previous = account.accountNumber
        account.accountNumber = AvisoBancoIALogica.numeroDeCuentaGuardado(digits)
        do {
            SaveBreadcrumb.willSave("InboxDraftEditSheet.saveLast4")
            try modelContext.save()
            SaveBreadcrumb.didSave("InboxDraftEditSheet.saveLast4")
            DS.Haptic.success()
            savedLast4 = true
        } catch {
            account.accountNumber = previous
            #if DEBUG
            print("InboxDraftEditSheet: Error saving last4: \(error)")
            #endif
        }
    }

    /// La subcategoría rellena de su color y, elegida, su categoría y su necesidad (en un gasto) con puntito (B1).
    private var subcategoryBlock: some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: selectedSubcategory?.effectiveIconName ?? "tag",
                text: selectedSubcategory?.name ?? L10n.Transaction.subcategory,
                isSelected: selectedSubcategory != nil,
                color: subcategoryChipColor,
                isMissing: amount != nil && selectedSubcategory == nil,
                fillsWhenSelected: true
            ) {
                dismissKeyboard()
                showSubcategorySelector = true
            }
            .padding(.horizontal, DS.Spacing.xl)
            .accessibilityIdentifier("draft_editor_subcategory_chip")

            if let subcategory = selectedSubcategory {
                CategoryNeedLine(
                    category: subcategory.safeCategory,
                    need: isExpense ? (selectedNeed ?? subcategory.need) : nil,
                    onNeedTap: { showNeedSelector = true }
                )
                .padding(.horizontal, DS.Spacing.xl)
            }
        }
    }

    /// Con el gasto elegido, lo mismo que Nuevo registro: «Devolución de gasto • Cena» y debajo la tarjeta del gasto.
    private func refundBlock(_ gasto: TransactionItem) -> some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: "arrow.uturn.backward",
                text: DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: gasto)),
                isSelected: true,
                color: Color.incomeFill,
                fillsWhenSelected: true
            ) {
                dismissKeyboard()
                showSubcategorySelector = true
            }
            .accessibilityIdentifier("draft_editor_subcategory_chip")
            Text(DevolucionesEIngresoText.noCuenta)
                .font(DS.Typography.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            TarjetaDevolucionView(
                gasto: gasto,
                previa: gastoElegido?.previa(importe: amount, divisa: displayCurrencyCode, fecha: transactionDate),
                onCambiar: {
                    dismissKeyboard()
                    showsExpensePicker = true
                },
                onQuitar: {
                    DS.Haptic.selection()
                    dsWithAnimation(reduceMotion) { gastoElegido = nil }
                })
        }
        .padding(.horizontal, DS.Spacing.xl)
    }

    /// La moneda del borrador es la de su cuenta (o la principal, sin cuenta).
    private var displayCurrencyCode: String {
        selectedAccount?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue
    }

    /// Las cuentas que tiene en cuenta la cápsula de moneda: activas y de la persona, con su tarjeta.
    private var currencyMenuAccounts: [AmountCurrencyAccount<PersistentIdentifier>] {
        // En una transferencia, la cuenta de enfrente no entra: elegir su moneda ponía la misma cuenta a los dos lados y
        // «Guardar» se apagaba sin decir por qué.
        let offered = currencyAccounts.filter {
            !isTransfer || $0.persistentModelID != counterpartyAccount?.persistentModelID
        }
        let nodes = offered.map { AccountLineNode($0) }
        return offered.map { account in
            let members = AccountCardLogic.liveMembers(of: account.shortcutID, nodes: nodes)
            return AmountCurrencyAccount(
                id: account.persistentModelID,
                currencyCode: account.currencyCode.uppercased(),
                cardMembers: members.count > 1
                    ? members.compactMap { node in offered.first { $0.shortcutID == node.id }?.persistentModelID }
                    : []
            )
        }
    }

    /// Como en Nuevo registro: todas las monedas con alguna cuenta (Jürgen, 23-nov-2026). Antes solo abría las líneas de
    /// una tarjeta; con el selector de cuenta filtrado por moneda, el borrador se quedaba sin forma de pasar a otra.
    private var currencyOptions: [AmountCurrencyOption] {
        AmountCurrencyMenuLogic.options(accounts: currencyMenuAccounts, current: displayCurrencyCode)
    }

    /// Elegir una moneda es elegir la cuenta que la tiene: la línea de su tarjeta o la primera cuenta en esa moneda.
    private func chooseAmountCurrency(_ code: String) {
        guard let id = AmountCurrencyMenuLogic.target(
            for: code, selected: selectedAccount?.persistentModelID, accounts: currencyMenuAccounts),
              let account = currencyAccounts.first(where: { $0.persistentModelID == id }) else { return }
        DS.Haptic.selection()
        selectedAccount = account
        accountChosenByHand = true
        accountCameFromSuggestion = false
    }

    private func loadCardMembers() {
        do {
            let all = try modelContext.fetch(FetchDescriptor<Account>())
            // También sin cuenta elegida: la cápsula ofrece las monedas para elegir una.
            currencyAccounts = all.filter { !$0.isArchived && !$0.isSystemAccount }
            guard let account = selectedAccount else {
                cardMembers = []
                return
            }
            let card = AccountCardLogic.liveMembers(of: account.shortcutID, nodes: all.map { AccountLineNode($0) })
            cardMembers = card.count > 1
                ? card.compactMap { node in all.first { $0.shortcutID == node.id } }
                : []
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error: fetch de cuentas de la tarjeta: \(error)")
            #endif
            cardMembers = []
        }
    }

    private var amountDisplay: some View {
        // La cápsula centrada en vertical con el monto, como en Nuevo registro (Jürgen, 25-nov-2026).
        HStack(alignment: .center, spacing: DS.Spacing.sm) {
            AmountCurrencyCapsule(
                label: appPreferences.currencyIdentifier(for: displayCurrencyCode),
                options: currencyOptions,
                current: displayCurrencyCode.uppercased(),
                identifierPrefix: "draft_editor",
                onChoose: chooseAmountCurrency
            )

            TextField("", text: $amountString, selection: $amountSelection.onlyWhenRequested,
                      prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary))
                .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                .foregroundStyle(amountColor)
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .focused($isAmountFieldFocused)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityIdentifier("draft_editor_amount")
                .onChange(of: isAmountFieldFocused) { _, isFocused in
                    if isFocused && (amountString == "0" || amountString == "0.00" || amountString == "0,00") {
                        amountString = ""
                    }
                    if !isFocused {
                        amountSelection = nil
                        if amountString.isEmpty || AmountInputHelper.parseDecimal(amountString) == 0 {
                            amountString = ""
                        } else {
                            let amt = AmountInputHelper.parseDecimal(amountString)
                            amountString = AmountInputHelper.formatWithGrouping(abs(amt))
                        }
                    }
                }
                .onChange(of: amountString) { _, newValue in
                    // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                    guard let reformatted = AmountInputHelper.reformatKeepingCaret(newValue, selection: amountSelection)
                    else { return }
                    amountString = reformatted.text
                }
        }
    }

    private var sourceIndicator: some View {
        VStack(spacing: DS.Spacing.sm) {
            // Source type button (tap to expand/collapse rawText)
            Button {
                if draft.rawText != nil {
                    dsWithAnimation(reduceMotion) {
                        showRawText.toggle()
                    }
                }
            } label: {
                HStack(spacing: DS.Spacing.sm) {
                    Image(systemName: draft.sourceIcon)
                        .font(DS.Typography.caption)
                    Text(sourceTypeName)
                        .font(DS.Typography.caption)
                    if draft.rawText != nil {
                        Image(systemName: showRawText ? "chevron.up" : "chevron.down")
                            .font(DS.Typography.captionSmall)
                    }
                }
                .foregroundStyle(.tertiary)
                .padding(.horizontal, DS.Spacing.md)
                .padding(.vertical, DS.Spacing.xs)
                .background(
                    Capsule()
                        .fill(Color.primary.opacity(0.05))
                )
            }
            .buttonStyle(.plain)

            // Expandable rawText
            if showRawText, let rawText = draft.rawText, !rawText.isEmpty {
                Text(rawText)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.sm)
                    .frame(maxWidth: 280)
                    .background(
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .fill(Color.primary.opacity(0.03))
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
    }

    private var sourceTypeName: String { draft.sourceDisplayName }

    // MARK: - Asociar un pago ya hecho (lote L09)

    /// Solo en un pendiente de pago planificado abierto desde la Bandeja: desde «Pagar ahora» la persona viene a apuntarlo
    /// y desde «Esto leí» no hay planificado.
    private var offersLinkExisting: Bool {
        initialStatus == .pending && payNowTitle == nil && onBack == nil && !draft.isFromGroup
            && draft.sourceScheduledPaymentID != nil
    }

    @ViewBuilder
    private var linkExistingButton: some View {
        if offersLinkExisting {
            Button(action: openLinkExisting) {
                Text(L10n.Inbox.plannedLinkExisting)
                    .font(DS.Typography.label)
                    .foregroundStyle(theme.accentText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.xs)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("draft_editor_link_existing")
        }
    }

    /// Abre «Ya lo apunté» del pago planificado para la fecha del pendiente.
    private func openLinkExisting() {
        dismissKeyboard()
        guard let id = draft.sourceScheduledPaymentID.flatMap(UUID.init(uuidString:)) else { return }
        do {
            var descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate<ScheduledPayment> { $0.id == id })
            descriptor.fetchLimit = 1
            guard let payment = try modelContext.fetch(descriptor).first else { return }
            linkExistingViewModel.setContext(modelContext)
            didLinkExisting = false
            linkExistingTarget = InboxLinkExistingTarget(payment: payment, occurrence: draft.scheduledOccurrenceDate)
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error fetching the planned payment to link: \(error)")
            #endif
        }
    }

    /// Asociado el registro, el pago avanzó y su pendiente se retiró (`associateTransaction`): la hoja se cierra.
    private func closeIfLinkedExisting() {
        guard didLinkExisting else { return }
        didLinkExisting = false
        close()
    }

    // MARK: - Sugerencia en vivo (lote L09)

    private func subcategorySelectorToggled(_ isPresenting: Bool) {
        if isPresenting {
            dismissKeyboard()
            subcategoryBeforeSelector = selectedSubcategory?.persistentModelID
        } else if selectedSubcategory?.persistentModelID != subcategoryBeforeSelector {
            subcategoryChosenByHand = true
        }
    }

    private func accountSelectorToggled(_ isPresenting: Bool) {
        if isPresenting {
            dismissKeyboard()
            accountBeforeSelector = selectedAccount?.persistentModelID
        } else if selectedAccount?.persistentModelID != accountBeforeSelector {
            accountChosenByHand = true
            accountCameFromSuggestion = false
        }
    }

    /// Tus registros con descripción, los más recientes, leídos una vez al abrir un pendiente: los chips de descripción
    /// (y la subcategoría en que coinciden) y, si el pendiente llegó sin cuenta, en qué cuenta sueles apuntar cada una (la
    /// que trajo la fuente no se reemplaza).
    private func loadSuggestionMemory() {
        guard initialStatus == .pending else { return }
        var descriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { $0.note != nil },
            sortBy: [SortDescriptor(\.date, order: .reverse)])
        descriptor.fetchLimit = InboxDescriptionChipsLogic.fetchLimit
        do {
            let fetched = try modelContext.fetch(descriptor)
            let recent = Array(fetched.prefix(InboxDescriptionChipsLogic.indexRecordLimit))
            descriptionIndex = DescriptionSuggestionLogic.buildIndex(from: recent)
            subcategoryByDescription = NewTransactionViewModel.buildDescriptionAutofillIndex(from: recent)
            var subcategories: [PersistentIdentifier: Subcategory] = [:]
            for tx in recent where tx.balanceAdjustmentType == nil {
                if let subcategory = tx.subcategory { subcategories[subcategory.persistentModelID] = subcategory }
            }
            subcategoriesByID = subcategories
            guard draft.account == nil else { return }
            let records = fetched.prefix(InboxLiveSuggestionLogic.historyFetchLimit)
                .compactMap { tx -> InboxLiveSuggestionLogic.Record<PersistentIdentifier>? in
                    guard let text = tx.note, tx.balanceAdjustmentType == nil, let account = tx.account,
                          !account.isSystemAccount, !account.isArchived else { return nil }
                    return .init(note: text, accountID: account.persistentModelID, date: tx.date)
                }
            accountHistory = InboxLiveSuggestionLogic.history(records)
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error reading the suggestion memory: \(error)")
            #endif
        }
    }

    /// Los chips para lo escrito, del lado del pendiente.
    private var descriptionChips: [String] {
        InboxDescriptionChipsLogic.chips(
            note: note, isExpense: isExpense, picked: pickedDescription, index: descriptionIndex)
    }

    /// Un chip tocado: su texto exacto y, en el acto, la subcategoría y la cuenta que sugiere (sin esperar la pausa).
    private func pickDescription(_ text: String) {
        pickedDescription = text
        note = text
        applyLiveSuggestion()
    }

    /// La descripción quedó quieta (`InboxLiveSuggestionLogic.debounce`): subcategoría y cuenta de la memoria para lo
    /// escrito, sin pisar lo elegido a mano ni la cuenta con la que llegó el pendiente.
    private func applyLiveSuggestion() {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != lastSuggestedNote else { return }
        lastSuggestedNote = trimmed
        guard !trimmed.isEmpty, initialStatus == .pending else { return }

        let fromMemory: Subcategory?
        switch MerchantMemoryService(modelContext: modelContext).suggest(for: trimmed, isExpense: isExpense) {
        case .suggest(let subcategory), .autoAssign(let subcategory): fromMemory = subcategory
        case .none: fromMemory = nil
        }
        // Sin memoria de comercios para ese texto, la subcategoría en que coinciden tus registros con él (chips).
        let fromRecords = fromMemory == nil ? recordsSubcategory(for: trimmed) : nil
        if gastoDevuelto == nil, let suggested = fromMemory ?? fromRecords, InboxLiveSuggestionLogic.subcategoryToApply(
            suggested: suggested.persistentModelID, current: selectedSubcategory?.persistentModelID,
            chosenByHand: subcategoryChosenByHand) != nil {
            selectedSubcategory = suggested
            if fromMemory != nil { merchantSuggestedSubcategory = suggested }
        }

        let remembered = InboxLiveSuggestionLogic.accountFromHistory(
            accountHistory[InboxLiveSuggestionLogic.historyKey(trimmed)] ?? [])
        if let id = InboxLiveSuggestionLogic.accountToApply(
            suggested: remembered, current: selectedAccount?.persistentModelID,
            currentCameFromSuggestion: accountCameFromSuggestion, chosenByHand: accountChosenByHand),
           !(isTransfer && id == counterpartyAccount?.persistentModelID),   // nunca la misma cuenta a los dos lados
           let account = currencyAccounts.first(where: { $0.persistentModelID == id }) {
            selectedAccount = account
            accountCameFromSuggestion = true
        }
    }

    /// La subcategoría en que coinciden tus registros con esa descripción, si vale para el lado del pendiente.
    private func recordsSubcategory(for text: String) -> Subcategory? {
        guard let id = InboxDescriptionChipsLogic.subcategoryFromRecords(
                note: text, isExpense: isExpense, in: subcategoryByDescription),
              let subcategory = subcategoriesByID[id], !subcategory.isDeleted,
              ManualSubcategoryPickerLogic.isPickable(subcategory, for: isExpense ? .expense : .income)
        else { return nil }
        return subcategory
    }

    // MARK: - Bottom Chips

    /// La fila de abajo de la hoja B1, siempre en una línea: Hoy · Cuenta · #. Si no cabe, encoge la cuenta y trunca su
    /// nombre. Una tarjeta con varias monedas dice la tarjeta; su línea la elige la cápsula de moneda. Lo que falta para
    /// aprobar, con el borde de acento. El grupo ya no va aquí: el botón «Compartido» está arriba de la descripción
    /// (Jürgen, 29-nov-2026, opción B).
    private var bottomChips: some View {
        bottomChipRow
            .padding(.horizontal, DS.Spacing.lg)
        .onChange(of: isExpense) { _, _ in releaseGroupIfItNoLongerFits() }
        .modifier(sharedSheet)
        .modifier(transferPresentations)
    }

    /// La hoja de la cuenta de enfrente y la pregunta de la otra pierna, colgadas de la fila (presupuesto del
    /// type-checker del CI, como `sharedSheet`).
    private var transferPresentations: InboxTransferPresentations {
        InboxTransferPresentations(
            showsCounterpartySelector: $showCounterpartySelector,
            showsPartnerAlert: $showTransferPartnerAlert,
            partnerMessage: transferPartnerMessage,
            counterpartySheet: AnyView(counterpartySheet),
            onSameTransfer: { commitTransfer(partner: transferPartnerCandidate) },
            onDistinct: { commitTransfer(partner: nil) },
            onCancel: { transferPartnerCandidate = nil }
        )
    }

    /// La hoja del botón «Compartido», colgada de la fila y no de la pila (el presupuesto del type-checker del CI).
    private var sharedSheet: CompartidoHojaPresentacion {
        CompartidoHojaPresentacion(
            isPresented: $showsSharedSheet,
            groups: eligibleGroups,
            selectedGroupID: chosenGroup?.id,
            onCreateGroup: createGroupAction,
            onClear: clearSharedTarget,
            onPick: chooseSharedTarget
        )
    }

    /// «Crear grupo» solo con el editor presentado: empujado desde «Esto leí», cerrarlo vuelve a lo leído y la hoja de la
    /// foto taparía la de crear grupo.
    private var createGroupAction: (() -> Void)? {
        guard onBack == nil else { return nil }
        return { createGroupFromSharedSheet() }
    }

    private func clearSharedTarget() {
        chooseGroup(nil)
    }

    private var showsGroupChip: Bool {
        !isTransfer && InboxDraftGroupChipLogic.showsChip(
            sourceType: draft.sourceType,
            isExpense: isExpense,
            hasEligibleGroups: !eligibleGroups.isEmpty,
            status: initialStatus,
            isPayingNow: payNowTitle != nil,
            hasChosenGroup: chosenGroup != nil
        )
    }

    private var bottomChipRow: some View {
        OneLineChipRow(spacing: DS.Spacing.sm) {
            if isTransfer {
                transferAccountChips
            } else {
                personalAccountChips
            }

            // «#» con su número; un punto si Yala IA creó alguna de sus etiquetas («Nueva»).
            TagCountChip(
                tags: selectedTags,
                marksNew: selectedTags.contains { draft.newlyCreatedTagNames.contains($0.name) }
            ) {
                dismissKeyboard()
                showTagSelector = true
            }
            .accessibilityIdentifier("draft_editor_tags_chip")
        }
    }

    /// Origen y destino, con los chips de Nuevo registro. Tocar el lado de la cuenta detectada la cambia; el otro elige
    /// la de enfrente.
    @ViewBuilder
    private var transferAccountChips: some View {
        RecordValueChip(
            icon: "arrow.up.circle",
            iconColor: Color.hotPink,
            text: transferSource?.name ?? L10n.Transaction.origin,
            isSet: transferSource != nil,
            isMissing: amount != nil && transferSource == nil
        ) {
            openTransferSide(isSource: true)
        }
        .accessibilityIdentifier("draft_editor_source_chip")
        .shrinksInChipRow()

        RecordValueChip(
            icon: "arrow.down.circle",
            iconColor: Color.electricIndigo,
            text: transferDestination?.name ?? L10n.Transaction.destination,
            isSet: transferDestination != nil,
            isMissing: amount != nil && transferDestination == nil
        ) {
            openTransferSide(isSource: false)
        }
        .accessibilityIdentifier("draft_editor_destination_chip")
        .shrinksInChipRow()
    }

    private func openTransferSide(isSource: Bool) {
        dismissKeyboard()
        if isSource == isExpense {
            showAccountSelector = true
        } else {
            showCounterpartySelector = true
        }
    }

    /// Hoy · Cuenta, la fila de siempre.
    @ViewBuilder
    private var personalAccountChips: some View {
            RecordDateValueChip(text: dateChipText) {
                dismissKeyboard()
                showDatePicker = true
            }
            .accessibilityIdentifier("draft_editor_date_chip")

            RecordValueChip(
                icon: "creditcard",
                iconColor: selectedAccount.map { Color(hex: $0.colorHex) },
                text: cardMembers.first?.name ?? selectedAccount?.name ?? L10n.Transaction.account,
                isSet: selectedAccount != nil,
                isMissing: amount != nil && selectedAccount == nil
            ) {
                dismissKeyboard()
                showAccountSelector = true
            }
            .accessibilityIdentifier("draft_editor_account_chip")
            .shrinksInChipRow()
    }

    /// El botón «Compartido» (Compartido estándar, 29-nov-2026; reemplaza al chip «Grupo» del 22-nov): abre la hoja
    /// «Grupo | Persona». Lo elegido se ve en el botón y «Guardar» lo convierte, como antes; «No compartir» lo quita.
    private var groupChip: some View {
        CompartidoBoton(eleccion: chosenGroup.map { CompartidoEleccion($0) }) {
            dismissKeyboard()
            showsSharedSheet = true
        }
        .accessibilityIdentifier("draft_editor_group_chip")
    }

    // MARK: - Cuotas (2A, 11-dic-2026)

    /// Con un gasto de tarjeta de crédito: el chip de cuotas a la derecha de «Yo», o solo si «Yo» no se ve. Las mismas
    /// reglas que Nuevo registro.
    @ViewBuilder
    private var installmentsRow: some View {
        if showsGroupChip {
            CompartidoYCuotasRow {
                groupChip
            } cuotas: {
                installmentsChip
            }
        } else {
            installmentsChip
        }
    }

    private var installmentsChip: some View {
        CuotasChip(cuotas: cuotasElegidas?.cuotas ?? 1, action: openInstallments)
            .accessibilityIdentifier("draft_editor_installments_chip")
    }

    /// Un gasto de tarjeta de crédito sin grupo ni persona elegidos, en un borrador que aprobar crea el registro.
    private var showsInstallmentsChip: Bool {
        guard initialStatus != .approved, !isTransfer else { return false }
        return CuotasChipLogic.muestraChip(
            esGasto: isExpense, esTransferencia: false,
            esTarjeta: CompraEnCuotasService.esTarjeta(selectedAccount), tieneCompartido: chosenGroup != nil,
            usaMiParte: false)
    }

    /// El formulario de cuotas antes de aprobar: el borrador se aprueba ya con lo elegido.
    private func openInstallments() {
        dismissKeyboard()
        cuotasPrevia = CompraEnCuotasEditorView.CuotasPrevia(
            monto: amount ?? 0,
            moneda: selectedAccount?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue,
            fechaCompra: transactionDate,
            tarjeta: selectedAccount,
            yaGuardada: false,
            tieneCuotas: false,
            elegidas: cuotasElegidas
        ) { elegidas in
            cuotasElegidas = elegidas
        }
    }

    /// Las cuotas con las que queda el borrador, o el registro que sale de él.
    private var cuotasAlCerrar: CuotasDelBorrador? {
        CuotasDelBorrador.alCerrar(cuotasElegidas ?? cuotasEnPausa, iniciales: cuotasDeOrigen, guardadas: cuotasGuardadas,
                                   fechaCompra: transactionDate, tarjeta: selectedAccount)
    }

    /// Una cuenta que no es de crédito no lleva cuotas: el chip vuelve a 1 y lo dice.
    /// Las que trajo la conciliación no se pierden: vuelven con una cuenta que sí lo sea.
    private func accountChangedForInstallments() {
        // Los meses de gracia se cuentan con los días de la tarjeta a la que vuelven.
        if CompraEnCuotasService.esTarjeta(selectedAccount), cuotasEnPausa != nil, cuotasEnPausa == cuotasDeOrigen {
            cuotasDeOrigen = cuotasGuardadas?.elegidas(fechaCompra: transactionDate, tarjeta: selectedAccount)
            cuotasEnPausa = cuotasDeOrigen
        }
        let result = CuotasDelBorrador.alCambiarCuenta(
            elegidas: cuotasElegidas, enPausa: cuotasEnPausa, guardadas: cuotasGuardadas,
            nuevaEsTarjeta: CompraEnCuotasService.esTarjeta(selectedAccount))
        cuotasElegidas = result.elegidas
        cuotasEnPausa = result.enPausa
        if result.avisa {
            DraftDiscardUndoNotice.show(
                message: CuotasChipText.soloCredito, systemImage: "creditcard",
                noticeIdentifier: "installments_credit_only_notice", onUndo: nil)
        }
    }

    /// Lo elegido en la hoja. Una persona recién creada no estaba entre los elegibles: se suma para que el botón la vea.
    private func chooseSharedTarget(_ group: SplitGroup) {
        if !eligibleGroups.contains(where: { $0.id == group.id }) { eligibleGroups.append(group) }
        chooseGroup(group.id)
    }

    /// «Crear grupo» (opción A de Jürgen, 29-nov-2026): lo editado se queda en el borrador, el editor se cierra y
    /// Compartido abre crear grupo; el borrador sigue en la Bandeja.
    private func createGroupFromSharedSheet() {
        if initialStatus == .pending, hasUnsavedChanges() { saveDraft() }
        AccesoCompartidoCrearGrupo.pedir(navigation: navigation, cerrando: { close() })
    }

    private func chooseGroup(_ id: UUID?) {
        DS.Haptic.selection()
        chosenGroupID = id
    }

    /// Un ingreso no se comparte: al pasar a ingreso, el grupo elegido se suelta.
    private func releaseGroupIfItNoLongerFits() {
        guard chosenGroupID != nil else { return }
        if !InboxDraftGroupChipLogic.keepsChosenGroup(
            chosenGroupID, isExpense: isExpense, eligibleGroupIDs: Set(eligibleGroups.map(\.id))) {
            chosenGroupID = nil
        }
    }

    private var subcategoryChipColor: Color? {
        guard let subcategory = selectedSubcategory else { return nil }
        return Color(hex: subcategory.safeCategory.colorHex)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: DS.Spacing.sm) {
            // Un borrador descartado dice que lo está y desde cuándo (UX 2.2 · L4-9): antes se abría con un solo
            // «Aprobar» y nada decía que estaba en Archivados.
            if initialStatus == .rejected {
                Label(L10n.Inbox.discardedOn(Self.discardedDateFormatter.string(from: draft.updatedAt)), systemImage: "archivebox")
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("inbox_discarded_on")
            }

            // Bandeja sin duplicados (lote 2): el mismo consumo unido de varias fuentes, con «Separar».
            if initialStatus == .pending, InboxJoinedSourcesSection.sources(of: draft) != nil,
               let joinedNames = draft.joinedSources?.map(\.name) {
                InboxJoinedSourcesSection(names: joinedNames, onSeparate: separateJoinedSources)
            }

            // Validation message when not ready
            if let missingText = missingFieldsText {
                Text(missingText)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DS.Semantic.errorForeground)
            }

            HStack(spacing: DS.Spacing.md) {
                // Save button (secondary) - "Aprobar luego" - only for pending drafts. Desde un pago planificado no: dejaría
                // en la Bandeja un borrador de una fecha que la persona venía a pagar ahora (L10-11).
                if initialStatus == .pending && payNowTitle == nil && onBack == nil {
                    Button {
                        saveDraft()
                        dismiss()
                    } label: {
                        Text(L10n.Inbox.saveLater)
                            .font(DS.Typography.headline)
                            .foregroundStyle(theme.accentText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, DS.Spacing.lg)
                            .background(
                                Capsule()
                                    .fill(theme.accent.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                }

                // Descartado: «Volver a pendientes» junto a «Guardar» (UX 2.2 · L4-9). Guarda lo editado y lo devuelve
                // a la lista de pendientes.
                if initialStatus == .rejected {
                    Button {
                        returnToPending()
                    } label: {
                        Text(L10n.Inbox.returnToPending)
                            .font(DS.Typography.headline)
                            .foregroundStyle(theme.accentText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, DS.Spacing.lg)
                            .background(
                                Capsule()
                                    .fill(theme.accent.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("inbox_return_to_pending_button")
                }

                // «Guardar». Con un grupo elegido en el chip, convierte el borrador en gasto de ese grupo (crea un
                // SplitExpense en vez de un TransactionItem personal): no exige subcategoría ni cuenta personal (se
                // eligen en el form de grupo), así que un borrador de Apple Pay sin clasificar también puede ir a un
                // grupo. «Guardar y hacer recurrente» está en el menú «…» (22-nov-2026).
                YalaPrimaryButton(
                    L10n.Inbox.approve,
                    isDisabled: !canSave
                ) {
                    if let group = chosenGroup {
                        convertToGroup(group)
                    } else {
                        approvesIntoRecurring = false
                        approveDraft()
                    }
                }
                .accessibilityHint(!canSave ? L10n.Accessibility.approveCompleteHint : "")
                .accessibilityIdentifier("inbox_approve_button")
            }
        }
    }

    /// El flujo de convertir a compartido de siempre, ya con el grupo elegido: `saveDraft()` primero para que el form de
    /// grupo se prellene con lo editado; quien presenta la hoja abre el form directo (un solo grupo). Si se cancela el
    /// form, el borrador queda igual.
    private func convertToGroup(_ group: SplitGroup) {
        saveDraft()
        onConvertToGroupExpense?(draft, [group])
        close()
    }

    // MARK: - Helpers

    private static let mediumDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        f.locale = AppLocale.current
        return f
    }()

    private var dateChipText: String {
        if Calendar.current.isDateInToday(transactionDate) {
            return L10n.Date.today
        } else if Calendar.current.isDateInYesterday(transactionDate) {
            return L10n.Date.yesterday
        } else {
            return Self.mediumDateFormatter.string(from: transactionDate)
        }
    }

    private func dismissKeyboard() {
        isNoteFieldFocused = false
        isAmountFieldFocused = false
    }

    // MARK: - Actions

    private func prefillFromDraft() {
        initialStatus = draft.status
        // Cada borrador empieza en 1 cuota («Aprobar siguiente» reusa el editor), salvo la compra de la conciliación.
        cuotasGuardadas = draft.sourceType == .bankStatement ? CuotasDelBorrador.leer(draft.evidence) : nil
        cuotasDeOrigen = cuotasGuardadas?.elegidas(fechaCompra: draft.effectiveDate, tarjeta: draft.account)
        let esTarjeta = CompraEnCuotasService.esTarjeta(draft.account)
        initialCuotas = esTarjeta ? cuotasDeOrigen : nil
        cuotasEnPausa = esTarjeta ? nil : cuotasDeOrigen
        cuotasElegidas = initialCuotas
        note = draft.note
        transactionDate = draft.effectiveDate
        selectedAccount = draft.account
        selectedSubcategory = draft.subcategory
        // Marcado como transferencia (YAL-362): abre en ese modo, con la cuenta de enfrente que apuntó este teléfono. La
        // subcategoría de transferencia no se enseña ni se elige a mano.
        draftService.setContext(modelContext)
        isTransfer = draft.subcategory?.systemRole == .transfer
        counterpartyAccount = isTransfer ? draftService.transferCounterparty(of: draft) : nil
        if isTransfer { selectedSubcategory = nil }
        transferPartnerCandidate = nil
        // CSV-mirror SSOT via resolver + TagResolver.
        selectedTags = TagResolver.fetchOrEmpty(
            ids: draft.resolvedTagIDs(scheduleBackfill: true) ?? [],
            in: modelContext,
            errorContext: "InboxDraftEditSheet/prefill"
        )

        if let amt = draft.amount {
            amountString = AmountInputHelper.formatWithGrouping(abs(amt))
            isExpense = amt < 0
        } else {
            amountString = ""
            isExpense = true // Default to expense
        }

        gastoElegido = DraftService.gastoApuntado(de: draft, in: modelContext)
            .map { GastoElegidoEnBandeja($0, context: modelContext) }
        // El gasto elegido manda sobre la subcategoría que le pusiera un aviso unido después.
        if gastoElegido != nil { selectedSubcategory = nil }

        // Force expense in expenses-only mode (una devolución sigue siendo un ingreso: como gasto perdería la unión)
        if sessionState.isExpensesOnlyMode, gastoElegido == nil {
            isExpense = true
        }

        // Merchant Memory: suggest subcategory if not already set
        merchantSuggestedSubcategory = nil
        if !isTransfer && gastoElegido == nil && selectedSubcategory == nil && !note.trimmingCharacters(in: .whitespaces).isEmpty {
            let merchantService = MerchantMemoryService(modelContext: modelContext)
            let suggestion = merchantService.suggest(for: note, isExpense: isExpense)
            switch suggestion {
            case .suggest(let subcategory), .autoAssign(let subcategory):
                selectedSubcategory = subcategory
                merchantSuggestedSubcategory = subcategory
            case .none:
                break
            }
        }

        // La sugerencia en vivo solo mira lo que la persona escribe después (lote L09).
        lastSuggestedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        // Save initial values for change detection
        initialNote = note
        initialAmountString = amountString
        initialDate = transactionDate
        initialAccount = selectedAccount
        initialSubcategory = selectedSubcategory
        initialGasto = gastoDevuelto?.persistentModelID
        initialTags = selectedTags
        initialIsExpense = isExpense
        initialIsTransfer = isTransfer
        initialCounterparty = counterpartyAccount

        // El grupo guardado al «Dejar para después». Se confirma contra los grupos elegibles al resolverlos
        // (`reconcileRestoredGroup`): hasta entonces el botón «Compartido» no lo pinta (`chosenGroup` es nil).
        chosenGroupID = BandejaGrupoGuardadoLogic.restoredGroupID(from: draft.chosenGroupID)
        initialChosenGroupID = chosenGroupID
    }

    /// Con los grupos elegibles ya resueltos, el grupo guardado sigue solo si todavía se puede elegir; si no, el botón
    /// vuelve vacío. Si la persona no lo había tocado, el valor inicial se mueve con él: soltarlo no es un cambio suyo.
    private func reconcileRestoredGroup() {
        let reconciled = BandejaGrupoGuardadoLogic.reconciled(
            chosenGroupID, isExpense: isExpense, eligibleGroupIDs: Set(eligibleGroups.map(\.id)))
        guard reconciled != chosenGroupID else { return }
        if chosenGroupID == initialChosenGroupID { initialChosenGroupID = reconciled }
        chosenGroupID = reconciled
    }

    private func hasUnsavedChanges() -> Bool {
        // Compare current values with initial values
        if note != initialNote { return true }
        if amountString != initialAmountString { return true }
        if !Calendar.current.isDate(transactionDate, inSameDayAs: initialDate) { return true }
        if selectedAccount?.persistentModelID != initialAccount?.persistentModelID { return true }
        if selectedSubcategory?.persistentModelID != initialSubcategory?.persistentModelID { return true }
        if gastoDevuelto?.persistentModelID != initialGasto { return true }
        if isExpense != initialIsExpense { return true }
        if isTransfer != initialIsTransfer { return true }
        if counterpartyAccount?.persistentModelID != initialCounterparty?.persistentModelID { return true }
        if chosenGroupID != initialChosenGroupID { return true }
        if draft.sourceType == .bankStatement, cuotasElegidas != initialCuotas { return true }

        // Compare tags by ID
        let currentTagIDs = Set(selectedTags.map { $0.persistentModelID })
        let initialTagIDs = Set(initialTags.map { $0.persistentModelID })
        if currentTagIDs != initialTagIDs { return true }

        return false
    }

    private func saveDraft() {
        // Update draft properties from local state
        draft.note = note
        draft.amount = amount.map { isExpense ? -abs($0) : abs($0) }
        draft.date = transactionDate
        draft.account = selectedAccount
        draft.subcategory = selectedSubcategory
        draft.setTags(from: selectedTags)
        // El grupo elegido (o el guardado, si los elegibles aún no se resolvieron: `reconcileRestoredGroup` lo suelta si ya
        // no se puede elegir). Sin grupo, `nil`: el borrador es personal.
        draft.chosenGroupID = BandejaGrupoGuardadoLogic.storedValue(for: chosenGroupID)
        if draft.sourceType == .bankStatement {
            draft.evidence = CuotasDelBorrador.escribir(cuotasAlCerrar, en: draft.evidence)
        }

        draftService.setContext(modelContext)
        do {
            // La marca de transferencia (YAL-362): su subcategoría y la cuenta de enfrente, o se quita la que tuviera.
            try draftService.setTransferMark(
                on: draft, asTransfer: isTransfer, counterparty: counterpartyAccount, isOutflow: isExpense)
            DraftService.apuntarGasto(gastoDevuelto, en: draft)
            try draftService.saveDraft(draft)
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error saving draft: \(error)")
            #endif
        }
    }

    private func approveDraft() {
        // Dismiss keyboard to ensure all field values are committed
        dismissKeyboard()

        if isTransfer {
            approveAsTransfer()
            return
        }

        guard let account = selectedAccount else {
            approveErrorMessage = L10n.Inbox.errorNoAccount
            DS.Haptic.error()
            showApproveError = true
            return
        }

        if account.isArchived {
            approveErrorMessage = L10n.Inbox.errorArchivedAccount
            DS.Haptic.error()
            showApproveError = true
            return
        }

        guard let amt = amount else {
            approveErrorMessage = L10n.Inbox.errorNoAmount
            DS.Haptic.error()
            showApproveError = true
            return
        }

        guard hasCategory else {
            approveErrorMessage = L10n.Inbox.errorNoSubcategory
            DS.Haptic.error()
            showApproveError = true
            return
        }

        // Check for potential duplicate
        let finalAmount = isExpense ? -abs(amt) : abs(amt)
        if let duplicate = findDuplicateTransaction(amount: finalAmount, date: transactionDate, account: account) {
            duplicateTransaction = duplicate
            duplicateWarningMessage = InboxDuplicateCheck.warningMessage(naming: duplicate)
            showDuplicateWarning = true
            return
        }

        // No duplicate, proceed
        createTransactionAndApprove(skipDuplicateCheck: true)
    }

    private func createTransactionAndApprove(skipDuplicateCheck: Bool) {
        // «Crear de todas formas» del aviso de duplicado, sobre una transferencia.
        if isTransfer {
            commitTransfer(partner: nil)
            return
        }
        if let gasto = gastoDevuelto {
            commitRefund(of: gasto)
            return
        }
        guard let account = selectedAccount,
              let amt = amount,
              let subcategory = selectedSubcategory else { return }

        let finalAmount = isExpense ? -abs(amt) : abs(amt)

        // Calculate amount in preferred currency for charts/statistics
        let preferredCode = CurrencyDefaults.currentPreferred
        let outcome = currencyConverter.convertChecked(
            Decimal(finalAmount),
            from: account.currencyCode,
            to: preferredCode,
            on: transactionDate,
            context: modelContext
        )
        let amountInPreferred = outcome.amount
        let exchangeRate: Double
        if abs(finalAmount) > 0.0001 {
            exchangeRate = (amountInPreferred as NSDecimalNumber).doubleValue / finalAmount
        } else {
            exchangeRate = 1.0
        }

        let transaction = TransactionItem(
            date: transactionDate,
            amount: finalAmount,
            currencyCode: account.currencyCode
        )
        transaction.note = note.isEmpty ? nil : note
        AltaDeMovimiento.insertar(
            transaction, cuenta: account, categoria: subcategory.safeCategory, subcategoria: subcategory,
            etiquetas: selectedTags, en: modelContext)
        transaction.exchangeRate = abs(exchangeRate)
        transaction.amountInPreferredCurrency = (amountInPreferred as NSDecimalNumber).doubleValue
        transaction.preferredCurrencyCode = preferredCode
        transaction.isExchangeRateProvisional = !outcome.quality.isExact

        // Set nature override if user changed it
        if let need = selectedNeed, need != subcategory.need {
            transaction.needOverride = need.rawValue
        }

        // Las cuotas del chip (2A): el registro nace con ellas.
        let installmentsAction = CuotasChipLogic.accionAlGuardar(
            elegidas: cuotasElegidas, iniciales: nil, muestraChip: showsInstallmentsChip, teniaCuotas: false)
        if case .poner(let elegidas) = installmentsAction {
            if let cuotas = cuotasAlCerrar, cuotasGuardadas != nil {
                CompraEnCuotasService.escribir(cuotas, en: transaction)
            } else {
                CompraEnCuotasService.escribir(elegidas, en: transaction, yaGuardada: false)
            }
        }

        // Update draft with current values and mark as approved
        draft.note = note
        draft.amount = finalAmount
        draft.date = transactionDate
        draft.account = account
        draft.subcategory = subcategory
        DraftService.apuntarGasto(nil, en: draft)
        draft.setTags(from: selectedTags)
        // Aprobado como gasto personal: ya no lleva grupo (si lo tuviera, «Guardar» lo habría convertido).
        draft.chosenGroupID = nil
        draft.status = .approved
        draft.approvedTransaction = transaction
        draft.updatedAt = Date.now

        // Cache display values for when related objects might be deleted later
        draft.cachedAccountName = account.name
        draft.cachedSubcategoryName = subcategory.name
        draft.cachedCategoryColorHex = subcategory.safeCategory.colorHex
        draft.cachedSubcategoryIcon = subcategory.iconName ?? subcategory.safeCategory.iconName
        draft.cachedCurrencyCode = account.currencyCode

        // Update Merchant Memory
        if !note.trimmingCharacters(in: .whitespaces).isEmpty {
            let merchantService = MerchantMemoryService(modelContext: modelContext)
            let wasCorrection = merchantSuggestedSubcategory != nil &&
                merchantSuggestedSubcategory?.persistentModelID != subcategory.persistentModelID
            merchantService.updateMemory(
                merchantRaw: note,
                subcategory: subcategory,
                wasCorrection: wasCorrection,
                source: draft.sourceType
            )
        }

        // Update scheduled payment if this draft came from one
        ScheduledPaymentDraftService.handleDraftApproved(draft: draft, context: modelContext)
        let createsAnOwnRecord = DraftService.approvalCreatesAnOwnRecord(draft)

        do {
            try modelContext.save()
            if installmentsAction != .nada { CompraEnCuotasService.trasGuardar([transaction], context: modelContext) }
            WidgetDataCache.updateCache(context: modelContext)
            SessionState.shared.incrementDataVersion()
            // Telemetría del usuario nuevo (card 4b7h): el primer gasto o ingreso propio, si no era de prueba. Este
            // «Aprobar» crea el registro aquí mismo, sin pasar por `DraftService.approveDraft`.
            if createsAnOwnRecord { NewUserMetrics.created(.firstExpense) }

            // Prepare success view data
            approvedTransaction = transaction
            successData = InboxApproveSuccessData(
                date: transactionDate,
                accountName: account.name,
                accountColorHex: account.colorHex,
                note: note,
                amount: finalAmount,
                currencyCode: account.currencyCode,
                subcategoryName: subcategory.name,
                categoryName: subcategory.safeCategory.name,
                categoryColorHex: subcategory.safeCategory.colorHex,
                isExpense: isExpense
            )
            DS.Haptic.success()

            // «Aprobar y hacer recurrente»: sin pantalla de éxito; la hoja pasa al editor de recurrentes. La Bandeja
            // ya sabe que se aprobó (al cerrarse, se cierra si no quedan pendientes, como tras «Listo»).
            if approvesIntoRecurring {
                approvesIntoRecurring = false
                onApproved?()
                recurringRecord = transaction
                return
            }

            // Desde un pago planificado se vuelve a su detalle: ni pantalla de éxito ni «Aprobar siguiente» (L10-11). Empujado
            // desde «Esto leí», tampoco: la tarjeta ya dice «Guardado en …» y la hoja se cierra sola como al guardar ahí.
            if payNowTitle != nil || onBack != nil {
                onApproved?()
                close()
                return
            }
            // Show success view with animation
            dsWithAnimation(reduceMotion) {
                showSuccessView = true
            }
        } catch {
            #if DEBUG
            print("Error approving draft: \(error)")
            #endif
        }
    }

    /// «Guardar» de una devolución: el ingreso real queda unido a su gasto (`DraftService.approveDraftAsRefund`).
    private func commitRefund(of gasto: TransactionItem) {
        guard let account = selectedAccount, let amt = amount else { return }
        let refundName = DevolucionesEIngresoText.nombre(de: TarjetaDevolucionView.nombre(de: gasto))
        draft.note = note
        draft.amount = abs(amt)
        draft.date = transactionDate
        draft.account = account
        draft.setTags(from: selectedTags)

        draftService.setContext(modelContext)
        do {
            approvedTransaction = try draftService.approveDraftAsRefund(
                draft, of: gasto, currencyConverter: currencyConverter)
            successData = InboxApproveSuccessData(
                date: transactionDate,
                accountName: account.name,
                accountColorHex: account.colorHex,
                note: note,
                amount: abs(amt),
                currencyCode: account.currencyCode,
                subcategoryName: refundName,
                categoryName: "",
                categoryColorHex: Color.incomeAmountLightHex,
                isExpense: false
            )
            DS.Haptic.success()
            if payNowTitle != nil || onBack != nil {
                onApproved?()
                close()
                return
            }
            dsWithAnimation(reduceMotion) {
                showSuccessView = true
            }
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error approving refund: \(error)")
            #endif
            presentApproveError(error is DevolucionesService.Fallo
                ? DevolucionesEIngresoText.fallo
                : (error as? LocalizedError)?.errorDescription ?? L10n.Inbox.cannotApprove)
        }
    }

    /// «Guardar» de una transferencia (YAL-362): dos cuentas distintas y activas y un monto. Si la otra pierna también está
    /// pendiente en la Bandeja, pregunta antes si es la misma; si alguna pata ya parece guardada, avisa como siempre.
    private func approveAsTransfer() {
        guard let account = selectedAccount, let other = counterpartyAccount else {
            presentApproveError(L10n.Inbox.Transfer.counterpartyMissing)
            return
        }
        guard !account.isArchived, !other.isArchived else {
            presentApproveError(L10n.Inbox.errorArchivedAccount)
            return
        }
        guard account.persistentModelID != other.persistentModelID else {
            presentApproveError(L10n.UXL2.chooseTwoDifferentAccounts)
            return
        }
        guard let amt = amount else {
            presentApproveError(L10n.Inbox.errorNoAmount)
            return
        }
        let leg = DraftService.TransferLegFacts(
            account: account, amount: isExpense ? -abs(amt) : abs(amt), date: transactionDate, note: note)
        draftService.setContext(modelContext)

        if let partner = draftService.transferPartner(for: leg, of: draft, counterparty: other),
           let partnerAmount = partner.amount {
            transferPartnerCandidate = partner
            transferPartnerMessage = L10n.Inbox.Transfer.partnerMessage(
                appPreferences.currency(partnerAmount, currencyCode: other.currencyCode, forceSign: true), other.name)
            showTransferPartnerAlert = true
            return
        }

        // Alguna pata ya guardada: la suya en su cuenta o la de enfrente. Una lectura fallida deja guardar, como siempre.
        var twin = findDuplicateTransaction(amount: leg.amount, date: transactionDate, account: account)
        if twin == nil {
            do {
                twin = try draftService.transferCounterLegDuplicate(for: leg, counterparty: other)
            } catch {
                #if DEBUG
                print("InboxDraftEditSheet: Error checking transfer duplicates: \(error)")
                #endif
            }
        }
        if let twin {
            duplicateTransaction = twin
            duplicateWarningMessage = InboxDuplicateCheck.warningMessage(naming: twin)
            showDuplicateWarning = true
            return
        }
        commitTransfer(partner: nil)
    }

    private func presentApproveError(_ message: String) {
        approveErrorMessage = message
        DS.Haptic.error()
        showApproveError = true
    }

    /// Guarda la transferencia con la misma lógica que Nuevo registro (`DraftService.approveDraftAsTransfer`). Con
    /// `partner`, la otra pierna sale de Pendientes con la otra pata.
    private func commitTransfer(partner: InboxDraft?) {
        transferPartnerCandidate = nil
        guard let account = selectedAccount, let other = counterpartyAccount, let amt = amount else { return }
        let finalAmount = isExpense ? -abs(amt) : abs(amt)
        draft.note = note
        draft.amount = finalAmount
        draft.date = transactionDate
        draft.account = account
        draft.chosenGroupID = nil
        DraftService.apuntarGasto(nil, en: draft)
        draft.setTags(from: selectedTags)

        draftService.setContext(modelContext)
        do {
            let transaction = try draftService.approveDraftAsTransfer(
                draft, counterparty: other, partner: partner, currencyConverter: currencyConverter)
            let source = isExpense ? account : other
            let destination = isExpense ? other : account
            approvedTransaction = transaction
            successData = InboxApproveSuccessData(
                date: transactionDate,
                accountName: "\(source.name) → \(destination.name)",
                accountColorHex: source.colorHex,
                note: note,
                amount: abs(amt),
                currencyCode: account.currencyCode,
                subcategoryName: "",
                categoryName: "",
                categoryColorHex: "",
                isExpense: isExpense,
                isTransfer: true
            )
            DS.Haptic.success()
            if payNowTitle != nil || onBack != nil {
                onApproved?()
                close()
                return
            }
            dsWithAnimation(reduceMotion) {
                showSuccessView = true
            }
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error approving transfer: \(error)")
            #endif
            presentApproveError((error as? LocalizedError)?.errorDescription ?? L10n.Inbox.cannotApprove)
        }
    }

    /// Busca un registro ya guardado que parezca el mismo pago. El criterio es el de toda la Bandeja
    /// (`InboxDuplicateCheck`); aquí una lectura fallida deja guardar, como siempre: la persona está mirando el borrador.
    private func findDuplicateTransaction(amount: Double, date: Date, account: Account) -> TransactionItem? {
        do {
            return try InboxDuplicateCheck.findDuplicate(
                amount: amount, date: date, account: account, fromSource: draft.sourceType, in: modelContext
            )
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error checking duplicates: \(error)")
            #endif
            return nil
        }
    }

    /// «Separar» (Bandeja sin duplicados, lote 2): cada fuente unida vuelve como pendiente aparte y este borrador recupera
    /// sus valores (`InboxArrivalJoin.separate`), y quedan marcados como distintos entre sí. Cierra la hoja: lo que
    /// enseña salió del borrador antes de separar. Si sostenía un pago planificado (lote 4, `plannedID`, leído antes: el
    /// borrador puede irse al separar), lo separado tampoco vuelve como «¿Es tu pago X?».
    private func separateJoinedSources() {
        let plannedID = draft.sourceScheduledPaymentID.flatMap(UUID.init(uuidString:))
        guard let separated = InboxArrivalJoin.separate(draft, context: modelContext) else {
            DS.Haptic.error()
            return
        }
        // Lo que la persona acaba de separar no vuelve a la lista como «¿Es el mismo gasto?» (lote 3, Paso 0 D4).
        InboxSameExpenseDistinct.markDistinct([draft] + separated)
        if let plannedID { InboxPlannedDistinct.markDistinct(separated, paymentID: plannedID) }
        DS.Haptic.success()
        sessionState.incrementDataVersion()
        dismiss()
    }

    private func rejectDraft() {
        // Save current selections to draft before rejecting
        // (so they persist if draft is returned to pending later)
        draft.account = selectedAccount
        draft.subcategory = selectedSubcategory
        draft.setTags(from: selectedTags)
        draft.note = note
        if let amt = amount {
            draft.amount = isExpense ? -abs(amt) : abs(amt)
        }
        draft.date = transactionDate
        DraftService.apuntarGasto(gastoDevuelto, en: draft)

        draftService.setContext(modelContext)
        do {
            try draftService.rejectDraft(draft)
            // Descartar desde el editor, una vez hecho (card C4; mapa de `DS.Haptic`).
            DS.Haptic.warning()
            close()
            showDiscardedNotice()
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error rejecting draft: \(error)")
            #endif
        }
    }

    /// «Lo moviste a Archivados · Deshacer» (UX 2.2 · L4-5). Sobrevive al cierre del editor: desde la voz, la persona
    /// vuelve al Panel y el aviso le dice dónde quedó el gasto. «Deshacer» lo devuelve a pendientes.
    private func showDiscardedNotice() {
        let draft = draft
        let draftService = draftService
        let context = modelContext
        DraftDiscardUndoNotice.show {
            // Si en esos segundos se borró o cambió de estado por otro camino, no hay nada que deshacer.
            guard !draft.isDeleted, draft.status == .rejected else { return }
            draftService.setContext(context)
            do {
                // La Bandeja abierta lo vuelve a enseñar sola: su lista lee el estado de cada borrador.
                try draftService.returnToPending(draft)
                // Deshacer, solo si de verdad se deshizo (card C3; mapa de `DS.Haptic`).
                DS.Haptic.success()
            } catch {
                #if DEBUG
                print("InboxDraftEditSheet: Error undoing discard: \(error)")
                #endif
            }
        }
    }

    /// Mes entero («17 de octubre»): la abreviatura termina en punto en español y con el punto de la frase salía
    /// «17 oct.. Está» (medido en el simulador).
    private static let discardedDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current
        formatter.setLocalizedDateFormatFromTemplate("dMMMM")
        return formatter
    }()

    /// Devuelve el descartado a pendientes con lo editado (UX 2.2 · L4-9).
    private func returnToPending() {
        saveDraft()
        draftService.setContext(modelContext)
        do {
            try draftService.returnToPending(draft)
            close()
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error returning draft to pending: \(error)")
            #endif
        }
    }

    /// Cerrar el editor: empujado desde «Esto leí», volver a lo leído; presentado, cerrar su hoja.
    private func close() {
        if let onBack {
            onBack()
        } else {
            dismiss()
        }
    }

    /// ‹ de «Ver todo»: lo editado se queda en el borrador (como los chips de la tarjeta, que guardan al momento) y se
    /// vuelve a lo leído.
    private func goBack() {
        dismissKeyboard()
        if initialStatus == .pending, hasUnsavedChanges() {
            saveDraft()
        }
        close()
    }

    private func deleteDraftPermanently() {
        draftService.setContext(modelContext)
        do {
            try draftService.deleteDraft(draft)
            DS.Haptic.warning()
            close()
        } catch {
            #if DEBUG
            print("InboxDraftEditSheet: Error deleting draft: \(error)")
            #endif
        }
    }
}

#Preview {
    InboxDraftEditSheet(draft: InboxDraft())
        .modelContainer(for: [InboxDraft.self, Account.self, Category.self, Tag.self], inMemory: true)
        .environment(SceneNavigation())
}

/// La hoja de la cuenta de enfrente y la pregunta «¿Es la otra parte de esta transferencia?» del editor del borrador
/// (YAL-362). Va aparte por el presupuesto del type-checker del CI: como mucho tres modificadores.
struct InboxTransferPresentations: ViewModifier {
    @Binding var showsCounterpartySelector: Bool
    @Binding var showsPartnerAlert: Bool
    let partnerMessage: String
    let counterpartySheet: AnyView
    let onSameTransfer: () -> Void
    let onDistinct: () -> Void
    let onCancel: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showsCounterpartySelector) { counterpartySheet }
            .alert(L10n.Inbox.Transfer.partnerTitle, isPresented: $showsPartnerAlert) {
                Button(L10n.Inbox.Transfer.partnerYes) { onSameTransfer() }
                    .accessibilityIdentifier("inbox_transfer_partner_yes")
                Button(L10n.Inbox.Transfer.partnerNo) { onDistinct() }
                    .accessibilityIdentifier("inbox_transfer_partner_no")
                Button(L10n.Common.cancel, role: .cancel) { onCancel() }
            } message: {
                Text(partnerMessage)
            }
    }
}
