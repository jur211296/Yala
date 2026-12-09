//
//  HallazgosLoteBTextosMarcasTests.swift
//  YalaTests
//
//  Lote B de hallazgos de 2.3.1 (3-dic-2026): textos y marcas que habían quedado desfasados.
//  - La ayuda del «Flujo del dinero» con «Solo gastos» ya no habla de ingresos.
//  - Las vistas previas del widget de Flujo de caja respetan «Solo gastos».
//  - La hoja de la parte «Presupuestos» sin nota con presupuestos ya no promete «el mes que viene».
//  - «≈» en el total del Flujo del dinero, en el de Top categorías y en el KPI de ingresos y gastos de Tendencias.
//  - Distribución enseña «Escrito con tus datos de las…» bajo el resumen con IA, como Observaciones.
//  - La vista previa del import lista la fila de saldo inicial de una cuenta nueva que no se eligió.
//
//  Los casos de «≈» discriminan: con el código de antes (sin señal) dan otro veredicto. `@Model` sueltos, sin contexto,
//  como `MarcaAproximadoInformesYGraficasTests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Textos

@MainActor
@Suite("Lote B 2.3.1 · textos en los 16 idiomas")
struct HallazgosLoteBTextosTests {

    private static let locales = [
        "es-419", "es", "es-AR", "es-ES", "en", "en-GB", "pt-BR", "pt-PT", "pt",
        "fr", "de", "it", "ja", "nl", "pl", "zh-Hans"
    ]
    private static let keys = ["sankeyWhatExpensesOnly", "budgetHeadlineNotThisPeriod"].map { "hallazgosLoteB.\($0)" }

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func table(_ locale: String) throws -> [String: String] {
        let url = root.appendingPathComponent("Yala/Resources/\(locale).lproj/HallazgosLoteB.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test("La tabla trae las dos claves en los 16 idiomas, con texto propio", arguments: locales)
    func everyLocaleHasTheKeys(locale: String) throws {
        let table = try Self.table(locale)
        let values = try Self.keys.map { try #require(table[$0], "\(locale) sin \($0)") }
        #expect(values.allSatisfy { !$0.isEmpty && !$0.contains("NEEDS_TRANSLATION") })
        #expect(Set(values).count == 2)
    }

    @Test("Los alias son copia de su base")
    func aliasesMatchTheirBase() throws {
        #expect(try Self.table("es") == Self.table("es-419"))
        #expect(try Self.table("pt") == Self.table("pt-BR"))
    }

    @Test("Español neutro: la ayuda del flujo no nombra los ingresos y la hoja no promete el mes que viene")
    func spanishTexts() throws {
        let table = try Self.table("es-419")
        let sankey = try #require(table["hallazgosLoteB.sankeyWhatExpensesOnly"])
        let budget = try #require(table["hallazgosLoteB.budgetHeadlineNotThisPeriod"])
        #expect(!sankey.localizedCaseInsensitiveContains("ingreso"))
        #expect(!sankey.localizedCaseInsensitiveContains("entra"))
        #expect(budget == "Ninguno de tus presupuestos cubre este período, así que esta parte no cuenta.")
        #expect(!budget.localizedCaseInsensitiveContains("mes que viene"))
    }

    @Test("La ayuda del Flujo del dinero cambia con «Solo gastos» y solo con él")
    func sankeyHelpFollowsTheMode() throws {
        func answer(_ expensesOnly: Bool) throws -> String {
            let content = WidgetInfoContent.content(for: .sankey, isExpensesOnlyMode: expensesOnly)
            return try #require(content.sections(.large).first?.answer)
        }
        #expect(try answer(true) == HallazgosLoteBText.sankeyWhatExpensesOnly)
        #expect(try answer(false) == L10n.Panel.WidgetInfo.Sankey.whatA)
        #expect(try answer(true) != answer(false))
    }
}

// MARK: - Cableado

@Suite("Lote B 2.3.1 · cableado")
struct HallazgosLoteBCableadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("Ninguna vista previa del Panel pinta el widget sin «Solo gastos»")
    func panelPreviewsPassTheMode() throws {
        for path in ["Yala/App/Views/Panel/PanelWidgetSection.swift",
                     "Yala/App/Views/Panel/InfoSheets/WidgetInfoPreviewFactory.swift"] {
            let code = try source(path)
            #expect(!code.contains("isExpensesOnlyMode: false"), "\(path)")
            #expect(code.contains("isExpensesOnlyMode: sessionState.isExpensesOnlyMode"), "\(path)")
        }
    }

    @Test("La hoja de ayuda pasa el modo a su contenido")
    func infoSheetReadsTheMode() throws {
        let code = try source("Yala/App/Views/Panel/InfoSheets/WidgetInfoSheet.swift")
        #expect(code.contains(".content(for: kind, isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode)"))
    }

    @Test("La hoja de Presupuestos usa el texto nuevo y el viejo ya no se lee")
    func budgetHeadline() throws {
        let sheet = try source("Yala/App/Views/Panel/Sheets/FinancialScoreDetailSheet.swift")
        #expect(sheet.contains("hasBudgets ? HallazgosLoteBText.budgetHeadlineNotThisPeriod"))
        #expect(!sheet.contains("budgetHeadlineStartsNextMonth"))
    }

    @Test("Los tres totales llevan su «≈»")
    func approximateMarksAreWired() throws {
        let section = try source("Yala/App/Views/Panel/PanelWidgetSection.swift")
        #expect(section.contains("totalIsApproximate: viewModel.categoriesTotalIsApproximate\n        )"))
        let top = try source("Yala/App/Views/Panel/TopCategoriesWidget.swift")
        #expect(top.contains("isEstimate: totalIsApproximate"))
        let distribution = try source("Yala/App/Views/Statistics/CategoriesTabView.swift")
        #expect(distribution.contains("isEstimate: viewModel.sankeyData.totalExpenseIsApproximate"))
        let trends = try source("Yala/App/Views/Statistics/TrendsTabView.swift")
        #expect(trends.contains("case .income: return trendsViewModel.totalIncomeIsApproximate"))
        #expect(trends.contains("case .expense: return trendsViewModel.totalExpenseIsApproximate"))
    }

    @Test("Distribución y Observaciones montan la misma marca del resumen con IA")
    func staleMarkInBothScreens() throws {
        let distribution = try source("Yala/App/Views/Statistics/CategoriesTabView.swift")
        #expect(distribution.contains("insightsViewModel.aiWrittenWithOlderDataAt"))
        #expect(distribution.contains("AIStaleMarkView(writtenAt: writtenAt, viewModel: insightsViewModel"))
        let insights = try source("Yala/App/Views/Statistics/InsightsTabView.swift")
        #expect(insights.contains("AIStaleMarkView(writtenAt: writtenAt, viewModel: viewModel)"))
        #expect(!insights.contains("func aiStaleMark("))
    }
}

// MARK: - «≈»

@MainActor
@Suite("Lote B 2.3.1 · «≈» en el Flujo del dinero y en el KPI de Tendencias")
struct HallazgosLoteBMarcasTests {

    private let calendar = Calendar.current
    private let stale = MockCurrencyConverter(fixedRate: 3.75, quality: .carriedForward(fromDateKey: "2026-04-09"))

    private func day(_ d: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 4, day: d, hour: 12)) ?? Date()
    }

