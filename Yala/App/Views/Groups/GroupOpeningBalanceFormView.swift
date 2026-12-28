//
//  GroupOpeningBalanceFormView.swift
//  Yala
//
//  Editor de un saldo inicial (deuda de apertura) — owner-only. Define "quién debe a
//  quién" + monto + moneda + fecha (card t3fq). Sin tipo de división, categoría ni descripción:
//  un saldo inicial es una arista de deuda pura entre dos miembros existentes.
//

import SwiftUI

struct GroupOpeningBalanceFormView: View {

    let group: SplitGroup
    let members: [SplitMember]
    let memberNameLookup: [String: String]
    /// Gasto a editar (nil = crear nuevo).
    var expenseToEdit: SplitExpense?
    /// Deudor actual del gasto a editar (la única share).
    var existingDebtorMemberID: String?
    /// Miembro pre-seleccionado como deudor (atajo al aprobar un miembro).
    var prefillDebtorMemberID: String?
    let onSave: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var debtorMemberID: String
    @State private var creditorMemberID: String
    @State private var amountString: String
    @State private var selectedCurrency: CurrencyCode
    /// Card t3fq: la fecha del saldo, que es la del registro en el grupo. Al crear, hoy; al editar, la que tenía.
    @State private var date: Date

    @State private var showDebtorPicker = false
    @State private var showCreditorPicker = false
    @State private var showCurrencyPicker = false
    @State private var errorMessage: String?
    @State private var showError = false
    @FocusState private var amountFocused: Bool
    /// Lote 12.3 (card rhgi, molde de L13-9): «Guardar» siempre activo; tocarlo con algo pendiente marca el campo y lo dice.
    @State private var showsMissingField = false
    /// Lote 2.3 de Grupos: añadir uno entre dos personas que ya tienen otro lo reemplaza, y antes se preguntaba nada.
    @State private var showReplaceConfirmation = false
    @State private var replaceTitle = ""
    @State private var replaceMessage = ""
    /// Al EDITAR: los saldos de la pareja y moneda nuevas que la persona confirmó reemplazar, leídos otra vez al guardar (ticket
    /// `groups-opening-balance-edit-can-duplicate-a-pair`).
    @State private var editReplacements: [SplitExpense] = []
    /// Los saldos que nombra la pregunta abierta; al confirmar se compara con lo que hay entonces.
    @State private var replaceShown: Set<UUID>?

    /// Decisión 39 de 2.3 (F1): lo que la persona puede cambiar aquí, para preguntar antes de tirarlo.
    private struct FormSnapshot: Equatable {
        let debtorMemberID: String
        let creditorMemberID: String
        let amountString: String
        let currency: CurrencyCode
        let date: Date
    }
    @State private var formBaseline: FormSnapshot?
    @State private var showDiscardAlert = false

    init(
        group: SplitGroup,
        members: [SplitMember],
        memberNameLookup: [String: String],
        expenseToEdit: SplitExpense? = nil,
        existingDebtorMemberID: String? = nil,
        prefillDebtorMemberID: String? = nil,
        onSave: @escaping () -> Void
    ) {
        self.group = group
        self.members = members
        self.memberNameLookup = memberNameLookup
        self.expenseToEdit = expenseToEdit
        self.existingDebtorMemberID = existingDebtorMemberID
        self.prefillDebtorMemberID = prefillDebtorMemberID
        self.onSave = onSave

        let debtor: String
        let creditor: String
        let amount: String
        let currency: CurrencyCode
        let initialDate: Date
        if let edit = expenseToEdit {
            debtor = existingDebtorMemberID ?? ""
            creditor = edit.paidByMemberID
            amount = AmountInputHelper.formatWithGrouping(edit.amount)
            // Fallback a la moneda del grupo (no .usd) si el código guardado fuese inválido/legacy.
            currency = CurrencyCode(rawValue: edit.currencyCode) ?? CurrencyCode(rawValue: group.currencyCode) ?? .usd
            initialDate = edit.date
        } else {
            debtor = prefillDebtorMemberID ?? ""
            creditor = ""
            amount = ""
            currency = CurrencyCode(rawValue: group.currencyCode) ?? .usd
            initialDate = Date.now
        }
        _debtorMemberID = State(initialValue: debtor)
        _creditorMemberID = State(initialValue: creditor)
        _amountString = State(initialValue: amount)
        _selectedCurrency = State(initialValue: currency)
        _date = State(initialValue: initialDate)
        _formBaseline = State(initialValue: FormSnapshot(
            debtorMemberID: debtor, creditorMemberID: creditor, amountString: amount, currency: currency, date: initialDate))
    }

