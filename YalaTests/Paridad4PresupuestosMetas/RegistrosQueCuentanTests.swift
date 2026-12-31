//
//  RegistrosQueCuentanTests.swift
//  YalaTests
//
//  PRE-20 (YAL-889): los registros que enseña un presupuesto son los que forman lo gastado, y se filtran por la categoría o la
//  subcategoría de «Por categoría».
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Paridad 4 · Registros que cuentan", .serialized)
struct RegistrosQueCuentanTests {

    private struct AlDoble: CurrencyConverting {
        var quality: RateQuality = .exact
        func factor(_ from: String, _ to: String) -> Decimal { from == to ? 1 : 2 }
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount * factor(from, to) }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount * factor(from, to) }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount * factor(from, to), quality) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount * factor(from, to), quality) }
    }

    private static func dia(_ mes: Int, _ dia: Int, hora: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: hora)) ?? .distantPast
    }

    private static let diciembre = DateInterval(
        start: dia(12, 1, hora: 0), end: dia(12, 31, hora: 0).addingTimeInterval(86_399))

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let comida = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
        let ropa = Yala.Category(name: "Ropa", colorHex: "#0000FF", isIncome: false)
        let mercado: Subcategory
        let delivery: Subcategory
        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "checking")
        let otra = Account(name: "Otra", currencyCode: "PEN", colorHex: "#222222", iconName: "banknote", type: "checking")
        let presupuesto: Budget
        var filas: [TransactionItem] = []

        init() throws {
            context = try makeTestContext()
            mercado = Subcategory(name: "Mercado", category: comida)
            delivery = Subcategory(name: "Delivery", category: comida)
            presupuesto = Budget(currencyCode: "PEN", limitAmount: 500, name: "BCP",
                                 accountIDs: CSVMirrorCodec.encode([bcp.shortcutID]))
            [comida, ropa].forEach(context.insert)
            [mercado, delivery].forEach(context.insert)
            [bcp, otra].forEach(context.insert)
            context.insert(presupuesto)
        }

        func tx(_ monto: Double, _ fecha: Date, nota: String? = nil, sub: Subcategory? = nil,
                categoria: Yala.Category? = nil, cuenta: Account? = nil, divisa: String = "PEN") {
            let item = TransactionItem(
                date: fecha, amount: monto, currencyCode: divisa, note: nota, category: categoria ?? sub?.category,
                subcategory: sub, account: cuenta ?? bcp, amountInPreferredCurrency: monto)
            item.createdAt = fecha
            context.insert(item)
            filas.append(item)
        }

        func registros(calidad: RateQuality = .exact) -> [RegistroQueCuenta] {
            RegistrosQueCuentan.calcular(
                budget: presupuesto, transactions: filas, interval: RegistrosQueCuentanTests.diciembre,
                converter: AlDoble(quality: calidad))
        }

        func gastado() -> Double {
            BudgetsViewModel.calculateSpending(
                budget: presupuesto, transactions: filas, interval: RegistrosQueCuentanTests.diciembre,
                converter: AlDoble())
        }
    }

    private func lleno() throws -> Escenario {
        let e = try Escenario()
        e.tx(-100, Self.dia(12, 3), nota: "Wong", sub: e.mercado)
        e.tx(-40, Self.dia(12, 20), sub: e.delivery)
        e.tx(-30, Self.dia(12, 10), nota: "  ", categoria: e.ropa)
        e.tx(-10, Self.dia(12, 5))
        e.tx(-15, Self.dia(12, 31, hora: 23), nota: "Amazon", sub: e.mercado, divisa: "USD")
        // Fuera: otra cuenta, otro mes (el 1 de enero a las 00:00) y un ingreso.
        e.tx(-999, Self.dia(12, 8), sub: e.mercado, cuenta: e.otra)
        e.tx(-999, Self.dia(12, 31, hora: 0).addingTimeInterval(86_400), sub: e.mercado)
        e.tx(500, Self.dia(12, 8), nota: "Sueldo")
        return e
    }

    @Test func sumanLoGastado_yVanDelMasRecienteAlMasAntiguo() throws {
        let e = try lleno()
        let registros = e.registros()
        #expect(registros.map(\.importe) == [30, 40, 30, 10, 100])
        #expect(registros.reduce(0) { $0 + $1.importe } == e.gastado())
        #expect(registros.map(\.fecha) == registros.map(\.fecha).sorted(by: >))
    }

    @Test func elTituloEsLaDescripcion_ySinElla_laSubcategoria() throws {
        let registros = try lleno().registros()
        #expect(registros.map(\.titulo) == [
            "Amazon", "Delivery", L10n.Subcategory.noSubcategory, L10n.Subcategory.noSubcategory, "Wong",
        ])
        #expect(registros.map(\.subcategoria) == ["Mercado", nil, nil, nil, "Mercado"], "No se repite en las dos líneas")
        #expect(registros.allSatisfy { $0.cuenta == "BCP" })
    }

    @Test func enOtraDivisa_enseniaTambienElImporteDelRegistro() throws {
        let registros = try lleno().registros()
        #expect(registros.first?.original == .init(importe: -15, divisa: "USD"))
        #expect(registros.dropFirst().allSatisfy { $0.original == nil })
    }

    @Test func conTasaDudosa_soloLaDeOtraDivisaSaleAproximada() throws {
        let e = try lleno()
        #expect(e.registros(calidad: .staticFallback).map(\.esAproximado) == [true, false, false, false, false])
        #expect(e.registros().allSatisfy { !$0.esAproximado })
    }

    /// Cada fila de «Por categoría» y sus registros suman lo mismo: los dos usan los mismos nombres.
    @Test func filtrarPorCadaFila_sumaLoQueDiceSuFila() throws {
        let e = try lleno()
        let registros = e.registros()
        let desglose = BudgetsViewModel.combinedBreakdown(
            budget: e.presupuesto, transactions: e.filas, interval: Self.diciembre, converter: AlDoble())
        #expect(desglose.parentCategories.count == 3)
        for fila in desglose.parentCategories {
            let suyos = RegistrosQueCuentan.filtrar(registros, categoria: fila.name, subcategoria: nil)
            #expect(suyos.reduce(0) { $0 + $1.importe } == fila.amount, "\(fila.name)")
        }
        for fila in desglose.subcategories {
            let suyos = RegistrosQueCuentan.filtrar(registros, categoria: fila.parentCategoryName, subcategoria: fila.name)
            #expect(suyos.reduce(0) { $0 + $1.importe } == fila.amount, "\(fila.parentCategoryName) › \(fila.name)")
        }
        #expect(RegistrosQueCuentan.filtrar(registros, categoria: nil, subcategoria: nil) == registros)
    }

    @Test func aLaVistaSeis_conFiltroOTodos_hastaElTope() throws {
        let e = try Escenario()
        for i in 0..<210 { e.tx(-1, Self.dia(12, 2).addingTimeInterval(Double(i) * 60), sub: e.mercado) }
        let registros = e.registros()
        #expect(registros.count == 210)
        #expect(RegistrosQueCuentan.visibles(registros, hayFiltro: false, todos: false).count == 6)
        #expect(RegistrosQueCuentan.visibles(registros, hayFiltro: false, todos: true).count == 200)
        #expect(RegistrosQueCuentan.visibles(registros, hayFiltro: true, todos: false).count == 200)
        #expect(RegistrosQueCuentan.visibles(registros, hayFiltro: false, todos: false).first == registros.first)
    }
}
