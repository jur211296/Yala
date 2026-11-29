//
//  SettlementFormView.swift
//  Yala
//
//  Formulario para registrar un pago de liquidación entre miembros.
//

import SwiftUI
import SwiftData

struct SettlementFormView: View {

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Input

    let group: SplitGroup
    let debt: Debt
    let memberNameLookup: [String: String]
    /// Member ID del current user en este grupo (para distinguir Caso C/D). `nil` si
    /// no se pudo resolver — el alert opt-in no se mostrará (defensivo).
    let currentUserMemberID: String?
    /// Recibe el pago guardado y si se puede deshacer: Saldos enseña con él el aviso del saldo nuevo y «Deshacer»
    /// (decisión 37 de 2.3, C3). Tras «Sí, registrar» en tus cuentas no se puede: ver `optInDraftCreated`.
    let onSave: (SplitSettlement, Bool) -> Void

    // MARK: - State

    @State private var amountString: String
    @State private var note: String = ""
    @State private var date: Date = .now
    @State private var isSaving: Bool = false
    @State private var showSaveError: Bool = false
    @State private var saveErrorMessage: String = ""
    /// El pago ya apuntado, para el `onSave` que llega después del «¿Registrarlo en tus cuentas?».
    @State private var savedSettlement: SplitSettlement?
    /// Se creó el borrador del «Sí, registrar»: lo que se apruebe en su hoja es un movimiento sin enlace al pago, que
    /// «Deshacer» no se llevaría.
    @State private var optInDraftCreated = false
    /// Decisión 37 de 2.3 (C2): «Todo» deja a mano; «Una parte» deja escribir lo que se paga.
    @State private var paymentScope: SettlementSaldar23Logic.PaymentScope = .all

    // A0-Bridge: Caso C proactivo — cuenta para liquidación (solo .full/.completed)
    @State private var selectedAccount: Account? = nil
    @State private var showAccountSelector: Bool = false

    // Opt-out: alert post-save cuando bridge effective OFF en Caso C.
    @State private var pendingOptInSettlementID: String?
    @State private var showOptInAlert: Bool = false
    /// UX 2.2 · L13-7: tras «Sí, registrar», el borrador del pago se completa ahí mismo con la hoja de la Bandeja.
    @State private var optInDraftToComplete: InboxDraft?
    /// Del «Sí» al cierre: el botón sigue apagado (el pago ya está apuntado; tocarlo otra vez lo duplicaría) y el cierre
    /// corre una sola vez.
    @State private var optInInFlight = false
    /// La hoja llegó a montarse (solo su `onAppear` lo prueba).
    @State private var optInSheetAppeared = false

    // Toggle del segmented control superior: alterna entre el monto original
    // (`debt.currencyCode`) y el sugerido convertido a `group.currencyCode`.
    @State private var useSuggestedAmount: Bool = false

    /// Lote 12.3 (card rhgi, molde de L13-9): «Apuntar pago» siempre activo; tocarlo sin importe marca el campo y lo dice.
    @State private var showsMissingAmount = false
    @FocusState private var amountFocused: Bool
    /// El cursor del monto: al reformatear con la coma de miles se recoloca (`AmountInputHelper.reformatKeepingCaret`).
    @State private var amountSelection: TextSelection?
    /// La hoja de fecha de Nuevo registro (Hoy / Ayer / Anteayer y el calendario), desde «Hoy» de la fila de abajo (B1).
    @State private var showDatePicker = false
    @ScaledMetric(relativeTo: .largeTitle) private var baseAmountSize: CGFloat = 56 // A11Y-DT: @ScaledMetric

    /// Decisión 39 de 2.3 (F1): lo que la persona puede cambiar aquí. El importe llega precargado con la deuda, así que
    /// solo pregunta si se cambió algo respecto a lo de partida.
    private struct FormSnapshot: Equatable {
        let amountString: String
        let note: String
        let date: Date
        let useSuggestedAmount: Bool
        let accountID: PersistentIdentifier?
    }
    @State private var formBaseline: FormSnapshot?
    @State private var showDiscardAlert = false

    // MARK: - Init

