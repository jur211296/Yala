//
//  CategoriaConMasDevolucionesTests.swift
//  YalaTests / DineroDevoluciones
//
//  Una categoría en la que te devolvieron más de lo que gastaste sale con su signo y no es parte del gasto (0 %); los
//  porcentajes del resto se miden sobre lo que sí suma. Es lo que hace Yala web (`repartir` en `estadisticas.ts`). Hasta
//  el 23-dic-2026 la app la enseñaba sin signo y los porcentajes pasaban de 100.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Categoría con más devoluciones que gastos", .serialized)
struct CategoriaConMasDevolucionesTests {

    private let comida = Yala.Category(name: "Comida", colorHex: "#111111", isIncome: false)
    private let viajes = Yala.Category(name: "Viajes", colorHex: "#222222", isIncome: false)
    private let sueldo = Yala.Category(name: "Sueldo", colorHex: "#333333", isIncome: true)

    private var intervalo: DateInterval {
        DateInterval(start: Date().addingTimeInterval(-86_400 * 30), end: Date().addingTimeInterval(60))
    }

    private func tx(_ importe: Double, _ categoria: Yala.Category?, _ sub: Subcategory? = nil) -> TransactionItem {
        let item = TransactionItem(
            date: Date().addingTimeInterval(-3_600), amount: importe, currencyCode: "USD", category: categoria,
            subcategory: sub, amountInPreferredCurrency: importe, preferredCurrencyCode: "USD")
        return item
    }

    private func categorias(_ txs: [TransactionItem], _ lados: Set<TransactionNature>? = nil) -> [CategorySpendingSummary] {
        TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: txs, interval: intervalo, currencyCode: "USD", transactionNatures: lados,
            converter: MockCurrencyConverter())
    }

    /// 100 en Comida, y en Viajes 200 gastados con 260 devueltos.
    private var movimientos: [TransactionItem] { [tx(-100, comida), tx(-200, viajes), tx(260, viajes)] }

    @Test("Viajes sale en −60, la última, y la suma es el gasto del período: 40")
    func conSigno() throws {
        let filas = categorias(movimientos)
        #expect(filas.map(\.name) == ["Comida", "Viajes"])
        #expect(filas.map(\.amount) == [100, -60])
        #expect(filas.reduce(0) { $0 + $1.amount } == 40)
        let flujo = CashFlowCalculator.calculateCashFlow(
            transactions: movimientos, interval: intervalo, grouping: .day, currencyCode: "USD",
            converter: MockCurrencyConverter())
        #expect(flujo.totalExpense == 40)
    }

    @Test("Comida es el 100 % y Viajes el 0 %: ninguno pasa de 100 (antes, 250 % y 150 %)")
    func porcentajes() {
        #expect(categorias(movimientos).map(\.percentage) == [100, 0])
    }

    @Test("Si solo hay devoluciones, la cifra va en negativo y no hay porcentajes")
    func soloDevoluciones() {
        let filas = categorias([tx(260, viajes)])
        #expect(filas.map(\.amount) == [-260])
        #expect(filas.map(\.percentage) == [0])
        #expect(DistributionCountLogic.categoryCount(filas) == 1, "sigue siendo una categoría con movimientos")
    }

    @Test("En ingresos, un descuento mayor que lo cobrado también va en negativo; con los dos lados, los porcentajes suman 100")
    func ingresosYLosDosLados() {
        #expect(categorias([tx(100, sueldo), tx(-130, sueldo)], [.income]).map(\.amount) == [-30])
        let ambos = categorias([tx(-100, comida), tx(300, sueldo)], [.income, .expense])
        #expect(ambos.map(\.amount) == [300, 100])
        #expect(ambos.map(\.percentage) == [75, 25])
    }

    @Test("Las subcategorías siguen la misma regla, sobre el total y sobre su categoría")
    func subcategorias() {
        let cenas = Subcategory(name: "Cenas", category: comida)
        let mercado = Subcategory(name: "Mercado", category: comida)
        let filas = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: [tx(-150, comida, cenas), tx(50, comida, mercado), tx(-50, viajes)], interval: intervalo,
            currencyCode: "USD", converter: MockCurrencyConverter())
        // Cenas, Mercado (50 devueltos) y Viajes sin subcategoría.
        #expect(filas.map(\.amount) == [150, -50, 50])
        #expect(filas.map(\.percentageOfTotal) == [75, 0, 25])
        #expect(filas.map(\.percentageOfCategory) == [100, 0, 100])
    }

    @Test("Con una categoría elegida, el porcentaje del total sigue mirando todo el gasto")
    func subcategoriasDeUnaCategoria() throws {
        let context = try makeTestContext()
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let viajes = makeTestCategory(context: context, name: "Viajes", isIncome: false)
        let cenas = makeTestSubcategory(context: context, name: "Cenas", category: comida)
        try context.save()
        let filas = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: [tx(-150, comida, cenas), tx(-50, viajes)], interval: intervalo, currencyCode: "USD",
            categoryFilter: comida.persistentModelID, converter: MockCurrencyConverter())
        #expect(filas.map(\.amount) == [150])
        #expect(filas.map(\.percentageOfTotal) == [75])
    }

    /// 1.000 en Comida, 40 de ellos con una tasa dudosa, y Viajes a favor por 900: la tarta pinta 100 y lo dudoso es el
    /// 40 %. Medido contra la suma de magnitudes (1.900) sería el 2 % y no marcaría.
    @Test("La marca «≈» del total se mide contra lo que se pinta, también con una categoría a favor", arguments: [
        PieTotalApproximateMark.Slices.categories, .subcategories
    ])
    func marcaDelTotal(trozos: PieTotalApproximateMark.Slices) {
        let dudoso = tx(-40, comida)
        dudoso.isExchangeRateProvisional = true
        let txs = [tx(-960, comida), dudoso, tx(-100, viajes), tx(1_000, viajes)]
        #expect(categorias(txs).reduce(0) { $0 + $1.amount } == 100)
        #expect(PieTotalApproximateMark.marks(
            transactions: txs, interval: intervalo, currencyCode: "USD", natures: nil, slices: trozos,
            adjustment: .none, converter: MockCurrencyConverter()))
        // Sin la devolución, los mismos 40 sobre 1.100 no llegan a marcar.
        #expect(!PieTotalApproximateMark.marks(
            transactions: Array(txs.dropLast()), interval: intervalo, currencyCode: "USD", natures: nil, slices: trozos,
            adjustment: .none, converter: MockCurrencyConverter()))
    }

    @Test("La mayor categoría que se nombra es una en la que se gastó, aunque otra a favor sea más grande")
    func laMayorCategoria() {
        let filas = categorias([tx(-100, comida), tx(300, viajes)])
        #expect(filas.first?.name == "Viajes", "la lista va por tamaño, como en la web")
        #expect(filas.first { !$0.isUncategorized && $0.amount > 0 }?.name == "Comida")
    }
}
