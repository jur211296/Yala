//
//  GroupExpenseFormView.swift
//  Yala
//
//  Formulario de creación/edición de gastos compartidos.
//  Propuesta B de `group-expense-views-redesign`: arriba lo de siempre (grupo, fecha,
//  descripción y monto); debajo, quién pagó con avatares y el reparto en la misma pantalla
//  (`GroupSplitEditorCard`), sin hojas aparte para pagador ni división.
//

import SwiftUI
import SwiftData

/// Cómo se muestra el chip de contexto de grupo (debajo del segmented control).
/// `.hidden` (default) preserva el form original; `.readOnly` muestra el grupo sin
/// permitir cambiarlo (dentro del detalle de un grupo); `.editable` permite tocarlo
/// para cambiar de grupo (al crear un gasto desde el FAB del tab Grupos). Al tocarlo entrega lo escrito, que viaja al
/// grupo que se elija (decisión 39 de 2.3, F3).
enum GroupContextChipMode {
    case hidden
    case readOnly
    case editable((GroupExpenseCarryOver) -> Void)
}

/// Plantilla de prellenado para crear un gasto de grupo "como favorito" — p.ej. al aprobar
/// un pago planificado de grupo desde el Inbox. El VM la aplica en `onAppear` vía `applyTemplate`.
struct GroupExpensePrefillTemplate {
    let totalAmount: Double
    let currencyCode: String
    let splitType: SplitType
    let participantIDs: [UUID]
    /// Valor crudo por participante según el modo (%/monto/partes). Vacío en `.equal`.
    let values: [UUID: Double]
    let description: String
    let accountPrefill: Account?
    /// Fecha del origen (el draft), NO la de la conversión.
    ///
    /// **Sin valor por defecto a propósito.** El bug que cierra este campo era justo su ausencia:
    /// `GroupExpenseViewModel.date` arranca en `.now`, así que un borrador de hace tres días se
    /// convertía en un gasto de grupo fechado HOY, y el usuario no tenía forma de notarlo salvo
    /// mirando la fecha. Un default `.now` aquí cumpliría la letra y dejaría el mismo agujero
    /// abierto para cualquier productor nuevo, en silencio: los DOS que existen hoy
    /// (`InboxView.loadGroupScheduledContext` y `loadConversionContext`, vía
    /// `DraftToGroupExpenseTemplateLogic`) nacieron con él. Quien añada un tercero tiene que
    /// decidir qué fecha corresponde, y el compilador se lo va a exigir.
    let date: Date
    /// La categoría del origen (la del pago planificado o la del borrador convertido).
    ///
    /// **Sin valor por defecto, por la misma razón que `date`.** Sin ella el gasto de grupo nacía sin
    /// clasificar y el puente dejaba en la Bandeja OTRO borrador del mismo gasto pidiendo la categoría que
    /// la persona ya había elegido (ticket `shared-scheduled-expense-shows-twice-in-inbox`). `nil` es una
    /// respuesta válida —el origen no tenía categoría y el puente la pedirá—, pero la decide cada productor.
    let subcategory: Subcategory?
    /// El total planificado, si `totalAmount` es otro porque el banco cobró distinto (YAL-705). Solo lo pone la Bandeja.
    var totalBeforeCharge: Double?
}

struct GroupExpenseFormView: View {

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    /// La Gota del (i) crece con la letra, como el símbolo al que sustituye, hasta el tope de 64 pt de las pantallas de uso.
    @ScaledMetric(relativeTo: .subheadline) private var ladoGotaInfo: CGFloat = 20
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Input

    let group: SplitGroup
    let members: [SplitMember]
    let memberNameLookup: [String: String]
    /// Chip de contexto de grupo debajo del segmented control. Default `.hidden`.
    let groupChip: GroupContextChipMode
    /// L13-8 · aviso arriba del formulario («Ahora apunta el gasto») cuando se abre justo después de crear el grupo.
    let notice: String?
    let expenseToEdit: SplitExpense?
    let existingShares: [SplitShare]
    let onSave: () -> Void
    /// Borra el gasto en edición. `nil` cuando el usuario no puede borrar (no se
    /// muestra el botón). El sheet cierra siempre tras confirmar — el resultado
    /// (éxito o alert de error) lo maneja la vista padre.
    let onDelete: ((SplitExpense) -> Void)?
    /// F4: plantilla de prellenado para crear desde un pago planificado de grupo (nil = flujo normal).
    let initialTemplate: GroupExpensePrefillTemplate?
    /// F4: callback con el `SplitExpense.id` creado tras `save()` exitoso — cierra el ciclo del
    /// pago planificado. Default nil → no afecta callers existentes.
    let onExpenseCreated: ((String) -> Void)?
    /// Flujos manuales (default `true`) muestran `GroupExpenseSuccessView` tras guardar (crear/editar).
    /// Los flujos de Inbox pasan `false` para conservar su cierre directo con su propia semántica.
    let presentsSuccessScreen: Bool
    /// «Convertir a gasto compartido» desde Editar de un registro (2.3): el registro que pasa a ser este gasto. Con él,
    /// importe, moneda, fecha, cuenta y pagador quedan fijos (son los del registro) y no hay «¿Lo registramos?»: el
    /// registro ya existe. Requiere `initialTemplate`.
    let conversionSource: TransactionItem?
    /// Lo que se escribió en otro grupo antes de cambiar a este (decisión 39 de 2.3, F3). Solo lo pasa «Nuevo gasto».
    let carriedOver: GroupExpenseCarryOver?
    /// El reparto de un recibo leído con Voz o Foto de Grupos (2026-11-14): se aplica al abrir, como lo escrito, y la
    /// persona sigue aquí (quién pagó, cuenta) y guarda como siempre.
    let receiptSplit: GroupExpensePrefillTemplate?
    /// Las fuentes que la Bandeja unió en el borrador del que sale este gasto, y «Separar» (YAL-705). Solo las pasa la
    /// Bandeja, que cierra el formulario y separa.
    let joinedSources: [String]
    let onSeparate: (() -> Void)?

    // MARK: - State

    @State private var viewModel: GroupExpenseViewModel
    @FocusState private var focusedField: ExpenseField?
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var amountSelection: TextSelection?

    // Sheets
    @State private var showCurrencyPicker = false
    @State private var showDatePicker = false
    @State private var showSubcategorySelector = false
    @State private var showAccountSelector = false  // M6 Caso A
    // Grupos de 2: hoja de cuatro opciones rápidas, desde «Opciones rápidas» del reparto.
    @State private var showTwoPersonSplit = false
    // Gate de monto: abrir las opciones rápidas con monto 0 no abre la hoja — muestra un
    // alert pidiendo ingresar el monto primero.
    @State private var showAmountRequiredAlert = false

    // Opt-out: alert post-save cuando bridge effective OFF + Caso A.
    @State private var pendingOptInExpenseID: String?
    @State private var showOptInAlert: Bool = false
    /// UX 2.2 · L13-7: tras «Sí, registrar», el borrador que se completa AHÍ MISMO con la hoja de la Bandeja (cuenta, y
    /// subcategoría si hace falta). Cerrarla sin elegir lo deja en la Bandeja.
    @State private var optInCompletion: OptInCompletion?
    /// La cuenta en la que quedó registrado (o enlazado) al completarlo; `nil` si se cerró sin elegir.
    @State private var optInRegisteredAccount: String?
    /// Del «Sí» al cierre de la hoja: «Guardar» queda apagado (el gasto ya está guardado) y `finishOptIn` corre UNA vez.
    @State private var optInInFlight = false
    /// La hoja llegó a montarse. Sin esto, una presentación que UIKit descarta dejaría el formulario abierto para
    /// siempre (`.claude/rules/swiftui-ds.md`, «Presentaciones»: solo el `onAppear` del contenido prueba que se presentó).
    @State private var optInSheetAppeared = false

    /// UX 2.2 · L13-9: se tocó «Guardar» con algo pendiente. Desde ahí se marca lo que falta y lo dice una línea, que
    /// se va sola en cuanto se completa.
    @State private var showsMissingField = false

    // Pantalla de éxito (solo flujos manuales; ver `presentsSuccessScreen`).
    @State private var showSuccessScreen = false
    @State private var successData: GroupExpenseSuccessData?
    /// Gate: el prefill (edición/plantilla) corre una sola vez, no al volver de la pantalla
    /// de éxito — así "Editar" conserva lo editado y "Crear otro" mantiene el form limpio.
    @State private var didInitialPrefill = false

