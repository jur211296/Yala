//
//  SoloGastosPulidoTests.swift
//  YalaTests
//
//  «Solo gastos», lote E de la auditoría 2.4 (pulido, 2026-12): K1 gastos sin signo menos (detalle de cuenta, Registros,
//  Bandeja, Pagos planificados), K2 «Sin pagos pausados», C3 los pesos de la salud que suman 100 y K4 «Tendencia de
//  gastos» para VoiceOver. Cada caso fija el modo y que sin él nada cambia.
//

import Foundation
import Testing

@testable import Yala

// MARK: - K1 · el signo

@Suite("Solo gastos · pulido · el signo de los gastos (K1)")
struct SoloGastosPulidoSignoTests {

    @Test("Con el modo, un gasto se pinta sin signo")
    func expenseWithoutSignInMode() {
        #expect(SoloGastosPulidoLogic.shownAmount(-42.5, isExpense: true, isExpensesOnlyMode: true) == 42.5)
    }

    @Test("Sin el modo, el gasto conserva su «-»")
    func expenseKeepsSignOutOfMode() {
        #expect(SoloGastosPulidoLogic.shownAmount(-42.5, isExpense: true, isExpensesOnlyMode: false) == -42.5)
    }

    @Test("Lo que no es gasto conserva su signo también con el modo", arguments: [-10.0, 10.0])
    func nonExpenseKeepsSign(amount: Double) {
        #expect(SoloGastosPulidoLogic.shownAmount(amount, isExpense: false, isExpensesOnlyMode: true) == amount)
    }

    @Test("Una devolución (gasto en positivo) se queda en positivo")
    func refundStaysPositive() {
        #expect(SoloGastosPulidoLogic.shownAmount(15, isExpense: true, isExpensesOnlyMode: true) == 15)
    }

    @Test("Transferencias y ajustes no son gasto para el signo; un registro sin ajuste y no ingreso, sí")
    func whatCountsAsExpense() {
        #expect(SoloGastosPulidoLogic.isExpense(balanceAdjustmentType: nil, isIncome: false))
        #expect(!SoloGastosPulidoLogic.isExpense(balanceAdjustmentType: nil, isIncome: true))
        #expect(!SoloGastosPulidoLogic.isExpense(
            balanceAdjustmentType: TransactionItem.adjustmentTypeTransfer, isIncome: false))
        #expect(!SoloGastosPulidoLogic.isExpense(balanceAdjustmentType: "adjustment", isIncome: false))
    }

    @Test("Pagos planificados: con el modo, sin «-»; sin él, «-»; un ingreso siempre «+»")
    func scheduledPrefix() {
        #expect(SoloGastosPulidoLogic.scheduledPrefix(isIncome: false, isExpensesOnlyMode: true) == "")
        #expect(SoloGastosPulidoLogic.scheduledPrefix(isIncome: false, isExpensesOnlyMode: false) == "-")
        #expect(SoloGastosPulidoLogic.scheduledPrefix(isIncome: true, isExpensesOnlyMode: true) == "+")
        #expect(SoloGastosPulidoLogic.scheduledPrefix(isIncome: true, isExpensesOnlyMode: false) == "+")
    }
}

// MARK: - K2 · «Sin pagos pausados»

@Suite("Solo gastos · pulido · lo que deja fuera «Te falta pagar» (K2)")
struct SoloGastosPulidoAlcanceTests {

    @Test("Con el modo, el texto nuevo; sin él, el de siempre")
    func scopeByMode() {
        #expect(SoloGastosPulidoLogic.scheduledHeroScope(isExpensesOnlyMode: true)
            == SoloGastosPulidoText.scheduledHeroScope)
        #expect(SoloGastosPulidoLogic.scheduledHeroScope(isExpensesOnlyMode: false) == L10n.UXL10.heroScope)
        #expect(SoloGastosPulidoText.scheduledHeroScope != L10n.UXL10.heroScope)
    }
}

// MARK: - C3 · los pesos de la salud

@Suite("Solo gastos · pulido · los pesos de la nota de salud (C3)")
struct SoloGastosPulidoPesosTests {

