//
//  WidgetsConSignoTests.swift
//  YalaTests / LoteDinero3
//
//  Una categoría en la que te devolvieron más de lo que gastaste salía sin signo en los widgets de inicio: con 100 en Comida
//  y 60 a favor en Viajes, Viajes 60 y un centro de 160, cuando Estadísticas decía −60 y 40. Aquí, los mismos movimientos en
//  los dos sitios dan las mismas filas, y el centro, «Otros» y los porcentajes cuadran.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Lote de dinero 3 · los widgets dan las cifras de Estadísticas", .serialized)
struct WidgetsConSignoTests {

    private let comida = Yala.Category(name: "Comida", colorHex: "#111111", isIncome: false)
    private let viajes = Yala.Category(name: "Viajes", colorHex: "#222222", isIncome: false)
    private let casa = Yala.Category(name: "Casa", colorHex: "#333333", isIncome: false)

    private var intervalo: DateInterval {
        DateInterval(start: Date().addingTimeInterval(-86_400 * 30), end: Date().addingTimeInterval(60))
    }

    private func tx(_ importe: Double, _ categoria: Yala.Category?, _ sub: Subcategory? = nil) -> TransactionItem {
        TransactionItem(date: Date().addingTimeInterval(-3_600), amount: importe, currencyCode: "USD", category: categoria,
                        subcategory: sub, amountInPreferredCurrency: importe, preferredCurrencyCode: "USD")
    }

    private func foto(_ txs: [TransactionItem]) -> WidgetPeriodSummary {
        WidgetDataCache.buildPeriodSummary(
            transactions: txs, periodStart: intervalo.start, periodEnd: intervalo.end, currencyCode: "USD",
            converter: MockCurrencyConverter())
    }

    @Test("Mismas filas, importes y porcentajes que Estadísticas, y el centro es el gasto del período")
    func mismasFilasQueEstadisticas() {
        let casos: [[TransactionItem]] = [
            [tx(-100, comida), tx(-200, viajes), tx(260, viajes)],
            [tx(-100, comida), tx(260, viajes), tx(-30, casa), tx(-45, nil)],
            [tx(260, viajes)],
            [tx(-70, comida), tx(-30, casa)],
        ]
        for movimientos in casos {
            let estadisticas = TopSpendingCategoriesCalculator.calculateTopSpending(
                transactions: movimientos, interval: intervalo, currencyCode: "USD", converter: MockCurrencyConverter())
            let widget = foto(movimientos)
            #expect(widget.topCategories.map(\.name) == estadisticas.map(\.name))
            #expect(widget.topCategories.map(\.amount) == estadisticas.map(\.amount))
            #expect(widget.topCategories.map(\.percentage) == estadisticas.map(\.percentage))
            #expect(widget.expenseBreakdownTotal == widget.totalExpense)
            #expect(widget.topCategories.reduce(0) { $0 + $1.amount } == widget.totalExpense)
        }
    }

    @Test("Comida 100 y Viajes −60: el centro dice 40, Comida es el 100 % y Viajes el 0 %")
    func elCasoDelTicket() {
        let widget = foto([tx(-100, comida), tx(-200, viajes), tx(260, viajes)])
        #expect(widget.topCategories.map(\.amount) == [100, -60])
        #expect(widget.topCategories.map(\.percentage) == [100, 0])
        #expect(widget.expenseBreakdownTotal == 40)
    }

    @Test("Las subcategorías también, y lo devuelto sin subcategoría queda en «Otros» con su signo")
    func subcategorias() {
        let cenas = Subcategory(name: "Cenas", category: comida)
        let vuelos = Subcategory(name: "Vuelos", category: viajes)
        let widget = foto([tx(-100, comida, cenas), tx(-50, viajes, vuelos), tx(80, viajes, vuelos), tx(20, comida)])
        #expect(widget.topSubcategories.map(\.amount) == [100, -30])
        #expect(widget.topSubcategories.map(\.percentage) == [100, 0])
        #expect(widget.expenseSubcategoryBreakdownTotal == 50)
        let leyenda = WidgetInsightsLogic.pieLegend(
            widget.topSubcategories, maxRows: 5, total: 50, amount: \.amount, percentage: \.percentage)
        #expect(leyenda.others == .init(amount: -20, percentage: 0, count: 0))
    }

