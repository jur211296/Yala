//
//  SoloGastosEstadisticasTests.swift
//  YalaTests
//
//  «Solo gastos» en Estadísticas (lotes B y C de la auditoría «Solo gastos», 2026-12). Fija, en el modo y fuera de él:
//  - R1: el Sankey empieza en «Gastos», sin columna de ingresos, sin «Otros fondos» y sin el sobrante («Diferencia»);
//    fuera del modo, el mismo flujo de siempre. Y la columna de ingresos deja de ocupar sitio.
//  - R2: «Tu mes en pocas palabras» calla la frase de ingresos frente a gastos (y la IA Pro no la recibe).
//  - C1/K6: el hero sin cifra enseña «Gastos del período» y «Sin gastos aún» (en curso) o «Sin gastos en este
//    período» (cerrado); el cuerpo vacío dice lo mismo.
//  - C2: Registros sin gastos no habla de filtros ni ofrece «Limpiar filtros» por el «Gasto» que fija el modo.
//

import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Yala

// MARK: - R1 · Sankey

@MainActor
@Suite("Solo gastos · el Sankey empieza en «Gastos»")
struct SoloGastosSankeyTests {

    /// El «ahora» del test es fijo (regla `ahora-fijo-en-pruebas`).
    private static let day = Date(timeIntervalSince1970: 1_794_700_800) // 2026-11-14 00:00 UTC
    private static let interval = DateInterval(
        start: day.addingTimeInterval(-10 * 86_400), end: day.addingTimeInterval(10 * 86_400)
    )

    private func transaction(_ amount: Double, category: YalaCategory?) -> TransactionItem {
        let tx = TransactionItem(
            date: Self.day,
            amount: amount,
            currencyCode: "USD",
            note: "",
            category: category,
            subcategory: nil,
            tags: [],
            amountInPreferredCurrency: amount
        )
        tx.preferredCurrencyCode = "USD"
        return tx
    }

    /// Un sueldo, un ingreso sin categoría y dos gastos (uno sin categoría): las filas que separan las reglas.
    private func fixture() -> [TransactionItem] {
        let salary = YalaCategory(name: "Salario", colorHex: "#00FF00", isIncome: true)
        let food = YalaCategory(name: "Comida", colorHex: "#FF0000", isIncome: false)
        return [
            transaction(1_000, category: salary),
            transaction(50, category: nil),
            transaction(-300, category: food),
            transaction(-20, category: nil)
        ]
    }

    private func compute(
        expensesOnly: Bool, planned: [PlannedOccurrence] = [], transactions: [TransactionItem]? = nil
    ) -> SankeyData {
        SankeyFlowCalculator.compute(
            transactions: transactions ?? fixture(),
            interval: Self.interval,
            currencyCode: "USD",
            plannedPending: planned,
            expensesOnly: expensesOnly
        )
    }

    @Test("En el modo: sin columna de ingresos, sin «Diferencia» y sin enlaces hacia «Gastos»")
    func expensesOnly_startsAtExpenses() {
        let data = compute(expensesOnly: true)
        #expect(data.nodes(in: .income).isEmpty, "La columna de ingresos no tiene que existir en el modo.")
        #expect(!data.nodes.contains { $0.id == SankeyNodeID.poolAvailable }, "Sin sobrante: no hay ingresos.")
        #expect(!data.nodes.contains { $0.id == SankeyNodeID.incomeDeficit }, "Sin «Otros fondos».")
        #expect(data.totalIncome == 0)
        #expect(data.totalExpense == 320, "El gasto con y sin categoría sigue entero.")
        let pool = data.nodes(in: .pool).map(\.id)
        #expect(pool == [SankeyNodeID.poolExpenses], "El flujo empieza en «Gastos».")
        #expect(!data.links.contains { $0.targetID == SankeyNodeID.poolExpenses },
                "Nada entra en «Gastos»: es la primera columna.")
        #expect(data.hasFlow)
    }

    @Test("En el modo con planificados: «Gastos» y lo planificado, sin «Otros fondos» que los cubra")
    func expensesOnly_keepsPlannedWithoutDeficit() {
        let planned = [PlannedOccurrence(amount: 2_000, kind: .recurring, categoryID: nil)]
        let data = compute(expensesOnly: true, planned: planned)
        #expect(data.nodes(in: .income).isEmpty)
        #expect(data.nodes(in: .pool).contains { $0.id == SankeyNodeID.poolPlanned })
        #expect(!data.nodes.contains { $0.id == SankeyNodeID.incomeDeficit })
    }

    @Test("Fuera del modo: el flujo de siempre, con ingresos y «Diferencia»")
    func normalMode_isUnchanged() {
        // Las mismas filas en las dos llamadas: cada `fixture()` crea categorías con otro id.
        let rows = fixture()
        let data = compute(expensesOnly: false, transactions: rows)
        #expect(data.totalIncome == 1_050)
        #expect(data.totalExpense == 320)
        #expect(!data.nodes(in: .income).isEmpty)
        #expect(data.nodes.contains { $0.id == SankeyNodeID.poolAvailable && $0.amount == 730 })
        #expect(data.links.contains { $0.targetID == SankeyNodeID.poolExpenses })
        #expect(data == SankeyFlowCalculator.compute(
            transactions: rows, interval: Self.interval, currencyCode: "USD"
        ), "El parámetro nuevo no cambia nada por defecto.")
    }

    @Test("Fuera del modo, con más gasto que ingreso, sigue saliendo «Otros fondos»")
    func normalMode_keepsDeficit() {
        let data = SankeyFlowCalculator.compute(
            transactions: fixture(), interval: Self.interval, currencyCode: "USD",
            plannedPending: [PlannedOccurrence(amount: 2_000, kind: .recurring, categoryID: nil)]
        )
        #expect(data.nodes.contains { $0.id == SankeyNodeID.incomeDeficit })
    }
}

