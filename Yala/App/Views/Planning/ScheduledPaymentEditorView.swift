//
//  ScheduledPaymentEditorView.swift
//  Yala
//
//  Editor sheet for creating and editing scheduled payments
//

import SwiftData
import SwiftUI

struct ScheduledPaymentPrefill {
    let transactionType: String
    let amount: String
    let note: String
    let account: Account?
    let subcategory: Subcategory?
    let tagIDs: Set<PersistentIdentifier>
    let needOverride: SubcategoryNeed?
    let currencyCode: String
    let transactionDate: Date
    /// El nombre del pago. `nil`: la descripción del registro, como desde «Hacer recurrente › Más opciones…». Desde un
    /// registro ya guardado sin nota, su subcategoría (`RecurringFromRecordLogic.paymentName`).
    var name: String? = nil
    /// Desde «Pagos que se repiten» (encargo del 17-nov): lo que dedujo el historial. Por defecto, lo de un registro
    /// (cada mes, el día del registro, pago fijo y recurrente).
    var recurrenceType: RecurrenceType? = nil
    /// El día del mes que se guarda si no es el de `transactionDate` (cobros el 31 y próximo el 30 de noviembre).
    var dayOfMonth: Int? = nil
    var isSubscription: Bool = false
    var isVariableAmount: Bool = false
    /// Desde un gasto de grupo («Reusar», encargo del 21-nov): el pago nace compartido con ese grupo y su reparto.
    var group: ScheduledPaymentGroupPrefill? = nil
}

/// Un pago compartido ya decidido: el grupo, la moneda, el TOTAL de la factura y el reparto, tal como lo guarda
/// `ScheduledPayment` (valor crudo por participante según el modo). Quién paga no se guarda: se elige al registrar cada
/// pago desde la Bandeja (decisión de Jürgen del 21-nov, opción A).
struct ScheduledPaymentGroupPrefill: Equatable {
    let groupZoneID: String
    let currencyCode: String
    let totalAmount: Double
    let splitType: SplitType
    let participantIDs: [UUID]
    let values: [UUID: Double]
}