    typealias Seccion = SaludFinancieraDetalleLogica.Seccion

    @Test("Con el modo: 40 / 35 / 25, como reparte la nota, y suman 100")
    func renormalizedInMode() {
        #expect(Seccion.presupuestos.pesoVisible(isExpensesOnlyMode: true) == 40)
        #expect(Seccion.compromisos.pesoVisible(isExpensesOnlyMode: true) == 35)
        #expect(Seccion.ritmo.pesoVisible(isExpensesOnlyMode: true) == 25)
        let visibles = Seccion.visibles(isExpensesOnlyMode: true)
        #expect(visibles.map { $0.pesoVisible(isExpensesOnlyMode: true) }.reduce(0, +) == 100)
    }

    @Test("Sin el modo: los pesos de siempre, 32 / 28 / 20 / 20")
    func nominalOutOfMode() {
        #expect(Seccion.presupuestos.pesoVisible(isExpensesOnlyMode: false) == 32)
        #expect(Seccion.compromisos.pesoVisible(isExpensesOnlyMode: false) == 28)
        #expect(Seccion.ritmo.pesoVisible(isExpensesOnlyMode: false) == 20)
        #expect(Seccion.teQueda.pesoVisible(isExpensesOnlyMode: false) == 20)
        let visibles = Seccion.visibles(isExpensesOnlyMode: false)
        #expect(visibles.map { $0.pesoVisible(isExpensesOnlyMode: false) }.reduce(0, +) == 100)
    }

    @Test("La frase de «sin presupuestos» usa el mismo peso que la cabecera")
    func budgetsLeadMatchesHeader() {
        #expect(FinancialScoreCalculator.shownWeightPercent(FinancialScoreCalculator.weightBudget, isExpensesOnlyMode: true)
            == Seccion.presupuestos.pesoVisible(isExpensesOnlyMode: true))
    }
}

// MARK: - K4 · el nombre del «?»

@Suite("Solo gastos · pulido · el «?» de la tendencia para VoiceOver (K4)")
struct SoloGastosPulidoVoiceOverTests {

    @Test("Con el modo, la tendencia se llama «de gastos»; sin él, el título de siempre")
    func trendName() {
        #expect(WidgetInfoKind.trend.accessibilityTitle(isExpensesOnlyMode: true) == SoloGastosPulidoText.trendInfoTitle)
        #expect(WidgetInfoKind.trend.accessibilityTitle(isExpensesOnlyMode: false) == WidgetInfoKind.trend.title)
    }

    @Test("Los demás «?» no cambian con el modo")
    func othersUnchanged() {
        for kind in [WidgetInfoKind.cashFlow, .categoriesPie, .budgets, .weekdayBar] {
            #expect(kind.accessibilityTitle(isExpensesOnlyMode: true) == kind.title)
        }
    }
}

// MARK: - Textos y cableado

@Suite("Solo gastos · pulido · textos y cableado")
struct SoloGastosPulidoWiringTests {

