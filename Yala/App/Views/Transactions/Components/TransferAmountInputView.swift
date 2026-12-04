//
//  TransferAmountInputView.swift
//  Yala
//
//  Extracted from NewTransactionView - Transfer amount input with exchange rate
//

import SwiftUI

// MARK: - Transfer Amount Input View

struct TransferAmountInputView: View {
    @Bindable var viewModel: NewTransactionViewModel
    /// Tras tocar un favorito, el importe de origen queda seleccionado con el teclado abierto (F1, 2.3).
    @Binding var favoriteAmountSelectionRequest: Bool
    @Environment(AppPreferences.self) private var appPreferences

    // Local state for destination amount text. Vacío = el «0.00» gris de ejemplo (UX 2.2 · L2-16).
    @State private var destinationAmountString: String = ""

    @ScaledMetric(relativeTo: .largeTitle) private var heroAmountSize: CGFloat = 48 // A11Y-DT: @ScaledMetric
    @ScaledMetric(relativeTo: .title) private var currencyLabelSize: CGFloat = 20

    // Focus states
    @FocusState private var isAmountFieldFocused: Bool
    @FocusState private var isDestFieldFocused: Bool
    @State private var amountSelection: TextSelection?
    /// El cursor del importe de destino: al reformatear con la coma de miles se recoloca (`AmountInputHelper`).
    @State private var destinationSelection: TextSelection?

    /// Símbolo o código según la preferencia de formato de moneda (UX 2.2 · L2-18): antes, siempre el código.
    private func currencyLabel(_ account: Account?) -> String {
        guard let account else { return "" }
        return appPreferences.currencyIdentifier(for: account.currencyCode)
    }

    // MARK: - T1 · Cada importe dice su cuenta (mejoras necesarias 2.3)

    private enum Leg { case source, destination }

    /// «Sale de Cuenta Principal» / «Llega a Ahorros USD», encima de su importe. Los chips de cuenta no se mueven.
    @ViewBuilder
    private func accountCaption(_ text: String?, identifier: String) -> some View {
        if let text {
            Text(text)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(identifier)
        }
    }

    /// «Importe que sale de Cuenta Principal, en soles (PEN)»: antes, solo «Monto origen».
    private func amountAccessibilityLabel(_ leg: Leg) -> String {
        let account = leg == .source ? viewModel.sourceAccount : viewModel.destinationAccount
        guard let account else {
            return leg == .source ? L10n.Accessibility.sourceAmount : L10n.Accessibility.destinationAmount
        }
        let currency = L10n.FormClarity.currencyPhrase(account.currencyCode)
        return leg == .source
            ? L10n.FormClarity.transferSourceAmountA11y(account: account.name, currency: currency)
            : L10n.FormClarity.transferDestinationAmountA11y(account: account.name, currency: currency)
    }

    private static func isEmptyAmount(_ text: String) -> Bool {
        text.isEmpty || text == "0" || text == "0.00" || text == "0,00"
    }

    var body: some View {
        // Aire más justo entre importes que antes (lg): los rótulos de cuenta (T1) ocupan ese sitio y la transferencia
        // sigue cabiendo sin desplazar en un iPhone 17 Pro, con la fila de cuentas fuera de la línea de «Guardar».
        VStack(spacing: DS.Spacing.xs) {
            // Source Amount (Large), con la cuenta de la que sale encima (mejoras necesarias 2.3 · T1)
            VStack(spacing: DS.Spacing.xxs) {
                accountCaption(viewModel.sourceAccount.map { L10n.FormClarity.transferSourceCaption($0.name) },
                               identifier: "transfer_source_caption")
                sourceAmountField
            }

            // Arrow visual
            Image(systemName: "arrow.down")
                .font(DS.Typography.title)
                .foregroundStyle(.secondary.opacity(0.5))

            // Destination Amount (Large), con la cuenta a la que llega encima (T1)
            VStack(spacing: DS.Spacing.xxs) {
                accountCaption(viewModel.destinationAccount.map { L10n.FormClarity.transferDestinationCaption($0.name) },
                               identifier: "transfer_destination_caption")
                destinationAmountField
            }

            // Exchange Rate (Clean, Explicit, No Box)
            exchangeRateField
        }
    }

    // MARK: - Source Amount Field

    private var sourceAmountField: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Text(currencyLabel(viewModel.sourceAccount))
                .font(.system(size: currencyLabelSize, weight: .medium, design: .rounded))
                .foregroundStyle(Color.hotPink.opacity(0.7))
                .accessibilityHidden(true)