struct ScheduledPaymentEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scaledAmountSize: CGFloat = 28 // A11Y-DT: @ScaledMetric
    @Environment(EntityDeletionService.self) private var deletionService
    @Environment(SessionState.self) private var sessionState

    @State private var viewModel = ScheduledPaymentEditorViewModel()

    @Environment(AppPreferences.self) private var appPreferences

    let payment: ScheduledPayment?
    let defaultCategory: String?
    var onDelete: (() -> Void)?
    let prefill: ScheduledPaymentPrefill?
    let onSaved: ((UUID) -> Void)?
    /// Quien abre el editor vibra él el éxito del guardado (Nuevo registro, al cerrarse con su aviso): aquí no se repite.
    let hostVibratesOnSave: Bool
    /// Lo respondido en el asistente antes de tocar «Usar formulario» (encargo del 17-nov). Con él, el formulario
    /// arranca relleno y la X o el gesto de bajar preguntan antes de tirarlo.
    let wizardPrefill: ScheduledPaymentWizardPrefill?
    @State private var showDiscardWizard = false
    /// Abierto como préstamo del banco («Agregar préstamo»): la fila «Es un préstamo» arranca encendida. Editar un
    /// préstamo la enciende también, por sus datos.
    let startsAsLoan: Bool

    // MARK: - Préstamo del banco (YAL-393)

    /// La fila «Es un préstamo»: esconde frecuencia y «Cambia cada vez» y enseña lo del préstamo.
    @State private var esPrestamo = false
    @State private var prestamo = PrestamoBorrador()
    /// El pago ya era un préstamo al abrirlo: apagar la fila pregunta antes.
    @State private var eraPrestamo = false
    @State private var preguntaQuitarPrestamo = false
    /// Se confirmó «Dejarlo como recurrente»: el apagado de la fila ya no vuelve a preguntar.
    @State private var quitandoPrestamo = false
    /// El calendario del préstamo tal como se abrió (`PrestamoBancoLogic.alGuardar`): sin cambios, un préstamo terminado
    /// no se reactiva por cambiarle el nombre.
    @State private var prestamoAlAbrir: PrestamoBancoLogic.Calendario?

    // Error state
    @State private var showSaveError = false

    // Basic Info
    @State private var name: String = ""
    @State private var amount: String = ""
    @State private var note: String = ""

    // Type
    @State private var transactionType: String = "expense"
    @State private var paymentCategory: PaymentCategory = .recurring
    @State private var isSubscription: Bool = false
    /// Logo de suscripción (card 9nn7, 2.3): `nil` = automático por el nombre, `SubscriptionBrandCatalog.noneID` =
    /// quitado, o el id del servicio elegido.
    @State private var brandLogoID: String?
    /// Logo propio: la foto del pago ya reducida (`PagoLogoPropioFoto`). `nil` = sin foto.
    @State private var customLogoData: Data?
    /// Lo que tenía el pago al abrir el editor: el logo se guarda solo si la persona lo cambió aquí, así no pisa una foto
    /// que llegó de otro teléfono con el editor abierto (lo cazó el revisor del gate, 2026-11-20).
    @State private var loadedBrandLogoID: String?
    @State private var loadedCustomLogoData: Data?
    @State private var showLogoPicker = false

    // Classification
    @State private var selectedAccount: Account?
    @State private var selectedSubcategory: Subcategory?
    @State private var selectedTags: Set<PersistentIdentifier> = []

    // Nature override
    @State private var selectedNeed: SubcategoryNeed?

    // Recurrence
    @State private var isRecurring: Bool = true
    @State private var recurrenceType: RecurrenceType = .monthly
    @State private var recurrenceInterval: Int = 1
    @State private var paymentDate: Date = Calendar.current.startOfDay(for: Date.now)  // For one-time or start date
    @State private var dayOfMonth: Int = 1
    @State private var selectedWeekdays: Set<Int> = [2]  // Default Monday (2)
    @State private var yearlyMonth: Int = 1
    @State private var yearlyDay: Int = 1
    @State private var endDate: Date? = nil
    @State private var hasEndDate: Bool = false

    // Notifications
    @State private var notifyOnDueDate: Bool = true
    @State private var notifyDaysBefore: Int = 3

    // Amount type
    @State private var isVariableAmount: Bool = false

    // Status
    @State private var isActive: Bool = true

    // Preview
    @State private var previewDates: [Date] = []

    // Sheet states
    @State private var showAccountSheet = false
    @State private var showCategoriesSheet = false
    @State private var showDeleteConfirmation = false

    // MARK: - Group Shared Expense State (F3)
    /// Toggle "¿Es un gasto compartido?". Al ON, el pago genera un gasto de grupo (no una TX personal).
    @State private var isGroupExpense: Bool = false
    @State private var availableGroups: [SplitGroup] = []
    /// Los que se pueden ELEGIR: los disponibles en los que sigues activo (21-nov). `availableGroups` sigue siendo el
    /// que casa la zona de un pago ya guardado, para no perder el grupo al editarlo.
    @State private var selectableGroups: [SplitGroup] = []
    @State private var selectedGroup: SplitGroup?
    @State private var groupMembers: [SplitMember] = []
    /// VM transitorio del gasto de grupo — SOLO alimenta `GroupSplitSelectorView`.
    /// NUNCA se le llama `save()` aquí (crearía un SplitExpense prematuro).
    @State private var splitExpenseVM: GroupExpenseViewModel?
    @State private var splitCurrency: CurrencyCode = .usd
    /// Config de división extraída del VM al cerrar el sheet — alimenta resumen + guardado.
    @State private var splitConfigType: SplitType = .equal
    @State private var splitParticipantIDs: [UUID] = []
    @State private var splitValues: [UUID: Double] = [:]
    @State private var splitMyShare: Double = 0
    @State private var splitConfigured: Bool = false
    @State private var showGroupPicker = false
    @State private var showSplitCurrencyPicker = false
    @State private var showSplitSheet = false
    /// El permiso de notificaciones al guardar el primer pago (UX 2.2 · L5-14).
    @State private var showNotificationPrimer = false
    @State private var isFinishingSave = false
    /// «Más opciones» desplegado (UX 2.2 · L10-4): compartido, suscripción, avisos, nota, etiquetas, fin y activo.
    @State private var showMoreOptions = false
    /// Tras tocar ✓ con algo pendiente: los campos que faltan se marcan (L10-4).
    @State private var highlightMissing = false
    /// Sube en cada ✓ con algo pendiente: el `ScrollViewReader` lleva al primer campo que falta.
    @State private var missingFieldScrollToken = 0

    // Focus state
    @FocusState private var isNameFieldFocused: Bool
    @FocusState private var isAmountFieldFocused: Bool
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var amountSelection: TextSelection?
    @FocusState private var isNoteFieldFocused: Bool

    private var today: Date {
        Calendar.current.startOfDay(for: Date.now)
    }

    init(
        payment: ScheduledPayment?,
        defaultCategory: String? = nil,
        onDelete: (() -> Void)? = nil,
        prefill: ScheduledPaymentPrefill? = nil,
        onSaved: ((UUID) -> Void)? = nil,
        hostVibratesOnSave: Bool = false,
        wizardPrefill: ScheduledPaymentWizardPrefill? = nil,
        startsAsLoan: Bool = false
    ) {
        self.payment = payment
        self.defaultCategory = defaultCategory
        self.onDelete = onDelete
        self.prefill = prefill
        self.onSaved = onSaved
        self.hostVibratesOnSave = hostVibratesOnSave
        self.wizardPrefill = wizardPrefill
        self.startsAsLoan = startsAsLoan
    }

    var body: some View {
        NavigationStack {
            editorScrollView
                .navigationTitle(editorTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { editorToolbar }
                .modifier(EditorSheets(
                    showCategoriesSheet: $showCategoriesSheet,
                    selectedSubcategory: $selectedSubcategory,
                    transactionType: transactionType,
                    showGroupPicker: $showGroupPicker,
                    availableGroups: selectableGroups,
                    selectedGroupID: selectedGroup?.id ?? UUID(),
                    memberCount: { activeMemberCount(for: $0) },
                    onSelectGroup: { selectGroup($0) },
                    showSplitCurrencyPicker: $showSplitCurrencyPicker,
                    splitCurrency: $splitCurrency,
                    showSplitSheet: $showSplitSheet,
                    splitExpenseVM: splitExpenseVM,
                    onSplitSheetDismiss: { extractSplitConfigFromVM() }
                ))
                .onChange(of: splitCurrency) { _, newCode in
                    applySplitCurrency(newCode)
                }
                .onAppear { handleOnAppear() }
                .modifier(RecurrencePreviewObservers(
                    isRecurring: isRecurring,
                    recurrenceType: recurrenceType,
                    recurrenceInterval: recurrenceInterval,
                    paymentDate: paymentDate,
                    dayOfMonth: dayOfMonth,
                    selectedWeekdays: selectedWeekdays,
                    yearlyMonth: yearlyMonth,
                    yearlyDay: yearlyDay,
                    hasEndDate: hasEndDate,
                    endDate: endDate,
                    onDismissKeyboard: { dismissEditorKeyboard() },
                    onUpdatePreview: { updatePreviewDates() }
                ))
                .onChange(of: isSubscription) { _, new in paymentCategory = new ? .subscription : .recurring }
                .onChange(of: showCategoriesSheet) { _, isPresenting in
                    if isPresenting { dismissEditorKeyboard() }
                }
                .modifier(EditorAlerts(
                    deleteAlertTitle: deleteAlertTitle,
                    showDeleteConfirmation: $showDeleteConfirmation,
                    onConfirmDelete: { deletePayment() },
                    saveErrorFlag: viewModel.showSaveError,
                    showSaveError: $showSaveError,
                    onDismissSaveError: { viewModel.dismissSaveError() }
                ))
                .modifier(PrestamoQuitarPresentacion(
                    esPrestamo: esPrestamo,
                    pregunta: $preguntaQuitarPrestamo,
                    cuotaTexto: prestamoCuotaTexto,
                    alCambiar: { prestamoCambio($0) },
                    alConfirmarQuitar: { confirmarQuitarPrestamo() }
                ))
                .notificationPrimerSheet(isPresented: $showNotificationPrimer, context: .scheduledPayment) {
                    dismiss()
                }
        }
    }

    private var editorTitle: String {
        if esPrestamo { return payment == nil ? Cuotas24Text.prestamoNewTitle : Cuotas24Text.prestamoEditTitle }
        return payment == nil
            ? NSLocalizedString("scheduled.new", comment: "")
            : NSLocalizedString("scheduled.edit", comment: "")
    }

    /// «¿Eliminar «Matrícula»?» (L10-15): nombra el pago. El mensaje dice que los registros se quedan.
    private var deleteAlertTitle: String {
        L10n.UXL10.deleteTitle(payment?.name ?? name)
    }

    private var editorScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                editorContent
                    .dismissKeyboardOnTap()
            }
            .onChange(of: missingFieldScrollToken) { _, _ in
                guard let target = firstMissingField else { return }
                dsWithAnimation(reduceMotion) { proxy.scrollTo(target, anchor: .center) }
            }
        }
        .scrollViewGlassEdges()
        .scrollDismissesKeyboard(.interactively)
        .yalaScreenBackground(.subtle)
        .modifier(ScheduledWizardDiscardPresentation(isActive: wizardPrefill != nil, isPresented: $showDiscardWizard) {
            dismiss()
        })
    }

    @ToolbarContentBuilder
    private var editorToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                if wizardPrefill != nil { showDiscardWizard = true } else { dismiss() }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            // Siempre tocable (L10-4): con algo pendiente no guarda, lleva al campo que falta y lo marca. El ✓ gris no
            // hacía nada ni decía qué faltaba. VoiceOver lo sigue diciendo con el hint.
            YalaSaveButton(action: saveOrRevealMissing, disabledHint: saveMissingHint,
                           accessibilityID: esPrestamo ? "prestamo_editor_save" : "toolbar_save_button")
                .accessibilityHint(saveMissingHint)
        }
    }

    private func handleOnAppear() {
        viewModel.setContext(modelContext, deletionService: deletionService)
        loadAvailableGroups()
        loadPaymentData()
        applyNewPaymentDefaults()
        if sessionState.isExpensesOnlyMode {
            transactionType = "expense"
        }
        // Con lo respondido en el asistente, el nombre ya viene: sin teclado de entrada.
        if payment == nil && prefill == nil && wizardPrefill == nil {
            Task {
                try? await Task.sleep(for: .milliseconds(500))
                isNameFieldFocused = true
            }
        }
        updatePreviewDates()
    }

    // MARK: - Editor Content

    /// UX 2.2 · L10-4 B (Jürgen, 2026-10-15, «abierto a rediseñar para simplificar»): arriba solo lo que define el
    /// pago —nombre, monto, subcategoría, cuenta (la última usada) y cuándo (hoy por defecto)— con una línea que lo
    /// resume; lo demás, plegado en «Más opciones». Un pago se crea sin desplazarse.
    private var editorContent: some View {
        VStack(spacing: DS.Spacing.xxl) {
            // Sin banner «¿Qué es un pago planificado?» (UX 2.2 · L5-6, opción A): Planificación ya lo explica.
            if muestraFilaPrestamo {
                prestamoToggleSection
            }
            basicInfoSection
            if esPrestamo {
                PrestamoFormularioSecciones(
                    borrador: $prestamo,
                    moneda: selectedAccount?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue,
                    cuentaNombre: selectedAccount?.name,
                    esNuevo: payment == nil,
                    marcaFalta: highlightMissing
                )
                .id(EditorField.loan)
            }
            classificationSection
            if showsGroupExpenseSection && !esPrestamo {
                groupExpenseConfigSection
            }
            if !esPrestamo {
                recurrenceSection
            }
            moreOptionsSection
            if payment != nil {
                deleteSection
            }
        }
        .padding(.vertical, DS.Spacing.xxl)
    }

    // MARK: - Basic Information Section

    private var basicInfoSection: some View {
        SectionBox(title: NSLocalizedString("scheduled.editor.basic.info", comment: "")) {
            VStack(spacing: DS.Spacing.none) {
                // Transaction Type (Income/Expense) — oculto en gasto compartido (siempre gasto)
                if !sessionState.isExpensesOnlyMode && !isGroupExpense && !esPrestamo {
                    // Con nombre para VoiceOver, sin rótulo visible: los selectores de esta pantalla se leían sin
                    // nombre (lote 04 de mejoras necesarias 2.3).
                    Picker(L10n.Transaction.type, selection: $transactionType) {
                        Text(NSLocalizedString("transaction.type.expense", comment: "")).tag("expense")
                        Text(NSLocalizedString("transaction.type.income", comment: "")).tag("income")
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .accessibilityLabel(L10n.Transaction.type)
                    .padding()
                }

                SubsectionDivider()

                // Name Field
                HStack(spacing: DS.Spacing.md) {
                    // Con un servicio conocido, su logo en lugar del icono genérico: así se ve que se propuso.
                    if let logo = resolvedLogo {
                        SubscriptionBrandBadge(logo: logo, diameter: DS.Icon.badgeSmall)
                            // Id propio: la lista de debajo de la hoja tiene los suyos con el mismo servicio.
                            .accessibilityIdentifier("scheduled_editor_brand_badge_\(logo.id)")
                    } else {
                        Image(systemName: "textformat")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    TextField(
                        NSLocalizedString("scheduled.editor.name.placeholder", comment: ""),
                        text: $name
                    )
                    .textContentType(.name)
                    .focused($isNameFieldFocused)
                    // Préstamo: el id del formulario propio de antes, que siguen usando sus pruebas.
                    .accessibilityIdentifier(esPrestamo ? "prestamo_editor_name" : "scheduled_name_field")
                    missingBadge(name.isEmpty)
                }
                .padding()
                .id(EditorField.name)

                SubsectionDivider()
                logoRow

                // Un préstamo no escribe su monto aquí: la cuota sale del préstamo (abajo).
                if !esPrestamo {
                SubsectionDivider()

                // Amount Field
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: DS.Spacing.xs) {
                        if isGroupExpense {
                            Text("\(L10n.Scheduled.GroupExpense.totalHint) · \(splitCurrency.rawValue)")
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                        } else if let account = selectedAccount {
                            // La divisa que se guarda: la del prellenado mientras la cuenta sea la suya.
                            Text(prefillCurrency ?? account.currencyCode)
                                .font(DS.Typography.caption)
                                .foregroundStyle(.secondary)
                        }
                        TextField("0.00", text: $amount, selection: $amountSelection)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: scaledAmountSize, weight: .bold))
                            .accessibilityIdentifier("scheduled_amount_field")
                            .foregroundStyle(transactionType == "income" ? Color.electricIndigo : .primary)
                            .focused($isAmountFieldFocused)
                            .onChange(of: isAmountFieldFocused) { _, isFocused in
                                if isFocused && (amount == "0" || amount == "0.00" || amount == "0,00") {
                                    amount = ""
                                }
                                if !isFocused { amountSelection = nil }
                                if !isFocused && !amount.isEmpty {
                                    let value = AmountInputHelper.parseDecimal(amount)
                                    amount = AmountInputHelper.formatWithGrouping(value)
                                }
                            }
                            .onChange(of: amount) { _, newValue in
                                // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                                guard let reformatted = AmountInputHelper.reformatKeepingCaret(
                                    newValue, selection: amountSelection) else { return }
                                amount = reformatted.text
                                if isAmountFieldFocused { amountSelection = reformatted.selection }
                            }
                        missingBadge(amount.isEmpty || AmountInputHelper.parseDecimal(amount) <= 0)
                    }
                }
                .padding()
                .id(EditorField.amount)
                }

            }
        }
    }

    // MARK: - Más opciones (L10-4)

    /// Lo que no define el pago, plegado: monto estimado, nota, etiquetas, suscripción, avisos, fecha de fin y «Activo».
    /// Antes iba entre el nombre y la cuenta, y lo obligatorio quedaba fuera de pantalla. «¿Es un gasto compartido?» salió
    /// de aquí el 21-nov: encendido abajo, sus campos obligatorios aparecían arriba sin que se notara.
    private var moreOptionsSection: some View {
        VStack(spacing: DS.Spacing.none) {
            Button {
                dsWithAnimation(reduceMotion) { showMoreOptions.toggle() }
            } label: {
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundStyle(.secondary)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    Text(L10n.UXL10.moreOptions)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(DS.Typography.indicator)
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(showMoreOptions ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(showMoreOptions ? .isSelected : [])
            .accessibilityIdentifier("scheduled_more_options")

            if showMoreOptions {
                // Préstamo: sin «Cambia cada vez», suscripción, fecha de fin (es la última cuota) ni «Activo» (lo decide
                // el calendario: `PrestamoBancoLogic.alGuardar`).
                if !esPrestamo {
                    SubsectionDivider()
                    variableAmountRow
                }
                SubsectionDivider()
                noteRow
                if !isGroupExpense {
                    SubsectionDivider()
                    tagsContent
                }
                if !esPrestamo {
                    SubsectionDivider()
                    subscriptionToggle
                }
                SubsectionDivider()
                notificationRows
                if isRecurring && !esPrestamo {
                    SubsectionDivider()
                    endDateSection
                }
                if !esPrestamo {
                    SubsectionDivider()
                    activeToggle
                }
            }
        }
        .solidCard()
    }

    private var variableAmountRow: some View {
        Toggle(isOn: $isVariableAmount) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "plusminus")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Scheduled.VariableAmount.toggle)
                    if isVariableAmount {
                        Text(L10n.Scheduled.VariableAmount.helper)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
    }

    private var noteRow: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "note.text")
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)
            TextField(
                NSLocalizedString("scheduled.editor.note.placeholder", comment: ""),
                text: $note
            )
            .focused($isNoteFieldFocused)
        }
        .padding()
    }

    private var activeToggle: some View {
        Toggle(isOn: $isActive) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(L10n.Scheduled.Editor.active)
            }
        }
        .padding()
    }

    private var groupExpenseToggle: some View {
        Toggle(isOn: $isGroupExpense) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "person.2")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Scheduled.GroupExpense.toggle)
                    if isGroupExpense {
                        Text(L10n.Scheduled.GroupExpense.toggleHelper)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding()
        .accessibilityIdentifier("scheduled_group_expense_toggle")
        .onChange(of: isGroupExpense) { _, on in
            if on {
                transactionType = "expense"   // gasto compartido = siempre gasto
                loadAvailableGroups()
            }
        }
    }

    // MARK: - Logo del comercio (cards 9nn7 y logos reales, 2.3)

    private var resolvedLogo: PaymentLogo? {
        // El logo propio gana (encargo del 2026-11-20).
        if let customLogoData, let photo = PhotoIntake.image(from: customLogoData, maxEdge: PagoLogoPropioFoto.lado) {
            return PaymentLogo(photo: photo, paymentName: name)
        }
        return PaymentLogoResolver.resolve(storedID: brandLogoID, name: name)
    }

    /// La fila «Logo» sale en todo pago, también en uno compartido (8-dic-2026): el logo es del pago planificado de la
    /// persona y no viaja al gasto del grupo. Desde el logo propio (2026-11-20) sirve también al pago cuyo comercio no
    /// está en el banco.
    private var logoRowValue: String {
        MerchantLogoRowValue.text(brandLogoID: brandLogoID, hasCustomPhoto: customLogoData != nil, paymentName: name)
    }

    /// Con cientos de comercios, elegir es una hoja con buscador (`MerchantLogoPickerSheet`), no un menú.
    private var logoRow: some View {
        Button {
            showLogoPicker = true
        } label: {
            HStack(spacing: DS.Spacing.md) {
                // Préstamo (YAL-395): la fila es «Logo del banco» y abre el selector de bancos.
                Image(systemName: esPrestamo ? "building.columns" : "seal")
                    .foregroundStyle(Color(.secondaryLabel))
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(esPrestamo ? BancoLogoText.titulo : L10n.Scheduled.logoTitle)
                    .foregroundStyle(Color(.label))
                Spacer(minLength: DS.Spacing.sm)
                Text(esPrestamo
                     ? BancoLogoCatalogo.valorFila(brandLogoID: brandLogoID, tieneFoto: customLogoData != nil, nombre: name)
                     : logoRowValue)
                    .foregroundStyle(Color(.secondaryLabel))
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(Color(.tertiaryLabel))
                    .accessibilityHidden(true)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scheduled_logo_row")
        .sheet(isPresented: $showLogoPicker) {
            if esPrestamo {
                BancoLogoPickerSheet(brandLogoID: $brandLogoID, customLogoData: $customLogoData, paymentName: name,
                                     accountName: selectedAccount?.name)
            } else {
                MerchantLogoPickerSheet(brandLogoID: $brandLogoID, customLogoData: $customLogoData, paymentName: name)
            }
        }
    }

    private var subscriptionToggle: some View {
        Toggle(isOn: $isSubscription) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(NSLocalizedString("scheduled.is.subscription", comment: ""))
            }
        }
        .padding()
    }

    // MARK: - Group Shared Expense Config Section (F3)

    /// «¿Es un gasto compartido?» y, encendido, sus filas justo debajo (Grupo → Moneda → División), en la misma caja
    /// (encargo del 21-nov). Sale si tienes algún grupo activo o si el pago ya es compartido: sin grupos no hay nada que
    /// elegir. Reusa GroupPickerSheet / CurrencyPickerSheet / GroupSplitSelectorView sin modificarlas.
    private var groupExpenseConfigSection: some View {
        SectionBox(title: L10n.Scheduled.GroupExpense.sectionTitle) {
            VStack(spacing: DS.Spacing.none) {
                groupExpenseToggle
                if isGroupExpense {
                    SubsectionDivider()
                    groupRow
                    missingLine(selectedGroup == nil, L10n.AsistentePagoPlanificado.faltaGrupo)
                    SubsectionDivider()
                    splitCurrencyRow
                    SubsectionDivider()
                    splitDivisionRow
                    missingLine(selectedGroup != nil && (!splitConfigured || splitParticipantIDs.isEmpty),
                                L10n.AsistentePagoPlanificado.faltaDivision)
                }
            }
        }
    }

    private var showsGroupExpenseSection: Bool {
        isGroupExpense || !selectableGroups.isEmpty
    }

    /// Tras tocar ✓ con algo pendiente, lo que falta en esa fila, dicho debajo de ella.
    @ViewBuilder
    private func missingLine(_ isMissing: Bool, _ text: String) -> some View {
        if highlightMissing && isMissing {
            Label(text, systemImage: "exclamationmark.circle")
                .font(DS.Typography.caption)
                .foregroundStyle(Color.hotPink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                .padding(.bottom, DS.Spacing.sm)
                .accessibilityIdentifier("scheduled_missing_line")
        }
    }

    private var groupRow: some View {
        Button {
            loadAvailableGroups()
            showGroupPicker = true
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "person.2.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                Text(L10n.Scheduled.GroupExpense.groupRow)
                    .foregroundStyle(.primary)
                Spacer()
                if let group = selectedGroup {
                    Text(group.name)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(NSLocalizedString("common.select", comment: ""))
                        .foregroundStyle(Color.hotPink.opacity(0.8))
                }
                Image(systemName: "chevron.right")
                    .font(DS.Typography.indicator)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(missingRowTint(selectedGroup == nil))
        .id(EditorField.group)
        .accessibilityIdentifier("scheduled_group_row")
    }

    private var splitCurrencyRow: some View {
        Button {
            showSplitCurrencyPicker = true
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "coloncurrencysign.circle")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                Text(L10n.Scheduled.GroupExpense.currencyRow)
                    .foregroundStyle(.primary)
                Spacer()
                Text(splitCurrency.rawValue)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.indicator)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(selectedGroup == nil)
        .accessibilityIdentifier("scheduled_split_currency_row")
    }

    private var splitDivisionRow: some View {
        Button {
            openSplitSheet()
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "chart.pie.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                Text(L10n.Scheduled.GroupExpense.divisionRow)
                    .foregroundStyle(.primary)
                Spacer()
                if splitConfigured {
                    Text(splitSummaryText)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .multilineTextAlignment(.trailing)
                } else {
                    Text(NSLocalizedString("common.select", comment: ""))
                        .foregroundStyle(Color.hotPink.opacity(0.8))
                }
                Image(systemName: "chevron.right")
                    .font(DS.Typography.indicator)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(selectedGroup == nil)
        .background(missingRowTint(selectedGroup != nil && (!splitConfigured || splitParticipantIDs.isEmpty)))
        .id(EditorField.division)
        .accessibilityIdentifier("scheduled_split_division_row")
    }

    /// Resumen "Entre N · {modo} · Tu parte S/X" para la fila División.
    private var splitSummaryText: String {
        let count = splitParticipantIDs.count
        let mode = splitConfigType.shortName
        // Con «Monto estimado», «≈» también en tu parte: es el mismo número que la frase de abajo marca.
        let share = appPreferences.currency(splitMyShare, currencyCode: splitCurrency.rawValue,
                                            isEstimate: isVariableAmount)
        return L10n.Scheduled.GroupExpense.splitSummary(count, mode, share)
    }

    // MARK: - Classification Section

    private var classificationSection: some View {
        SectionBox(title: NSLocalizedString("scheduled.editor.classification", comment: "")) {
            VStack(spacing: DS.Spacing.none) {
                subcategoryRow
                SubsectionDivider()
                accountRow
            }
        }
    }

    /// Cuentas disponibles para el picker. En gasto compartido, filtradas a la moneda elegida.
    private var accountOptions: [Account] {
        // Tarjeta con varias divisas (entrega 3): cada línea justo detrás de su tarjeta, no donde caiga por nombre. Un menú
        // no se sangra; el nombre de la línea («Visa · USD») ya dice de qué tarjeta es. El pago se guarda en la divisa de
        // la cuenta elegida, y su borrador pasa por `ScheduledPaymentDraftService.draftAccount`.
        guard isGroupExpense else {
            let active = viewModel.activeAccounts
            let roles = AccountLineLogic.resolve(active.map { AccountLineNode($0) })
            return AccountCardLogic.cards(active, roles: roles, id: \.shortcutID, currencyCode: \.currencyCode)
                .flatMap(\.members)
        }
        return viewModel.activeAccounts.filter { $0.currencyCode == splitCurrency.rawValue }
    }

    private var accountRow: some View {
        Menu {
            ForEach(accountOptions) { account in
                Button {
                    selectedAccount = account
                } label: {
                    HStack {
                        Text(account.name)
                        if selectedAccount?.persistentModelID == account.persistentModelID {
                            Image(systemName: "checkmark")
                        }
                    }
                }
                .accessibilityIdentifier("scheduled_account_option_\(account.name)")
            }
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "creditcard")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)

                Text(NSLocalizedString("scheduled.editor.account", comment: ""))
                    .foregroundStyle(.primary)

                Spacer()

                if let account = selectedAccount {
                    HStack(spacing: DS.Spacing.xs) {
                        Circle()
                            .fill(Color(hex: account.colorHex))
                            .frame(width: 10, height: 10)
                        Text(account.name)
                            .foregroundStyle(.secondary)
                    }
                } else if isGroupExpense {
                    // En un pago compartido la cuenta es solo un prefill: no hace falta para guardar (L10-16).
                    Text(L10n.UXL10.optional)
                        .foregroundStyle(.secondary)
                } else {
                    Text(highlightMissing ? L10n.UXL10.missing : NSLocalizedString("common.select", comment: ""))
                        .foregroundStyle(Color.hotPink.opacity(0.8))
                }

                if !accountOptions.isEmpty {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(DS.Typography.indicator)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(accountOptions.isEmpty ? L10n.Accessibility.createAccountFirst : "")
        .accessibilityIdentifier("scheduled_account_menu")
        .disabled(accountOptions.isEmpty)
        .background(missingRowTint(selectedAccount == nil && !isGroupExpense))
        .id(EditorField.account)
    }

    private var subcategoryRow: some View {
        Button {
            showCategoriesSheet = true
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "tag")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)

                Text(NSLocalizedString("scheduled.editor.subcategory", comment: ""))
                    .foregroundStyle(.primary)

                Spacer()

                if let subcategory = selectedSubcategory {
                    HStack(spacing: DS.Spacing.xs) {
                        Image(systemName: subcategory.iconName ?? "tag.fill")
                            .font(DS.Typography.caption)
                            .foregroundStyle(Color(hex: subcategory.colorHex ?? subcategory.safeCategory.colorHex))
                        Text(subcategory.name)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(highlightMissing ? L10n.UXL10.missing : NSLocalizedString("common.select", comment: ""))
                        .foregroundStyle(Color.hotPink.opacity(0.8))
                }

                Image(systemName: "chevron.right")
                    .font(DS.Typography.indicator)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(missingRowTint(selectedSubcategory == nil && !isGroupExpense))
        .id(EditorField.subcategory)
        .accessibilityIdentifier("scheduled_subcategory_row")
    }

    private var tagsContent: some View {
        FilterChipsSection(
            icon: "number",
            title: NSLocalizedString("settings.tags", comment: ""),
            status: selectedTagsText,
            items: viewModel.activeTags,
            showEmptyPlaceholder: true
        ) { tag in
            tagChip(tag)
        }
    }

    private func tagChip(_ tag: Tag) -> some View {
        let isSelected = selectedTags.contains(tag.persistentModelID)

        return Button {
            if isSelected {
                selectedTags.remove(tag.persistentModelID)
            } else {
                selectedTags.insert(tag.persistentModelID)
            }
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: tag.iconName)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(isSelected ? .white : Color(hex: tag.colorHex))

                Text(tag.name)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(isSelected ? .white : .primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.sm)
            .background(
                Capsule()
                    .fill(isSelected ? Color(hex: tag.colorHex) : Color(.tertiarySystemFill))
            )
        }
        .buttonStyle(.plain)
    }

    private var selectedTagsText: String {
        if selectedTags.isEmpty {
            return NSLocalizedString("filters.none", comment: "")
        }
        return "\(selectedTags.count)"
    }

    private var maxInterval: Int {
        switch recurrenceType {
        case .daily: return 30
        case .weekly: return 12
        case .monthly: return 12
        case .yearly: return 5
        }
    }

    // MARK: - Recurrence Section

    private var recurrenceSection: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                Text(L10n.UXL10.when)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thSecondaryText)
                InfoHintButton(
                    title: L10n.Scheduled.Help.title,
                    message: L10n.Scheduled.Help.message
                )
            }
            .padding(.leading, DS.Spacing.sm)

            VStack(spacing: DS.Spacing.none) {
                // One-time vs Recurring toggle
                Picker(L10n.UXL10.when, selection: $isRecurring) {
                    Text(NSLocalizedString("scheduled.recurrence.onetime", comment: "")).tag(false)
                    Text(NSLocalizedString("scheduled.recurrence.recurring", comment: "")).tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .accessibilityLabel(L10n.UXL10.when)
                // Sin este id el control es INALCANZABLE desde automatización: un `Picker`
                // segmentado no aparece como elemento tapeable en el árbol de accesibilidad (sale
                // como texto), y targetear por el rótulo está prohibido porque está localizado.
                // Bloqueó el QA de las notificaciones de pagos el 2026-08-14: para que el pago
                // venza HOY hay que elegir "Una sola vez" —el default es repetición mensual con
                // `dayOfMonth = 1`, o sea que el primer vencimiento cae el día 1 del mes que
                // viene—, y sin poder tocarlo el escenario entero se queda sin montar.
                // Los dos segmentos se alcanzan por índice sobre este id (0 = una sola vez).
                .accessibilityIdentifier("scheduled_recurrence_picker")
                .padding()

                SubsectionDivider()

                if !isRecurring {
                    // ONE-TIME: Just payment date
                    paymentDateRow
                } else {
                    // RECURRING: Interval + Type + conditional fields
                    recurrenceIntervalRow

                    SubsectionDivider()

                    // Conditional fields based on recurrence type
                    switch recurrenceType {
                    case .daily:
                        // Nothing extra needed
                        EmptyView()
                    case .weekly:
                        weekdaySelector
                        SubsectionDivider()
                    case .monthly:
                        dayOfMonthPicker
                        SubsectionDivider()
                    case .yearly:
                        yearlyDatePicker
                        SubsectionDivider()
                    }

                    // Start date
                    startDateRow
                }

                // «S/ 45.00 cada mes, el día 14. Primer pago: hoy.» (L10-4): explica la recurrencia sin pasos extra.
                if let summary = scheduleSummary {
                    SubsectionDivider()
                    Text(summary)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .accessibilityIdentifier("scheduled_schedule_summary")
                }
            }
            .solidCard()
        }
    }

    private var paymentDateRow: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "calendar")
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(NSLocalizedString("scheduled.payment.date", comment: ""))
                .foregroundStyle(.primary)

            Spacer()

            DateFieldButton(
                date: $paymentDate,
                minDate: (payment == nil && prefill == nil) ? today : .distantPast,
                title: NSLocalizedString("scheduled.payment.date", comment: "")
            )
        }
        .padding()
    }

    private var recurrenceIntervalRow: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "repeat")
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(NSLocalizedString("scheduled.every", comment: ""))
                .foregroundStyle(.primary)

            Spacer()

            Picker(NSLocalizedString("scheduled.every", comment: ""), selection: $recurrenceInterval) {
                ForEach(1...maxInterval, id: \.self) { num in
                    Text("\(num)").tag(num)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 60)
            .onChange(of: recurrenceType) {
                // Clamp interval when switching to a type with lower max
                if recurrenceInterval > maxInterval {
                    recurrenceInterval = maxInterval
                }
            }

            Picker(L10n.Scheduled.Detail.frequency, selection: $recurrenceType) {
                ForEach(RecurrenceType.allCases) { type in
                    Text(recurrenceInterval == 1 ? type.localizedNameSingular : type.localizedNamePlural)
                        .tag(type)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        .padding()
    }

    private var weekdaySelector: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "calendar.day.timeline.left")
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)

                Text(NSLocalizedString("scheduled.which.days", comment: ""))
                    .foregroundStyle(.primary)
            }

            // Weekday chips
            HStack(spacing: DS.Spacing.sm) {
                ForEach(weekdayOptions, id: \.value) { weekday in
                    weekdayChip(weekday)
                }
            }
        }
        .padding()
    }

    private var weekdayOptions: [(value: Int, short: String)] {
        [
            (1, NSLocalizedString("weekday.short.sunday", comment: "")),
            (2, NSLocalizedString("weekday.short.monday", comment: "")),
            (3, NSLocalizedString("weekday.short.tuesday", comment: "")),
            (4, NSLocalizedString("weekday.short.wednesday", comment: "")),
            (5, NSLocalizedString("weekday.short.thursday", comment: "")),
            (6, NSLocalizedString("weekday.short.friday", comment: "")),
            (7, NSLocalizedString("weekday.short.saturday", comment: ""))
        ]
    }

    private func weekdayChip(_ weekday: (value: Int, short: String)) -> some View {
        let isSelected = selectedWeekdays.contains(weekday.value)

        return Button {
            if isSelected {
                // Don't allow deselecting if it's the only one
                if selectedWeekdays.count > 1 {
                    selectedWeekdays.remove(weekday.value)
                }
            } else {
                selectedWeekdays.insert(weekday.value)
            }
        } label: {
            Text(weekday.short)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(isSelected ? theme.onAccent : .primary)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(isSelected ? theme.accent : Color.clear)
                )
                .glassEffect(isSelected ? .clear : .regular.interactive(), in: .circle)
                .frame(height: DS.Button.actionSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(weekday.short)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dayOfMonthPicker: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "number")
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(NSLocalizedString("scheduled.editor.day.of.month", comment: ""))
                .foregroundStyle(.primary)

            Spacer()

            Picker(NSLocalizedString("scheduled.editor.day.of.month", comment: ""), selection: $dayOfMonth) {
                ForEach(1...31, id: \.self) { day in
                    Text("\(day)").tag(day)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            // Hermano del id del selector de recurrencia: es la otra vía para que un pago
            // recurrente venza HOY (poner aquí el día de hoy) y tampoco era alcanzable.
            .accessibilityIdentifier("scheduled_day_of_month_picker")
        }
        .padding()
    }

    private var yearlyDatePicker: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "calendar")
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(NSLocalizedString("scheduled.yearly.date", comment: ""))
                .foregroundStyle(.primary)

            Spacer()

            // Month picker
            Picker(L10n.Scheduled.Recurrence.month, selection: $yearlyMonth) {
                ForEach(1...12, id: \.self) { month in
                    Text(monthName(month)).tag(month)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)

            // Day picker
            Picker(L10n.Scheduled.Recurrence.day, selection: $yearlyDay) {
                ForEach(1...daysInMonth(yearlyMonth), id: \.self) { day in
                    Text("\(day)").tag(day)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        .padding()
    }

    private static let monthSymbolFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale.current
        return f
    }()

    private func monthName(_ month: Int) -> String {
        return Self.monthSymbolFormatter.monthSymbols[month - 1]
    }

    private func daysInMonth(_ month: Int) -> Int {
        switch month {
        case 2: return 29  // Allow 29 for leap years
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    private var startDateRow: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "calendar.badge.plus")
                .foregroundStyle(.secondary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(NSLocalizedString("scheduled.start.date", comment: ""))
                .foregroundStyle(.primary)

            Spacer()

            DateFieldButton(
                date: $paymentDate,
                minDate: (payment == nil && prefill == nil) ? today : .distantPast,
                title: NSLocalizedString("scheduled.start.date", comment: "")
            )
        }
        .padding()
    }

    private var endDateSection: some View {
        VStack(spacing: DS.Spacing.none) {
            // Toggle for end date
            Toggle(isOn: $hasEndDate) {
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "calendar.badge.minus")
                        .foregroundStyle(.secondary)
                        .frame(width: 24)
                        .accessibilityHidden(true)

                    Text(NSLocalizedString("scheduled.has.end.date", comment: ""))
                }
            }

            .padding()

            if hasEndDate {
                SubsectionDivider()

                HStack(spacing: DS.Spacing.md) {
                    Spacer()
                        .frame(width: 24 + DS.Spacing.md)

                    Text(NSLocalizedString("scheduled.end.date", comment: ""))
                        .foregroundStyle(.primary)

                    Spacer()

                    DateFieldButton(
                        date: Binding(
                            get: { endDate ?? Calendar.current.date(byAdding: .year, value: 1, to: paymentDate) ?? paymentDate },
                            set: { endDate = $0 }
                        ),
                        minDate: paymentDate,
                        title: NSLocalizedString("scheduled.end.date", comment: "")
                    )
                }
                .padding()
            }
        }
    }

    // MARK: - Recurrence Preview

    private func updatePreviewDates() {
        let weekdaysStr = selectedWeekdays.sorted().map { String($0) }.joined(separator: ",")
        let effectiveEndDate = hasEndDate ? endDate : nil
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: isRecurring,
            recurrenceType: recurrenceType.rawValue,
            recurrenceInterval: recurrenceInterval,
            nextDueDate: paymentDate,
            createdAt: payment?.createdAt ?? Date.now,
            endDate: effectiveEndDate,
            dayOfMonth: recurrenceType == .monthly ? dayOfMonth : nil,
            selectedWeekdays: recurrenceType == .weekly ? weekdaysStr : nil,
            yearlyMonth: recurrenceType == .yearly ? yearlyMonth : nil,
            yearlyDay: recurrenceType == .yearly ? yearlyDay : nil
        )

        let calendar = Calendar.current
        let now = Date.now
        var allDates: [Date] = []
        for offset in 0...2 {
            if let month = calendar.date(byAdding: .month, value: offset, to: now) {
                allDates.append(contentsOf: ScheduledPaymentDateCalculator.paymentDatesInMonth(params: params, month: month))
            }
        }
        previewDates = Array(Set(allDates)).sorted().prefix(5).map { $0 }
    }

    // MARK: - Notifications Section

    private var notificationRows: some View {
            VStack(spacing: DS.Spacing.none) {
                // Notify on due date
                Toggle(isOn: $notifyOnDueDate) {
                    HStack(spacing: DS.Spacing.md) {
                        Image(systemName: "bell")
                            .foregroundStyle(.secondary)
                            .frame(width: 24)
                            .accessibilityHidden(true)

                        Text(NSLocalizedString("scheduled.notify.on.due", comment: ""))
                    }
                }

                .padding()

                SubsectionDivider()

                // Notify days before
                HStack(spacing: DS.Spacing.md) {
                    Image(systemName: "bell.badge")
                        .foregroundStyle(.secondary)
                        .frame(width: 24)
                        .accessibilityHidden(true)

                    Text(NSLocalizedString("scheduled.notify.days.before", comment: ""))
                        .foregroundStyle(.primary)

                    Spacer()

                    Picker(NSLocalizedString("scheduled.notify.days.before", comment: ""), selection: $notifyDaysBefore) {
                        Text(NSLocalizedString("common.disabled", comment: "")).tag(0)
                        Text("1").tag(1)
                        Text("2").tag(2)
                        Text("3").tag(3)
                        Text("5").tag(5)
                        Text("7").tag(7)
                        Text("14").tag(14)
                        Text("30").tag(30)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                .padding()
            }
    }

    // MARK: - Delete Section

    private var deleteSection: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            HStack {
                Spacer()
                Text(NSLocalizedString("scheduled.delete", comment: ""))
                    .font(DS.Typography.bodyBold)
                Spacer()
            }
            .padding(.vertical, DS.Spacing.lg)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .fill(DS.Semantic.errorBackgroundSubtle)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                    .stroke(DS.Semantic.errorBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(DS.Semantic.errorForeground)
        .accessibilityIdentifier("scheduled_editor_delete")
        .padding(.top, DS.Spacing.lg)
    }

    // MARK: - Group Shared Expense Helpers (F3)

    /// Carga los grupos disponibles (no archivados ni ocultos) para el picker.
    private func loadAvailableGroups() {
        let descriptor = FetchDescriptor<SplitGroup>(
            predicate: #Predicate { !$0.isArchived && !$0.isHiddenForAll },
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            availableGroups = try modelContext.fetch(descriptor)
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditor: error fetching groups: \(error)")
            #endif
            availableGroups = []
        }
        // En un grupo del que saliste el pago no genera su borrador (`groupGateDecision`): no se ofrece.
        selectableGroups = availableGroups.filter { AsistenteRepartoPuente.soyMiembroActivo(de: $0, in: modelContext) }
    }

    /// Conteo de miembros activos de un grupo (subtítulo del picker).
    private func activeMemberCount(for group: SplitGroup) -> Int {
        let zone = group.cloudKitZoneID
        let descriptor = FetchDescriptor<SplitMember>(
            predicate: #Predicate { $0.groupZoneID == zone && $0.status == "active" }
        )
        do {
            return try modelContext.fetchCount(descriptor)
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditor: error counting active members: \(error)")
            #endif
            return 0
        }
    }

    private func selectGroup(_ group: SplitGroup) {
        selectedGroup = group
        loadGroupMembers(for: group)
        resetSplitConfig()
        // Setear splitCurrency puede disparar `.onChange` → applySplitCurrency (idempotente).
        splitCurrency = CurrencyCode(rawValue: group.currencyCode) ?? .usd
        buildTransientVM()
        // Cuenta prefill incompatible con la moneda del grupo → limpiar.
        if let account = selectedAccount, account.currencyCode != splitCurrency.rawValue {
            selectedAccount = nil
        }
    }

    /// Un pago compartido ya decidido (desde un gasto de grupo, o desde el asistente): grupo, moneda, total y reparto. La
    /// división se recalcula con el VM transitorio, así la parte propia sale del mismo cálculo que el selector. Un grupo
    /// que ya no está entre los disponibles deja el interruptor encendido y la fila «Grupo» por elegir.
    private func applyGroupPrefill(_ group: ScheduledPaymentGroupPrefill) {
        isGroupExpense = true
        transactionType = TransactionType.expense.rawValue
        selectedTags = []
        amount = AmountInputHelper.formatWithGrouping(group.totalAmount)
        splitCurrency = CurrencyCode(rawValue: group.currencyCode) ?? .usd
        if availableGroups.isEmpty { loadAvailableGroups() }
        guard let match = availableGroups.first(where: { $0.cloudKitZoneID == group.groupZoneID }) else { return }
        selectedGroup = match
        loadGroupMembers(for: match)
        splitConfigType = group.splitType
        splitParticipantIDs = group.participantIDs
        splitValues = group.values
        buildTransientVM()
        applyStoredConfigToVM()
        extractSplitConfigFromVM()
        if let account = selectedAccount, account.currencyCode != splitCurrency.rawValue {
            selectedAccount = nil
        }
    }

    private func loadGroupMembers(for group: SplitGroup) {
        do {
            groupMembers = try GroupService.shared.fetchMembers(for: group, context: modelContext)
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditor: error fetching members: \(error)")
            #endif
            groupMembers = []
        }
    }

    /// Instancia el VM transitorio que alimenta `GroupSplitSelectorView`. SOLO captura config
    /// — nunca se le llama `save()`.
    private func buildTransientVM() {
        guard let group = selectedGroup else { splitExpenseVM = nil; return }
        let lookup = Dictionary(
            groupMembers.map { ($0.id.uuidString, $0.resolvedDisplayName) },
            uniquingKeysWith: { first, _ in first }
        )
        let vm = GroupExpenseViewModel(group: group, members: groupMembers, memberNameLookup: lookup)
        vm.setContext(modelContext)
        vm.currencyCode = splitCurrency.rawValue
        vm.amountString = amount   // el campo del editor = total de la factura
        splitExpenseVM = vm
    }

    private func openSplitSheet() {
        guard selectedGroup != nil else { return }
        if splitExpenseVM == nil { buildTransientVM() }
        splitExpenseVM?.amountString = amount
        splitExpenseVM?.currencyCode = splitCurrency.rawValue
        if splitConfigured { applyStoredConfigToVM() }
        showSplitSheet = true
    }

    private func applySplitCurrency(_ code: CurrencyCode) {
        guard isGroupExpense, selectedGroup != nil else { return }
        // Ya sincronizado (p.ej. onChange disparado por selectGroup) → no-op.
        if splitExpenseVM?.currencyCode == code.rawValue { return }
        resetSplitConfig()
        buildTransientVM()
        if let account = selectedAccount, account.currencyCode != code.rawValue {
            selectedAccount = nil
        }
    }

    /// Lee la config elegida del VM al cerrar el sheet → @State (resumen + guardado).
    /// Guarda el valor CRUDO por modo (%/monto/partes) para reconstruir la división.
    private func extractSplitConfigFromVM() {
        guard let vm = splitExpenseVM else { return }
        vm.purgeEmptyParticipants()   // quien no recibió valor no participa (modos ≠ equal)
        splitConfigType = vm.splitType
        splitParticipantIDs = vm.selectedMemberIDs.compactMap { UUID(uuidString: $0) }

        var values: [UUID: Double] = [:]
        for id in vm.selectedMemberIDs {
            guard let uuid = UUID(uuidString: id) else { continue }
            switch vm.splitType {
            case .equal: break
            case .exact: values[uuid] = AmountInputHelper.parseDecimal(vm.exactAmounts[id] ?? "")
            case .percentage: values[uuid] = AmountInputHelper.parseDecimal(vm.percentages[id] ?? "")
            case .shares: values[uuid] = AmountInputHelper.parseDecimal(vm.sharesCounts[id] ?? "")
            }
        }
        splitValues = values

        // Mi parte = monto efectivo del current user (lo que se guarda en `amount`).
        if let myID = vm.currentUserMemberID {
            splitMyShare = vm.effectiveAmountsByID[myID] ?? 0
        } else {
            splitMyShare = 0
        }
        splitConfigured = !splitParticipantIDs.isEmpty && vm.isSharesBalanced && vm.currentUserMemberID != nil
    }

    /// Aplica la config guardada al VM (al reabrir el sheet en edición).
    private func applyStoredConfigToVM() {
        guard let vm = splitExpenseVM else { return }
        vm.splitType = splitConfigType
        vm.selectedMemberIDs = Set(splitParticipantIDs.map { $0.uuidString })
        vm.exactAmounts = [:]; vm.percentages = [:]; vm.sharesCounts = [:]
        var percentages: [(id: String, percentage: Double)] = []
        for (uuid, value) in splitValues {
            let id = uuid.uuidString
            switch splitConfigType {
            case .exact: vm.exactAmounts[id] = AmountInputHelper.formatWithGrouping(value)
            case .percentage: percentages.append((id: id, percentage: value))
            case .shares: vm.sharesCounts[id] = String(Int(value.rounded()))
            case .equal: break
            }
        }
        // Que sumen 100 al reabrir: «Porcentaje» se exige al céntimo desde el lote 02 de mejoras necesarias de 2.3.
        if !percentages.isEmpty { vm.loadPercentages(percentages) }
    }

    private func resetSplitConfig() {
        splitConfigured = false
        splitParticipantIDs = []
        splitValues = [:]
        splitMyShare = 0
        splitConfigType = .equal
    }

    // MARK: - Lo que falta (L10-4)

    /// Los campos a los que lleva el ✓ cuando falta algo.
    enum EditorField: Hashable {
        case name, amount, subcategory, account, group, division, loan
    }

    /// El primero que falta, en el orden de la pantalla.
    private var firstMissingField: EditorField? {
        if esPrestamo {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .name }
            if prestamoDatos == nil { return .loan }
            return selectedAccount == nil ? .account : nil
        }
        if name.isEmpty { return .name }
        if amount.isEmpty || AmountInputHelper.parseDecimal(amount) <= 0 { return .amount }
        if isGroupExpense {
            if selectedGroup == nil { return .group }
            if !splitConfigured || splitParticipantIDs.isEmpty { return .division }
            return nil
        }
        if selectedSubcategory == nil { return .subcategory }
        if selectedAccount == nil { return .account }
        return nil
    }

    /// Con todo, guarda. Con algo pendiente, marca lo que falta y lleva al primero (y al teclado si es un texto).
    private func saveOrRevealMissing() {
        guard !canSave, let missing = firstMissingField else {
            savePayment()
            return
        }
        highlightMissing = true
        missingFieldScrollToken += 1
        DS.Haptic.error()
        switch missing {
        case .name: isNameFieldFocused = true
        case .amount: isAmountFieldFocused = true
        default: dismissEditorKeyboard()
        }
    }

    /// «Falta» junto a un campo de texto vacío, solo tras tocar ✓.
    @ViewBuilder
    private func missingBadge(_ isMissing: Bool) -> some View {
        if highlightMissing && isMissing {
            Text(L10n.UXL10.missing)
                .font(DS.Typography.captionSmall)
                .foregroundStyle(Color.hotPink)
                .accessibilityIdentifier("scheduled_missing_badge")
        }
    }

    /// Un fondo rosa suave en la fila que falta, solo tras tocar ✓.
    private func missingRowTint(_ isMissing: Bool) -> Color {
        highlightMissing && isMissing ? Color.hotPink.opacity(0.10) : Color.clear
    }

    // MARK: - Línea resumen (L10-4)

    /// «S/ 45.00 cada mes, el día 14. Primer pago: hoy.» Sin monto todavía, no hay frase que resumir.
    private var scheduleSummary: String? {
        let value = AmountInputHelper.parseDecimal(amount)
        guard value > 0 else { return nil }
        let code = isGroupExpense
            ? splitCurrency.rawValue
            : (selectedAccount?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue)
        let amountText = appPreferences.currency(value, currencyCode: code, forceFullPrecision: true, isEstimate: isVariableAmount)
        guard isRecurring else {
            return L10n.UXL10.summaryOnce(amountText, ScheduledPaymentDateText.dayMonthLong(paymentDate))
        }
        let weekdaysStr = selectedWeekdays.sorted().map { String($0) }.joined(separator: ",")
        let first = ScheduledPaymentEditorViewModel.firstDueDate(
            start: paymentDate, recurrenceType: recurrenceType, recurrenceInterval: recurrenceInterval,
            dayOfMonth: dayOfMonth, weekdays: weekdaysStr, yearlyMonth: yearlyMonth, yearlyDay: yearlyDay,
            endDate: hasEndDate ? endDate : nil
        )
        let cadence: String
        switch recurrenceType {
        case .daily: cadence = L10n.UXL10.cadenceDaily(interval: recurrenceInterval)
        case .weekly: cadence = L10n.UXL10.cadenceWeekly(interval: recurrenceInterval)
        case .monthly: cadence = L10n.UXL10.cadenceMonthly(interval: recurrenceInterval, day: dayOfMonth)
        case .yearly:
            var components = DateComponents()
            components.month = yearlyMonth
            components.day = yearlyDay
            components.year = 2024 // bisiesto: el 29 de febrero también tiene nombre
            let date = Calendar.current.date(from: components) ?? paymentDate
            cadence = L10n.UXL10.cadenceYearly(interval: recurrenceInterval, date: ScheduledPaymentDateText.dayMonthLong(date))
        }
        return L10n.UXL10.summaryRecurring(amountText, cadence, summaryDate(first))
    }

    /// «hoy» o «1 de noviembre».
    private func summaryDate(_ date: Date) -> String {
        Calendar.current.isDateInToday(date) ? L10n.UXL10.today : ScheduledPaymentDateText.dayMonthLong(date)
    }

    // MARK: - Valores por defecto de un pago nuevo (L10-4)

    /// Hoy por defecto (el día del mes, el día de la semana y la fecha anual de hoy, no el día 1) y la última cuenta
    /// usada. Antes arrancaba en «Cada 1 Mes, Día del mes 1» aunque hoy fuera 14, y el primer pago caía el mes que viene
    /// sin decirlo.
    private func applyNewPaymentDefaults() {
        guard payment == nil else { return }
        // Lo respondido en el asistente ya trae su día (el sugerido también es hoy).
        if prefill == nil && wizardPrefill == nil {
            let calendar = Calendar.current
            let now = Date.now
            dayOfMonth = calendar.component(.day, from: now)
            selectedWeekdays = [calendar.component(.weekday, from: now)]
            yearlyMonth = calendar.component(.month, from: now)
            yearlyDay = calendar.component(.day, from: now)
        }
        if selectedAccount == nil {
            let last = viewModel.lastUsedAccount()
            // En un pago compartido, solo si es de la moneda del gasto (como al elegir el grupo).
            if !isGroupExpense || last?.currencyCode == splitCurrency.rawValue {
                selectedAccount = last
            }
        }
    }

    /// Desde un registro, la divisa del importe que enseñaba su pantalla, sin convertir, mientras la cuenta sea la suya
    /// (card 4k2q: un gasto de 50 USD en una cuenta en soles creaba un pago de 50 PEN). La misma para enseñar y guardar.
    private var prefillCurrency: String? {
        prefill.flatMap { prefill in
            prefill.account?.persistentModelID == selectedAccount?.persistentModelID ? prefill.currencyCode : nil
        }
    }

    // MARK: - Validation

    private var canSave: Bool {
        if esPrestamo {
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && prestamoDatos != nil
                && selectedAccount != nil
        }
        guard !name.isEmpty,
              !amount.isEmpty,
              AmountInputHelper.parseDecimal(amount) > 0 else { return false }
        if isGroupExpense {
            // Gasto compartido: exige grupo + división válida. Cuenta y subcategoría son prefill
            // opcional (el bridge/form las resuelve al aprobar).
            return selectedGroup != nil && splitConfigured && !splitParticipantIDs.isEmpty
        }
        return selectedAccount != nil && selectedSubcategory != nil
    }

    /// VoiceOver del ✓ apagado: lo que falta de verdad. Decía «Crea al menos una cuenta y una categoría» aunque las
    /// hubiera y faltara elegirlas, o faltara el nombre.
    private var saveMissingHint: String {
        guard !canSave else { return "" }
        if esPrestamo { return Cuotas24Text.prestamoMissing }
        var missing: [String] = []
        if name.isEmpty { missing.append(NSLocalizedString("scheduled.editor.name.placeholder", comment: "")) }
        if amount.isEmpty || AmountInputHelper.parseDecimal(amount) <= 0 { missing.append(L10n.Common.amount) }
        if isGroupExpense {
            if selectedGroup == nil { missing.append(L10n.Scheduled.GroupExpense.groupRow) }
            if !splitConfigured || splitParticipantIDs.isEmpty { missing.append(L10n.Scheduled.GroupExpense.divisionRow) }
        } else {
            if selectedAccount == nil { missing.append(L10n.Scheduled.Editor.account) }
            if selectedSubcategory == nil { missing.append(L10n.Scheduled.Editor.subcategory) }
        }
        guard !missing.isEmpty else { return "" }
        return L10n.Scheduled.Editor.saveMissing(missing.formatted(.list(type: .and).locale(AppLocale.current)))
    }

    // MARK: - Data Management

    private func loadPaymentData() {
        // Set default category from tab if creating new
        if payment == nil, let defaultCat = defaultCategory {
            paymentCategory = PaymentCategory(rawValue: defaultCat) ?? .recurring
        }
        if payment == nil && startsAsLoan {
            esPrestamo = true
        }

        // Lo respondido en el asistente de «Nuevo pago planificado».
        if payment == nil, let wizardPrefill {
            applyWizardPrefill(wizardPrefill)
            return
        }

        // Pre-fill from transaction data (when creating from "Save as Recurring")
        if payment == nil, let prefill = prefill {
            let calendar = Calendar.current
            // Desde «Hacer recurrente › Más opciones…» el nombre es la descripción del registro (UX 2.2 · L2-15).
            name = prefill.name ?? prefill.note.trimmingCharacters(in: .whitespacesAndNewlines)
            amount = prefill.amount
            note = prefill.note
            transactionType = prefill.transactionType
            selectedAccount = prefill.account
            selectedSubcategory = prefill.subcategory
            selectedTags = prefill.tagIDs
            selectedNeed = prefill.needOverride
            paymentDate = calendar.startOfDay(for: prefill.transactionDate)
            dayOfMonth = calendar.component(.day, from: prefill.transactionDate)
            // El día de la semana del registro: con precarga se quedaba en lunes (L2-15).
            selectedWeekdays = [calendar.component(.weekday, from: prefill.transactionDate)]
            yearlyMonth = calendar.component(.month, from: prefill.transactionDate)
            yearlyDay = calendar.component(.day, from: prefill.transactionDate)
            if let recurrence = prefill.recurrenceType { recurrenceType = recurrence }
            if let day = prefill.dayOfMonth { dayOfMonth = day }
            if prefill.isSubscription {
                isSubscription = true
                paymentCategory = .subscription
            }
            isVariableAmount = prefill.isVariableAmount
            if let group = prefill.group { applyGroupPrefill(group) }
            return
        }

        guard let payment = payment else { return }

        name = payment.name
        amount = AmountInputHelper.formatWithGrouping(payment.amount)
        note = payment.note ?? ""
        transactionType = payment.transactionType
        paymentCategory = PaymentCategory(rawValue: payment.paymentCategory) ?? .recurring
        isSubscription = paymentCategory == .subscription
        brandLogoID = payment.brandLogoID
        customLogoData = payment.customLogoData
        loadedBrandLogoID = payment.brandLogoID
        loadedCustomLogoData = payment.customLogoData
        selectedAccount = payment.account
        selectedSubcategory = payment.subcategory
        // CSV-mirror SSOT via resolver + TagResolver → set of persistentModelIDs.
        let resolved = TagResolver.fetchOrEmpty(
            ids: payment.resolvedTagIDs(scheduleBackfill: true) ?? [],
            in: modelContext,
            errorContext: "ScheduledPaymentEditorView/load"
        )
        selectedTags = Set(resolved.map(\.persistentModelID))

        // Recurrence
        isRecurring = payment.isRecurring
        recurrenceType = RecurrenceType(rawValue: payment.recurrenceType) ?? .monthly
        recurrenceInterval = payment.recurrenceInterval
        paymentDate = payment.nextDueDate
        dayOfMonth = payment.dayOfMonth ?? 1

        // Parse selectedWeekdays from comma-separated string
        if let weekdaysStr = payment.selectedWeekdays {
            selectedWeekdays = Set(weekdaysStr.split(separator: ",").compactMap { Int($0) })
        }
        if selectedWeekdays.isEmpty {
            selectedWeekdays = [2]  // Default Monday
        }

        yearlyMonth = payment.yearlyMonth ?? 1
        yearlyDay = payment.yearlyDay ?? 1

        if let end = payment.endDate {
            hasEndDate = true
            endDate = end
        }

        notifyOnDueDate = payment.notifyOnDueDate
        notifyDaysBefore = payment.notifyDaysBefore
        isActive = payment.isActive
        isVariableAmount = payment.isVariableAmount
        selectedNeed = payment.needOverride.flatMap { SubcategoryNeed(rawValue: $0) }

        // Un préstamo del banco abre con la fila «Es un préstamo» encendida y su calendario tal como está.
        if let datos = PrestamoBancoLogic.datos(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate,
            count: payment.loanInstallmentCount, firstDue: payment.loanFirstDueDate, amount: payment.amount) {
            prestamo = .cargado(datos, nextDueDate: payment.nextDueDate, dayOfMonth: payment.dayOfMonth)
            eraPrestamo = true
            esPrestamo = true
            prestamoAlAbrir = calendarioPrestamo
        }

        // Group shared expense (F3): reconstruir estado desde el payment.
        if payment.isGroupPayment {
            isGroupExpense = true
            splitCurrency = CurrencyCode(rawValue: payment.currencyCode) ?? .usd
            // El campo Monto muestra el TOTAL de la factura (no mi parte).
            if let total = payment.splitTotalAmount {
                amount = AmountInputHelper.formatWithGrouping(total)
            }
            splitConfigType = SplitType(rawValue: payment.splitType ?? "equal") ?? .equal
            splitParticipantIDs = payment.resolvedParticipantIDs()
            splitValues = payment.resolvedSplitValues()
            splitMyShare = payment.amount   // amount ya es mi parte
            splitConfigured = !splitParticipantIDs.isEmpty
            if let zone = payment.groupZoneID {
                loadAvailableGroups()
                selectedGroup = availableGroups.first(where: { $0.cloudKitZoneID == zone })
                if let group = selectedGroup {
                    loadGroupMembers(for: group)
                    buildTransientVM()
                    applyStoredConfigToVM()
                }
            }
        }
    }

    private func savePayment() {
        // Ya guardado y esperando a la hoja de notificaciones: un segundo toque no crea otro pago.
        guard !isFinishingSave else { return }
        if esPrestamo {
            savePrestamo()
            return
        }
        let amountValue = AmountInputHelper.parseDecimal(amount)
        guard amountValue > 0 else { return }

        let effectiveEndDate = hasEndDate ? endDate : nil

        // Gasto compartido: `amount` guardado = MI PARTE (splitMyShare); el total va a
        // splitTotalAmount. Moneda = la elegida para el gasto de grupo. Etiquetas no aplican.
        let amountToSave = isGroupExpense ? splitMyShare : amountValue
        let currencyToSave = isGroupExpense
            ? splitCurrency.rawValue
            : (prefillCurrency ?? selectedAccount?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue)

        let savedID = viewModel.savePayment(
            existing: payment,
            name: name,
            amount: amountToSave,
            note: note,
            currencyCode: currencyToSave,
            transactionType: transactionType,
            paymentCategory: paymentCategory,
            account: selectedAccount,
            subcategory: selectedSubcategory,
            selectedTags: isGroupExpense ? [] : selectedTags,
            isRecurring: isRecurring,
            recurrenceType: recurrenceType,
            recurrenceInterval: recurrenceInterval,
            paymentDate: paymentDate,
            dayOfMonth: dayOfMonth,
            selectedWeekdays: selectedWeekdays,
            yearlyMonth: yearlyMonth,
            yearlyDay: yearlyDay,
            endDate: effectiveEndDate,
            notifyOnDueDate: notifyOnDueDate,
            notifyDaysBefore: notifyDaysBefore,
            isActive: isActive,
            needOverride: selectedNeed?.rawValue,
            isVariableAmount: isVariableAmount,
            splitTotalAmount: isGroupExpense ? amountValue : nil,
            groupZoneID: isGroupExpense ? selectedGroup?.cloudKitZoneID : nil,
            splitType: isGroupExpense ? splitConfigType.rawValue : nil,
            splitParticipantIDs: isGroupExpense ? splitParticipantIDs : [],
            splitValues: isGroupExpense ? splitValues : [:],
            brandLogoID: ScheduledPaymentEditorViewModel.logoEdit(
                brandLogoID, loaded: loadedBrandLogoID, isGroupExpense: isGroupExpense),
            customLogoData: ScheduledPaymentEditorViewModel.logoEdit(
                customLogoData, loaded: loadedCustomLogoData, isGroupExpense: isGroupExpense),
            // Era un préstamo y se apagó «Es un préstamo»: queda como recurrente, sin sus datos de préstamo.
            loan: payment?.loanPrincipal != nil ? .some(nil) : .none
        )

        if let id = savedID {
            // Guardado de verdad, no al tocar el botón (card C4; mapa de `DS.Haptic`). Uno por gesto: si el anfitrión ya
            // vibra al cerrarse, no.
            if !hostVibratesOnSave { DS.Haptic.success() }
            onSaved?(id)
            if payment == nil {
                Self.noteCreated(name: name, paymentID: id, in: modelContext)
            } else {
                SetupChecklistManager.shared.markCompleted(.scheduledPayment)
            }
            finishAfterSave(isNew: payment == nil)
        }
    }

    /// Lo que se apunta al crear un pago, desde el formulario o desde el asistente: el paso «primer pago planificado» y,
    /// si es el ÚNICO, la pregunta «¿Era de prueba?» (ver `markFirstCreation`). Mismo criterio que `autoDetect` desde el
    /// Panel: todos los pagos.
    static func noteCreated(name: String, paymentID id: UUID, in modelContext: ModelContext) {
        guard SetupChecklistManager.shared.stepCompleted[.scheduledPayment] != true else {
            SetupChecklistManager.shared.markCompleted(.scheduledPayment)
            return
        }
        let descriptor = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == id })
        do {
            if let persistentID = try modelContext.fetch(descriptor).first?.persistentModelID {
                let total = try modelContext.fetchCount(FetchDescriptor<ScheduledPayment>())
                SetupChecklistManager.shared.markFirstCreation(
                    .scheduledPayment,
                    totalOfKind: total,
                    practiceItem: PracticeCleanupItem(
                        stepID: .scheduledPayment,
                        itemName: name,
                        persistentID: persistentID
                    )
                )
            } else {
                SetupChecklistManager.shared.markCompleted(.scheduledPayment)
            }
        } catch {
            #if DEBUG
            print("ScheduledPaymentEditor: Error fetching saved payment: \(error)")
            #endif
            SetupChecklistManager.shared.markCompleted(.scheduledPayment)
        }
    }

    /// Rellena el formulario con lo respondido en el asistente. Lo que no llegó (monto, tipo, aviso) queda como en un
    /// pago nuevo.
    private func applyWizardPrefill(_ wizard: ScheduledPaymentWizardPrefill) {
        let calendar = Calendar.current
        transactionType = TransactionType.expense.rawValue
        name = wizard.name
        if let value = wizard.amount { amount = AmountInputHelper.formatWithGrouping(value) }
        isVariableAmount = wizard.isVariableAmount
        isSubscription = wizard.isSubscription
        paymentCategory = wizard.isSubscription ? .subscription : .recurring
        if let id = wizard.subcategoryID {
            selectedSubcategory = modelContext.model(for: id) as? Subcategory
        }
        isRecurring = wizard.isRecurring
        recurrenceType = wizard.recurrenceType
        recurrenceInterval = 1
        paymentDate = wizard.isRecurring ? today : calendar.startOfDay(for: wizard.date)
        dayOfMonth = wizard.dayOfMonth
        selectedWeekdays = [wizard.weekday]
        yearlyMonth = calendar.component(.month, from: wizard.date)
        yearlyDay = calendar.component(.day, from: wizard.date)
        if let onDueDate = wizard.notifyOnDueDate { notifyOnDueDate = onDueDate }
        if let daysBefore = wizard.notifyDaysBefore { notifyDaysBefore = daysBefore }
        note = wizard.extras.note
        selectedTags = wizard.extras.tagIDs
        if let id = wizard.extras.accountID { selectedAccount = modelContext.model(for: id) as? Account }
        if let end = wizard.extras.endDate {
            hasEndDate = true
            endDate = end
        }
        isActive = wizard.extras.isActive
        brandLogoID = wizard.extras.brandLogoID
        customLogoData = wizard.extras.customLogoData
        if let group = wizard.group { applyGroupPrefill(group) }
        if let respondido = wizard.prestamo {
            prestamo = respondido
            esPrestamo = true
        }
    }

    /// Un pago NUEVO es el momento de pedir las notificaciones (UX 2.2 · L5-14): la hoja sale sobre el editor y, al
    /// cerrarla, el editor se cierra. Si no toca, se cierra en el acto, como antes.
    private func finishAfterSave(isNew: Bool) {
        guard isNew else {
            dismiss()
            return
        }
        isFinishingSave = true
        Task { @MainActor in
            if await NotificationPrimerMoments.claim(.scheduledPayment) {
                showNotificationPrimer = true
            } else {
                dismiss()
            }
        }
    }

    private func dismissEditorKeyboard() {
        isNameFieldFocused = false
        isAmountFieldFocused = false
        isNoteFieldFocused = false
    }

    /// Cierra y deja el borrado unos segundos en espera con «Deshacer» (L10-15).
    private func deletePayment() {
        guard let payment = payment else { return }
        // Al confirmar el borrado; «Deshacer» vibra éxito en quien deshace (card C4).
        DS.Haptic.warning()
        let editorViewModel = viewModel
        dismiss()
        onDelete?()
        let context = modelContext
        ScheduledPaymentPendingDeletion.shared.request(
            paymentID: payment.id,
            name: payment.name,
            refreshAfterUndo: { WidgetDataCache.updateCache(context: context) }
        ) {
            // Con un fetch antes, como los registros: si entretanto el pago se borró por otro camino (otro dispositivo,
            // borrar su cuenta), el objeto capturado está muerto y leerlo puede tumbar la app.
            let paymentID = payment.id
            var stillThere = FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.id == paymentID })
            stillThere.fetchLimit = 1
            do {
                guard let live = try context.fetch(stillThere).first else { return }
                _ = editorViewModel.deletePayment(live)
            } catch {
                #if DEBUG
                print("ScheduledPaymentEditorView: Error checking payment before delete: \(error)")
                #endif
            }
        }
    }
}