    private var april: DateInterval {
        let start = calendar.date(from: DateComponents(year: 2026, month: 4, day: 1)) ?? Date()
        let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    private struct Escenario {
        let account: Account
        let txs: [TransactionItem]
    }

    /// 10.000 PEN de ingreso exacto, 1.000 PEN de gasto exacto y un gasto en dólares guardado con una tasa que no era la
    /// del día.
    private func escenario(usdSpent: Double) -> Escenario {
        let account = Account(
            name: "Main", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard", type: "bank"
        )
        let salary = YalaCategory(name: "Salary", colorHex: "#00FF00", isIncome: true)
        let food = YalaCategory(name: "Food", colorHex: "#FF0000", isIncome: false)
        let income = TransactionItem(
            date: day(2), amount: 10_000, currencyCode: "PEN", note: "", category: salary,
            account: account, tags: [], amountInPreferredCurrency: 10_000
        )
        income.preferredCurrencyCode = "PEN"
        let local = TransactionItem(
            date: day(3), amount: -1_000, currencyCode: "PEN", note: "", category: food,
            account: account, tags: [], amountInPreferredCurrency: -1_000
        )
        local.preferredCurrencyCode = "PEN"
        let spent = TransactionItem(
            date: day(4), amount: -usdSpent, currencyCode: "USD", note: "", category: food,
            account: account, tags: [], amountInPreferredCurrency: -usdSpent * 3.75
        )
        spent.preferredCurrencyCode = "PEN"
        spent.isExchangeRateProvisional = true
        return Escenario(account: account, txs: [income, local, spent])
    }

    @Test("El total del Flujo del dinero lleva «≈» cuando la parte dudosa pesa, y no cuando no")
    func sankeyTotal() {
        let grande = SankeyFlowCalculator.compute(
            transactions: escenario(usdSpent: 400).txs, interval: april, currencyCode: "PEN", converter: stale)
        let pequeno = SankeyFlowCalculator.compute(
            transactions: escenario(usdSpent: 10).txs, interval: april, currencyCode: "PEN", converter: stale)
        // 1.500 dudosos sobre 2.500 de gasto; 37,5 sobre 1.037,5 (3,6 %).
        #expect(grande.totalExpenseIsApproximate)
        #expect(!pequeno.totalExpenseIsApproximate)

        // Discrimina el denominador: 150 dudosos son el 13 % de los 1.150 de gasto (marca) y el 1,3 % de los 11.150 de
        // ingreso + gasto (no marcaría). Con el denominador equivocado este caso cae.
        let medio = SankeyFlowCalculator.compute(
            transactions: escenario(usdSpent: 40).txs, interval: april, currencyCode: "PEN", converter: stale)
        #expect(medio.totalExpenseIsApproximate)
    }

    @Test("Un ingreso dudoso no marca el total de gastos del Flujo del dinero")
    func sankeyTotalIgnoresTheIncomeSide() {
        let account = Account(name: "Main", currencyCode: "PEN", colorHex: "#6366F1", iconName: "creditcard", type: "bank")
        let salary = YalaCategory(name: "Salary", colorHex: "#00FF00", isIncome: true)
        let food = YalaCategory(name: "Food", colorHex: "#FF0000", isIncome: false)
        let income = TransactionItem(
            date: day(2), amount: 2_000, currencyCode: "USD", note: "", category: salary,
            account: account, tags: [], amountInPreferredCurrency: 7_500
        )
        income.preferredCurrencyCode = "PEN"
        income.isExchangeRateProvisional = true
        let spent = TransactionItem(
            date: day(3), amount: -500, currencyCode: "PEN", note: "", category: food,
            account: account, tags: [], amountInPreferredCurrency: -500
        )
        spent.preferredCurrencyCode = "PEN"
        let data = SankeyFlowCalculator.compute(
            transactions: [income, spent], interval: april, currencyCode: "PEN", converter: stale)
        #expect(!data.totalExpenseIsApproximate)
    }

    @Test("El KPI de gastos de Tendencias marca su lado y no el de ingresos (los dos caminos)")
    func trendsKPI() {
        let e = escenario(usdSpent: 400)
        let totals = StatisticsViewModel.periodTotals(
            filtered: e.txs, currencyCode: "PEN", adjustment: .none, converter: stale)
        #expect(totals.marks.expenseIsApproximate)
        #expect(!totals.marks.incomeIsApproximate)

        let result = TrendDataProcessor.processTrendData(
            transactions: e.txs, accounts: [e.account], metric: .expense, period: .lastMonth,
            grouping: .day, interval: april, currencyCode: "PEN", converter: stale
        )
        #expect(result.totalExpenseIsApproximate)
        #expect(!result.totalIncomeIsApproximate)

        let pequeno = StatisticsViewModel.periodTotals(
            filtered: escenario(usdSpent: 10).txs, currencyCode: "PEN", adjustment: .none, converter: stale)
        #expect(!pequeno.marks.expenseIsApproximate)

        // Discrimina el denominador, por los dos caminos: 150 dudosos sobre 1.150 de gasto marcan; sobre los 11.150 de
        // los dos lados, no.
        let medio = escenario(usdSpent: 40)
        #expect(StatisticsViewModel.periodTotals(
            filtered: medio.txs, currencyCode: "PEN", adjustment: .none, converter: stale).marks.expenseIsApproximate)
        #expect(TrendDataProcessor.processTrendData(
            transactions: medio.txs, accounts: [medio.account], metric: .expense, period: .lastMonth,
            grouping: .day, interval: april, currencyCode: "PEN", converter: stale
        ).totalExpenseIsApproximate)
    }

    @Test("La marca por lado: un ingreso dudoso marca ingresos y deja los gastos sin marca")
    func sideMarkIsPerSide() {
        var marks = SideApproximateMark()
        marks.add(isIncome: true, value: 7_500, approximateMagnitude: 7_500)
        marks.add(isIncome: false, value: -500, approximateMagnitude: 0)
        #expect(marks.incomeIsApproximate)
        #expect(!marks.expenseIsApproximate)
        #expect(!SideApproximateMark().incomeIsApproximate)
    }
}