            TextField(
                "", text: $viewModel.amountString, selection: $amountSelection,
                prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary)
            )
                .accessibilityLabel(amountAccessibilityLabel(.source))
                .accessibilityIdentifier("transfer_source_amount")
                .font(.system(size: heroAmountSize, weight: .bold, design: .rounded))
                .foregroundStyle(Color.hotPink)
                .multilineTextAlignment(.center)
                .amountKeyboard()
                .focused($isAmountFieldFocused)
                .frame(minWidth: 100)
                .fixedSize(horizontal: true, vertical: false)
                .selectsAmountOnRequest(
                    $favoriteAmountSelectionRequest, isActive: viewModel.needsExchangeRate,
                    select: focusAndSelectAmount)
                .onChange(of: isAmountFieldFocused) { _, isFocused in
                    if isFocused && Self.isEmptyAmount(viewModel.amountString) {
                        viewModel.amountString = ""
                    }
                    if !isFocused {
                        amountSelection = nil
                        if Self.isEmptyAmount(viewModel.amountString) {
                            // Vacío se queda vacío: el «0.00» gris es de ejemplo, no un monto escrito (L2-16).
                            viewModel.amountString = ""
                        } else {
                            let amount = AmountInputHelper.parseDecimal(viewModel.amountString)
                            viewModel.amountString = AmountInputHelper.formatWithGrouping(amount)
                        }
                    }
                }
                .onChange(of: viewModel.amountString) { _, newValue in
                    // Con la coma de miles el cursor quedaba un espacio atrás: se recoloca con lo mismo detrás.
                    guard let reformatted = AmountInputHelper.reformatKeepingCaret(newValue, selection: amountSelection)
                    else { return }
                    viewModel.amountString = reformatted.text
                    if isAmountFieldFocused { amountSelection = reformatted.selection }
                }
        }
    }

    /// Foco en el importe de origen y todo su texto seleccionado: escribir lo sustituye.
    private func focusAndSelectAmount() {
        Task { @MainActor in
            do {
                try await Task.sleep(for: FavoriteAmountSelection.focusDelay)
            } catch {
                return
            }
            isAmountFieldFocused = true
            await Task.yield()
            amountSelection = FavoriteAmountSelection.all(of: viewModel.amountString)
        }
    }

    // MARK: - Destination Amount Field

    private var destinationAmountField: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
            Text(currencyLabel(viewModel.destinationAccount))
                .font(.system(size: currencyLabelSize, weight: .medium, design: .rounded))
                .foregroundStyle(Color.electricIndigo.opacity(0.7))
                .accessibilityHidden(true)

            TextField(
                "", text: $destinationAmountString, selection: $destinationSelection,
                prompt: Text(verbatim: "0.00").foregroundStyle(.tertiary)
            )
                .accessibilityLabel(amountAccessibilityLabel(.destination))
                .accessibilityIdentifier("transfer_destination_amount")
                .font(.system(size: heroAmountSize, weight: .bold, design: .rounded))
                .foregroundStyle(Color.electricIndigo)
                .multilineTextAlignment(.center)
                .amountKeyboard()
                .focused($isDestFieldFocused)
                .frame(minWidth: 100)
                .fixedSize(horizontal: true, vertical: false)
                .onAppear {
                    destinationAmountString = Self.destinationText(viewModel.destinationAmount)
                }
                .onChange(of: isDestFieldFocused) { _, isFocused in
                    // Same clear-on-focus behavior as Source Amount
                    if isFocused && Self.isEmptyAmount(destinationAmountString) {
                        destinationAmountString = ""
                    }
                    // Format on blur
                    if !isFocused {
                        destinationSelection = nil
                        if Self.isEmptyAmount(destinationAmountString) {
                            destinationAmountString = ""
                        } else {
                            let amount = AmountInputHelper.parseDecimal(destinationAmountString)
                            destinationAmountString = AmountInputHelper.formatWithGrouping(amount)
                        }
                    }
                }
                .onChange(of: viewModel.destinationAmount) { _, newValue in
                    // Only update string if USER is NOT editing it
                    if !isDestFieldFocused {
                        destinationAmountString = Self.destinationText(newValue)
                    }
                }
                .onChange(of: destinationAmountString) { _, newValue in
                    // Only sync to model if USER IS editing it
                    if isDestFieldFocused {
                        var filtered = newValue
                        if let reformatted = AmountInputHelper.reformatKeepingCaret(
                            newValue, selection: destinationSelection) {
                            filtered = reformatted.text
                            destinationAmountString = reformatted.text
                            destinationSelection = reformatted.selection
                        }

                        let amount = AmountInputHelper.parseDecimal(filtered)
                        if amount > 0
                        {
                            viewModel.destinationAmount = amount
                            viewModel.updateExchangeRateFromDestination()
                        }
                    }
                }
        }
    }

    // MARK: - Exchange Rate Field

    /// La cápsula con lápiz y «Tipo de cambio de hoy · tócalo si tu banco usó otro» (UX 2.2 · L2-18), el mismo
    /// componente que el gasto en otra divisa (L2-11). Editar la tasa recalcula el destino, como antes.
    @ViewBuilder
    private var exchangeRateField: some View {
        if let source = viewModel.sourceAccount, let dest = viewModel.destinationAccount {
            ExchangeRateCapsule(
                caption: L10n.UXL2B.rateWithHint(ExchangeRateCaptionLogic.caption(for: viewModel.transactionDate)),
                fromCurrency: source.currencyCode,
                toCurrency: dest.currencyCode,
                rate: viewModel.exchangeRate
            ) { newRate in
                viewModel.exchangeRate = newRate
                viewModel.isExchangeRateManual = true
                viewModel.updateDestinationAmount()
            }
        }
    }

    /// El destino como texto: vacío si es 0 (el «0.00» gris de ejemplo).
    private static func destinationText(_ amount: Double) -> String {
        amount > 0 ? AmountInputHelper.formatWithGrouping(amount) : ""
    }

    // MARK: - Helper Methods

    private func filterAmountInput(_ input: String) -> String {
        AmountInputHelper.filterAmountInput(input)
    }
}