// MARK: - Préstamo del banco (YAL-393)

extension ScheduledPaymentEditorView {
    /// La fila «Es un préstamo» va arriba en un gasto que no es compartido; encendida, siempre (no hay otra forma de
    /// apagarla).
    fileprivate var muestraFilaPrestamo: Bool {
        esPrestamo || (!isGroupExpense && transactionType == TransactionType.expense.rawValue)
    }

    fileprivate var prestamoToggleSection: some View {
        Toggle(isOn: $esPrestamo) {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "building.columns.fill")
                    .font(DS.Typography.title3)
                    .foregroundStyle(theme.accentText)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.PrestamoAsistente.esPrestamo)
                        .font(DS.Typography.headline)
                    Text(L10n.PrestamoAsistente.esPrestamoDetalle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding()
        .solidCard()
        .accessibilityIdentifier("scheduled_is_loan_toggle")
    }

    fileprivate var prestamoDatos: PrestamoBancoLogic.Datos? { prestamo.datos(monto: prestamo.monto) }

    fileprivate var calendarioPrestamo: PrestamoBancoLogic.Calendario {
        PrestamoBancoLogic.Calendario(pagadas: prestamo.pagadasAGuardar(), cuotas: prestamo.cuotas,
                                      primerVencimiento: Calendar.current.startOfDay(for: prestamo.primeraCuota))
    }