    private var formSnapshot: FormSnapshot {
        FormSnapshot(debtorMemberID: debtorMemberID, creditorMemberID: creditorMemberID, amountString: amountString,
                     currency: selectedCurrency, date: date)
    }

    private var hasUnsavedInput: Bool {
        GroupFormDiscardLogic.asksBeforeDiscarding(current: formSnapshot, baseline: formBaseline)
    }

    private func closeOrAskToDiscard() {
        if hasUnsavedInput {
            amountFocused = false
            showDiscardAlert = true
        } else {
            dismiss()
        }
    }

    private var amountValue: Double { AmountInputHelper.parseDecimal(amountString) }

    private var firstMissingField: GroupOpeningBalanceMissingField? {
        GroupOpeningBalanceMissingFieldLogic.firstMissing(
            debtorMemberID: debtorMemberID,
            creditorMemberID: creditorMemberID,
            amount: amountValue
        )
    }

    /// Lo que se marca: lo primero que falta, solo después de haber tocado «Guardar».
    private var markedMissingField: GroupOpeningBalanceMissingField? {
        showsMissingField ? firstMissingField : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    // UX 2.2 · L13-10: qué es un saldo inicial, en una línea, antes de pedir nada.
                    Text(L10n.Groups.OpeningBalance.formHelp)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, DS.Spacing.xs)
                        .accessibilityIdentifier("opening_balance_help")
                    missingFieldHint
                    memberRow(
                        label: L10n.Groups.OpeningBalance.debtorLabel,
                        selectedID: debtorMemberID,
                        isMarked: markedMissingField == .debtor || markedMissingField == .samePerson,
                        action: { showDebtorPicker = true },
                        identifier: "opening_balance_debtor"
                    )
                    memberRow(
                        label: L10n.Groups.OpeningBalance.creditorLabel,
                        selectedID: creditorMemberID,
                        isMarked: markedMissingField == .creditor || markedMissingField == .samePerson,
                        action: { showCreditorPicker = true },
                        identifier: "opening_balance_creditor"
                    )
                    amountSection
                    dateRow
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.top, DS.Spacing.md)
            }
            // Comparte ancla con el aviso de error: por eso, si guardar falla tras «Reemplazar», ese aviso espera a que
            // este termine de cerrarse (`performSave(afterConfirmation:)`). Encendido en la misma vuelta, UIKit lo tira.
            .alert(replaceTitle, isPresented: $showReplaceConfirmation) {
                Button(L10n.Groups.OpeningBalance.replaceConfirm) { performSave(afterConfirmation: true) }
                    .accessibilityIdentifier("opening_balance_replace_confirm")
                Button(L10n.Action.cancel, role: .cancel) {}
                    .accessibilityIdentifier("opening_balance_replace_cancel")
            } message: {
                Text(replaceMessage)
            }
            .dismissKeyboardOnTap()
            .yalaScreenBackground(.subtle)
            .navigationTitle(L10n.Groups.OpeningBalance.editorTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "xmark", label: L10n.Action.close) { closeOrAskToDiscard() }
                        .accessibilityIdentifier("opening_balance_close")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    YalaToolbarTextButton(L10n.Action.save) { save() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("opening_balance_save")
                }
            }
            .sheet(isPresented: $showDebtorPicker) {
                MemberPickerView(
                    title: L10n.Groups.OpeningBalance.debtorLabel,
                    members: members.filter { $0.id.uuidString != creditorMemberID },
                    groupColorHex: group.colorHex,
                    selectedMemberID: $debtorMemberID
                )
            }
            .sheet(isPresented: $showCreditorPicker) {
                MemberPickerView(
                    title: L10n.Groups.OpeningBalance.creditorLabel,
                    members: members.filter { $0.id.uuidString != debtorMemberID },
                    groupColorHex: group.colorHex,
                    selectedMemberID: $creditorMemberID
                )
            }
            .sheet(isPresented: $showCurrencyPicker) {
                NavigationStack {
                    CurrencySelectorView(selectedCurrency: $selectedCurrency)
                }
                .yalaSheetDetents([.large])
            }
            .asksBeforeDiscardingGroupForm(
                hasUnsavedInput: hasUnsavedInput,
                title: L10n.GroupsDiscard.openingBalanceTitle,
                isPresented: $showDiscardAlert,
                onDiscard: { dismiss() }
            )
            .alert(L10n.Common.error, isPresented: $showError) {
                Button(L10n.Common.ok) {}
            } message: {
                Text(errorMessage ?? L10n.Groups.Errors.actionFailed)
            }
        }
    }

    // MARK: - Rows

    private func memberRow(label: String, selectedID: String, isMarked: Bool, action: @escaping () -> Void, identifier: String) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.md) {
                Text(label)
                    .font(DS.Typography.body)
                    .foregroundStyle(.primary)
                Spacer()
                Text(selectedID.isEmpty ? L10n.Action.select : (memberNameLookup[selectedID] ?? "?"))
                    .font(DS.Typography.body)
                    .foregroundStyle(selectedID.isEmpty ? .secondary : .primary)
                Image(systemName: "chevron.right")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, DS.FormRow.paddingH)
            .padding(.vertical, DS.FormRow.paddingV)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .solidCard(padding: DS.Spacing.none, radius: DS.Radius.lg)
        .overlay {
            if isMarked {
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .strokeBorder(DS.Semantic.errorForeground, lineWidth: 2)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityIdentifier(identifier)
    }

    private var amountSection: some View {
        HStack(alignment: .center, spacing: DS.Spacing.md) {
            Button {
                showCurrencyPicker = true
            } label: {
                // Lote 13: respeta la preferencia «S/» / «PEN», como el formulario de gasto.
                Text(appPreferences.currencyDisplayFormat.label(for: selectedCurrency.rawValue))
                    .font(DS.Typography.label)
                    .foregroundStyle(theme.accentText)
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.vertical, DS.Spacing.sm)
                    .background(Capsule().fill(theme.accent.opacity(0.12)))
            }
            .buttonStyle(.plain)
            // Lote 06 de mejoras 2.3: VoiceOver leía «S/» sin decir qué es.
            .accessibilityLabel(L10n.Groups.Expense.currency)
            .accessibilityValue(AppLocale.current.localizedString(forCurrencyCode: selectedCurrency.rawValue)
                                ?? selectedCurrency.rawValue)
            .accessibilityIdentifier("opening_balance_currency")

            TextField("0.00", text: $amountString)
                .font(.system(size: 34, weight: .bold, design: .rounded)) // A11Y-DT: campo de monto hero, escala con minimumScaleFactor
                .foregroundStyle(theme.accentText)
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .focused($amountFocused)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                // Lote 06 de mejoras 2.3: sin nombre, VoiceOver leía el ejemplo «0.00».
                .accessibilityLabel(L10n.Transaction.amount)
                .accessibilityValue(amountString.isEmpty ? L10n.GroupsNecesarias06.amountEmptyA11y : amountString)
                .accessibilityIdentifier("opening_balance_amount")
                .overlay(alignment: .bottom) {
                    if markedMissingField == .amount {
                        Capsule()
                            .fill(DS.Semantic.errorForeground)
                            .frame(height: 2)
                            .accessibilityHidden(true)
                    }
                }
        }
        .padding(.vertical, DS.Spacing.lg)
    }

    /// La fecha del saldo, en una tarjeta como las de las personas. Nada en el futuro: un saldo inicial es lo que ya
    /// se debía.
    private var dateRow: some View {
        DatePicker(
            L10n.Groups.OpeningBalance.dateLabel,
            selection: $date,
            in: ...Date.now,
            displayedComponents: .date
        )
        .font(DS.Typography.body)
        .padding(.horizontal, DS.FormRow.paddingH)
        .padding(.vertical, DS.FormRow.paddingV)
        .solidCard(padding: DS.Spacing.none, radius: DS.Radius.lg)
        .accessibilityIdentifier("opening_balance_date")
    }

    // MARK: - Qué falta (card rhgi)

    private func missingFieldMessage(_ missing: GroupOpeningBalanceMissingField) -> String {
        switch missing {
        case .debtor: L10n.Groups.OpeningBalance.missingDebtor
        case .creditor: L10n.Groups.OpeningBalance.missingCreditor
        case .samePerson: L10n.Groups.OpeningBalance.missingDistinctPeople
        case .amount: L10n.Groups.Expense.missingAmount
        }
    }

    /// Una línea bajo la ayuda —lo más cerca de «Guardar», que está arriba— con lo que falta; se va al completarlo.
    @ViewBuilder
    private var missingFieldHint: some View {
        if let missing = markedMissingField {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
                Text(missingFieldMessage(missing))
                    .font(DS.Typography.subheadline)
                Spacer(minLength: DS.Spacing.none)
            }
            .foregroundStyle(DS.Semantic.errorForeground)
            .padding(.horizontal, DS.Spacing.xs)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("opening_balance_missing_hint")
            .transition(.opacity)
        }
    }

    private func showMissingField(_ missing: GroupOpeningBalanceMissingField) {
        DS.Haptic.error()
        dsWithAnimation(reduceMotion) {
            showsMissingField = true
            if missing == .amount { amountFocused = true }
        }
        UIAccessibility.post(notification: .announcement, argument: missingFieldMessage(missing))
    }

    // MARK: - Save

    private func save() {
        if let missing = firstMissingField {
            showMissingField(missing)
            return
        }
        showsMissingField = false
        editReplacements = []
        if let edit = expenseToEdit {
            if askBeforeReplacingOnEdit(edit) { return }
        } else if askBeforeReplacing() {
            return
        }
        performSave()
    }

    /// Al editar, si la pareja y moneda que quedan ya tienen otro saldo, la misma pregunta que al añadir. Al confirmar,
    /// `updateOpeningBalance(replacing:)` deja uno solo.
    private func askBeforeReplacingOnEdit(_ edit: SplitExpense) -> Bool {
        asksBeforeReplacing(currentReplacements(editing: edit))
    }

    /// Si añadir este saldo reemplazaría el que ya tienen esas dos personas en esa moneda, prepara la pregunta y devuelve
    /// `true`. Lo que se guarda al confirmar no cambia: `setOpeningBalance` edita ese mismo saldo y funde en él los otros
    /// de la pareja, así que la pregunta los nombra a todos (hallazgo h-ccbb43d7c5).
    private func askBeforeReplacing() -> Bool {
        asksBeforeReplacing(currentReplacements(editing: nil))
    }

    private func asksBeforeReplacing(_ lookup: ChatGuidedReplaceLookup) -> Bool {
        switch lookup {
        case .nothing:
            return false
        case .replaces(let found):
            presentReplaceConfirmation(showing: found)
            return true
        case .failed(let message):
            errorMessage = message
            showError = true
            return true
        }
    }

    /// Lo que este saldo reemplazaría si se guardara ahora mismo.
    private func currentReplacements(editing edit: SplitExpense?) -> ChatGuidedReplaceLookup {
        do {
            let found = if let edit {
                try GroupExpenseService.shared.openingBalancesThatEditingWouldReplace(
                    edit,
                    in: group,
                    debtorMemberID: debtorMemberID,
                    creditorMemberID: creditorMemberID,
                    currencyCode: selectedCurrency.rawValue
                )
            } else {
                try GroupExpenseService.shared.openingBalancesThatAddingWouldReplace(
                    in: group,
                    debtorMemberID: debtorMemberID,
                    creditorMemberID: creditorMemberID,
                    currencyCode: selectedCurrency.rawValue
                )
            }
            return found.isEmpty ? .nothing : .replaces(found)
        } catch {
            return .failed(OpeningBalanceErrorCopyLogic.message(for: error))
        }
    }

    /// Entre la pregunta y «Reemplazar» puede llegar otro saldo de la pareja desde otro teléfono. Se vuelve a mirar, con la
    /// misma regla que Yala IA: lo que la persona no vio se enseña y se pregunta otra vez, y sin poder mirar no se guarda.
    private func confirmedReplacementsStillHold() -> Bool {
        let current = currentReplacements(editing: expenseToEdit)
        switch ChatGuidedReplaceGate.decide(shown: replaceShown, current: current) {
        case .save:
            if case .replaces(let found) = current { editReplacements = found } else { editReplacements = [] }
            return true
        case .confirmAgain:
            if case .replaces(let found) = current {
                afterAlertCloses { presentReplaceConfirmation(showing: found) }
            }
            return false
        case .fail(let message):
            errorMessage = message
            afterAlertCloses { showError = true }
            return false
        }
    }

    /// El aviso de «Reemplazar» aún se está cerrando (~0,3-0,5 s): el siguiente, después.
    private func afterAlertCloses(_ present: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            do {
                try await Task.sleep(for: .milliseconds(600))
            } catch {
                return
            }
            present()
        }
    }

    private func presentReplaceConfirmation(showing existing: [SplitExpense]) {
        let name = { (id: String) in memberNameLookup[id] ?? "?" }
        replaceTitle = L10n.Groups.OpeningBalance.replaceTitle(name(debtorMemberID), name(creditorMemberID))
        let current = existing.map { balance in
            let debtor = GroupExpenseService.shared.openingBalanceDebtorMemberID(of: balance) ?? ""
            return L10n.Groups.OpeningBalance.feedRow(name(debtor), name(balance.paidByMemberID))
                + " · " + appPreferences.currency(balance.amount, currencyCode: balance.currencyCode)
        }
        replaceMessage = L10n.Groups.OpeningBalance.replaceMessage(current.joined(separator: "; "))
        replaceShown = Set(existing.map(\.id))
        showReplaceConfirmation = true
    }

    private func performSave(afterConfirmation: Bool = false) {
        if afterConfirmation, !confirmedReplacementsStillHold() { return }
        do {
            if let edit = expenseToEdit {
                try GroupExpenseService.shared.updateOpeningBalance(
                    edit,
                    in: group,
                    debtorMemberID: debtorMemberID,
                    creditorMemberID: creditorMemberID,
                    amount: amountValue,
                    currencyCode: selectedCurrency.rawValue,
                    date: date,
                    replacing: editReplacements
                )
            } else {
                try GroupExpenseService.shared.setOpeningBalance(
                    in: group,
                    debtorMemberID: debtorMemberID,
                    creditorMemberID: creditorMemberID,
                    amount: amountValue,
                    currencyCode: selectedCurrency.rawValue,
                    date: date
                )
            }
            DS.Haptic.success()
            onSave()
            dismiss()
        } catch {
            errorMessage = OpeningBalanceErrorCopyLogic.message(for: error)
            guard afterConfirmation else {
                showError = true
                return
            }
            afterAlertCloses { showError = true }
        }
    }
}
