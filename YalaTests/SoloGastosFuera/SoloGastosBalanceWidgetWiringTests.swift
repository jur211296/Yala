//
//  SoloGastosBalanceWidgetWiringTests.swift
//  YalaTests
//
//  Lote D de «Solo gastos» (R5, auditoría 2.4). Con el modo, el widget «Saldo» enseña «Gastado»: lo gastado en el
//  período, su acumulado y el promedio diario, sin saldo ni su variación. Sin el modo, el widget sale como siempre.
//
//  Source-scan: `YalaTests` no compila `YalaWidgets` (`testing.md`, la última regla), así que se fija el cableado
//  entero —orden incluido— y no dos literales sueltos. Las capturas del banco `qa/widget-render/` son la otra mitad.
//

import Foundation
import Testing

@Suite("Solo gastos · widget Saldo enseña lo gastado (source-scan)")
struct SoloGastosBalanceWidgetWiringTests {

    private static func source() throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("YalaWidgets/Widgets/BalanceWidget.swift")
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// El código de un tramo, sin comentarios ni sangría, en una línea: así se compara el cuerpo y no su formato.
    private static func codeOnly(_ text: Substring) -> String {
        text.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("//") && !$0.hasPrefix("///") }
            .joined(separator: " ")
    }

    private static func body(_ source: String, from start: String, to end: String) throws -> String {
        let lower = try #require(source.range(of: start), "no está «\(start)»")
        let upper = try #require(source.range(of: end, range: lower.upperBound..<source.endIndex), "no está «\(end)»")
        return codeOnly(source[lower.upperBound..<upper.lowerBound])
    }

    /// Lo primero que hace el proveedor con el modo es irse a lo gastado; el resto del cuerpo, el saldo de siempre.
    @Test func provider_branchesFirstAndKeepsTheBalancePathForNormalMode() throws {
        let createEntry = try Self.body(
            Self.source(), from: "private func createEntry(for configuration: BalanceWidgetIntent) -> BalanceEntry {",
            to: "private func spentEntry(")
        let guardLine = "if WidgetDataService.isExpensesOnlyMode { return spentEntry(for: configuration) }"
        #expect(createEntry.hasPrefix(guardLine), "el modo no es lo primero que mira el proveedor")
        let rest = createEntry.dropFirst(guardLine.count)
        #expect(rest.contains("let balance = WidgetDataService.getBalance(for: period)"),
                "sin el modo el widget dejó de leer el saldo")
        #expect(!rest.contains("isExpensesOnly"), "la entrada del modo normal no puede marcarse como «Solo gastos»")
    }

    /// La entrada de «Solo gastos»: la cifra es el gasto, sin variación del saldo, marcada y con su promedio diario.
    @Test func spentEntry_carriesTheSpendingAndNoBalanceChange() throws {
        let spent = try Self.body(
            Self.source(), from: "private func spentEntry(for configuration: BalanceWidgetIntent) -> BalanceEntry {",
            to: "static func change(for period:")
        #expect(spent.contains("let totalExpense = summary?.totalExpense ?? 0"))
        #expect(spent.contains("balance: totalExpense,"))
        #expect(spent.contains("change: nil,"))
        #expect(spent.contains("isExpensesOnly: true,"))
        #expect(spent.contains("balanceIsApproximate: summary?.expenseIsApproximate ?? false,"))
        #expect(spent.contains("(date: $0.date, value: $0.expense)"), "la curva no acumula lo gastado")
        #expect(!spent.contains("getBalance("), "con el modo no se lee el saldo")
        #expect(!spent.contains(".income"), "con el modo no entra el ingreso")
    }

    /// El «Gastado» del widget Saldo copia el cálculo del widget Gastos (`ExpenseWidgetProvider.createEntry`): con el modo,
    /// los dos widgets dicen «Gastado» y tienen que dar la misma cifra, la misma curva y el mismo promedio. Cada paso tiene
    /// que estar en los dos cuerpos y en el mismo orden; si cambias uno, cambia el otro.
    @Test func spentEntry_matchesTheExpenseWidgetStepByStep() throws {
        let fullEnd = "fullPeriodEnd(for: period, interval: interval, asOf: asOf, calendar: calendar)"
        func normalized(_ text: String) -> String {
            text.replacingOccurrences(of: "Self.\(fullEnd)", with: "periodEnd")
                .replacingOccurrences(of: "ExpenseWidgetProvider.\(fullEnd)", with: "periodEnd")
                .replacingOccurrences(of: "( ", with: "(")
                .replacingOccurrences(of: " )", with: ")")
        }
        let spent = normalized(try Self.body(
            Self.source(), from: "private func spentEntry(for configuration: BalanceWidgetIntent) -> BalanceEntry {",
            to: "static func change(for period:"))
        let expenseURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("YalaWidgets/Widgets/ExpenseWidget.swift")
        let expense = normalized(try Self.body(
            String(contentsOf: expenseURL, encoding: .utf8),
            from: "private func createEntry(for configuration: ExpenseWidgetIntent) -> ExpenseEntry {",
            to: "static func fullPeriodEnd("))

        // La foto manda: período, hora y calendario salen del mismo sitio en los dos (`widgets.md`, «la hora de la FOTO»).
        let steps = [
            "let period = configuration.period.toWidgetPeriod",
            "let lastUpdated = WidgetDataService.getLastUpdated()",
            "let asOf = lastUpdated ?? now",
            "let calendar = WidgetDataService.widgetConfiguredCalendar()",
            "let summary = WidgetDataService.calculateSummary(for: period)",
            "let totalExpense = summary?.totalExpense ?? 0",
            "let interval = period.dateInterval(now: asOf)",
            "let daily = (summary?.cashFlowPoints ?? []).map { (date: $0.date, value: $0.expense) }",
            #"let start = period == .allTime ? (daily.map(\.date).min().map { calendar.startOfDay(for: $0) } ?? interval.start) : interval.start"#,
            "let periodDays = WidgetInsightsLogic.daysElapsed(from: start, to: periodEnd, calendar: calendar)",
            "let elapsedDays = min(WidgetInsightsLogic.daysElapsed(from: start, to: min(interval.end, asOf), calendar: calendar), periodDays)",
            "let cumulative = WidgetInsightsLogic.cumulativeByDay(daily, start: start, days: elapsedDays, calendar: calendar)",
            "let trend = cumulative.enumerated().compactMap { index, value -> WidgetTrendPoint? in guard let day = calendar.date(byAdding: .day, value: index, to: calendar.startOfDay(for: start)) else { return nil } return WidgetTrendPoint(date: day, balance: value) }",
            "if configuration.showProjected, !cumulative.isEmpty, let flow = WidgetDataService.getProjectedFlow() {",
            "anchor: cumulative.last ?? 0, deltas: flow.days.map { (date: $0.date, value: $0.expense) }, asOf: asOf, end: periodEnd, calendar: calendar)",
            "dailyAverage: WidgetInsightsLogic.dailyAverage(total: totalExpense, start: start, end: interval.end, now: asOf, calendar: calendar)",
        ]
        for (name, body) in [("widget Saldo (Solo gastos)", spent), ("widget Gastos", expense)] {
            var cursor = body.startIndex
            for step in steps {
                guard let found = body.range(of: step, range: cursor..<body.endIndex) else {
                    Issue.record("\(name): falta, o va fuera de orden, «\(step)»")
                    continue
                }
                cursor = found.upperBound
            }
            #expect(body.contains("WidgetDataService.getPreferredCurrency()"), "\(name): la divisa no es la preferida")
        }
    }

    /// Título, icono y línea de abajo: con el modo, «Gastado» y el promedio; sin él, «Saldo» y la variación.
    @Test func view_switchesTitleAndLineOnlyWithTheMode() throws {
        let source = try Self.source()
        let title = try Self.body(source, from: "var title: String {", to: "var periodName: String")
        #expect(title.contains(
            #"isExpensesOnly ? String(localized: "widget.ui.spent", bundle: .main) : String(localized: "widget.ui.balance", bundle: .main)"#))
        #expect(title.contains(#"var systemImage: String { isExpensesOnly ? "arrow.down.right" : "wallet.bifold.fill" }"#))

        let line = try Self.body(source, from: "private struct BalanceChangeLine: View {", to: "private extension BalanceChangeLine")
        let modeBranch = try #require(line.range(of: "if entry.isExpensesOnly {"))
        let changeBranch = try #require(line.range(of: "} else if let change = entry.change {"))
        #expect(modeBranch.lowerBound < changeBranch.lowerBound, "la variación se pinta antes de mirar el modo")
        #expect(line.contains(#"String(localized: "widget.expense.perDay", bundle: .main), dailyAverageText"#))
        #expect(line.contains("if showsPeriod && !entry.isExpensesOnly {"))
    }

    /// La galería tampoco habla de saldo con el modo, y sin él dice lo de siempre.
    @Test func gallery_followsTheMode() throws {
        let gallery = try Self.body(Self.source(), from: "struct BalanceWidget: Widget {", to: ".supportedFamilies(")
        #expect(gallery.contains(
            #".configurationDisplayName(WidgetDataService.isExpensesOnlyMode ? "widget.ui.spent" : "widget.gallery.balance")"#))
        #expect(gallery.contains(
            #"? "widget.gallery.balance.desc.expensesOnly" : "widget.gallery.balance.desc")"#))
    }
}