    // Borrado del gasto desde el toolbar (solo en modo edición).
    @State private var showDeleteConfirmation = false
    /// El nombre del gasto, copiado al tocar la papelera. El título del diálogo se vuelve a evaluar al cerrarse, con el
    /// gasto ya borrado y el formulario aún presentado: leerlo ahí aborta en iOS 27.x (card 1w89, molde de #687).
    @State private var deleteDialogExpenseName = ""

    // Red: presenta cualquier `viewModel.saveError` que hoy moriría mudo (grupo congelado
    // por migración, carrera pull-congela-mientras-guardas, o cualquier otro throw del save).
    @State private var showSaveErrorAlert = false

    // Amount scaling
    @ScaledMetric(relativeTo: .largeTitle) private var baseAmountSize: CGFloat = 56 // A11Y-DT: @ScaledMetric
    @ScaledMetric(relativeTo: .body) private var payerAvatarSize: CGFloat = 44 // A11Y-DT: @ScaledMetric

    /// Parte abierta bajo la frase «Pagado por · dividido»; `nil` = las dos plegadas.
    @State private var expandedSection: ExpandedSection?

    /// Decisión 39 de 2.3 (F1): lo que había al abrir, precargado incluido. La X y el gesto de bajar comparan con esto.
    @State private var formBaseline: GroupExpenseViewModel.FormSnapshot?
    @State private var showDiscardAlert = false

    // MARK: - Init

    init(
        group: SplitGroup,
        members: [SplitMember],
        memberNameLookup: [String: String],
        groupChip: GroupContextChipMode = .hidden,
        notice: String? = nil,
        expenseToEdit: SplitExpense? = nil,
        existingShares: [SplitShare] = [],
        initialTemplate: GroupExpensePrefillTemplate? = nil,
        onSave: @escaping () -> Void,
        onExpenseCreated: ((String) -> Void)? = nil,
        presentsSuccessScreen: Bool = true,
        conversionSource: TransactionItem? = nil,
        carriedOver: GroupExpenseCarryOver? = nil,
        receiptSplit: GroupExpensePrefillTemplate? = nil,
        joinedSources: [String] = [],
        onSeparate: (() -> Void)? = nil,
        onDelete: ((SplitExpense) -> Void)? = nil
    ) {
        self.group = group
        self.members = members
        self.memberNameLookup = memberNameLookup
        self.groupChip = groupChip
        self.notice = notice
        self.expenseToEdit = expenseToEdit
        self.existingShares = existingShares
        self.initialTemplate = initialTemplate
        self.onSave = onSave
        self.onExpenseCreated = onExpenseCreated
        self.presentsSuccessScreen = presentsSuccessScreen
        self.conversionSource = conversionSource
        self.carriedOver = carriedOver
        self.receiptSplit = receiptSplit
        self.joinedSources = joinedSources
        self.onSeparate = onSeparate
        self.onDelete = onDelete

        let vm = GroupExpenseViewModel(group: group, members: members, memberNameLookup: memberNameLookup)
        self._viewModel = State(initialValue: vm)
    }

    // MARK: - Body

    var body: some View {
        if showSuccessScreen, let data = successData {
            GroupExpenseSuccessView(
                data: data,
                onAccept: {
                    onSave()
                    dismiss()
                },
                onCreateAnother: { resetForAnother() },
                onEdit: {
                    dsWithAnimation(reduceMotion) {
                        showSuccessScreen = false
                        successData = nil
                    }
                }
            )
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
        } else {
            formView
                .transition(.opacity)
        }
    }