    init(
        group: SplitGroup,
        debt: Debt,
        memberNameLookup: [String: String],
        currentUserMemberID: String?,
        onSave: @escaping (SplitSettlement, Bool) -> Void
    ) {
        self.group = group
        self.debt = debt
        self.memberNameLookup = memberNameLookup
        self.currentUserMemberID = currentUserMemberID
        self.onSave = onSave
        let initialAmount = AmountInputHelper.formatWithGrouping(debt.amount)
        let initialDate = Date.now
        self._amountString = State(initialValue: initialAmount)
        self._date = State(initialValue: initialDate)
        self._formBaseline = State(initialValue: FormSnapshot(
            amountString: initialAmount, note: "", date: initialDate, useSuggestedAmount: false, accountID: nil))
    }

    private var formSnapshot: FormSnapshot {
        FormSnapshot(amountString: amountString, note: note, date: date, useSuggestedAmount: useSuggestedAmount,
                     accountID: selectedAccount?.persistentModelID)
    }

    /// Algo distinto de lo que había al abrir. Con el pago ya apuntado (el «Sí» del puente en curso) no hay nada que perder.
    private var hasUnsavedInput: Bool {
        guard !optInInFlight else { return false }
        return GroupFormDiscardLogic.asksBeforeDiscarding(current: formSnapshot, baseline: formBaseline)
    }

    private func closeOrAskToDiscard() {
        if hasUnsavedInput {
            amountFocused = false
            showDiscardAlert = true
        } else {
            dismiss()
        }
    }

    // MARK: - Body

    // MARK: - Suggested Amount Computeds (cross-currency)

    /// Monto sugerido en `group.currencyCode` si el toggle del grupo está ON, el debt
    /// es cross-currency y existe un tipo de cambio que produzca un delta significativo.
    /// Si la conversión devuelve el mismo monto (sin rate disponible) → nil para ocultar
    /// el segmented silenciosamente.
    private var suggestedAmount: Double? { suggestedAmount(on: date) }

    /// Con el tipo de cambio del día del pago (decisión A, 2026-11-02): es el mismo con el que ese pago cubre una venta en
    /// otra divisa (`GroupTransactionBridge.convertAtPaymentDay`), así que pagar lo sugerido la deja cobrada entera.
    private func suggestedAmount(on paymentDate: Date) -> Double? {
        guard group.showDebtsInSingleCurrency,
              debt.currencyCode != group.currencyCode
        else { return nil }

        let converted = GroupTransactionBridge.convertAtPaymentDay(
            Decimal(debt.amount),
            from: debt.currencyCode,
            to: group.currencyCode,
            on: paymentDate,
            context: modelContext
        )
        let result = NSDecimalNumber(decimal: converted).doubleValue
        guard abs(result - debt.amount) > 0.01 else { return nil }
        return result
    }

    /// Currency efectivo según selección del segmented (Original / Sugerido).
    private var effectiveCurrency: String {
        useSuggestedAmount ? group.currencyCode : debt.currencyCode
    }