    private static let locales = [
        "es-419", "es", "es-AR", "es-ES", "en", "en-GB", "pt-BR", "pt-PT", "pt",
        "fr", "de", "it", "ja", "nl", "pl", "zh-Hans"
    ]
    private static let keys = ["scheduledHeroScope", "trendInfoTitle"].map { "soloGastosPulido.\($0)" }

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("La tabla trae las dos claves en los 16 idiomas", arguments: locales)
    func everyLocaleHasTheKeys(locale: String) throws {
        let url = Self.root.appendingPathComponent("Yala/Resources/\(locale).lproj/SoloGastosPulido.strings")
        let table = try #require(NSDictionary(contentsOf: url) as? [String: String])
        let values = try Self.keys.map { try #require(table[$0], "\(locale) sin \($0)") }
        #expect(values.allSatisfy { !$0.isEmpty })
        #expect(Set(values).count == 2)
    }

    @Test("Español neutro: «Sin pagos pausados» y «Tendencia de gastos»")
    func spanishTexts() throws {
        let url = Self.root.appendingPathComponent("Yala/Resources/es-419.lproj/SoloGastosPulido.strings")
        let table = try #require(NSDictionary(contentsOf: url) as? [String: String])
        #expect(table["soloGastosPulido.scheduledHeroScope"] == "Sin pagos pausados")
        #expect(table["soloGastosPulido.trendInfoTitle"] == "Tendencia de gastos")
    }

    @Test("Los textos se resuelven en el bundle de la app")
    func textsResolve() {
        #expect(!SoloGastosPulidoText.scheduledHeroScope.hasPrefix("soloGastosPulido."))
        #expect(!SoloGastosPulidoText.trendInfoTitle.hasPrefix("soloGastosPulido."))
    }

    @Test("Las filas y totales con signo pasan por la regla del modo")
    func signSitesAreWired() throws {
        let row = try source("Yala/App/Views/Records/Components/RecordRowView.swift")
        #expect(row.contains("value: shownAmount,"))
        #expect(!row.contains("value: record.amount,"))
        let recent = try source("Yala/App/Views/Panel/RecentRecordsWidget.swift")
        #expect(recent.contains("value: shownAmount(for: record),"))
        let records = try source("Yala/App/Views/Statistics/RecordsTabView.swift")
        #expect(records.contains("SoloGastosPulidoLogic.shownAmount(-spent, isExpense: true"))
        let inbox = try source("Yala/App/Views/Inbox/InboxDraftRowView.swift")
        #expect(inbox.contains("value: shownAmount(amount),"))
        #expect(inbox.contains("appPreferences.currency(shownAmount($0)"))
        let detail = try source("Yala/App/Views/Records/TransactionDetailSheet.swift")
        #expect(detail.contains("value: SoloGastosPulidoLogic.shownAmount(transaction),"))
        let paid = try source("Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift")
        #expect(paid.contains("value: SoloGastosPulidoLogic.shownAmount(transaction),"))
        let scheduledRow = try source("Yala/App/Views/Planning/ScheduledPaymentRowView.swift")
        #expect(scheduledRow.contains("SoloGastosPulidoLogic.scheduledPrefix("))
        let scheduledList = try source("Yala/App/Views/Planning/ScheduledPaymentsListView.swift")
        #expect(scheduledList.contains("isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode))"))
        #expect(scheduledList.contains("SoloGastosPulidoLogic.scheduledHeroScope("))
        #expect(!scheduledList.contains("Text(L10n.UXL10.heroScope)"))
    }

    @Test("Huérfanos y «Hacer recurrente» también pasan por la regla del modo")
    func orphanedAndRecurringAreWired() throws {
        let orphaned = try source("Yala/App/Views/Accounts/OrphanedRecordsSheet.swift")
        #expect(orphaned.contains("AmountText(value: shownAmount(of: record),"))
        #expect(orphaned.contains("SoloGastosPulidoLogic.shownAmount(transaction)"))
        #expect(!orphaned.contains("AmountText(value: record.amount,"))
        let recurring = try source("Yala/App/Views/Transactions/RecurringQuickSheet.swift")
        #expect(recurring.contains("SoloGastosPulidoLogic.shownAmount("))
        #expect(recurring.contains("isExpense: record.transactionType == .expense,"))
        #expect(!recurring.contains("appPreferences.currency(record.amount,"))
    }

    @Test("La hoja de salud enseña el peso visible en sus tres sitios")
    func healthSheetIsWired() throws {
        let view = try source("Yala/App/Views/Panel/Sheets/SaludFinanciera/SaludFinancieraDetalleView.swift")
        #expect(view.contains("Texto.peso(seccion.pesoVisible(isExpensesOnlyMode: soloGastos))"))
        #expect(view.components(separatedBy: "shownWeightPercent(").count - 1 == 2)
        #expect(!view.contains("peso * 100") && !view.contains("weightBudget * 100"))
    }

    @Test("El «?» toma su nombre del modo")
    func infoButtonIsWired() throws {
        let button = try source("Yala/App/Views/Panel/InfoSheets/WidgetInfoButton.swift")
        #expect(button.contains(".accessibilityLabel(kind.accessibilityTitle(isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode))"))
    }
}