@Suite("Solo gastos · columnas del Sankey sin la de ingresos")
struct SoloGastosSankeyColumnsTests {

    @Test("iPhone sin ingresos: «Gastos» y categorías, sin hueco para la columna de ingresos")
    func iPhone_withoutIncome() {
        let columns = SankeyColumnLayoutLogic.columns(containerWidth: 370, hasCategorySelection: false, showsIncome: false)
        #expect(columns.visible == [.pool, .expenseCategory])
        #expect(columns.originX[.pool] == 0, "La primera columna arranca en el borde: no queda el sitio de ingresos.")
        #expect(columns.totalWidth <= 370)
    }

    @Test("iPhone con lo elegido: «Gastos», categorías y subcategorías")
    func iPhone_withSelection() {
        let columns = SankeyColumnLayoutLogic.columns(containerWidth: 370, hasCategorySelection: true, showsIncome: false)
        #expect(columns.visible == [.pool, .expenseCategory, .expenseSubcategory])
    }

    @Test("iPad sin ingresos: las tres columnas que quedan, repartidas en el ancho")
    func iPad_withoutIncome() {
        let columns = SankeyColumnLayoutLogic.columns(containerWidth: 700, hasCategorySelection: false, showsIncome: false)
        #expect(columns.visible == [.pool, .expenseCategory, .expenseSubcategory])
        #expect(!columns.stacksLabels)
        #expect(abs(columns.totalWidth - 700) < 0.5)
    }

    @Test("Con ingresos, las columnas de siempre", arguments: [370.0, 700.0, 0.0])
    func withIncome_isUnchanged(width: Double) {
        let new = SankeyColumnLayoutLogic.columns(containerWidth: width, hasCategorySelection: false, showsIncome: true)
        let old = SankeyColumnLayoutLogic.columns(containerWidth: width, hasCategorySelection: false)
        #expect(new == old)
        #expect(new.visible.first == .income)
    }
}

// MARK: - R2 · «Tu mes en pocas palabras»

@Suite("Solo gastos · «Tu mes en pocas palabras» sin ingresos")
struct SoloGastosTrendBulletsTests {

    private let summary = CashFlowSummary(
        totalIncome: 8_500, totalExpense: 797.5, netFlow: 7_702.5, chartData: [], currencyCode: "PEN",
        incomeAmountsAreApproximate: false, expenseAmountsAreApproximate: false, amountsAreApproximate: false
    )
    private let noIncome = CashFlowSummary(
        totalIncome: 0, totalExpense: 797.5, netFlow: -797.5, chartData: [], currencyCode: "PEN",
        incomeAmountsAreApproximate: false, expenseAmountsAreApproximate: false, amountsAreApproximate: false
    )

    private func bullets(_ summary: CashFlowSummary, expensesOnly: Bool) -> [TrendInsightBullet] {
        TrendInsightLogic.bullets(
            metric: .expense, currentTotal: 797.5, previousTotal: 770, comparisonAvailable: true, history: [],
            historyUnit: .months, cashFlowSummary: summary, weekdaySpending: [], currencyCode: "PEN",
            periodInProgress: true, expensesOnly: expensesOnly
        )
    }

    @Test("En el modo no sale «Tus ingresos cubren el X %»")
    func expensesOnly_dropsCoverage() {
        #expect(!bullets(summary, expensesOnly: true).contains { $0.id == .cashFlow })
    }

    @Test("En el modo tampoco sale «no registraste ningún ingreso»")
    func expensesOnly_dropsNoIncome() {
        #expect(!bullets(noIncome, expensesOnly: true).contains { $0.id == .cashFlow })
    }

