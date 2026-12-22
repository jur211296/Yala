//
//  WidgetGastosConNetoTests.swift
//  YalaTests
//
//  Gastos mediano dice lo que entró y el neto, y «Entradas y salidas» deja de ofrecerse en la pantalla de inicio (card
//  YAL-692). La cuenta se compara con la de la app (`CashFlowCalculator`); lo que vive en la extensión, que `YalaTests` no
//  compila, se fija leyendo su fuente.
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct WidgetGastosConNetoTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let expense = "YalaWidgets/Widgets/ExpenseWidget.swift"
    private static let cashFlow = "YalaWidgets/Widgets/CashFlowWidget.swift"

    /// La fuente sin comentarios: una regla cumplida solo en un comentario no cuenta.
    private static func code(_ path: String) throws -> String {
        try String(contentsOf: root.appending(path: path), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El cuerpo de una declaración de primer nivel, hasta su llave de cierre.
    private static func body(of declaration: String, in path: String) throws -> String {
        let source = try code(path)
        let start = try #require(source.range(of: "struct \(declaration) {"), "no encuentro \(declaration)")
        let rest = source[start.upperBound...]
        let end = try #require(rest.range(of: "\n}"))
        return String(rest[..<end.lowerBound])
    }

    // MARK: - El neto cuadra con la app

    /// Con las filas que separan reglas: una devolución en una categoría de gasto y movimientos sin categoría de cada
    /// signo. El día siguiente al cierre queda fuera en los dos.
    @Test(arguments: [DetailPeriod.thisMonth, .lastMonth, .thisYear])
    func loQueEntroYElNeto_sonLosDeLaApp(period: DetailPeriod) {
        let interval = period.dateInterval(now: .now)
        let account = Account(name: "Principal", currencyCode: "PEN", colorHex: "#000", iconName: "x", type: "bank")
        let salary = Yala.Category(name: "Sueldo", colorHex: "#00C2CB", isIncome: true)
        let food = Yala.Category(name: "Comida", colorHex: "#FF0080", isIncome: false)
        let day = interval.start.addingTimeInterval(3_600)
        let rows: [(Double, Yala.Category?, Date)] = [
            (1_000, salary, day), (-1_700, food, day), (50, food, day), (-40, nil, day), (10, nil, day),
            (999, salary, interval.end.addingTimeInterval(86_400)),
        ]
        let transactions = rows.map { amount, category, date in
            TransactionItem(
                date: date, amount: amount, currencyCode: "PEN", category: category, account: account,
                amountInPreferredCurrency: amount, preferredCurrencyCode: "PEN")
        }

        let widget = WidgetDataCache.buildPeriodSummary(
            transactions: transactions, periodStart: interval.start, periodEnd: interval.end, currencyCode: "PEN",
            converter: MockCurrencyConverter())
        // La app filtra las filas del período antes de llamar (Panel, Tendencias).
        let app = CashFlowCalculator.calculateCashFlow(
            transactions: transactions.filter { interval.contains($0.date) }, interval: interval, grouping: .day, currencyCode: "PEN",
            converter: MockCurrencyConverter())

        #expect(widget.totalIncome == 1_010)
        #expect(widget.netCashFlow == -680)
        #expect(widget.totalIncome == app.totalIncome)
        #expect(widget.totalExpense == app.totalExpense)
        #expect(widget.netCashFlow == app.netFlow)
        #expect(widget.netCashFlow == widget.totalIncome - widget.totalExpense, "las tres cifras del widget cuadran")
    }

    /// La marca «≈» del neto se mide contra el neto que se ve: 49 dudosos no pesan sobre un ingreso de 1,000, pero sí sobre
    /// un neto de 1. Medida contra lo facturado, el neto saldría como exacto.
    @Test func elNetoLlevaSuPropiaMarcaDeAproximado() {
        let interval = DetailPeriod.lastMonth.dateInterval(now: .now)
        let account = Account(name: "Principal", currencyCode: "PEN", colorHex: "#000", iconName: "x", type: "bank")
        let salary = Yala.Category(name: "Sueldo", colorHex: "#00C2CB", isIncome: true)
        let food = Yala.Category(name: "Comida", colorHex: "#FF0080", isIncome: false)
        let rows: [(Double, Yala.Category, Bool)] = [(951, salary, false), (49, salary, true), (-999, food, false)]
        let transactions = rows.map { amount, category, provisional in
            TransactionItem(
                date: interval.start.addingTimeInterval(3_600), amount: amount, currencyCode: "PEN", category: category,
                account: account, amountInPreferredCurrency: amount, preferredCurrencyCode: "PEN",
                isExchangeRateProvisional: provisional)
        }

        let widget = WidgetDataCache.buildPeriodSummary(
            transactions: transactions, periodStart: interval.start, periodEnd: interval.end, currencyCode: "PEN",
            converter: MockCurrencyConverter())

        #expect(widget.netCashFlow == 1)
        #expect(widget.incomeIsApproximate == false)
        #expect(widget.expenseIsApproximate == false)
        #expect(widget.netCashFlowIsApproximate == true)
    }

    // MARK: - Lo que pinta Gastos

    @Test func gastosLeeLasCifrasDeLaFoto_yEnSoloGastosNoSalen() throws {
        let provider = try Self.body(of: "ExpenseWidgetProvider: AppIntentTimelineProvider", in: Self.expense)
        #expect(provider.contains("flow: WidgetDataService.isExpensesOnlyMode ? nil : ExpenseFlow("))
        #expect(provider.contains("income: summary?.totalIncome ?? 0,"))
        #expect(provider.contains("net: summary?.netCashFlow ?? 0,"))
        #expect(provider.contains("incomeIsApproximate: summary?.incomeIsApproximate ?? false,"))
        #expect(provider.contains("netIsApproximate: summary?.netCashFlowIsApproximate ?? false)"))
    }

    @Test func laLineaSaleSoloEnElMediano() throws {
        #expect(try Self.body(of: "MediumExpenseView: View", in: Self.expense)
            .contains("if let flow = entry.flow {\n                ExpenseFlowRow(entry: entry, flow: flow)"))
        #expect(!(try Self.body(of: "SmallExpenseView: View", in: Self.expense)).contains("ExpenseFlowRow"))
    }

    /// El ojo de «Ocultar montos» va en `WidgetAmountText` (card YAL-688): un monto escrito de otra forma quedaría a la vista.
    @Test func losDosMontosPasanPorWidgetAmountText() throws {
        let row = try Self.body(of: "ExpenseFlowRow: View", in: Self.expense)
        #expect(row.contains("WidgetAmountText("))
        #expect(row.contains("value: flow.income") && row.contains("value: flow.net"))
        #expect(row.contains("isEstimate: flow.incomeIsApproximate") && row.contains("isEstimate: flow.netIsApproximate"))
        for loose in ["amountText(", "WidgetAmountSplitter", ".formatted(", "String(format:"] {
            #expect(!row.contains(loose), "\(loose) escribe un monto sin mirar el ojo")
        }
    }

    // MARK: - La galería

    /// Sin tamaños o fuera del bundle, el que ya está puesto se congela con una cifra vieja.
    @Test func entradasYSalidasSeOcultaSoloEnInicio_ySigueVivo() throws {
        let widget = try Self.body(of: "CashFlowWidget: Widget", in: Self.cashFlow)
        #expect(widget.contains(#"let kind: String = "CashFlowWidget""#), "otro kind borra los que ya están puestos")
        #expect(widget.contains(
            "families = WidgetFamilies.addingExtraLargePortrait([.systemSmall, .systemMedium, .systemLarge])"))
        #expect(widget.contains(".supportedFamilies(Self.families)"))
        #expect(widget.contains(".disfavoredLocations([.homeScreen], for: Self.families)"), "todos sus tamaños de inicio")
        #expect(widget.contains("provider: CashFlowWidgetProvider()"))
        #expect(try Self.code("YalaWidgets/YalaWidgetsBundle.swift").contains("        CashFlowWidget()"))
    }

    /// Opción A de Jürgen: la pantalla bloqueada queda con sus cuatro widgets de siempre, y Saldo y Gastos no ganan tamaños ahí.
    @Test func laPantallaBloqueadaNoCambia() throws {
        let bundle = try Self.code("YalaWidgets/YalaWidgetsBundle.swift")
        for name in ["AccessoryBalanceWidget", "AccessoryExpenseWidget", "AccessoryBudgetWidget", "AccessoryNextPaymentWidget"] {
            #expect(bundle.contains("        \(name)()"))
        }
        #expect(!(try Self.code("YalaWidgets/Widgets/AccessoryWidgets.swift")).contains("disfavoredLocations"))
        for (name, path) in [("ExpenseWidget", Self.expense), ("BalanceWidget", "YalaWidgets/Widgets/BalanceWidget.swift")] {
            let widget = try Self.body(of: "\(name): Widget", in: path)
            #expect(widget.contains(".supportedFamilies([.systemSmall, .systemMedium])"))
            #expect(!widget.contains("disfavoredLocations"))
        }
    }

    // MARK: - Los textos

    /// «Entró» y «Neto» dicen lo mismo que en la app, en los 16 idiomas.
    @Test func losDosRotulosSonLosDeLaApp() throws {
        let resources = Self.root.appending(path: "YalaWidgets/Resources")
        let languages = try FileManager.default.contentsOfDirectory(atPath: resources.path())
            .filter { $0.hasSuffix(".lproj") }
        #expect(languages.count == 16)
        for language in languages {
            let widget = try #require(NSDictionary(contentsOf: resources.appending(path: "\(language)/Localizable.strings")))
            let app = try #require(NSDictionary(
                contentsOf: Self.root.appending(path: "Yala/Resources/\(language)/Localizable.strings")))
            for (key, appKey) in [("widget.expense.moneyIn", "accountDetail.moneyIn"), ("widget.ui.net", "cashFlow.net")] {
                let text = try #require(widget[key] as? String, "\(language) no tiene \(key)")
                #expect(!text.isEmpty)
                #expect(text == app[appKey] as? String, "\(language): \(key)")
            }
        }
    }
}