    /// L13-8 (decisión B de Jürgen): el grupo se acaba de crear para esto, y el formulario lo dice.
    private func noticeBanner(_ text: String) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.electricIndigo)
                .accessibilityHidden(true)
            Text(text)
                .font(DS.Typography.subheadline.weight(.semibold))
                .foregroundStyle(.thPrimaryText)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: 0, radius: DS.Radius.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("group_expense_notice")
    }

    /// Al pasar un registro: qué pasa con él. Se queda en su cuenta y desde ahora es este gasto del grupo.
    private var conversionNotice: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            noticeInfoIcon
            Text(L10n.Groups.Convert.notice(viewModel.selectedAccount?.name ?? ""))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: 0, radius: DS.Radius.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("group_expense_conversion_notice")
    }

    /// YAL-705: el banco cobró un total distinto y el reparto va en montos exactos: los ajusta la persona.
    private var exactTotalNotice: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            noticeInfoIcon
            Text(L10n.BandejaUnir.grupoAvisoExacto(
                antes: noticeAmount(initialTemplate?.totalBeforeCharge ?? 0),
                ahora: noticeAmount(initialTemplate?.totalAmount ?? 0)))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: 0, radius: DS.Radius.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("group_expense_exact_total_notice")
    }

    private func noticeAmount(_ value: Double) -> String {
        appPreferences.currency(value, currencyCode: initialTemplate?.currencyCode ?? "", forceFullPrecision: true)
    }

    private var formView: some View {
        NavigationStack {
            // Registro unificado (opción A, 2026-10-31): el mismo molde que Nuevo registro. Arriba, en el sitio del control
            // segmentado, el grupo; en medio, fecha, descripción, monto y la frase de quién paga; abajo, los selectores. El
            // alto se reparte con `Spacer`s dentro de un scroll con alto mínimo: cuando cabe no desplaza y no queda el
            // hueco de abajo que dejaba el formulario de antes.
            GeometryReader { proxy in
                ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: DS.Spacing.none) {
                        if let notice {
                            noticeBanner(notice)
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.bottom, DS.Spacing.lg)
                            // Card fptw (opción B de Jürgen, 2026-10-23): quien crea su primer grupo desde «Grupo» del
                            // Panel (L13-8) llega aquí en vez de a «está listo», y ésa era la pantalla que pedía los avisos.
                            GroupNotificationsOptInCard()
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.bottom, DS.Spacing.lg)
                        }

                        groupContextChip
                            .padding(.top, DS.Spacing.sm)

                        if carriedOver?.hasContent == true {
                            groupChangedNotice
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.top, DS.Spacing.lg)
                        }

                        if let onSeparate, !joinedSources.isEmpty {
                            InboxJoinedSourcesSection(names: joinedSources, onSeparate: onSeparate)
                                .padding(DS.Spacing.md)
                                .solidCard(padding: 0, radius: DS.Radius.lg)
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.top, DS.Spacing.lg)
                        }

                        if GroupScheduledExpenseTemplateLogic.showsExactTotalNotice(
                            initialTemplate, splitType: viewModel.splitType, isBalanced: viewModel.isSharesBalanced) {
                            exactTotalNotice
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.top, DS.Spacing.lg)
                        }

                        if viewModel.isConversion {
                            conversionNotice
                                .padding(.horizontal, DS.Spacing.lg)
                                .padding(.top, DS.Spacing.lg)
                        }

                        Spacer(minLength: DS.Spacing.xl)

                        centralContent
                            .padding(.horizontal, DS.Spacing.lg)

                        Spacer(minLength: DS.Spacing.xl)

                        bottomChips
                            .padding(.bottom, DS.Spacing.lg)
                            .id(Self.bottomChipsAnchor)
                    }
                    .padding(.top, DS.Spacing.md)
                    // Con el teclado puesto, sin alto mínimo: el alto que mide el `GeometryReader` no descuenta entonces
                    // la barra de «Guardar», el contenido «cabía» y no se podía bajar hasta los selectores, que quedaban
                    // debajo de ella (medido el 2026-11-01 en XCUITest). Con su alto natural, el scroll baja hasta ellos.
                    .frame(minHeight: focusedField == nil ? proxy.size.height : nil)
                }
                .scrollBounceBehavior(.basedOnSize)
                // La cuenta es una pastilla de abajo: si es lo que falta al tocar «Guardar» y queda fuera de la vista
                // (con el reparto desplegado, por ejemplo), se baja hasta ella para que se vea su marca.
                .onChange(of: markedMissingField) { _, missing in
                    scrollToAccountIfMissing(missing, with: scroller)
                }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnTap()
            // Barra y no inset (barrido final 2.2): con el texto al máximo el formulario se desplaza por debajo de «Guardar»,
            // y la barra difumina ese borde del scroll.
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
                VStack(spacing: DS.Spacing.none) {
                    migratedFrozenHint

                    missingFieldHint

                    registerButton
                        .padding(.horizontal, DS.Spacing.xl)
                        .padding(.top, DS.Spacing.sm)
                        .padding(.bottom, DS.Spacing.md)
                }
                .background(.thBackground)
            }
            .yalaScreenBackground(.subtle)
            .navigationTitle(viewModel.isEditMode ? L10n.Groups.Expense.editTitle : L10n.Groups.Expense.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        closeOrAskToDiscard()
                    }
                    .accessibilityIdentifier("group_expense_close")
                }
                if viewModel.isEditMode, onDelete != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            deleteDialogExpenseName = expenseToEdit?.expenseDescription ?? ""
                            showDeleteConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                                .fontWeight(.medium)
                                .foregroundStyle(DS.Semantic.errorForeground)
                        }
                        .accessibilityLabel(L10n.Action.delete)
                        .accessibilityIdentifier("group_expense_delete")
                        .buttonBorderShape(.circle)
                    }
                }
            }
            .alert(L10n.Groups.Bridge.optoutAlertTitle, isPresented: $showOptInAlert) {
                Button(L10n.Groups.Bridge.optoutAlertYes) { confirmOptIn() }
                Button(L10n.Groups.Bridge.optoutAlertNo, role: .cancel) { declineOptIn() }
            } message: {
                Text(L10n.Groups.Bridge.optoutAlertBody)
            }
            .alert(L10n.Groups.Expense.amountRequiredTitle, isPresented: $showAmountRequiredAlert) {
                Button(L10n.Common.understood, role: .cancel) { }
            } message: {
                Text(L10n.Groups.Expense.amountRequiredMessage)
            }
            .alert(L10n.Common.error, isPresented: $showSaveErrorAlert) {
                Button(L10n.Common.ok, role: .cancel) { viewModel.saveError = nil }
            } message: {
                // NUNCA pipear `error.localizedDescription` a la UI (review H-2): varios casos de
                // GroupExpenseServiceError alcanzables (.saveFailed/.inactiveMember) son dev-strings
                // en inglés sin localizar. Mensaje SIEMPRE localizado: freeze → movedToBackend
                // (la carrera pull-congela-mientras-guardas); resto → genérico.
                Text(group.isMigratedFrozen
                    ? L10n.Groups.Errors.movedToBackend
                    : L10n.Groups.Errors.actionFailed)
            }
            .confirmationDialog(
                L10n.Groups.Expense.deleteTitle(deleteDialogExpenseName),
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button(L10n.Action.delete, role: .destructive) {
                    if let expense = expenseToEdit {
                        onDelete?(expense)
                        dismiss()
                    }
                }
                .accessibilityIdentifier("group_expense_delete_confirm")
                // Lote 13: borrar afecta a todo el grupo; sin esta salida el diálogo solo se cerraba tocando fuera.
                // Sin `role: .cancel`: con él, el diálogo (sale como popover en iOS 26) no la pinta.
                Button(L10n.Common.cancel) {}
            } message: {
                // UX 2.2 · L13-4: el alcance de borrar — para todo el grupo, y de tus cuentas si estaba ahí.
                Text(L10n.Groups.Expense.deleteMessage)
            }
            .sheet(item: $optInCompletion, onDismiss: finishOptIn) { completion in
                optInCompletionSheet(completion)
                    .onAppear { optInSheetAppeared = true }
            }
            .onAppear {
                viewModel.setContext(modelContext)
                // Prefill una sola vez: al volver de la pantalla de éxito (edit/crear otro) el
                // form se remonta y este onAppear vuelve a correr — no debe re-prellenar.
                if !didInitialPrefill {
                    didInitialPrefill = true
                    if let expense = expenseToEdit {
                        viewModel.prefill(from: expense, shares: existingShares)
                    } else if let source = conversionSource, let template = initialTemplate {
                        viewModel.applyConversion(from: source, template: template)
                    } else if let template = initialTemplate {
                        viewModel.applyTemplate(template)
                    }
                    // La foto de partida es lo precargado; lo que viene de otro grupo cuenta como escrito.
                    formBaseline = viewModel.formSnapshot
                    if let carriedOver, carriedOver.hasContent {
                        viewModel.applyCarryOver(carriedOver)
                    }
                    // Después de la foto de partida: el reparto cuenta como escrito y la X pregunta antes de perderlo.
                    if let receiptSplit {
                        applyReceiptSplit(receiptSplit)
                    }
                }
                // Nunca autoenfocamos el monto: el form abre sin teclado (decisión de UX).
                // M6: defensa profundidad — si VM no resolvió current user (members no cargados),
                // canSave queda bloqueado pero el form sigue navegable.
                #if DEBUG
                if !viewModel.isReady {
                    print("GroupExpenseFormView: VM not ready (currentUserMemberID nil) — canSave will block save")
                }
                #endif
            }
            .sheet(isPresented: $showDatePicker) {
                DatePickerSheet(selectedDate: $viewModel.date)
            }
            .sheet(isPresented: $showCurrencyPicker) {
                // NavigationStack para que el .toolbar con la "X" de CurrencySelectorView
                // se renderice (sin barra de navegación no hay dónde colocarlo).
                NavigationStack {
                    CurrencySelectorView(selectedCurrency: currencyCodeBinding)
                }
                .yalaSheetDetents([.large])
            }
            .sheet(isPresented: $showAccountSelector) {
                // M6: filtrado por moneda para que la cuenta seleccionada siempre sea compatible.
                AccountSelectorSheet(
                    selectedAccount: $viewModel.selectedAccount,
                    title: L10n.Transaction.account,
                    currencyFilter: viewModel.currencyCode,
                    sizing: .mediumFirst,
                    onCreatedAccount: adoptCreatedAccount
                )
            }
            // Card 10u2: con dos homónimas, la que se queda es la que leerá el puente.
            .sheet(isPresented: $showSubcategorySelector, onDismiss: { viewModel.alignSubcategoryWithBridge() }) {
                SubcategorySelectorSheet(
                    selectedSubcategory: $viewModel.selectedSubcategory,
                    transactionType: .expense,
                    // Grupos B · card 7: también las de ingreso (una venta). No al pasar un registro: es un gasto, y una
                    // venta haría que el puente lo retirara de tus cuentas.
                    offersIncome: !viewModel.isConversion,
                    sizing: .mediumFirst
                )
            }
            // Grupos de 2: cuatro opciones rápidas. «Más opciones» cierra la hoja y despliega el
            // reparto completo en el formulario.
            .sheet(isPresented: $showTwoPersonSplit) {
                GroupTwoPersonSplitView(viewModel: viewModel) {
                    showTwoPersonSplit = false
                    expandedSection = .split
                }
            }
            // M6: si user cambia moneda y la cuenta seleccionada deja de ser compatible,
            // se limpia. El form vuelve a pedir cuenta antes de guardar (canSave bloquea).
            .onChange(of: viewModel.currencyCode) { _, _ in
                viewModel.resetAccountIfIncompatible()
            }
            .asksBeforeDiscardingGroupForm(
                hasUnsavedInput: hasUnsavedInput,
                title: L10n.GroupsDiscard.expenseTitle,
                isPresented: $showDiscardAlert,
                onDiscard: { dismiss() }
            )
        }
    }

    // MARK: - No tirar lo escrito (decisión 39 de 2.3)

    /// Algo distinto de lo que había al abrir. Con la pantalla de éxito delante ya está guardado.
    private var hasUnsavedInput: Bool {
        guard !showSuccessScreen else { return false }
        return GroupFormDiscardLogic.asksBeforeDiscarding(current: viewModel.formSnapshot, baseline: formBaseline)
    }

    /// La cuenta que la hoja de cuentas acaba de crear no cuenta como cambio (pulido 2.3.1): se pone y entra en la foto de
    /// partida si hasta entonces nada había cambiado.
    private func adoptCreatedAccount(_ account: Account) {
        let before = viewModel.formSnapshot
        viewModel.selectedAccount = account
        formBaseline = GroupFormDiscardLogic.baselineAfterCreatedAccount(
            baseline: formBaseline, beforePick: before, afterPick: viewModel.formSnapshot)
    }

    private func closeOrAskToDiscard() {
        if hasUnsavedInput {
            dismissKeyboard()
            showDiscardAlert = true
        } else {
            dismiss()
        }
    }

    /// El (i) de los dos avisos del formulario: la Gota de Yala IA en reposo con la mascota encendida (pieza 10 de la
    /// mascota: «la mascota va dentro de todos los (i) de la app»); apagada, el (i) de siempre. Decoración en los dos.
    @ViewBuilder private var noticeInfoIcon: some View {
        if appPreferences.muestraMascota(en: .ayuda) {
            MascotaInfoCirculo(lado: min(ladoGotaInfo, MascotaReglas.topeEnUso), variante: .gotaSola)
        } else {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.thAccentText)
                .accessibilityHidden(true)
        }
    }

    /// Tras cambiar de grupo con algo escrito (F3): lo escrito se quedó; quién pagó y el reparto, no.
    private var groupChangedNotice: some View {
        HStack(alignment: .top, spacing: DS.Spacing.sm) {
            noticeInfoIcon
            Text(L10n.GroupsDiscard.groupChangedNotice)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard(padding: 0, radius: DS.Radius.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("group_expense_group_changed_notice")
    }

    // MARK: - Central Content

    /// Fecha, descripción y monto en el orden, el tamaño y el aire de Nuevo registro; debajo, quién paga y cómo se reparte.
    /// Como la hoja B1 de Nuevo registro: la descripción, el monto con la cápsula de moneda, la subcategoría bajo el monto
    /// con su categoría y, después, lo propio de Grupos (quién pagó y el reparto). La fecha baja a la fila de abajo.
    private var centralContent: some View {
        VStack(spacing: DS.Spacing.xl) {
            descriptionField
            amountDisplay
            subcategoryBlock
            whoPaysCard
        }
    }

    /// La subcategoría rellena de su color y, elegida, «● Categoría» (B1). Sin necesidad: en Grupos no se elige, como en
    /// un gasto de grupo abierto desde Nuevo registro.
    private var subcategoryBlock: some View {
        VStack(spacing: DS.Spacing.sm) {
            SelectionChip(
                icon: viewModel.selectedSubcategory?.effectiveIconName ?? "tag",
                text: viewModel.selectedSubcategory?.name ?? L10n.Transaction.subcategory,
                isSelected: viewModel.selectedSubcategory != nil,
                color: subcategoryChipColor,
                fillsWhenSelected: true
            ) {
                dismissKeyboard()
                showSubcategorySelector = true
            }
            .accessibilityIdentifier("group_expense_subcategory_chip")

            if let subcategory = viewModel.selectedSubcategory {
                CategoryNeedLine(category: subcategory.safeCategory, need: nil, onNeedTap: {})
            }
        }
    }

    // MARK: - Date Chip

    /// La pastilla de fecha de los tres formularios (registro unificado); antes iba en letra pequeña junto al grupo.
    private var dateChip: some View {
        // En la fila de abajo, como «Hoy» de la hoja B1.
        RecordDateValueChip(text: dateChipText) {
            dismissKeyboard()
            showDatePicker = true
        }
        // Al pasar un registro, la fecha es la suya: cambiarla aquí cambiaría el registro.
        .disabled(viewModel.isConversion)
        // El chip no era alcanzable desde XCUITest, y sin él la FECHA del prellenado no se podía
        // afirmar: es el campo del bug que `GroupExpensePrefillTemplate.date` existe para impedir
        // (un borrador de hace tres días convirtiéndose en un gasto fechado HOY). El label expone
        // `dateChipText`, así que un test puede distinguir «Hoy» de una fecha real.
        .accessibilityIdentifier("group_expense_date_chip")
        .accessibilityLabel(dateChipText)
    }

    /// Lo que devuelve la hoja del recibo (Voz o Foto de Grupos): el formulario se rellena con el total, la descripción y el reparto exacto, y
    /// la persona sigue aquí (cuenta, categoría, quién pagó) y guarda como siempre.
    ///
    /// La fecha y una descripción ya escritas se quedan: el recibo no trae fecha, y sin nombre de local no borra la que
    /// la persona puso antes de abrirlo.
    private func applyReceiptSplit(_ template: GroupExpensePrefillTemplate) {
        let typedDescription = viewModel.expenseDescription
        let chosenDate = viewModel.date
        viewModel.applyTemplate(template)
        viewModel.date = chosenDate
        if template.description.isEmpty { viewModel.expenseDescription = typedDescription }
        expandedSection = .split
    }

    private var dateChipText: String {
        if Calendar.current.isDateInToday(viewModel.date) { return L10n.Date.today }
        if Calendar.current.isDateInYesterday(viewModel.date) { return L10n.Date.yesterday }
        return viewModel.date.formatted(.dateTime.day().month(.abbreviated))
    }

    // MARK: - Description Field

    private var descriptionField: some View {
        TextField(L10n.Groups.Expense.descriptionPlaceholder, text: $viewModel.expenseDescription)
            .recordDescriptionStyle()
            .autocorrectionDisabled(false)
            .focused($focusedField, equals: .description)
            .accessibilityLabel(L10n.Groups.Expense.descriptionPlaceholder)
            .accessibilityIdentifier("group_expense_description")
            .overlay(alignment: .bottom) { missingMark(for: .description) }
    }

    // MARK: - Amount Display

    private var amountFontSize: CGFloat {
        let length = viewModel.amountString.count
        let ratio: CGFloat
        switch length {
        case 0...7: ratio = 1.0
        case 8...9: ratio = 54.0 / 64.0
        case 10...11: ratio = 46.0 / 64.0
        case 12...13: ratio = 38.0 / 64.0
        default: ratio = 32.0 / 64.0
        }
        return baseAmountSize * ratio
    }

    private var amountDisplay: some View {
        // La cápsula centrada en vertical con el monto, como en Nuevo registro (Jürgen, 25-nov-2026).
        HStack(alignment: .center, spacing: DS.Spacing.sm) {
            currencyChip

            // El rosa del gasto de los tres formularios de registro (registro unificado); antes, el acento del tema. Sin
            // monto, el «0.00» es el ejemplo gris de Nuevo registro, no una cifra escrita. (Cambiar el color de un campo
            // mientras se escribe no se aplica hasta salir de él: por eso el gris va en el ejemplo y no en el texto.)
            TextField("", text: $viewModel.amountString, selection: $amountSelection.onlyWhenRequested,
                      prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary))
                .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                .foregroundStyle(Color.recordFormAmount(isIncome: false))
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .focused($focusedField, equals: .amount)
                // Lote 06 de mejoras 2.3: sin nombre, VoiceOver leía el ejemplo «0.00».
                .accessibilityLabel(L10n.GroupsNecesarias06.expenseAmountA11y)
                .accessibilityValue(amountA11yValue)
                .accessibilityIdentifier("group_expense_amount")
                // Al pasar un registro, el importe es el suyo: el puente lo reescribiría al del gasto.
                .disabled(viewModel.isConversion)
                .fixedSize(horizontal: true, vertical: false)
                .onChange(of: focusedField) { _, newFocus in
                    if newFocus == .amount
                        && (viewModel.amountString == "0" || viewModel.amountString == "0.00" || viewModel.amountString == "0,00")
                    {
                        viewModel.amountString = ""
                    }
                    if newFocus != .amount {
                        amountSelection = nil
                        // Vacío o en cero se queda vacío y enseña el ejemplo gris (antes se escribía «0.00» de verdad).
                        if viewModel.amountString.isEmpty || viewModel.amount == 0 {
                            viewModel.amountString = ""
                        } else {
                            viewModel.amountString = AmountInputHelper.formatWithGrouping(viewModel.amount)
                        }
                    }
                }
                .onChange(of: viewModel.amountString) { _, newValue in
                    // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                    guard let reformatted = AmountInputHelper.reformatKeepingCaret(newValue, selection: amountSelection)
                    else { return }
                    viewModel.amountString = reformatted.text
                }
        }
        .padding(.bottom, DS.Spacing.xs)
        .overlay(alignment: .bottom) { missingMark(for: .amount) }
    }

    // MARK: - Currency Chip

    /// Respeta `appPreferences.currencyDisplayFormat`: `.symbol` muestra "S/"/"£"/"$",
    /// `.code` muestra "PEN"/"GBP"/"USD".
    private var displayedCurrency: String {
        switch appPreferences.currencyDisplayFormat {
        case .symbol: return CurrencyCode.symbol(for: viewModel.currencyCode)
        case .code: return viewModel.currencyCode
        }
    }

    /// La cápsula «S/ ▾» de la hoja B1; en Grupos abre su hoja de monedas (la del grupo y las demás).
    private var currencyChip: some View {
        AmountCurrencyCapsule(
            label: displayedCurrency,
            options: [],
            // Lote 06 de mejoras 2.3: VoiceOver dice cuál, no solo «Moneda».
            current: AppLocale.current.localizedString(forCurrencyCode: viewModel.currencyCode) ?? viewModel.currencyCode,
            identifierPrefix: "group_expense",
            onTapInsteadOfMenu: {
                dismissKeyboard()
                showCurrencyPicker = true
            },
            onChoose: { _ in }
        )
        .disabled(viewModel.isConversion)
    }

    /// «S/ 400.00», o «sin importe» con el campo vacío.
    private var amountA11yValue: String {
        viewModel.amount > 0
            ? appPreferences.currency(viewModel.amount, currencyCode: viewModel.currencyCode)
            : L10n.GroupsNecesarias06.amountEmptyA11y
    }

    // MARK: - Group Context Chip

    /// El grupo del gasto, arriba, en el sitio que en Nuevo registro ocupa el control segmentado (registro unificado,
    /// Jürgen 2026-10-31): Grupos no tiene tipos. Editable al crear desde el FAB del tab; solo lectura dentro del detalle.
    @ViewBuilder
    private var groupContextChip: some View {
        switch groupChip {
        case .hidden:
            EmptyView()
        case .readOnly:
            groupChipLabel(showsChevron: false)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("group_expense_group_chip")
                .accessibilityLabel("\(L10n.Groups.groupLabel): \(group.name)")
        case .editable:
            // Compartido estándar (29-nov-2026): el mismo botón «Compartido» que el resto de registros, arriba de la
            // descripción como en todas las pantallas (Jürgen, opción B).
            sharedChip
        }
    }

    /// El grupo o la persona elegidos, con el mismo botón que el resto de registros (Compartido estándar, 29-nov-2026).
    /// Solo cuando se puede cambiar: al tocarlo entrega lo escrito, que viaja a lo que se elija.
    @ViewBuilder
    private var sharedChip: some View {
        if case .editable(let onTap) = groupChip {
            CompartidoBoton(eleccion: CompartidoEleccion(group)) {
                dismissKeyboard()
                onTap(viewModel.carryOver)
            }
            .accessibilityIdentifier("group_expense_group_chip")
            .accessibilityLabel("\(L10n.Groups.groupLabel): \(group.name)")
        }
    }

    /// El grupo al tamaño de la pastilla de la fecha, con su icono y su color. Solo lleva cápsula cuando se puede tocar
    /// (con chevron): dentro del detalle es contexto y no responde, y con cápsula parecería un botón. El a11y label
    /// conserva «Grupo: <nombre>».
    private func groupChipLabel(showsChevron: Bool) -> some View {
        RecordPillLabel(
            icon: group.iconName,
            iconColor: Color(hex: group.colorHex),
            text: group.name,
            showsChevron: showsChevron,
            filled: showsChevron
        )
    }

    // MARK: - Pagado por · Reparto (frase + secciones plegables)

    /// Qué parte está abierta debajo de la frase. Una a la vez: abrir una pliega la otra.
    private enum ExpandedSection { case payer, split }

    private var memberColors: [String: Color] {
        GroupMemberPalette.colors(
            for: members.map { $0.id.uuidString },
            currentMemberID: viewModel.currentUserMemberID,
            names: memberNameLookup
        )
    }

    /// Quién pagó y cómo se reparte, dicho en una frase (molde de Splitwise, feedback del
    /// 2026-10-04: menos ruido a primera vista). En grupos de 3+, «Pagado por [Ana] y dividido
    /// [en partes iguales]» con las dos piezas tocables; cada una abre su parte debajo. En grupos
    /// de 2, una sola pastilla con la frase entera que abre las cuatro opciones rápidas; «Más
    /// opciones» despliega el reparto completo. La cuenta del Caso A ya no va aquí: es una pastilla de abajo,
    /// junto a la subcategoría, como en Nuevo registro (registro unificado).
    private var whoPaysCard: some View {
        let colors = memberColors
        return VStack(spacing: DS.Spacing.lg) {
            // Al pasar un registro pagaste tú: sin las opciones rápidas, que también cambian el pagador.
            if viewModel.isTwoPersonGroup && !viewModel.isConversion && expandedSection == nil {
                twoPersonSentence
            } else {
                splitSentence
            }

            if expandedSection == .payer {
                payerPicker(colors: colors)
                    .transition(.opacity)
            }

            if expandedSection == .split {
                GroupSplitEditorCard(
                    viewModel: viewModel,
                    onRequestQuickOptions: viewModel.isTwoPersonGroup && !viewModel.isConversion
                        ? { openQuickOptions() } : nil
                )
                .padding(DS.Spacing.lg)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                        .fill(.thCard)
                )
                .transition(.opacity)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("group_expense_paidby_card")
    }

    private func toggle(_ section: ExpandedSection) {
        dismissKeyboard()
        dsWithAnimation(reduceMotion) {
            expandedSection = expandedSection == section ? nil : section
        }
    }

    /// Nombre del pagador dentro de la frase: «ti» para el usuario actual («Pagado por ti»).
    private var payerSentenceName: String {
        guard !viewModel.paidByMemberID.isEmpty else { return "—" }
        if viewModel.paidByMemberID == viewModel.currentUserMemberID { return L10n.Groups.Member.youObject }
        return memberNameLookup[viewModel.paidByMemberID] ?? "—"
    }

    /// Lo que VoiceOver lee tras «Dividido»: el reparto real de las partes calculadas («Todo de Pia»), no el tipo
    /// guardado, que es `equal` también cuando todo es de una persona (encargo del 2026-11-27).
    private var spokenSplitLabel: String {
        GruposPulidoDivisionDetalleText.splitLabel(
            splitType: viewModel.splitType.rawValue,
            shares: viewModel.calculatedShares ?? [],
            currentMemberID: viewModel.currentUserMemberID
        ) { memberNameLookup[$0] ?? "—" }
    }

    /// Grupos de 3+: «Pagado por [Ana] y dividido [en partes iguales]». Si no cabe en una línea,
    /// pasa a dos, partida por la «y».
    private var splitSentence: some View {
        let payerPiece = HStack(spacing: DS.Spacing.sm) {
            Text(L10n.Groups.Expense.paidByTitle)
                .foregroundStyle(.secondary)
            sentenceToken(
                text: payerSentenceName,
                isOpen: expandedSection == .payer,
                warning: false,
                identifier: "group_expense_paidby_row",
                a11yLabel: "\(L10n.Groups.Expense.paidByTitle): \(payerSentenceName)"
            ) { toggle(.payer) }
            // Al pasar un registro, pagaste tú: el dinero salió de tu cuenta.
            .disabled(viewModel.isConversion)
        }
        let splitPiece = HStack(spacing: DS.Spacing.sm) {
            Text(L10n.Groups.Expense.andDividedLabel)
                .foregroundStyle(.secondary)
            sentenceToken(
                text: viewModel.splitType.inlineLabel,
                isOpen: expandedSection == .split,
                warning: !viewModel.isSharesBalanced,
                identifier: "group_expense_split_row",
                a11yLabel: "\(L10n.Groups.Expense.dividedLabel): \(spokenSplitLabel)"
            ) { toggle(.split) }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.Spacing.sm) { payerPiece; splitPiece }
            VStack(spacing: DS.Spacing.sm) { payerPiece; splitPiece }
        }
        .font(DS.Typography.body)
        .frame(maxWidth: .infinity)
    }

    /// Una pieza tocable de la frase. Abierta, en el color del tema.
    private func sentenceToken(
        text: String,
        isOpen: Bool,
        warning: Bool,
        identifier: String,
        a11yLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.xxs) {
                Text(text)
                    .lineLimit(1)
                if warning {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(DS.Typography.labelTiny)
                        .foregroundStyle(Color.hotPink)
                        .accessibilityHidden(true)
                }
            }
            // En reposo, el tinte del tema (se ve tocable); abierta, el tema sólido (se está
            // editando). Decisión de Jürgen, 2026-10-04.
            .foregroundStyle(isOpen ? theme.onAccent : theme.accentText)
            .padding(.horizontal, DS.Spacing.md)
            .padding(.vertical, DS.Spacing.xs)
            .background(Capsule().fill(isOpen ? theme.accent : theme.accent.opacity(0.18)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(a11yLabel)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    /// Grupos de 2: la frase entera en una pastilla. Abre las cuatro opciones rápidas.
    private var twoPersonSentence: some View {
        let text = "\(L10n.Groups.Expense.paidByTitle) \(payerSentenceName) \(L10n.Groups.Expense.andDividedLabel) \(viewModel.splitType.inlineLabel)"
        return Button {
            openQuickOptions()
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Text(text)
                    .multilineTextAlignment(.center)
                if !viewModel.isSharesBalanced {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(DS.Typography.labelTiny)
                        .foregroundStyle(Color.hotPink)
                        .accessibilityHidden(true)
                }
            }
            .font(DS.Typography.body)
            .foregroundStyle(theme.accentText)
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .background(Capsule().fill(theme.accent.opacity(0.18)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(text)
        .accessibilityHint(L10n.Groups.Expense.TwoPerson.quickOptions)
        .accessibilityIdentifier("group_expense_quick_options")
    }

    /// Avatares para elegir quién pagó.
    private func payerPicker(colors: [String: Color]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: DS.Spacing.lg) {
                ForEach(members, id: \.id) { member in
                    payerOption(member, color: colors[member.id.uuidString] ?? theme.accent)
                }
            }
            .padding(.vertical, DS.Spacing.sm)
            .padding(.horizontal, DS.Spacing.lg)
        }
        .fadesTowardVerticalBar()
        // El anillo del elegido sobresale del avatar: sin esto el scroll lo recorta.
        .scrollClipDisabled()
        .padding(.vertical, DS.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                .fill(.thCard)
        )
    }

    private func openQuickOptions() {
        openSplitIfAmountValid { showTwoPersonSplit = true }
    }

    private func payerOption(_ member: SplitMember, color: Color) -> some View {
        let id = member.id.uuidString
        let isSelected = viewModel.paidByMemberID == id
        let name = payerDisplayName(member)
        return Button {
            dismissKeyboard()
            // Elegir quién pagó: selección (card C4; mapa de `DS.Haptic`).
            if !isSelected { DS.Haptic.selection() }
            viewModel.paidByMemberID = id
        } label: {
            VStack(spacing: DS.Spacing.xs) {
                ZStack {
                    Circle()
                        .fill(isSelected ? color : color.opacity(0.2))
                        .frame(width: payerAvatarSize, height: payerAvatarSize)
                    Text(String(member.resolvedDisplayName.prefix(1)).uppercased())
                        .font(DS.Typography.headline)
                        .foregroundStyle(isSelected ? Color.white : color)
                }
                .overlay {
                    if isSelected {
                        Circle()
                            .stroke(color, lineWidth: 2)
                            .padding(-DS.Spacing.xs)
                    }
                }
                Text(name)
                    .font(DS.Typography.caption)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .frame(maxWidth: payerAvatarSize + DS.Spacing.xl)
            }
            .opacity(member.isActive ? 1 : 0.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("group_expense_payer_\(member.resolvedDisplayName)")
    }


    /// «Tú» para el usuario actual (sin paréntesis: aquí es el nombre); el resto, su nombre.
    private func payerDisplayName(_ member: SplitMember) -> String {
        if member.id.uuidString == viewModel.currentUserMemberID { return L10n.Groups.Member.youName }
        return memberNameLookup[member.id.uuidString] ?? member.resolvedDisplayName
    }

    // MARK: - Bottom Chips

    /// La fila de abajo, como la hoja B1 de Nuevo registro: la fecha y la cuenta, cuando pagas tú (Caso A con el puente
    /// activo), en una sola línea; si no cabe, se trunca el nombre de la cuenta. La subcategoría subió bajo el monto. La
    /// cuenta conserva el identificador de la fila que sustituyó (`group_expense_account_row`) y la marca cuando falta.
    /// Debajo, lo que de verdad pasa en tus registros cuando pagas tú.
    private var bottomChips: some View {
        VStack(spacing: DS.Spacing.sm) {
            // La fila de abajo de la hoja B1, siempre en una línea: Hoy · Cuenta. Sin «#»: Grupos no lleva etiquetas.
            OneLineChipRow(spacing: DS.Spacing.sm) {
                dateChip

                if viewModel.isAccountRequired {
                    RecordValueChip(
                        icon: "creditcard",
                        iconColor: viewModel.selectedAccount.map { Color(hex: $0.colorHex) },
                        text: viewModel.selectedAccount?.name ?? L10n.Transaction.account,
                        isSet: viewModel.selectedAccount != nil,
                        isMissing: markedMissingField == .account
                    ) {
                        dismissKeyboard()
                        showAccountSelector = true
                    }
                    // Al pasar un registro, la cuenta es la suya y se queda.
                    .disabled(viewModel.isConversion)
                    .accessibilityIdentifier("group_expense_account_row")
                    .shrinksInChipRow()
                }
            }
            .padding(.horizontal, DS.Spacing.lg)

            outflowLine
        }
    }

    /// «Salen S/ 240.00 de tu cuenta y te deben S/ 160.00»: solo al crear, cuando pagas tú y el reparto cuadra
    /// (`GroupExpenseOutflowLineLogic`). No dice «tu parte»: lo que sale de la cuenta es el gasto entero. Con una venta
    /// (card 7) dice quién te debe y cuándo cuenta como ingreso.
    @ViewBuilder
    private var outflowLine: some View {
        if let sale = GroupExpenseOutflowLineLogic.saleLine(
            isSale: viewModel.isSale,
            isGroupsOnlySession: viewModel.isGroupsOnlySession,
            amount: viewModel.amount,
            hasParticipants: viewModel.hasSelectedMembers,
            sharesBalanced: viewModel.isSharesBalanced,
            shares: viewModel.calculatedShares,
            myMemberID: viewModel.currentUserMemberID
        ) {
            let owed = appPreferences.currency(sale.owedToYou, currencyCode: viewModel.currencyCode, forceFullPrecision: true)
            let debtor = sale.debtorMemberID.flatMap { id in viewModel.members.first { $0.id.uuidString == id } }
            Label(
                debtor.map { L10n.Groups.Expense.saleLineOne(payerDisplayName($0), owed) }
                    ?? L10n.Groups.Expense.saleLineMany(owed),
                systemImage: "arrow.down.left.circle"
            )
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, DS.Spacing.xl)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("group_expense_sale_line")
        } else if let line = GroupExpenseOutflowLineLogic.line(
            accountRequired: viewModel.isAccountRequired,
            isEditing: viewModel.isEditMode,
            amount: viewModel.amount,
            hasParticipants: viewModel.hasSelectedMembers,
            sharesBalanced: viewModel.isSharesBalanced,
            myShare: GroupExpenseOutflowLineLogic.myStoredShare(
                viewModel.calculatedShares, myMemberID: viewModel.currentUserMemberID)
        ) {
            let paidOut = appPreferences.currency(line.paidOut, currencyCode: viewModel.currencyCode, forceFullPrecision: true)
            let text = line.owedToYou.map {
                L10n.Groups.Expense.outflowLine(
                    paidOut,
                    appPreferences.currency($0, currencyCode: viewModel.currencyCode, forceFullPrecision: true)
                )
            } ?? L10n.Groups.Expense.outflowLineNoDebt(paidOut)
            Label(text, systemImage: "arrow.left.arrow.right.circle")
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.xl)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("group_expense_outflow_line")
        }
    }

    private var subcategoryChipColor: Color? {
        guard let sub = viewModel.selectedSubcategory else { return nil }
        return Color(hex: sub.safeCategory.colorHex)
    }

    // MARK: - Register Button

    /// UX 2.2 · L13-9 (decisión B): «Guardar» está SIEMPRE activo; si falta algo, tocarlo lo dice (`missingFieldHint`).
    /// Solo se apaga con el grupo congelado por migración, que ya tiene su aviso encima. La lectura de
    /// `group.isMigratedFrozen` sobre el @Model vivo es reactiva: un pull que congele el grupo voltea el botón solo.
    private var saveButtonEnabled: Bool {
        !group.isMigratedFrozen
    }

    private var registerButton: some View {
        Button {
            handleSave()
        } label: {
            HStack {
                if viewModel.isSaving {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(DS.Typography.headline)
                    Text(L10n.Action.save)
                        .font(DS.Typography.headline)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(saveButtonEnabled ? theme.accent : DS.Semantic.disabledForeground.opacity(0.4))
        .foregroundStyle(saveButtonEnabled ? theme.onAccent : Color.white)
        .controlSize(.large)
        .disabled(!saveButtonEnabled || viewModel.isSaving || optInInFlight)
        .accessibilityIdentifier("group_expense_save")
        .dsAnimation(.easeInOut(duration: 0.2), value: saveButtonEnabled, reduceMotion: reduceMotion)
    }

    // MARK: - Migrated Frozen Hint

    /// Banner compacto (molde de `MigratedGroupBanner` del detalle) sobre el botón Guardar
    /// cuando el grupo está congelado por migración: explica por qué no se puede guardar y
    /// remite a volver a entrar. Reusa `Groups.Migrated.bannerBody` (0 keys nuevas).
    @ViewBuilder
    private var migratedFrozenHint: some View {
        if group.isMigratedFrozen {
            HStack(alignment: .center, spacing: DS.Spacing.sm) {
                Image(systemName: "icloud.and.arrow.up")
                    .font(DS.Typography.label)
                    .foregroundStyle(DS.Semantic.warningForeground)
                Text(L10n.Groups.Migrated.bannerBody)
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                Spacer(minLength: DS.Spacing.none)
            }
            .padding(DS.Spacing.md)
            .background(DS.Semantic.warningBackground, in: RoundedRectangle(cornerRadius: DS.Radius.md))
            .accessibilityElement(children: .combine)
            .padding(.horizontal, DS.Spacing.xl)
            .padding(.bottom, DS.Spacing.md)
        }
    }

    // MARK: - Actions

    private func handleSave() {
        dismissKeyboard()
        // Quien quedó sin valor en %/monto/partes no participa. Antes lo hacía el cierre de la
        // hoja de división; con el reparto en el formulario, se hace al guardar.
        viewModel.purgeEmptyParticipants()
        // L13-9: con algo pendiente, «Guardar» no guarda: marca el campo y dice qué falta.
        if let missing = viewModel.firstMissingField {
            showMissingField(missing)
            return
        }
        showsMissingField = false
        guard viewModel.save() else {
            // El save falló (throw atrapado en el VM). Presenta el error en vez de morir mudo:
            // cubre el grupo congelado por migración, la carrera pull-congela-mientras-guardas
            // y cualquier otro saveError. Sin esto el botón quedaba activo sin feedback alguno.
            if viewModel.saveError != nil {
                DS.Haptic.error()
                showSaveErrorAlert = true
            }
            return
        }
        DS.Haptic.success()
        // Ya está guardado: cerrar desde aquí (o al volver con «Editar») no pierde nada.
        formBaseline = viewModel.formSnapshot
        // «Nuevo gasto» abrirá en este grupo la próxima vez (decisión 39 de 2.3, F3).
        if viewModel.lastCreatedExpenseID != nil {
            LastExpenseGroupMark.record(group.id)
        }

        // F4: pago planificado de grupo — cierra el ciclo (marca pagado, avanza fecha, vincula
        // scheduledPaymentID en la TX real, borra el draft) en cuanto el SplitExpense existe,
        // independiente del alert opt-in de abajo. No-op para callers normales (callback nil).
        if let createdID = viewModel.lastCreatedExpenseID {
            onExpenseCreated?(createdID)
        }

        // Flujo Inbox (`presentsSuccessScreen == false`): comportamiento original — sin pantalla
        // de éxito. El opt-in (Caso A + bridge OFF) sigue gateando el dismiss.
        guard presentsSuccessScreen else {
            if optInApplies {
                pendingOptInExpenseID = viewModel.lastCreatedExpenseID
                showOptInAlert = true
                return
            }
            onSave()
            dismiss()
            return
        }

        // Flujo manual: construir el payload (crear o editar) y mostrar la pantalla de éxito.
        successData = buildSuccessData()

        // Opt-out: si Caso A + bridge OFF + creación, primero el alert; al resolver, se presenta
        // la pantalla de éxito (ver `resolveAfterOptIn`). El alert vive en `formView`, que sigue
        // montado (aún no activamos `showSuccessScreen`).
        if optInApplies {
            pendingOptInExpenseID = viewModel.lastCreatedExpenseID
            showOptInAlert = true
            return
        }

        presentSuccess()
    }

    /// Opt-out: Caso A + bridge effective OFF + creación (no edit). Una venta no pregunta: no salió dinero de ninguna
    /// cuenta que registrar (card 7). NO en una sesión solo-grupos: ahí el
    /// bridge es M5 puro (par virtual, sin TX real) y el invitado minimal no tiene cuentas
    /// personales donde registrar — consistente con `isAccountRequired` y el gate Caso C de
    /// `SettlementFormView`. Solo aplica en creación (`lastCreatedExpenseID != nil`).
    private var optInApplies: Bool {
        // Al pasar un registro no se pregunta: el registro ya está en tus cuentas.
        !viewModel.isConversion
            && !viewModel.effectiveBridgeEnabled
            && !viewModel.isGroupsOnlySession
            && viewModel.isCaseA
            && !viewModel.isSale
            && viewModel.lastCreatedExpenseID != nil
    }

    /// Presenta la pantalla de éxito tras un pequeño delay (deja asentar el teclado/estado),
    /// espejando `NewTransactionView.showTransactionSuccess`.
    private func presentSuccess() {
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            dsWithAnimation(reduceMotion) {
                showSuccessScreen = true
            }
        }
    }

    /// Construye el payload de la pantalla de éxito desde el estado actual del VM (post-save).
    /// - Parameter optIn: cómo terminó el aviso «¿Lo registramos?» cuando se hizo; con él la línea de «qué pasó con tu
    ///   dinero» (L13-3) dice en qué cuenta quedó o si espera en la Bandeja (L13-7).
    private func buildSuccessData(optIn: GroupExpenseOptInResolution? = nil) -> GroupExpenseSuccessData {
        let shares = viewModel.calculatedShares ?? []
        let participants = shares.map { share in
            GroupExpenseSuccessData.Participant(
                id: share.memberID,
                name: memberNameLookup[share.memberID] ?? "—",
                amount: share.amount
            )
        }
        let debt = GroupExpenseSuccessLogic.debt(
            total: viewModel.amount,
            shares: shares,
            currentUserMemberID: viewModel.currentUserMemberID,
            paidByMemberID: viewModel.paidByMemberID
        )
        return GroupExpenseSuccessData(
            groupName: group.name,
            groupColorHex: group.colorHex,
            date: viewModel.date,
            description: viewModel.expenseDescription,
            totalAmount: viewModel.amount,
            currencyCode: viewModel.currencyCode,
            paidByName: memberNameLookup[viewModel.paidByMemberID] ?? "—",
            paidByIsMe: viewModel.isCaseA,
            subcategoryName: viewModel.subcategoryName,
            accountName: viewModel.isCaseA ? viewModel.selectedAccount?.name : nil,
            accountColorHex: viewModel.isCaseA ? viewModel.selectedAccount?.colorHex : nil,
            splitType: viewModel.splitType,
            participants: participants,
            debt: debt,
            // `viewModel.isEditMode` ya es true aquí incluso tras CREAR (save() vincula
            // editingExpense al gasto nuevo). El discriminante de ESTE save es
            // lastCreatedExpenseID: non-nil solo en la rama de creación.
            isEditMode: viewModel.lastCreatedExpenseID == nil,
            currentUserMemberID: viewModel.currentUserMemberID,
            // Lo que la pantalla diría, confirmado contra lo que el puente dejó escrito (card dx3m).
            personalOutcome: GroupExpenseSuccessLogic.confirmedOutcome(
                GroupExpenseSuccessLogic.personalOutcome(
                    isCaseA: viewModel.isCaseA,
                    isGroupsOnlySession: viewModel.isGroupsOnlySession,
                    bridgeEnabled: viewModel.effectiveBridgeEnabled,
                    accountName: viewModel.selectedAccount?.name,
                    isCreation: viewModel.lastCreatedExpenseID != nil,
                    optIn: optIn,
                    myShare: viewModel.currentUserMemberID.flatMap { me in
                        shares.first(where: { $0.memberID == me })?.amount
                    } ?? 0
                ),
                trace: bridgeTrace()
            ),
            splitExpenseID: savedExpenseID,
            offersSplitLines: offersSplitLines(savedExpenseID),
            // Card 00xj: una venta no dice «¡Gasto agregado!».
            isSale: viewModel.isSale
        )
    }

    /// El gasto que se acaba de guardar (creado o editado).
    private var savedExpenseID: String? {
        viewModel.lastCreatedExpenseID ?? viewModel.editingExpense?.id.uuidString
    }

    /// Grupos B (card 6): «Partir tu parte» en la pantalla de éxito, con la misma puerta que el puente.
    private func offersSplitLines(_ expenseID: String?) -> Bool {
        guard let expenseID else { return false }
        do {
            return try GroupSplitLinesService.target(splitExpenseID: expenseID, context: modelContext)?.offersSplit ?? false
        } catch {
            #if DEBUG
            print("GroupExpenseFormView: Error: \(error)")
            #endif
            return false
        }
    }

    /// Lo que el puente dejó para el gasto que se acaba de guardar (creado o editado); `nil` si no se pudo leer.
    private func bridgeTrace() -> GroupExpenseBridgeTrace? {
        guard let expenseID = viewModel.lastCreatedExpenseID ?? viewModel.editingExpense?.id.uuidString else {
            return nil
        }
        do {
            return try GroupExpenseBridgeTraceReader.read(expenseID: expenseID, context: modelContext)
        } catch {
            #if DEBUG
            print("GroupExpenseFormView: Error: no se pudo leer lo que escribió el puente: \(error)")
            #endif
            return nil
        }
    }

    /// "Crear otro gasto": reinicia el VM a un form limpio del mismo grupo y vuelve al formulario.
    /// El gate `didInitialPrefill` (ya `true`) evita que el `onAppear` re-prellene.
    private func resetForAnother() {
        let vm = GroupExpenseViewModel(group: group, members: members, memberNameLookup: memberNameLookup)
        vm.setContext(modelContext)
        viewModel = vm
        formBaseline = vm.formSnapshot
        // El formulario nuevo no arrastra la marca de «qué falta» del anterior.
        showsMissingField = false
        dsWithAnimation(reduceMotion) {
            showSuccessScreen = false
            successData = nil
        }
    }

    /// «Sí, registrar»: crea el borrador y lo completa AHÍ MISMO (UX 2.2 · L13-7, decisión B de Jürgen): se abre la hoja de
    /// la Bandeja que pide la cuenta. Elegirla registra de verdad (o enlaza un movimiento que ya estaba, L13-15); cerrarla
    /// sin elegir deja el borrador en la Bandeja. El desenlace lo recoge `finishOptIn`.
    private func confirmOptIn() {
        guard let expenseID = pendingOptInExpenseID else { return }
        pendingOptInExpenseID = nil
        let draft: InboxDraft
        do {
            draft = try DraftService.shared.createGroupExpenseOptInDraft(
                splitExpenseID: expenseID,
                groupZoneID: group.cloudKitZoneID
            )
        } catch {
            #if DEBUG
            print("GroupExpenseFormView: createGroupExpenseOptInDraft failed: \(error)")
            #endif
            // Sin borrador no hay nada que completar: la pantalla de éxito dice lo que pasó de verdad (solo tu parte).
            if presentsSuccessScreen { successData = buildSuccessData(optIn: .declined) }
            resolveAfterOptIn()
            return
        }
        optInRegisteredAccount = nil
        optInSheetAppeared = false
        optInInFlight = true
        let completion = OptInCompletion(
            draft: draft, needsSubcategory: draft.needsUserInput.contains(DraftInputRequirement.subcategory))
        presentOptInSheet(completion, attempt: 1)
    }

    /// La alerta se está cerrando: la hoja se pide un momento después, y se comprueba que llegó. Si UIKit la descarta,
    /// se reintenta una vez; si tampoco, el borrador se queda en la Bandeja y el flujo sigue (lo dice la pantalla de éxito).
    private func presentOptInSheet(_ completion: OptInCompletion, attempt: Int) {
        Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            guard optInInFlight else { return }
            optInCompletion = completion
            do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
            guard optInInFlight, !optInSheetAppeared else { return }
            optInCompletion = nil
            if attempt < 2 {
                presentOptInSheet(completion, attempt: attempt + 1)
            } else {
                finishOptIn()
            }
        }
    }

    /// Se cerró la hoja de la cuenta: registrado (con su cuenta) o esperando en la Bandeja. Corre una sola vez por «Sí».
    private func finishOptIn() {
        guard optInInFlight else { return }
        optInInFlight = false
        let resolution: GroupExpenseOptInResolution = optInRegisteredAccount.map { .registered(accountName: $0) }
            ?? .waitingInInbox
        optInRegisteredAccount = nil
        if presentsSuccessScreen { successData = buildSuccessData(optIn: resolution) }
        resolveAfterOptIn()
    }

    /// La misma hoja que abriría la Bandeja para este borrador. La ruta se fija al abrirla: al aprobar, el borrador se
    /// borra, y volver a leerlo en un repintado sería leer un `@Model` borrado.
    @ViewBuilder
    private func optInCompletionSheet(_ completion: OptInCompletion) -> some View {
        if completion.needsSubcategory {
            GroupExpenseAccountAndSubcategoryFinalizationSheet(
                draft: completion.draft, onApproved: {}, onRegistered: { optInRegisteredAccount = $0 })
        } else {
            GroupExpenseAccountFinalizationSheet(
                draft: completion.draft, onApproved: {}, onRegistered: { optInRegisteredAccount = $0 })
        }
    }

    /// User dice "No" al alert opt-in: continúa sin crear draft.
    private func declineOptIn() {
        pendingOptInExpenseID = nil
        if presentsSuccessScreen { successData = buildSuccessData(optIn: .declined) }
        resolveAfterOptIn()
    }

    // MARK: - L13-9 · Qué falta

    /// Lo que se marca: el primer campo que falta, solo después de haber tocado «Guardar».
    private var markedMissingField: GroupExpenseMissingField? {
        showsMissingField ? viewModel.firstMissingField : nil
    }

    private static let bottomChipsAnchor = "group_expense_bottom_chips"

    private func scrollToAccountIfMissing(_ missing: GroupExpenseMissingField?, with scroller: ScrollViewProxy) {
        guard missing == .account else { return }
        dsWithAnimation(reduceMotion) {
            scroller.scrollTo(Self.bottomChipsAnchor, anchor: .bottom)
        }
    }

    private func showMissingField(_ missing: GroupExpenseMissingField) {
        DS.Haptic.error()
        dsWithAnimation(reduceMotion) {
            showsMissingField = true
            switch missing {
            case .description: focusedField = .description
            case .amount: focusedField = .amount
            case .payer: expandedSection = .payer
            case .participants, .split: expandedSection = .split
            case .account: dismissKeyboard()
            }
        }
        UIAccessibility.post(notification: .announcement, argument: missingFieldMessage(missing))
    }

    private func missingFieldMessage(_ missing: GroupExpenseMissingField) -> String {
        switch missing {
        case .description: L10n.Groups.Expense.missingDescription
        case .amount: L10n.Groups.Expense.missingAmount
        case .payer: L10n.Groups.Expense.missingPayer
        case .participants: L10n.Groups.Expense.missingParticipants
        case .split: L10n.Groups.Expense.missingSplit
        case .account: L10n.Groups.Expense.missingAccount
        }
    }

    /// Una línea sobre «Guardar» con lo que falta; desaparece cuando se completa.
    @ViewBuilder
    private var missingFieldHint: some View {
        if let missing = markedMissingField {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
                Text(missingFieldMessage(missing))
                    .font(DS.Typography.subheadline)
            }
            .foregroundStyle(DS.Semantic.errorForeground)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DS.Spacing.xl)
            .padding(.top, DS.Spacing.sm)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("group_expense_missing_hint")
            .transition(.opacity)
        }
    }

    /// La raya bajo la descripción o el importe cuando es eso lo que falta.
    @ViewBuilder
    private func missingMark(for field: GroupExpenseMissingField) -> some View {
        if markedMissingField == field {
            Capsule()
                .fill(DS.Semantic.errorForeground)
                .frame(height: 2)
                .accessibilityHidden(true)
        }
    }

    /// Tras resolver el alert opt-in: en flujo manual presenta la pantalla de éxito; en flujo
    /// Inbox mantiene el cierre directo original.
    private func resolveAfterOptIn() {
        if presentsSuccessScreen {
            presentSuccess()
        } else {
            onSave()
            dismiss()
        }
    }

    /// Abre las opciones rápidas (`open`) solo si ya hay un monto válido. Con monto 0
    /// muestra el alert pidiéndolo: dividir 0 no tiene sentido (los montos por persona
    /// quedarían en 0).
    private func openSplitIfAmountValid(_ open: () -> Void) {
        dismissKeyboard()
        guard viewModel.isAmountValid else {
            showAmountRequiredAlert = true
            return
        }
        open()
    }

    private func dismissKeyboard() {
        focusedField = nil
    }

    // MARK: - Helpers

    private var currencyCodeBinding: Binding<CurrencyCode> {
        Binding(
            get: { CurrencyCode(rawValue: viewModel.currencyCode) ?? .usd },
            set: { viewModel.currencyCode = $0.rawValue }
        )
    }
}

// MARK: - Opt-in (L13-7)

/// El borrador de «Sí, registrar» y qué hoja le toca, fijado al abrirla.
private struct OptInCompletion: Identifiable {
    let id = UUID()
    let draft: InboxDraft
    let needsSubcategory: Bool
}

// MARK: - Focus Field

private enum ExpenseField: Hashable {
    case amount
    case description
}