    @Test("En el modo siguen las demás frases")
    func expensesOnly_keepsTheRest() {
        #expect(bullets(summary, expensesOnly: true).contains { $0.id == .comparison })
    }

    @Test("Fuera del modo la frase del flujo sigue")
    func normalMode_keepsCashFlow() {
        #expect(bullets(summary, expensesOnly: false).contains { $0.id == .cashFlow })
        #expect(bullets(noIncome, expensesOnly: false).contains { $0.finding == .cashFlowNoIncome })
    }
}

// MARK: - C1 / K6 / C2 · sin gastos

@Suite("Solo gastos · Estadísticas sin gastos")
struct SoloGastosEmptyTests {

    @Test("Hero en el modo sin cifra: «Sin gastos aún» en curso y «Sin gastos en este período» cerrado")
    func hero_inMode() {
        #expect(SoloGastosEstadisticasLogic.heroEmptyText(
            isExpensesOnlyMode: true, caption: .expensePeriod, hasFigure: false, isClosed: false) == .noExpensesYet)
        #expect(SoloGastosEstadisticasLogic.heroEmptyText(
            isExpensesOnlyMode: true, caption: .expensePeriod, hasFigure: false, isClosed: true) == .noExpensesInPeriod)
    }

    @Test("Hero con cifra, fuera del modo o con otro rótulo: como siempre")
    func hero_unchanged() {
        #expect(SoloGastosEstadisticasLogic.heroEmptyText(
            isExpensesOnlyMode: true, caption: .expensePeriod, hasFigure: true, isClosed: false) == nil)
        #expect(SoloGastosEstadisticasLogic.heroEmptyText(
            isExpensesOnlyMode: false, caption: .expensePeriod, hasFigure: false, isClosed: false) == nil)
        #expect(SoloGastosEstadisticasLogic.heroEmptyText(
            isExpensesOnlyMode: true, caption: .moneyToday, hasFigure: false, isClosed: false) == nil)
    }

    @Test("Cuerpo vacío: en el modo, el texto del hero; fuera, el de siempre")
    func page() {
        #expect(SoloGastosEstadisticasLogic.pageEmptyTitle(isExpensesOnlyMode: true, isClosed: false, defaultTitle: "X")
                == SoloGastosEstadisticasText.noExpensesYet)
        #expect(SoloGastosEstadisticasLogic.pageEmptyTitle(isExpensesOnlyMode: true, isClosed: true, defaultTitle: "X")
                == SoloGastosEstadisticasText.noExpensesInPeriod)
        #expect(SoloGastosEstadisticasLogic.pageEmptyTitle(isExpensesOnlyMode: false, isClosed: true, defaultTitle: "X")
                == "X")
    }

    private func records(mode: Bool, active: Bool, user: Int, closed: Bool = false)
        -> SoloGastosEstadisticasLogic.RecordsEmpty {
        SoloGastosEstadisticasLogic.recordsEmpty(
            isExpensesOnlyMode: mode, hasActiveFilters: active, userFilterCount: user, isClosed: closed,
            defaultTitle: "Sin registros", filteredMessage: "Con filtros", emptyMessage: "Vacío"
        )
    }

    @Test("Registros en el modo, con solo el «Gasto» del modo: sin «filtros» ni «Limpiar filtros»")
    func records_inModeWithoutUserFilters() {
        let empty = records(mode: true, active: true, user: 0)
        #expect(empty.title == SoloGastosEstadisticasText.noExpensesYet)
        #expect(empty.message == nil)
        #expect(!empty.offersClearFilters)
        #expect(records(mode: true, active: true, user: 0, closed: true).title
                == SoloGastosEstadisticasText.noExpensesInPeriod)
    }

    @Test("Registros en el modo con un filtro propio: sigue ofreciendo limpiarlo")
    func records_inModeWithUserFilter() {
        #expect(records(mode: true, active: true, user: 1)
                == .init(title: "Sin registros", message: "Con filtros", offersClearFilters: true))
    }

    @Test("Registros fuera del modo: como siempre")
    func records_normalMode() {
        #expect(records(mode: false, active: true, user: 1)
                == .init(title: "Sin registros", message: "Con filtros", offersClearFilters: true))
        #expect(records(mode: false, active: false, user: 0)
                == .init(title: "Sin registros", message: "Vacío", offersClearFilters: false))
    }

    @Test("El «Gasto» que fija el modo no cuenta como filtro propio")
    func forcedNatureIsNotAUserFilter() {
        #expect(FilterControlBarLogic.userFilterCount(
            activeFilterCount: 1, isExpensesOnlyMode: true, natures: [.expense]) == 0)
        #expect(FilterControlBarLogic.userFilterCount(
            activeFilterCount: 1, isExpensesOnlyMode: false, natures: [.expense]) == 1)
    }
}

// MARK: - Textos y cableado

