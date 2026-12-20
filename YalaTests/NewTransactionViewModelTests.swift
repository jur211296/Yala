//
//  NewTransactionViewModelTests.swift
//  YalaTests
//
//  Unit tests for NewTransactionViewModel - Tier 1: Pure logic (no SwiftData)
//

import Foundation
import Testing

@testable import Yala

struct NewTransactionViewModelTests {

    // MARK: - Numeric Keypad: Basic Input
    // Note: Tests call clearAmount() first because the append logic checks for "0" specifically (the ViewModel starts
    // empty since UX 2.2 · L2-16)

    @MainActor
    @Test("Append digit replaces initial zero")
    func appendDigitReplacesZero() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()  // Sets to "0"
        vm.appendDigit("5")
        #expect(vm.amountString == "5")
    }

    @MainActor
    @Test("Append multiple digits builds number")
    func appendMultipleDigits() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit("2")
        vm.appendDigit("3")
        #expect(vm.amountString == "123")
    }

    @MainActor
    @Test("Append zero to existing number")
    func appendZeroToNumber() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("5")
        vm.appendDigit("0")
        #expect(vm.amountString == "50")
    }

    // MARK: - Numeric Keypad: Decimal Handling

    @MainActor
    @Test("Append decimal point once")
    func appendDecimalOnce() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit(".")
        vm.appendDigit("5")
        #expect(vm.amountString == "1.5")
    }

    @MainActor
    @Test("Prevent multiple decimal points")
    func preventMultipleDecimals() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit(".")
        vm.appendDigit(".")
        vm.appendDigit("5")
        #expect(vm.amountString == "1.5")
    }

    @MainActor
    @Test("Limit decimals to two places")
    func limitDecimalsToTwo() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit(".")
        vm.appendDigit("2")
        vm.appendDigit("3")
        vm.appendDigit("4")  // Should be ignored
        #expect(vm.amountString == "1.23")
    }

    @MainActor
    @Test("Decimal at start adds to zero")
    func decimalAtStart() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit(".")
        vm.appendDigit("5")
        #expect(vm.amountString == "0.5")
    }

    // MARK: - Numeric Keypad: Delete

    @MainActor
    @Test("Delete last digit")
    func deleteLastDigit() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit("2")
        vm.deleteLastDigit()
        #expect(vm.amountString == "1")
    }

    @MainActor
    @Test("Delete resets single digit to zero")
    func deleteResetsToZero() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("5")
        vm.deleteLastDigit()
        #expect(vm.amountString == "0")
    }

    @MainActor
    @Test("Delete on zero stays zero")
    func deleteOnZeroStaysZero() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.deleteLastDigit()
        #expect(vm.amountString == "0")
    }

    @MainActor
    @Test("Delete decimal point")
    func deleteDecimalPoint() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit(".")
        vm.deleteLastDigit()
        #expect(vm.amountString == "1")
    }

    // MARK: - Numeric Keypad: Clear

    @MainActor
    @Test("Clear amount resets to zero")
    func clearAmountResetsToZero() async {
        let vm = NewTransactionViewModel()
        vm.appendDigit("1")
        vm.appendDigit("2")
        vm.appendDigit("3")
        vm.clearAmount()
        #expect(vm.amountString == "0")
    }

    // MARK: - Amount Parsing

    @MainActor
    @Test("Amount parses integer correctly")
    func amountParsesInteger() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit("0")
        vm.appendDigit("0")
        #expect(vm.amount == 100.0)
    }

    @MainActor
    @Test("Amount parses decimal correctly")
    func amountParsesDecimal() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit("2")
        vm.appendDigit(".")
        vm.appendDigit("5")
        #expect(vm.amount == 12.5)
    }

    @MainActor
    @Test("Amount parses two decimal places")
    func amountParsesTwoDecimals() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("9")
        vm.appendDigit(".")
        vm.appendDigit("9")
        vm.appendDigit("9")
        #expect(vm.amount == 9.99)
    }

    @MainActor
    @Test("Initial amount is zero")
    func initialAmountIsZero() async {
        let vm = NewTransactionViewModel()
        // Initial is "" (nothing typed, UX 2.2 · L2-16), which parses to 0.0
        #expect(vm.amount == 0.0)
    }

    // MARK: - Validation: Amount

    @MainActor
    @Test("Amount valid when greater than zero")
    func amountValidWhenGreaterThanZero() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        #expect(vm.isAmountValid == true)
    }

    @MainActor
    @Test("Amount invalid when zero")
    func amountInvalidWhenZero() async {
        let vm = NewTransactionViewModel()
        #expect(vm.isAmountValid == false)
    }

    @MainActor
    @Test("Amount valid with decimal")
    func amountValidWithDecimal() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("0")
        vm.appendDigit(".")
        vm.appendDigit("0")
        vm.appendDigit("1")
        #expect(vm.isAmountValid == true)
        #expect(vm.amount == 0.01)
    }

    // MARK: - Validation: Account

    @MainActor
    @Test("Account invalid when nil for expense")
    func accountInvalidWhenNilForExpense() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .expense
        #expect(vm.isAccountValid == false)
    }

    @MainActor
    @Test("Account invalid when nil for income")
    func accountInvalidWhenNilForIncome() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .income
        #expect(vm.isAccountValid == false)
    }

    @MainActor
    @Test("Transfer invalid when source nil")
    func transferInvalidWhenSourceNil() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        vm.sourceAccount = nil
        #expect(vm.isAccountValid == false)
    }

    @MainActor
    @Test("Transfer invalid when destination nil")
    func transferInvalidWhenDestinationNil() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        vm.destinationAccount = nil
        #expect(vm.isAccountValid == false)
    }

    // MARK: - Validation: Subcategory

    @MainActor
    @Test("Subcategory invalid when nil for expense")
    func subcategoryInvalidWhenNilForExpense() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .expense
        #expect(vm.isSubcategoryValid == false)
    }

    @MainActor
    @Test("Subcategory optional for transfer")
    func subcategoryOptionalForTransfer() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        vm.selectedSubcategory = nil
        #expect(vm.isSubcategoryValid == true)
    }

    // MARK: - Transaction Type

    @MainActor
    @Test("Default type is expense")
    func defaultTypeIsExpense() async {
        let vm = NewTransactionViewModel()
        #expect(vm.transactionType == .expense)
    }

    @MainActor
    @Test("isTransfer true when transfer type")
    func isTransferTrueWhenTransfer() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        #expect(vm.isTransfer == true)
    }

    @MainActor
    @Test("isTransfer false when expense")
    func isTransferFalseWhenExpense() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .expense
        #expect(vm.isTransfer == false)
    }

    // MARK: - Exchange Rate

    @MainActor
    @Test("needsExchangeRate false when not transfer")
    func needsExchangeRateFalseWhenNotTransfer() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .expense
        #expect(vm.needsExchangeRate == false)
    }

    @MainActor
    @Test("needsExchangeRate false when no accounts")
    func needsExchangeRateFalseWhenNoAccounts() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        vm.sourceAccount = nil
        vm.destinationAccount = nil
        #expect(vm.needsExchangeRate == false)
    }

    @MainActor
    @Test("Update exchange rate from destination")
    func updateExchangeRateFromDestination() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        vm.appendDigit("1")
        vm.appendDigit("0")
        vm.appendDigit("0")  // amount = 100
        vm.destinationAmount = 350.0
        vm.updateExchangeRateFromDestination()
        #expect(vm.exchangeRate == 3.5)
        #expect(vm.isExchangeRateManual == true)
    }

    @MainActor
    @Test("Exchange rate unchanged when amount zero")
    func exchangeRateUnchangedWhenAmountZero() async {
        let vm = NewTransactionViewModel()
        let initialRate = vm.exchangeRate
        vm.destinationAmount = 100.0
        vm.updateExchangeRateFromDestination()
        #expect(vm.exchangeRate == initialRate)
    }

    // MARK: - Reset

    @MainActor
    @Test("Reset clears all form state")
    func resetClearsAllState() async {
        let vm = NewTransactionViewModel()

        // Set various state
        vm.appendDigit("1")
        vm.appendDigit("2")
        vm.appendDigit("3")
        vm.transactionType = .income
        vm.note = "Test note"
        vm.exchangeRate = 3.5
        vm.destinationAmount = 100.0
        vm.isExchangeRateManual = true
        vm.showValidationErrors = true

        // Reset
        vm.reset()

        // Verify all cleared. El monto vuelve a vacío, el estado de «nada escrito» (UX 2.2 · L2-16).
        #expect(vm.amountString.isEmpty)
        #expect(vm.transactionType == .expense)
        #expect(vm.note == "")
        #expect(vm.exchangeRate == 1.0)
        #expect(vm.destinationAmount == 0.0)
        #expect(vm.isExchangeRateManual == false)
        #expect(vm.showValidationErrors == false)
        #expect(vm.selectedAccount == nil)
        #expect(vm.sourceAccount == nil)
        #expect(vm.destinationAccount == nil)
        #expect(vm.selectedSubcategory == nil)
        #expect(vm.selectedTags.isEmpty)
    }

    // MARK: - Edge Cases

    @MainActor
    @Test("Large number input")
    func largeNumberInput() async {
        let vm = NewTransactionViewModel()
        vm.clearAmount()
        for _ in 1...9 {
            vm.appendDigit("9")
        }
        #expect(vm.amount == 999999999.0)
    }

    @MainActor
    @Test("Formatted amount has two decimals")
    func formattedAmountHasTwoDecimals() async {
        let vm = NewTransactionViewModel()
        vm.appendDigit("5")
        // formattedAmount should include decimals
        #expect(vm.formattedAmount.contains(".") || vm.formattedAmount.contains(","))
    }

    // MARK: - Split Calculator

    @MainActor
    @Test("applySplitResult sets all split fields correctly")
    func applySplitResultSetsFields() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .percentage, totalAmount: 125, myValue: 80, divisor: 100)
        #expect(vm.splitTotalAmount == 125)
        #expect(vm.splitType == .percentage)
        #expect(vm.splitMyValue == 80)
        #expect(vm.splitDivisor == 100)
        #expect(vm.isSplitStale == false)
    }

    @MainActor
    @Test("applySplitResult updates amountString")
    func applySplitResultUpdatesAmount() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .percentage, totalAmount: 125, myValue: 80, divisor: 100)
        #expect(vm.amountString == "100.00")
    }

    @MainActor
    @Test("clearSplitData clears all split fields")
    func clearSplitDataClearsAll() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .percentage, totalAmount: 125, myValue: 80, divisor: 100)
        vm.clearSplitData()
        #expect(vm.splitTotalAmount == nil)
        #expect(vm.splitType == nil)
        #expect(vm.splitMyValue == nil)
        #expect(vm.splitDivisor == nil)
        #expect(vm.isSplitStale == false)
    }

    @MainActor
    @Test("hasSplitData returns true when split is set")
    func hasSplitDataTrue() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .equal, totalAmount: 300, myValue: 3, divisor: 3)
        #expect(vm.hasSplitData == true)
    }

    @MainActor
    @Test("hasSplitData returns false when no split")
    func hasSplitDataFalse() async {
        let vm = NewTransactionViewModel()
        #expect(vm.hasSplitData == false)
    }

    // El chip de «Mi parte» (UX 2.2 · L2-12) lleva el total: lo cubre `UXAudit22Decidido02BLogicTests`. Aquí, que el
    // ViewModel pasa sus datos sin intercambiarlos. Se compara contra el texto LOCALIZADO, no contra un literal: el CI
    // arranca en inglés y la Mac del owner en español.

    @MainActor
    @Test("splitChipText for percentage type")
    func splitChipTextPercentage() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .percentage, totalAmount: 125, myValue: 80, divisor: 100)
        #expect(vm.splitChipText(format: { String(format: "%.2f", $0) })
            == L10n.UXL2B.splitChipPercentage(total: "125.00", percent: SplitSummaryLogic.percentText(80)))
    }

    @MainActor
    @Test("splitChipText for shares type keeps mine and total apart")
    func splitChipTextShares() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 200, splitType: .shares, totalAmount: 500, myValue: 2, divisor: 5)
        let format: (Double) -> String = { String(format: "%.2f", $0) }
        #expect(vm.splitChipText(format: format) == L10n.UXL2B.splitChipShares(total: "500.00", mine: 2, of: 5))
        #expect(vm.splitChipText(format: format) != L10n.UXL2B.splitChipShares(total: "500.00", mine: 5, of: 2))
    }

    @MainActor
    @Test("reset clears split data")
    func resetClearsSplitData() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .percentage, totalAmount: 125, myValue: 80, divisor: 100)
        vm.reset()
        #expect(vm.hasSplitData == false)
        #expect(vm.isSplitStale == false)
    }

    @MainActor
    @Test("isSplitStale can be set manually")
    func splitStaleManualSet() async {
        let vm = NewTransactionViewModel()
        vm.applySplitResult(amount: 100, splitType: .percentage, totalAmount: 125, myValue: 80, divisor: 100)
        vm.isSplitStale = true
        #expect(vm.isSplitStale == true)
    }

    // MARK: - Transfer pair ID resolution

    @Test("Resolve transfer pairID returns existing valid UUID")
    func resolveTransferPairID_returnsExisting() {
        let validUUID = UUID().uuidString
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: validUUID)
        #expect(result == validUUID)
    }

    @Test("Resolve transfer pairID generates new UUID when nil")
    func resolveTransferPairID_generatesNewWhenNil() {
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: nil)
        #expect(UUID(uuidString: result) != nil)
    }

    @Test("Resolve transfer pairID generates new UUID when empty")
    func resolveTransferPairID_generatesNewWhenEmpty() {
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: "")
        #expect(UUID(uuidString: result) != nil)
        #expect(result != "")
    }

    @Test("Resolve transfer pairID is stable across calls when existing")
    func resolveTransferPairID_stableAcrossCalls() {
        let existing = UUID().uuidString
        let first = NewTransactionViewModel.resolveTransferPairID(existingPairID: existing)
        let second = NewTransactionViewModel.resolveTransferPairID(existingPairID: existing)
        #expect(first == second)
        #expect(first == existing)
    }

    @Test("Resolve transfer pairID rejects malformed (non-UUID) strings")
    func resolveTransferPairID_rejectsMalformedUUID() {
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: "abc-123-not-a-uuid")
        #expect(UUID(uuidString: result) != nil)
        #expect(result != "abc-123-not-a-uuid")
    }

    @Test("Resolve transfer pairID trims whitespace and preserves valid trimmed UUID")
    func resolveTransferPairID_trimsWhitespace() {
        let validUUID = UUID().uuidString
        let padded = "  \(validUUID)  \n"
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: padded)
        #expect(result == validUUID)
    }

    @Test("Resolve transfer pairID generates new UUID for whitespace-only strings")
    func resolveTransferPairID_whitespaceOnlyGeneratesNew() {
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: "   \n\t  ")
        #expect(UUID(uuidString: result) != nil)
        #expect(result.trimmingCharacters(in: .whitespacesAndNewlines) == result)
    }

    @Test("Resolve transfer pairID canonicalizes lowercase UUID to uppercase")
    func resolveTransferPairID_canonicalizesCaseToUppercase() {
        let lower = "550e8400-e29b-41d4-a716-446655440000"
        let result = NewTransactionViewModel.resolveTransferPairID(existingPairID: lower)
        #expect(result == lower.uppercased())
        #expect(result.contains("550E8400"))  // sanity: canonical uppercase
    }

    @Test("Resolve transfer pairID candidates falls back to second when first is empty")
    func resolveTransferPairID_candidatesFallback() {
        let validUUID = UUID().uuidString
        let result = NewTransactionViewModel.resolveTransferPairID(candidates: ["", validUUID])
        #expect(result == validUUID)
    }

    @Test("Resolve transfer pairID candidates skips nil/empty/malformed and picks first valid")
    func resolveTransferPairID_candidatesPicksFirstValid() {
        let validUUID = UUID().uuidString
        let result = NewTransactionViewModel.resolveTransferPairID(
            candidates: [nil, "  ", "not-a-uuid", validUUID, "another"]
        )
        #expect(result == validUUID)
    }

    @Test("Resolve transfer pairID candidates generates new when all invalid")
    func resolveTransferPairID_candidatesAllInvalid() {
        let result = NewTransactionViewModel.resolveTransferPairID(
            candidates: [nil, "", "abc-xyz", "   "]
        )
        #expect(UUID(uuidString: result) != nil)
    }

    // MARK: - transactionType didSet (B-NEW-1)

    @MainActor
    @Test("Setting transactionType to .expense clears transfer state")
    func transactionType_setToExpense_clearsTransferState() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        vm.destinationAmount = 50.0
        vm.exchangeRate = 1.5
        vm.isExchangeRateManual = true
        // editingTransferPair se setearía vía prefill; aquí simulamos solo lo testable sin context

        vm.transactionType = .expense

        #expect(vm.editingTransferPair == nil)
        #expect(vm.destinationAccount == nil)
        #expect(vm.exchangeRate == 1.0)
        #expect(vm.destinationAmount == 0.0)
        #expect(vm.isExchangeRateManual == false)
    }

    @MainActor
    @Test("Setting transactionType to .income clears transfer state")
    func transactionType_setToIncome_clearsTransferState() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .transfer
        vm.destinationAmount = 50.0
        vm.exchangeRate = 1.5

        vm.transactionType = .income

        #expect(vm.destinationAccount == nil)
        #expect(vm.exchangeRate == 1.0)
        #expect(vm.destinationAmount == 0.0)
    }

    @MainActor
    @Test("Setting transactionType to same value is no-op")
    func transactionType_setToSameType_noOp() async {
        let vm = NewTransactionViewModel()
        vm.transactionType = .expense
        vm.destinationAmount = 100.0  // Would survive only if didSet doesn't fire

        vm.transactionType = .expense  // Same value

        #expect(vm.destinationAmount == 100.0)
    }

    @MainActor
    @Test("Toggling .expense ↔ .income preserves exchangeRate (didSet only fires on .transfer exit)")
    func transactionType_expenseIncomeToggle_preservesExchangeRate() async {
        let vm = NewTransactionViewModel()
        vm.exchangeRate = 3.7  // Foreign-currency TX prefilled rate
        vm.destinationAmount = 50.0

        vm.transactionType = .income  // .expense → .income (NO transfer involvement)

        #expect(vm.exchangeRate == 3.7)
        #expect(vm.destinationAmount == 50.0)

        vm.transactionType = .expense  // .income → .expense

        #expect(vm.exchangeRate == 3.7)
        #expect(vm.destinationAmount == 50.0)
    }

    // MARK: - YAL-382: el monto de un borrador del chat no se multiplica por 100 en regiones de punto de miles

    @MainActor
    private func vmConBorrador(_ monto: Decimal, locale: Locale) -> NewTransactionViewModel {
        let vm = NewTransactionViewModel()
        vm.amountLocale = locale
        vm.prefill(
            fromChatDraft: ChatDraftPrefill(
                originMessageID: UUID(), originDraftID: UUID(), accountID: nil, subcategoryID: nil,
                amount: monto, currencyCode: "PEN", note: "", date: Date(timeIntervalSince1970: 1_765_000_000),
                isExpense: true, tagIDs: []
            ),
            accounts: [], subcategories: []
        )
        return vm
    }

    @MainActor
    @Test("YAL-382 · el monto del borrador se lee igual en cualquier región", arguments: ["es_ES", "pt_BR", "de_DE", "es_PE", "en_US"])
    func yal382_montoDelBorradorSinMultiplicar(_ id: String) {
        let vm = vmConBorrador(Decimal(string: "1234.5") ?? 0, locale: Locale(identifier: id))
        #expect(vm.amount == 1234.5, "relleno «\(vm.amountString)» en \(id)")
    }

    @MainActor
    @Test("YAL-382 · el relleno usa la coma decimal de la región")
    func yal382_rellenoConLaComaDeLaRegion() {
        #expect(vmConBorrador(12.5, locale: Locale(identifier: "es_ES")).amountString == "12,50")
        #expect(vmConBorrador(12.5, locale: Locale(identifier: "en_US")).amountString == "12.50")
    }
}