    /// La cuota con la que se queda si deja de ser préstamo («Se queda con … su cuota de S/ 494.88»).
    fileprivate var prestamoCuotaTexto: String {
        let cuota = prestamoDatos?.cuotaPagada ?? payment?.amount ?? 0
        let moneda = selectedAccount?.currencyCode ?? appPreferences.defaultCurrencyCode.rawValue
        return appPreferences.currency(cuota, currencyCode: moneda, forceFullPrecision: true)
    }

    /// Se tocó «Es un préstamo». Encendida: lo que un préstamo no tiene se apaga. Apagada en un préstamo ya guardado:
    /// vuelve a encenderse y pregunta; en uno nuevo, o tras confirmar, queda como pago mensual con la cuota.
    fileprivate func prestamoCambio(_ encendida: Bool) {
        if encendida {
            prepararPrestamo()
        } else if eraPrestamo && !quitandoPrestamo {
            esPrestamo = true
            preguntaQuitarPrestamo = true
        } else {
            quitarPrestamo()
        }
    }

    /// Un préstamo es un gasto mensual de monto fijo, personal y no es suscripción; con «Préstamos y créditos» si aún
    /// no tiene subcategoría. Repetirlo no cambia nada.
    fileprivate func prepararPrestamo() {
        transactionType = TransactionType.expense.rawValue
        isGroupExpense = false
        isVariableAmount = false
        isSubscription = false
        paymentCategory = .recurring
        if selectedSubcategory == nil {
            selectedSubcategory = AsistentePrestamoCreador.subcategoriaDePrestamos(in: modelContext)
        }
        // Lo escrito en el monto de un pago nuevo es el monto financiado, no una cuota.
        if payment == nil && prestamo.montoTexto.isEmpty && !amount.isEmpty { prestamo.montoTexto = amount }
    }