    @Test("Con cualquier tope de filas, filas más «Otros» suman el centro y los porcentajes suman 100",
          arguments: [2, 3, 4, 5])
    func otrosCuadra(_ filas: Int) {
        let trozos = WidgetInsightsLogic.netExpenseSlices(
            [("a", 500.0), ("b", -300), ("c", 200), ("d", -120), ("e", 80), ("f", 20)].map { (key: $0.0, expense: $0.1) })
        let importes = trozos.map(\.amount)
        #expect(importes == [500, -300, 200, -120, 80, 20])
        let centro = WidgetInsightsLogic.breakdownTotal(importes), base = WidgetInsightsLogic.breakdownBase(importes)
        #expect(centro == 380)
        let porcentaje = { WidgetInsightsLogic.breakdownPercentage($0, of: base) }
        let leyenda = WidgetInsightsLogic.pieLegend(
            importes, maxRows: filas, total: centro, amount: { $0 }, percentage: porcentaje)
        let suma = leyenda.shown.reduce(0, +) + (leyenda.others?.amount ?? 0)
        #expect(abs(suma - centro) < 1e-9)
        let porcentajes = leyenda.shown.map(porcentaje) + [leyenda.others?.percentage ?? 0]
        #expect(abs(porcentajes.reduce(0, +) - 100) < 1e-9)
        #expect(porcentajes.allSatisfy { (0...100).contains($0) })
    }

    @Test("Lo que no tiene fila puede cancelarse: «Otros» sale con 0 y su parte del 100 %")
    func otrosQueSeCancela() {
        let cenas = Subcategory(name: "Cenas", category: comida)
        let widget = foto([tx(-100, comida, cenas), tx(-50, comida), tx(50, casa)])
        #expect(widget.expenseSubcategoryBreakdownTotal == 100)
        let leyenda = WidgetInsightsLogic.pieLegend(
            widget.topSubcategories, maxRows: 5, total: 100, amount: \.amount, percentage: \.percentage)
        #expect(leyenda.others?.amount == 0)
        let suma = leyenda.shown.reduce(0) { $0 + $1.percentage } + (leyenda.others?.percentage ?? 0)
        #expect(abs(suma - 100) < 1e-9)
    }

    @Test("Si solo hay devoluciones no hay porcentajes, tampoco en «Otros»")
    func soloDevoluciones() {
        let leyenda = WidgetInsightsLogic.pieLegend(
            [-50.0, -30, -20], maxRows: 2, total: -100, amount: { $0 }, percentage: { _ in 0 })
        #expect(leyenda.others == .init(amount: -50, percentage: 0, count: 2))
    }

    @Test("Los porcentajes del widget son los de la app (`BreakdownSide`)")
    func paridadConLaApp() {
        for importes in [[100.0, -60], [30, 20, 10], [-5, -1], []] {
            let base = WidgetInsightsLogic.breakdownBase(importes)
            #expect(base == BreakdownSide.base(importes))
            for importe in importes {
                #expect(WidgetInsightsLogic.breakdownPercentage(importe, of: base)
                    == BreakdownSide.percentage(importe, of: base))
            }
        }
    }

    /// `YalaTests` no compila la extensión: se fija por su código.
    @Test("Los aros miden cada porcentaje: una categoría a favor no tiene arco")
    func losArosMidenElPorcentaje() throws {
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for fichero in ["Views/WidgetCategoryBreakdown.swift", "Widgets/MonthSummaryWidget.swift"] {
            let codigo = try String(contentsOf: raiz.appending(path: "YalaWidgets/\(fichero)"), encoding: .utf8)
            #expect(codigo.contains("WidgetDonutSlice(id: $0.id, value: $0.percentage,"))
            #expect(!codigo.contains("value: $0.amount, color:"))
        }
    }
}