    /// Monto canónico para la moneda efectivo (sin contar edits manuales del user).
    private var effectiveCanonicalAmount: Double {
        useSuggestedAmount ? (suggestedAmount ?? debt.amount) : debt.amount
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.xxl) {
                    // Header: who pays whom
                    paymentHeader

                    // La nota, con el tamaño y el sitio de la descripción de la hoja B1 (antes, en una caja con la fecha).
                    noteField

                    // Segmented currency picker (solo si hay suggested amount real)
                    currencySegmentedControl

                    // C2: «Todo» o «Una parte»
                    paymentScopeControl

                    // Amount
                    amountSection

                    // C2: lo que queda, o el aviso de pagar de más
                    amountOutcomeHint

                    // La fila de abajo de la hoja B1, en una línea: Hoy · Cuenta (la cuenta, solo cuando la pides tú, A0-Bridge).
                    bottomRow

                    // Submit button
                    VStack(spacing: DS.Spacing.sm) {
                        missingAmountHint
                        // El id va en el botón y no en la pila: puesto en el contenedor pisaría el de la línea de arriba.
                        YalaPrimaryButton(saveButtonTitle, icon: "checkmark.circle.fill") {
                            handleSave()
                        }
                        .accessibilityIdentifier("settlement_form_save")
                    }
                    .disabled(isSaving || optInInFlight)
                    .padding(.horizontal, DS.Spacing.lg)
                }
                .padding(.top, DS.Spacing.lg)
                .padding(.bottom, DS.Spacing.safeBottom)
                .dismissKeyboardOnTap()
            }
            .scrollDismissesKeyboard(.interactively)
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Groups.Settlement.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) {
                        closeOrAskToDiscard()
                    }
                    .accessibilityIdentifier("settlement_form_close")
                }
            }
            .asksBeforeDiscardingGroupForm(
                hasUnsavedInput: hasUnsavedInput,
                title: L10n.GroupsDiscard.paymentTitle,
                isPresented: $showDiscardAlert,
                onDiscard: { dismiss() }
            )
            .alert(L10n.Common.error, isPresented: $showSaveError) {
                Button(L10n.Common.ok) {}
            } message: {
                Text(saveErrorMessage)
            }
            .alert(L10n.Groups.Bridge.optoutAlertTitle, isPresented: $showOptInAlert) {
                Button(L10n.Groups.Bridge.optoutAlertYes) { confirmOptIn() }
                Button(L10n.Groups.Bridge.optoutAlertNo, role: .cancel) { declineOptIn() }
            } message: {
                Text(L10n.Groups.Bridge.optoutAlertBody)
            }
            // Elegir la cuenta lo registra; cerrar sin elegir lo deja en la Bandeja. En los dos casos el formulario se cierra.
            .sheet(item: $optInDraftToComplete, onDismiss: finishOptIn) { draft in
                GroupSettlementDraftFinalizationSheet(draft: draft, onApproved: {})
                    .onAppear { optInSheetAppeared = true }
            }
            .sheet(isPresented: $showDatePicker) {
                DatePickerSheet(selectedDate: $date, quickPick: true)
            }
            .sheet(isPresented: $showAccountSelector) {
                AccountSelectorSheet(
                    selectedAccount: $selectedAccount,
                    title: L10n.Groups.Settlement.fromAccount,
                    currencyFilter: effectiveCurrency
                )
            }
            // M6: NO defaults — selectedAccount inicial nil, user siempre elige.
            // Cambio de currency → reset amount al canónico + nullify selectedAccount si
            // deja de ser compatible (selectivo: preserva la cuenta si sigue OK).
            .onChange(of: date) { oldDate, _ in refreshSuggestedAmount(changedFrom: oldDate) }
            .onChange(of: useSuggestedAmount) { _, _ in
                // Otra moneda: el importe vuelve a la deuda entera en ella, así que vuelve a «Todo» (C2).
                paymentScope = .all
                let newAmount = AmountInputHelper.formatWithGrouping(effectiveCanonicalAmount)
                if amountString != newAmount {
                    amountString = newAmount
                }
                if let account = selectedAccount, account.currencyCode != effectiveCurrency {
                    selectedAccount = nil
                }
            }
        }
    }

    // MARK: - Currency Segmented Control (cross-currency settlement)

    @ViewBuilder
    private var currencySegmentedControl: some View {
        if let suggested = suggestedAmount {
            Picker(L10n.GroupsNecesarias06.settlementCurrencyA11y, selection: $useSuggestedAmount) {
                Text("\(appPreferences.currencyDisplayFormat.label(for: debt.currencyCode)) \(AmountInputHelper.formatWithGrouping(debt.amount))")
                    .tag(false)
                Text("≈ \(appPreferences.currencyDisplayFormat.label(for: group.currencyCode)) \(AmountInputHelper.formatWithGrouping(suggested))")
                    .tag(true)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            // Un segmentado no pasa su título a VoiceOver (regla de `swiftui-ds.md`); lote 06 de mejoras 2.3.
            .accessibilityLabel(L10n.GroupsNecesarias06.settlementCurrencyA11y)
            .padding(.horizontal, DS.Spacing.lg)
        }
    }

    // MARK: - Bridge Effective Mode

    /// Opt-out: si bridge effective OFF, el form NO pide cuenta (alert post-save F2c
    /// ofrece opt-in para crear draft Inbox bajo demanda).
    private var bridgeEnabled: Bool {
        BridgeModeResolver.shared.isBridgeEnabled(for: group, context: modelContext)
    }

    // MARK: - Fila de abajo (A0-Bridge Caso C proactivo)

    /// La cuenta de origen solo la pide quien paga, con sesión privada y el puente activo (A0-Bridge Caso C proactivo).
    private var asksForAccount: Bool {
        sessionState.hasPrivateSession && bridgeEnabled
            && SettlementFormAccountLogic.asksForAccount(
                currentUserMemberID: currentUserMemberID, payerMemberID: debt.fromMemberID)
    }

    /// «Hoy · Cuenta» como la fila de abajo de la hoja B1: siempre en una línea; si no cabe, se trunca la cuenta.
    private var bottomRow: some View {
        OneLineChipRow(spacing: DS.Spacing.sm) {
            RecordDateValueChip(text: dateChipText) {
                amountFocused = false
                showDatePicker = true
            }
            .accessibilityIdentifier("settlement_form_date_chip")

            if asksForAccount {
                RecordValueChip(
                    icon: "creditcard",
                    iconColor: selectedAccount.map { Color(hex: $0.colorHex) },
                    text: selectedAccount?.name ?? L10n.Groups.Settlement.fromAccount,
                    isSet: selectedAccount != nil
                ) {
                    amountFocused = false
                    showAccountSelector = true
                }
                .accessibilityIdentifier("settlement_form_account_chip")
                .shrinksInChipRow()
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    private var dateChipText: String {
        if Calendar.current.isDateInToday(date) { return L10n.Date.today }
        if Calendar.current.isDateInYesterday(date) { return L10n.Date.yesterday }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    // MARK: - Payment Header

    private var paymentHeader: some View {
        VStack(spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.md) {
                memberBubble(debt.fromMemberID)

                VStack(spacing: DS.Spacing.xxs) {
                    Image(systemName: "arrow.right")
                        .font(DS.Typography.headline)
                        .foregroundStyle(.secondary)
                    Text(L10n.Groups.Settlement.payTo)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }

                memberBubble(debt.toMemberID)
            }

            // C1: si no lo pagas ni lo recibes tú, queda esperando a quien recibe.
            if recorderRole == .thirdParty {
                Text(L10n.GruposSaldar23.thirdPartyHint(memberNameLookup[debt.toMemberID] ?? "?"))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DS.Spacing.lg)
                    .accessibilityIdentifier("settlement_form_third_party_hint")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.lg)
    }

    private func memberBubble(_ memberID: String) -> some View {
        let name = memberNameLookup[memberID] ?? "?"
        return VStack(spacing: DS.Spacing.xs) {
            ZStack {
                Circle()
                    .fill(Color(hex: group.colorHex).opacity(0.2))
                    .frame(width: 48, height: 48) // A11Y-DT: decorative avatar, fixed size

                Text(String(name.prefix(1)).uppercased())
                    .font(DS.Typography.headline)
                    .foregroundStyle(Color(hex: group.colorHex))
            }

            Text(name)
                .font(DS.Typography.caption)
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .accessibilityLabel(name)
    }

    // MARK: - Amount Section

    private var amountSection: some View {
        VStack(spacing: DS.Spacing.xs) {
            // La cápsula centrada en vertical con el monto, como en Nuevo registro (Jürgen, 25-nov-2026).
            HStack(alignment: .center, spacing: DS.Spacing.sm) {
                // La cápsula de moneda de la hoja B1, sin menú: la moneda la eligen el saldo y el segmentado de arriba.
                // Lote 13: respeta la preferencia «S/» / «PEN», como el formulario de gasto.
                AmountCurrencyCapsule(
                    label: appPreferences.currencyDisplayFormat.label(for: effectiveCurrency),
                    options: [],
                    current: effectiveCurrency,
                    identifierPrefix: "settlement_form",
                    onChoose: { _ in }
                )

                TextField("", text: $amountString, selection: $amountSelection,
                          prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary))
                    .font(.system(size: baseAmountSize, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .keyboardType(.decimalPad)
                    .fixedSize(horizontal: true, vertical: false)
                    .focused($amountFocused)
                    // Lote 06 de mejoras 2.3: sin nombre, VoiceOver leía el ejemplo «0.00».
                    .accessibilityLabel(L10n.GroupsNecesarias06.settlementAmountA11y)
                    .accessibilityValue(parsedAmount > 0
                                        ? appPreferences.currency(parsedAmount, currencyCode: effectiveCurrency)
                                        : L10n.GroupsNecesarias06.amountEmptyA11y)
                    .accessibilityIdentifier("settlement_form_amount")
                    .onChange(of: amountString) { oldValue, newValue in
                        // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                        if let reformatted = AmountInputHelper.reformatKeepingCaret(newValue, selection: amountSelection) {
                            amountString = reformatted.text
                            if amountFocused { amountSelection = reformatted.selection }
                        }
                        followTypedAmount(from: oldValue)
                    }
                    .onChange(of: amountFocused) { _, focused in
                        if !focused { amountSelection = nil }
                    }
            }
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
                if markedMissingAmount {
                    Capsule()
                        .fill(DS.Semantic.errorForeground)
                        .frame(height: 2)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
    }

    // MARK: - Qué falta (card rhgi)

    /// Solo después de tocar «Apuntar pago», y mientras siga faltando: al escribir el importe se va sola.
    private var markedMissingAmount: Bool {
        showsMissingAmount && SettlementMissingFieldLogic.amountMissing(parsedAmount)
    }

    /// Una línea sobre «Apuntar pago» con lo que falta (la de L13-9 en el gasto de grupo).
    @ViewBuilder
    private var missingAmountHint: some View {
        if markedMissingAmount {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
                Text(L10n.Groups.Expense.missingAmount)
                    .font(DS.Typography.subheadline)
            }
            .foregroundStyle(DS.Semantic.errorForeground)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settlement_form_missing_hint")
            .transition(.opacity)
        }
    }

    private func showMissingAmount() {
        DS.Haptic.error()
        dsWithAnimation(reduceMotion) {
            showsMissingAmount = true
            amountFocused = true
        }
        UIAccessibility.post(notification: .announcement, argument: L10n.Groups.Expense.missingAmount)
    }

    // MARK: - Details Section

    private var noteField: some View {
        TextField(L10n.Groups.Expense.notePlaceholder, text: $note)
            .recordDescriptionStyle()
            .accessibilityLabel(L10n.Groups.Expense.noteLabel)
            .accessibilityIdentifier("settlement_form_note")
            .padding(.horizontal, DS.Spacing.lg)
    }

    // MARK: - Actions

    /// Al cambiar la fecha con el sugerido elegido, el importe sigue al tipo de cambio de la fecha nueva, salvo que la
    /// persona lo haya escrito a mano.
    private func refreshSuggestedAmount(changedFrom oldDate: Date) {
        guard useSuggestedAmount, let old = suggestedAmount(on: oldDate),
              amountString == AmountInputHelper.formatWithGrouping(old),
              let new = suggestedAmount(on: date) else { return }
        amountString = AmountInputHelper.formatWithGrouping(new)
    }

    private var parsedAmount: Double {
        AmountInputHelper.parseDecimal(amountString)
    }

    private func handleSave() {
        guard !SettlementMissingFieldLogic.amountMissing(parsedAmount) else {
            showMissingAmount()
            return
        }
        showsMissingAmount = false
        isSaving = true

        do {
            // A0-Bridge: Caso C proactivo — para .full/.completed + bridge ON pasamos cuenta
            // seleccionada; en una sesión solo-grupos o con el bridge OFF no aplica (solo TX virtual).
            let accountToPass = (!sessionState.hasPrivateSession || !bridgeEnabled) ? nil : selectedAccount

            // Nace (confirmado o pendiente, ver C1 abajo) en un solo guardado; si nace confirmado, dispara el puente con
            // la cuenta (Caso C proactivo). Antes eran dos
            // guardados, y si fallaba el de confirmar, reintentar apuntaba el pago dos veces (ticket
            // settlement-retry-after-a-failed-confirmation-duplicates-the-payment).
            let settlement = try GroupExpenseService.shared.createSettlement(
                in: group,
                fromMemberID: debt.fromMemberID,
                toMemberID: debt.toMemberID,
                amount: parsedAmount,
                currencyCode: effectiveCurrency,
                note: note.isEmpty ? nil : note,
                date: date,
                accountForCurrentUser: accountToPass,
                // C1 (decisión 37 de 2.3): si lo apunta alguien que no paga ni recibe, nace pendiente («Falta que
                // <quien recibe> lo confirme») y sin puente; si no, nace confirmado en el mismo guardado.
                confirmed: SettlementSaldar23Logic.confirmsOnRecord(
                    recorderMemberID: currentUserMemberID, fromMemberID: debt.fromMemberID, toMemberID: debt.toMemberID)
            )

            DS.Haptic.success()
            isSaving = false
            savedSettlement = settlement

            // Opt-out: solo Caso C (yo pago) con bridge OFF dispara el alert opt-in que crea
            // un draft personal. Caso D (yo recibo) ya tiene su draft auto del bridge — un
            // segundo draft lo duplicaría. groupInvite no aplica (sin cuentas reales).
            let bridgeCase = BridgeOptOutAlertLogic.settlementCase(
                currentUserMemberID: currentUserMemberID,
                fromMemberID: debt.fromMemberID,
                toMemberID: debt.toMemberID
            )
            if sessionState.hasPrivateSession,
               let bridgeCase,
               BridgeOptOutAlertLogic.shouldShowAlert(case: bridgeCase, bridgeEffectivelyEnabled: bridgeEnabled) {
                pendingOptInSettlementID = settlement.id.uuidString
                showOptInAlert = true
                return  // diferir dismiss hasta resolver alert
            }

            onSave(settlement, true)
            dismiss()
        } catch {
            #if DEBUG
            print("SettlementFormView: Error saving: \(error)")
            #endif
            saveErrorMessage = GroupsUserFacingErrorLogic.message(for: error)
            showSaveError = true
            isSaving = false
        }
    }

    /// «Sí, registrar» pide la cuenta ahí mismo (UX 2.2 · L13-7, decisión B): crea el borrador del pago y abre su hoja.
    private func confirmOptIn() {
        guard let settlementID = pendingOptInSettlementID else { return }
        pendingOptInSettlementID = nil
        let draft: InboxDraft
        do {
            draft = try DraftService.shared.createGroupSettlementOptInDraft(
                splitSettlementID: settlementID,
                groupZoneID: group.cloudKitZoneID
            )
        } catch {
            #if DEBUG
            print("SettlementFormView: createGroupSettlementOptInDraft failed: \(error)")
            #endif
            notifySaved()
            dismiss()
            return
        }
        optInDraftCreated = true
        optInSheetAppeared = false
        optInInFlight = true
        presentOptInSheet(draft, attempt: 1)
    }

    /// La alerta se está cerrando: la hoja se pide un momento después y se comprueba que llegó. Si UIKit la descarta,
    /// un reintento; si tampoco, el borrador se queda en la Bandeja y el formulario se cierra igual.
    private func presentOptInSheet(_ draft: InboxDraft, attempt: Int) {
        Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            guard optInInFlight else { return }
            optInDraftToComplete = draft
            do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
            guard optInInFlight, !optInSheetAppeared else { return }
            optInDraftToComplete = nil
            if attempt < 2 {
                presentOptInSheet(draft, attempt: attempt + 1)
            } else {
                finishOptIn()
            }
        }
    }

    private func finishOptIn() {
        guard optInInFlight else { return }
        optInInFlight = false
        notifySaved()
        dismiss()
    }

    private func declineOptIn() {
        pendingOptInSettlementID = nil
        notifySaved()
        dismiss()
    }

    private func notifySaved() {
        guard let savedSettlement else { return }
        onSave(savedSettlement, !optInDraftCreated)
    }

    // MARK: - Decisión 37 de 2.3 · C1 y C2

    private var recorderRole: SettlementSaldar23Logic.RecorderRole {
        SettlementSaldar23Logic.recorderRole(
            recorderMemberID: currentUserMemberID, fromMemberID: debt.fromMemberID, toMemberID: debt.toMemberID)
    }

    /// La deuda en la moneda elegida, tal como se escribe en el campo.
    private var shownDebtAmount: String { AmountInputHelper.formatWithGrouping(effectiveCanonicalAmount) }

    private var matchesShownDebt: Bool { amountString == shownDebtAmount }

    private var amountOutcome: SettlementSaldar23Logic.AmountOutcome? {
        SettlementSaldar23Logic.amountOutcome(
            owed: effectiveCanonicalAmount, paying: parsedAmount, matchesShownDebt: matchesShownDebt)
    }

    private var saveButtonTitle: String {
        if case .overpays = amountOutcome { return L10n.GruposSaldar23.saveAnyway }
        return L10n.Groups.Settlement.registerPayment
    }

    private var paymentScopeControl: some View {
        Picker(L10n.GruposSaldar23.scopeA11y, selection: $paymentScope) {
            Text(L10n.GruposSaldar23.scopeAll(appPreferences.currency(effectiveCanonicalAmount,
                                                                      currencyCode: effectiveCurrency)))
                .tag(SettlementSaldar23Logic.PaymentScope.all)
            Text(L10n.GruposSaldar23.scopePart)
                .tag(SettlementSaldar23Logic.PaymentScope.part)
        }
        .pickerStyle(.segmented)
        // Un segmentado no pasa su título a VoiceOver (regla de `swiftui-ds.md`).
        .accessibilityLabel(L10n.GruposSaldar23.scopeA11y)
        .accessibilityIdentifier("settlement_form_scope")
        .padding(.horizontal, DS.Spacing.lg)
        .onChange(of: paymentScope) { _, newValue in applyScope(newValue) }
    }

    /// «Todo» pone la deuda; «Una parte» vacía el campo para escribir lo que se paga.
    private func applyScope(_ scope: SettlementSaldar23Logic.PaymentScope) {
        switch scope {
        case .all:
            if !matchesShownDebt { amountString = shownDebtAmount }
        case .part:
            if matchesShownDebt {
                amountString = ""
                amountFocused = true
            }
        }
    }

    /// Cuelga del `VStack` del formulario, que siempre existe: el «Todo → Una parte» al escribir va en el `onChange` del
    /// campo (un `onChange` en una vista que se queda sin hijos con el campo vacío no correría).
    @ViewBuilder
    private var amountOutcomeHint: some View {
        if let text = amountOutcomeText {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                if case .overpays = amountOutcome {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(DS.Typography.caption)
                        .accessibilityHidden(true)
                }
                Text(text)
                    .font(DS.Typography.subheadline)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(isOverpaying ? DS.Semantic.warningForeground : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, DS.Spacing.lg)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settlement_form_outcome")
        }
    }

    /// Escribir otro importe con «Todo» elegido pasa a «Una parte». Y si el importe pasa a ser más de lo que se debe,
    /// VoiceOver lo dice: el texto y el botón cambian sin que nada se anuncie.
    private func followTypedAmount(from oldValue: String) {
        let next = SettlementSaldar23Logic.scopeAfterTyping(paymentScope, matchesShownDebt: matchesShownDebt)
        if next != paymentScope { paymentScope = next }
        let wasOverpaying: Bool = {
            if case .overpays = SettlementSaldar23Logic.amountOutcome(
                owed: effectiveCanonicalAmount, paying: AmountInputHelper.parseDecimal(oldValue)) { return true }
            return false
        }()
        if isOverpaying, !wasOverpaying, let text = amountOutcomeText {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }

    private var isOverpaying: Bool {
        if case .overpays = amountOutcome { return true }
        return false
    }

    private var amountOutcomeText: String? {
        guard let outcome = amountOutcome else { return nil }
        let from = memberNameLookup[debt.fromMemberID] ?? "?"
        let to = memberNameLookup[debt.toMemberID] ?? "?"
        let money = { (value: Double) in appPreferences.currency(value, currencyCode: effectiveCurrency) }
        let role = GroupBalancesPresentationLogic.pairRole(
            fromMemberID: debt.fromMemberID, toMemberID: debt.toMemberID, currentUserMemberID: currentUserMemberID)
        switch (outcome, role) {
        case (.settles, .youPay): return L10n.GruposSaldar23.settlesWith(to)
        case (.settles, .paysYou): return L10n.GruposSaldar23.settlesWith(from)
        case (.settles, .others): return L10n.GruposSaldar23.settlesOthers(from: from, to: to)
        case (.leaves(let rest), .youPay): return L10n.GruposSaldar23.leavesYouPay(amount: money(rest), to: to)
        case (.leaves(let rest), .paysYou): return L10n.GruposSaldar23.leavesPaysYou(from: from, amount: money(rest))
        case (.leaves(let rest), .others):
            return L10n.GruposSaldar23.leavesOthers(from: from, amount: money(rest), to: to)
        case (.overpays(let excess), .youPay):
            return L10n.GruposSaldar23.overpaysYouPay(
                owed: money(effectiveCanonicalAmount), to: to, excess: money(excess))
        case (.overpays(let excess), .paysYou):
            return L10n.GruposSaldar23.overpaysPaysYou(
                owed: money(effectiveCanonicalAmount), excess: money(excess), from: from)
        case (.overpays(let excess), .others):
            return L10n.GruposSaldar23.overpaysOthers(
                from: from, to: to, owed: money(effectiveCanonicalAmount), excess: money(excess))
        }
    }
}