    fileprivate func confirmarQuitarPrestamo() {
        quitandoPrestamo = true
        esPrestamo = false
    }

    /// Queda como pago mensual: la cuota que se pagaba, el día de pago y, si ya era préstamo, su próxima fecha y su fin
    /// (que la persona puede quitar en «Más opciones»). El guardado borra los datos del préstamo.
    fileprivate func quitarPrestamo() {
        if let datos = prestamoDatos {
            amount = AmountInputHelper.formatWithGrouping(datos.cuotaPagada)
        }
        isRecurring = true
        recurrenceType = .monthly
        recurrenceInterval = 1
        dayOfMonth = prestamo.diaDePago
        if eraPrestamo, let payment {
            paymentDate = payment.nextDueDate
            if let fin = payment.endDate {
                hasEndDate = true
                endDate = fin
            }
        }
        quitandoPrestamo = false
        eraPrestamo = false
    }

    /// Guarda el préstamo como el editor propio de antes: mensual, con la cuota que se paga, la última cuota como fin y
    /// la próxima fecha según lo pagado (`PrestamoBancoLogic.alGuardar`). Al crearlo, el desembolso si se pidió.
    fileprivate func savePrestamo() {
        guard !isFinishingSave, let datos = prestamoDatos, let cuenta = selectedAccount else { return }
        let calendar = Calendar.current
        let actual = calendarioPrestamo
        let guardado = payment.map { pago in
            PrestamoBancoLogic.Guardado(
                proximo: pago.nextDueDate, activo: pago.isActive,
                pausado: ScheduledPaymentListLogic.isPaused(
                    isActive: pago.isActive, isRecurring: pago.isRecurring, lastPaidDate: pago.lastPaidDate,
                    nextDueDate: pago.nextDueDate, endDate: pago.endDate))
        }
        let (proximo, activo) = PrestamoBancoLogic.alGuardar(
            abierto: prestamoAlAbrir, actual: actual, guardado: guardado,
            calculado: PrestamoBancoLogic.proximoVencimiento(datos, pagadas: actual.pagadas, calendar: calendar))
        let nombre = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedID = viewModel.savePayment(
            existing: payment,
            name: nombre,
            amount: datos.cuotaPagada,
            note: note,
            currencyCode: cuenta.currencyCode,
            transactionType: TransactionType.expense.rawValue,
            paymentCategory: .recurring,
            account: cuenta,
            subcategory: selectedSubcategory,
            selectedTags: selectedTags,
            isRecurring: true,
            recurrenceType: .monthly,
            recurrenceInterval: 1,
            paymentDate: proximo,
            dayOfMonth: prestamo.diaDePago,
            selectedWeekdays: [],
            yearlyMonth: nil,
            yearlyDay: nil,
            endDate: PrestamoBancoLogic.ultimoVencimiento(datos, calendar: calendar),
            notifyOnDueDate: notifyOnDueDate,
            notifyDaysBefore: notifyDaysBefore,
            isActive: activo,
            needOverride: selectedNeed?.rawValue,
            isVariableAmount: false,
            brandLogoID: ScheduledPaymentEditorViewModel.logoEdit(
                brandLogoID, loaded: loadedBrandLogoID, isGroupExpense: false),
            customLogoData: ScheduledPaymentEditorViewModel.logoEdit(
                customLogoData, loaded: loadedCustomLogoData, isGroupExpense: false),
            loan: .some(datos)
        )
        guard let id = savedID else { return }
        if payment == nil && prestamo.registrarDesembolso {
            AsistentePrestamoCreador.registrarDesembolso(monto: datos.monto, cuenta: cuenta,
                                                        fecha: prestamo.fechaDesembolso, nombre: nombre,
                                                        context: modelContext)
        }
        if !hostVibratesOnSave { DS.Haptic.success() }
        onSaved?(id)
        if payment == nil {
            Self.noteCreated(name: nombre, paymentID: id, in: modelContext)
        } else {
            SetupChecklistManager.shared.markCompleted(.scheduledPayment)
        }
        finishAfterSave(isNew: payment == nil)
    }
}