// MARK: - Import

@MainActor
@Suite("Lote B 2.3.1 · vista previa del import")
struct HallazgosLoteBImportTests {

    @Test("La fila de saldo inicial de una cuenta no elegida sale entre las que no entran, en su orden")
    func initialBalanceOfANotChosenAccountIsListed() {
        let day = Date(timeIntervalSince1970: 1_790_000_000)
        func row(_ n: Int, _ key: String?, _ amount: Double) -> ImportPreview.Row {
            .init(date: day, amount: amount, currencyCode: "PEN", categoryName: "X", subcategoryName: "Y",
                  rowNumber: n, newAccountKey: key)
        }
        let rows = [row(3, "a", -20), row(4, "b", -30)]
        var preview = ImportPreviewLogic.make(rows: rows, accountNames: ["A", "B"], failures: [], ignoredFutureCount: 0)
        preview.newAccounts = [
            ImportNewAccountSummary(key: "a", name: "A", currencyCode: "PEN", rowCount: 1),
            ImportNewAccountSummary(key: "b", name: "B", currencyCode: "PEN", rowCount: 1),
        ]
        preview.allRows = rows
        preview.allInitialBalances = [
            ImportInitialBalanceSummary(rowNumber: 2, accountName: "A", amount: 100, currencyCode: "PEN", newAccountKey: "a"),
            ImportInitialBalanceSummary(rowNumber: 5, accountName: "B", amount: 50, currencyCode: "PEN", newAccountKey: "b"),
        ]

        let applied = ImportPreviewLogic.applying(chosen: ["b"], to: preview)
        let expected = [2, 3].map { ImportError.newAccountNotChosen(row: $0, name: "A").errorDescription ?? "" }
        #expect(applied.failures == expected)
        #expect(applied.initialBalances.map(\.rowNumber) == [5])

        // Elegidas todas, no sale nada.
        #expect(ImportPreviewLogic.applying(chosen: ["a", "b"], to: preview).failures.isEmpty)
    }
}