@Suite("Solo gastos · textos y cableado de Estadísticas")
struct SoloGastosEstadisticasWiringTests {

    private static let locales = [
        "es-419", "es", "es-AR", "es-ES", "en", "en-GB", "pt-BR", "pt-PT", "pt",
        "fr", "de", "it", "ja", "nl", "pl", "zh-Hans"
    ]
    private static let keys = ["noExpensesYet", "noExpensesInPeriod"].map { "soloGastosEstadisticas.\($0)" }

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("La tabla trae las dos claves en los 16 idiomas, distintas entre sí", arguments: locales)
    func everyLocaleHasTheKeys(locale: String) throws {
        let url = Self.root.appendingPathComponent("Yala/Resources/\(locale).lproj/SoloGastosEstadisticas.strings")
        let table = try #require(NSDictionary(contentsOf: url) as? [String: String])
        let values = try Self.keys.map { try #require(table[$0], "\(locale) sin \($0)") }
        #expect(values.allSatisfy { !$0.isEmpty })
        #expect(Set(values).count == 2)
    }

    @Test("Español neutro: «Sin gastos aún» y «Sin gastos en este período»")
    func spanishTexts() throws {
        let url = Self.root.appendingPathComponent("Yala/Resources/es-419.lproj/SoloGastosEstadisticas.strings")
        let table = try #require(NSDictionary(contentsOf: url) as? [String: String])
        #expect(table["soloGastosEstadisticas.noExpensesYet"] == "Sin gastos aún")
        #expect(table["soloGastosEstadisticas.noExpensesInPeriod"] == "Sin gastos en este período")
    }

    @Test("Los textos se resuelven en el bundle de la app")
    func textsResolve() {
        #expect(!SoloGastosEstadisticasText.noExpensesYet.hasPrefix("soloGastosEstadisticas."))
        #expect(!SoloGastosEstadisticasText.noExpensesInPeriod.hasPrefix("soloGastosEstadisticas."))
    }

    @Test("El Sankey de Estadísticas recibe el modo, y su firma también (cambiar de modo recalcula)")
    func sankeyIsWired() throws {
        let vm = try source("Yala/App/ViewModels/StatisticsViewModel.swift")
        #expect(vm.contains("expensesOnly: SessionState.shared.isExpensesOnlyMode\n        )\n        if newData != sankeyData"))
        #expect(vm.contains("excluded: excludedEntitiesKey,\n            expensesOnly: SessionState.shared.isExpensesOnlyMode"))
        let chart = try source("Yala/App/Views/Statistics/Sankey/SankeyChartView.swift")
        #expect(chart.contains("showsIncome: showsIncomeColumn"))
        #expect(chart.contains("data.nodes.contains { $0.column == .income }"))
    }

    @Test("Tendencias pasa el modo a las frases y no manda el flujo a la IA")
    func trendsIsWired() throws {
        let trends = try source("Yala/App/Views/Statistics/TrendsTabView.swift")
        #expect(trends.contains("expensesOnly: sessionState.isExpensesOnlyMode\n        )"))
        #expect(trends.contains("cashFlow: sessionState.isExpensesOnlyMode ? nil : cashFlowSummary"))
    }

    @Test("El hero pinta el vacío del modo con su id")
    func heroIsWired() throws {
        let hero = try source("Yala/App/Views/Statistics/StatsHeroView.swift")
        #expect(hero.contains("SoloGastosEstadisticasLogic.heroEmptyText("))
        #expect(hero.contains("if figure != nil || emptyText != nil {"))
        #expect(hero.contains("\"stats_hero_empty\""))
    }

    @Test("Los cuerpos vacíos de Resumen, Tendencias y Distribución usan el texto del modo")
    func pagesAreWired() throws {
        #expect(try source("Yala/App/Views/Statistics/InsightsTabView.swift")
            .contains("title: expensesOnlyAwareEmptyTitle(L10n.Insights.emptyTitle)"))
        #expect(try source("Yala/App/Views/Statistics/TrendsTabView.swift")
            .contains("title: expensesOnlyAwareEmptyTitle(L10n.Empty.noData)"))
        #expect(try source("Yala/App/Views/Statistics/CategoriesTabView.swift")
            .contains("title: expensesOnlyAwareEmptyTitle(L10n.Empty.noData)"))
    }

    @Test("El vacío de Registros cuenta solo los filtros propios")
    func recordsIsWired() throws {
        let records = try source("Yala/App/Views/Statistics/RecordsTabView.swift")
        #expect(records.contains("SoloGastosEstadisticasLogic.recordsEmpty("))
        #expect(records.contains(
            "userFilterCount: viewModel.userFilterCount(isExpensesOnlyMode: sessionState.isExpensesOnlyMode)"))
        #expect(records.contains("actionTitle: empty.offersClearFilters ? L10n.Filters.clearFilters : nil"))
    }
}