/// «Es un préstamo» encendida o apagada, y la pregunta al apagarla en un préstamo guardado. En su propio modificador para
/// no alargar el `body` (`swiftui-ds.md`, el compilador del CI). El texto del botón va fijo (un `.alert` no admite uno
/// que dependa del estado).
private struct PrestamoQuitarPresentacion: ViewModifier {
    let esPrestamo: Bool
    @Binding var pregunta: Bool
    let cuotaTexto: String
    let alCambiar: (Bool) -> Void
    let alConfirmarQuitar: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: esPrestamo) { _, nuevo in alCambiar(nuevo) }
            .alert(L10n.PrestamoAsistente.quitarTitulo, isPresented: $pregunta) {
                Button(L10n.PrestamoAsistente.quitarConfirmar, action: alConfirmarQuitar)
                    .accessibilityIdentifier("scheduled_loan_off_confirm")
                Button(L10n.Action.cancel, role: .cancel) {}
            } message: {
                Text(L10n.PrestamoAsistente.quitarMensaje(cuotaTexto))
            }
    }
}

// MARK: - Body Decomposition (ViewModifiers)
//
// El `body` de este editor era una única cadena de ~24 modificadores (4 sheets + 14 onChange +
// 2 alerts) que excedía el límite del solver de Swift ("unable to type-check this expression in
// reasonable time"). Se agrupan en `ViewModifier`s privados para que cada `body(content:)` se
// type-checkee por separado. Sin cambios de comportamiento: mismos efectos, mismo orden.

