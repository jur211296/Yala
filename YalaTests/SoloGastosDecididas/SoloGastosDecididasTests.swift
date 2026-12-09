//
//  SoloGastosDecididasTests.swift
//  YalaTests
//
//  «Solo gastos», tres decisiones de Jürgen del 4-dic-2026:
//  - Editar cuenta conserva «Otras divisas» y la línea nueva nace en 0 sin preguntar el saldo (opción B).
//  - El aviso de cambio de moneda de una cuenta habla de los gastos y no del saldo (opción A).
//  - Primeros pasos se salta la pregunta del saldo y la cuenta nace en 0 (opción A).
//  Cada regla con el modo tiene su gemelo sin él: fuera del modo nada cambia.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Solo gastos · decisiones del 4-dic", .serialized)
@MainActor
struct SoloGastosDecididasTests {

    // MARK: - Editar cuenta: la línea en otra divisa

    private func editor(_ context: ModelContext, _ account: Account, soloGastos: Bool) -> AccountFormViewModel {
        let vm = AccountFormViewModel(accountToEdit: account, existingNames: [])
        vm.name = account.name
        vm.hidesBalances = soloGastos
        vm.setContext(context)
        return vm
    }

    private func openingBalance(of currency: String, under main: Account, _ context: ModelContext) throws -> Double {
        let lines = try context.fetch(FetchDescriptor<Account>()).filter {
            $0.parentAccountID == main.shortcutID && normalizeCurrencyCode($0.currencyCode) == currency
        }
        let line = try #require(lines.first, "no se creó la línea en \(currency)")
        return try context.fetch(FetchDescriptor<TransactionItem>())
            .filter { $0.account?.persistentModelID == line.persistentModelID }
            .reduce(0) { $0 + $1.amount }
    }

    @Test func lineaNueva_conElModo_noPreguntaElSaldo_yNaceEnCero() throws {
        let context = try makeTestContext()
        let main = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        try context.save()
        let vm = editor(context, main, soloGastos: true)
        #expect(!vm.asksNewLineBalance, "con «Solo gastos» la hoja no pregunta el saldo")
        #expect(vm.newLineInitialBalance(typed: 250) == 0, "aunque llegara algo escrito, nace en 0")
        #expect(vm.addLine(currency: .usd, initialBalance: vm.newLineInitialBalance(typed: nil)))
        #expect(try openingBalance(of: "USD", under: main, context) == 0)
    }

    @Test func lineaNueva_sinElModo_siguePreguntando() throws {
        let context = try makeTestContext()
        let main = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        try context.save()
        let vm = editor(context, main, soloGastos: false)
        #expect(vm.asksNewLineBalance)
        #expect(vm.newLineInitialBalance(typed: 250) == 250)
        #expect(vm.newLineInitialBalance(typed: nil) == nil)
        #expect(vm.addLine(currency: .usd, initialBalance: vm.newLineInitialBalance(typed: 250)))
        #expect(try openingBalance(of: "USD", under: main, context) == 250, "sin el modo, el saldo escrito llega")
    }