private extension ScheduledPaymentEditorView {

    /// Los `.onChange` de recurrencia que sólo recalculan el preview de fechas.
    /// `dismissEditorKeyboard()` se dispara únicamente en `isRecurring`/`recurrenceType`
    /// (igual que el original); el resto sólo actualiza el preview.
    struct RecurrencePreviewObservers: ViewModifier {
        let isRecurring: Bool
        let recurrenceType: RecurrenceType
        let recurrenceInterval: Int
        let paymentDate: Date
        let dayOfMonth: Int
        let selectedWeekdays: Set<Int>
        let yearlyMonth: Int
        let yearlyDay: Int
        let hasEndDate: Bool
        let endDate: Date?
        let onDismissKeyboard: () -> Void
        let onUpdatePreview: () -> Void

        func body(content: Content) -> some View {
            content
                .onChange(of: isRecurring) { _, _ in onDismissKeyboard(); onUpdatePreview() }
                .onChange(of: recurrenceType) { _, _ in onDismissKeyboard(); onUpdatePreview() }
                .onChange(of: recurrenceInterval) { _, _ in onUpdatePreview() }
                .onChange(of: paymentDate) { _, _ in onUpdatePreview() }
                .onChange(of: dayOfMonth) { _, _ in onUpdatePreview() }
                .onChange(of: selectedWeekdays) { _, _ in onUpdatePreview() }
                .onChange(of: yearlyMonth) { _, _ in onUpdatePreview() }
                .onChange(of: yearlyDay) { _, _ in onUpdatePreview() }
                .onChange(of: hasEndDate) { _, _ in onUpdatePreview() }
                .onChange(of: endDate) { _, _ in onUpdatePreview() }
        }
    }

    /// Los 4 `.sheet` del editor: categorías, selector de grupo, moneda del split y división.
    struct EditorSheets: ViewModifier {
        @Binding var showCategoriesSheet: Bool
        @Binding var selectedSubcategory: Subcategory?
        let transactionType: String

        @Binding var showGroupPicker: Bool
        let availableGroups: [SplitGroup]
        let selectedGroupID: UUID
        let memberCount: (SplitGroup) -> Int
        let onSelectGroup: (SplitGroup) -> Void

        @Binding var showSplitCurrencyPicker: Bool
        @Binding var splitCurrency: CurrencyCode

        @Binding var showSplitSheet: Bool
        let splitExpenseVM: GroupExpenseViewModel?
        let onSplitSheetDismiss: () -> Void

        func body(content: Content) -> some View {
            content
                .sheet(isPresented: $showCategoriesSheet) {
                    SubcategorySelectorSheet(
                        selectedSubcategory: $selectedSubcategory,
                        transactionType: transactionType == "income" ? .income : .expense
                    )
                }
                .sheet(isPresented: $showGroupPicker) {
                    GroupPickerSheet(
                        groups: availableGroups,
                        selectedGroupID: selectedGroupID,
                        memberCount: { memberCount($0) },
                        // Elegir un grupo cierra la hoja (L10-16): antes lo marcaba y la dejaba abierta.
                        onSelect: { group in
                            onSelectGroup(group)
                            showGroupPicker = false
                        }
                    )
                }
                .sheet(isPresented: $showSplitCurrencyPicker) {
                    CurrencyPickerSheet(selectedCurrency: $splitCurrency)
                }
                .sheet(isPresented: $showSplitSheet, onDismiss: { onSplitSheetDismiss() }) {
                    if let vm = splitExpenseVM {
                        GroupSplitSelectorView(viewModel: vm)
                    }
                }
        }
    }

    /// Las 2 `.alert` del editor (confirmación de borrado y error al guardar) junto con el
    /// `.onChange` que dispara el alert de error — contiguos para preservar el orden original.
    struct EditorAlerts: ViewModifier {
        let deleteAlertTitle: String
        @Binding var showDeleteConfirmation: Bool
        let onConfirmDelete: () -> Void

        let saveErrorFlag: Bool
        @Binding var showSaveError: Bool
        let onDismissSaveError: () -> Void

        func body(content: Content) -> some View {
            content
                .alert(deleteAlertTitle, isPresented: $showDeleteConfirmation) {
                    Button(NSLocalizedString("action.cancel", comment: ""), role: .cancel) {}
                    Button(NSLocalizedString("action.delete", comment: ""), role: .destructive) {
                        onConfirmDelete()
                    }
                } message: {
                    Text(L10n.UXL10.deleteKeepsRecords)
                }
                .onChange(of: saveErrorFlag) { _, new in if new { showSaveError = true } }
                .alert(
                    L10n.Common.error,
                    isPresented: $showSaveError,
                    actions: {
                        Button(L10n.Common.understood, role: .cancel) { onDismissSaveError() }
                    },
                    message: {
                        Text(L10n.Common.saveError)
                    }
                )
        }
    }
}


// MARK: - Lo que llega del asistente

/// Lo respondido en el asistente de «Nuevo pago planificado», tal cual lo recibe el formulario
/// (`AsistentePagoPlanificadoLogica.alFormulario`). Lo que no se contestó va vacío y el formulario lo deja como siempre.
struct ScheduledPaymentWizardPrefill: Equatable {
    var name: String
    var amount: Double?
    var isVariableAmount: Bool
    var isSubscription: Bool
    var subcategoryID: PersistentIdentifier?
    var isRecurring: Bool
    var recurrenceType: RecurrenceType
    var dayOfMonth: Int
    /// Día de la semana del calendario (1 = domingo).
    var weekday: Int
    /// La fecha de «Cada año» y de «Una vez».
    var date: Date
    /// El aviso, solo si se contestó en el asistente.
    var notifyOnDueDate: Bool?
    var notifyDaysBefore: Int?
    /// Lo compartido elegido en el asistente (encargo del 21-nov).
    var group: ScheduledPaymentGroupPrefill? = nil
    /// «¿Algo más?».
    var extras = ScheduledPaymentWizardExtras()
    /// Lo respondido de «Préstamo del banco» (YAL-393), con el monto financiado: el formulario abre con la fila
    /// «Es un préstamo» encendida.
    var prestamo: PrestamoBorrador? = nil
}

/// «¿Algo más?» del asistente: lo que el formulario guarda en «Más opciones» y en la cuenta. Por defecto, lo de un pago
/// nuevo: la última cuenta usada, sin descripción ni etiquetas, sin fecha de fin y activo.
struct ScheduledPaymentWizardExtras: Equatable {
    /// `nil`: la última cuenta usada.
    var accountID: PersistentIdentifier?
    var note = ""
    var tagIDs: Set<PersistentIdentifier> = []
    var endDate: Date?
    var isActive = true
    /// El logo elegido en el resumen (`nil` = automático, por el nombre), como en la fila «Logo» del formulario.
    var brandLogoID: String?
    var customLogoData: Data?
}

/// Con lo respondido en el asistente, ni la X ni el gesto de bajar la hoja tiran nada sin preguntar (los mismos textos
/// que el asistente). En su propio modificador para no alargar el `body` (`swiftui-ds.md`, el compilador del CI).
private struct ScheduledWizardDiscardPresentation: ViewModifier {
    let isActive: Bool
    @Binding var isPresented: Bool
    let onDiscard: () -> Void

    func body(content: Content) -> some View {
        content
            .onSheetDismissAttempt(isActive: isActive) { isPresented = true }
            .alert(L10n.AsistentePagoPlanificado.descartarTitulo, isPresented: $isPresented) {
                Button(AsistenteCreacionTexto.descartar, role: .destructive, action: onDiscard)
                    .accessibilityIdentifier("asistente_discard_confirm")
                Button(AsistenteCreacionTexto.seguir, role: .cancel) {}
                    .accessibilityIdentifier("asistente_discard_keep")
            } message: {
                Text(AsistenteCreacionTexto.descartarMensaje)
            }
    }
}