    @Test func hojaDeLinea_escondeElSaldoConElModo() throws {
        let source = try Self.source("Yala/App/Views/Accounts/AccountLineSheets.swift")
        #expect(source.contains("if viewModel.asksNewLineBalance {\n                        balanceSection"))
        #expect(source.contains("selected != nil && (!viewModel.asksNewLineBalance || parsedBalance != nil)"))
        #expect(source.contains("balance = viewModel.newLineInitialBalance(typed: nil)"))
        let form = try Self.source("Yala/App/Views/Accounts/AccountFormView.swift")
        #expect(form.contains("lineViewModel.hidesBalances = viewModel.hidesBalances"),
                "la línea que se ofrece al crear la cuenta tampoco pregunta el saldo con el modo")
    }

    // MARK: - Aviso de cambio de moneda

    private func pending(rows: Int, initialBalance: Bool = false, drafts: Int = 0) -> AccountFormViewModel.PendingCurrencyConversion {
        AccountFormViewModel.PendingCurrencyConversion(
            rowCount: rows, fromCurrencyCode: "PEN", toCurrencyCode: "USD", draftCount: drafts,
            balancePreview: AccountCurrencyBalancePreviewLogic.Preview(before: 2000, after: 540, isExact: true),
            includesInitialBalance: initialBalance)
    }

    @Test func avisoDivisa_conElModo_hablaDeLosGastos_noDelSaldo() {
        let message = AccountFormView.currencyConversionMessage(pending(rows: 3, initialBalance: true, drafts: 1),
                                                                expensesOnly: true)
        let paragraphs = message.components(separatedBy: "\n\n")
        #expect(paragraphs.first == SoloGastosDivisaText.expensesLine("USD"))
        #expect(!message.contains(L10n.UXL7.currencyBalanceLine("PEN 2,000.00", "USD 540.00")))
        #expect(!message.contains(L10n.UXL7.currencyIncludesInitialBalance), "el modo no habla del saldo inicial")
        #expect(message.contains(L10n.Account.CurrencyChange.confirmMessage("PEN", "USD")),
                "lo que pasa con los registros sigue: tipo de cambio de su fecha y no se puede deshacer")
        #expect(message.contains(L10n.Account.CurrencyChange.draftsLine(1, "USD")), "los borradores siguen")
    }

    @Test func avisoDivisa_sinElModo_sigueConElSaldo() {
        let message = AccountFormView.currencyConversionMessage(pending(rows: 3, initialBalance: true))
        #expect(!message.contains(SoloGastosDivisaText.expensesLine("USD")))
        #expect(message.contains(L10n.UXL7.currencyIncludesInitialBalance))
        let first = message.components(separatedBy: "\n\n").first ?? ""
        #expect(first.contains("USD") && first.contains("PEN"), "la línea del saldo va primero, como siempre")
        #expect(first != L10n.Account.CurrencyChange.confirmMessage("PEN", "USD"))
    }

    @Test func avisoDivisa_conElModo_sinRegistros_noPrometeGastos() {
        let message = AccountFormView.currencyConversionMessage(pending(rows: 0, drafts: 2), expensesOnly: true)
        #expect(!message.contains(SoloGastosDivisaText.expensesLine("USD")),
                "sin registros no hay gastos que se vayan a ver en otra moneda")
        #expect(message.contains(L10n.Account.CurrencyChange.cannotUndo))
    }

    @Test func avisoDivisa_laVistaPasaElModo() throws {
        let form = try Self.source("Yala/App/Views/Accounts/AccountFormView.swift")
        #expect(form.contains("Text(Self.currencyConversionMessage(pending, expensesOnly: viewModel.hidesBalances))"))
    }

    @Test func avisoDivisa_textosEnLos16Idiomas() throws {
        try Self.expectTable("SoloGastosDivisa", keys: ["soloGastosDivisa.expensesLine"], placeholder: "%@")
    }

    // MARK: - Primeros pasos

    private typealias Logic = FirstAccountFlowLogic

    @Test func primerosPasos_conElModo_noHayPasoDelSaldo() {
        let steps = Logic.steps(kind: .checking, currencyCount: 2, paymentDay: nil, asksBalance: false)
        #expect(steps == [.kind, .currencies, .name, .done])
        #expect(!steps.contains { if case .balance = $0 { true } else { false } })
        #expect(Logic.next(after: .name, kind: .checking, currencyCount: 2, paymentDay: nil, asksBalance: false) == .done,
                "del nombre a «¡Lista!», sin un paso vacío")
    }

    @Test func primerosPasos_tarjetaConElModo_siguenCierrePagoYRecordatorio() {
        let steps = Logic.steps(kind: .creditCard, currencyCount: 1, paymentDay: nil, asksBalance: false)
        #expect(steps == [.kind, .currencies, .name, .statementDay, .paymentDay, .reminder, .done])
        #expect(Logic.next(after: .name, kind: .creditCard, currencyCount: 1, paymentDay: nil, asksBalance: false)
                == .statementDay)
    }

    @Test func primerosPasos_sinElModo_igualQueHoy() {
        let withBalance = Logic.steps(kind: .checking, currencyCount: 2, paymentDay: nil, asksBalance: true)
        #expect(withBalance == Logic.steps(kind: .checking, currencyCount: 2, paymentDay: nil))
        #expect(withBalance == [.kind, .currencies, .name, .balance(index: 0), .balance(index: 1), .done])
        #expect(Logic.next(after: .name, kind: .checking, currencyCount: 2, paymentDay: nil) == .balance(index: 0))
    }

    @Test func primerosPasos_elModoDecide_yLaCuentaNaceEnCero() {
        #expect(!Logic.asksBalance(expensesOnly: true))
        #expect(Logic.asksBalance(expensesOnly: false))
        #expect(Logic.balancesWithoutAsking(currencies: ["PEN", "USD", "PEN"]) == ["PEN": 0, "USD": 0])
    }

    @Test func primerosPasos_laVistaUsaElModo() throws {
        let view = try Self.source("Yala/App/Views/Onboarding/PrimerosPasos/FirstAccountFlowView.swift")
        #expect(view.contains("private var asksBalance: Bool { Logic.asksBalance(expensesOnly: sessionState.isExpensesOnlyMode) }"))
        #expect(view.contains("FirstAccountCardPreview(draft: draft, suggestedName: suggestedName, showsBalance: asksBalance)"))
        #expect(view.contains("if !asksBalance { draft.balances = Logic.balancesWithoutAsking(currencies: draft.currencies) }"))
        // Las dos lecturas del orden pasan el modo: el avance y los puntos de progreso.
        #expect(view.components(separatedBy: "asksBalance: asksBalance").count - 1 == 2)
    }

    // MARK: - Ayudantes

    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func source(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
    }

    static func expectTable(_ table: String, keys: [String], placeholder: String? = nil) throws {
        let langs = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR",
                     "pt-PT", "zh-Hans"]
        for lang in langs {
            let url = repoRoot.appendingPathComponent("Yala/Resources/\(lang).lproj/\(table).strings")
            let dict = try #require(NSDictionary(contentsOf: url) as? [String: String], "falta \(table) en \(lang)")
            #expect(Set(dict.keys) == Set(keys), "\(lang)")
            for (key, value) in dict {
                #expect(!value.isEmpty, "\(lang) \(key)")
                if let placeholder { #expect(value.contains(placeholder), "\(lang) \(key) sin \(placeholder)") }
            }
        }
    }
}
