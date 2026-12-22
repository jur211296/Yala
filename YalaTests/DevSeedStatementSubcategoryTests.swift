//
//  DevSeedStatementSubcategoryTests.swift
//  YalaTests
//
//  La semilla `tarjeta-corte` elegía la categoría de «Sueldo QA» con `subcategoryLookup.values.first`: la primera de
//  ingreso de un diccionario, que cambia de un arranque a otro. Cuando salía una de sistema («Préstamo a grupos»,
//  «Transferencia entre cuentas»), «Crear mi plan» la descartaba, se quedaba sin ingresos y preguntaba «¿Cuánto recibes
//  al mes?» sin ofrecer el botón: así cayó `CreditCardStatementUITests.test_cashFlow_showsTheCardPaymentInItsMonth` en
//  las nocturnas del 13 y del 15-dic-2026 («El plan no se creó»), verde al repetirla.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct DevSeedStatementSubcategoryTests {

    /// Diez catálogos con cada vez más subcategorías de sistema: si la semilla vuelve a sortear, alguno cae.
    @Test("El sueldo y los gastos de la semilla nunca caen en una subcategoría de sistema")
    func sueldoYGastosEnSubcategoriasDeLaPersona() throws {
        for sistema in 1...10 {
            let context = try makeTestContext()
            let ingresos = YalaCategory(name: "Ingresos", colorHex: "#000000", isIncome: true, sortOrder: 9)
            let compras = YalaCategory(name: "Compras", colorHex: "#000000", isIncome: false, sortOrder: 1)
            [ingresos, compras].forEach { context.insert($0) }
            let sueldo = Subcategory(name: L10n.Subcategory.salary, colorHex: "#000000", category: ingresos)
            let mercado = Subcategory(name: L10n.Subcategory.supermarkets, colorHex: "#000000", category: compras)
            // La de verdad: la crea la semilla de categorías y su papel de sistema se deduce del nombre.
            let transferencia = Subcategory(name: L10n.Subcategory.accountTransfer, colorHex: "#000000", category: ingresos)
            #expect(transferencia.isAnySystem)
            var subcategorias = [sueldo, mercado, transferencia]
            for indice in 0..<sistema {
                for categoria in [ingresos, compras] {
                    let sub = Subcategory(name: "Sistema \(categoria.name) \(indice)", colorHex: "#000000", category: categoria)
                    sub.isSystem = true
                    subcategorias.append(sub)
                }
            }
            subcategorias.forEach { context.insert($0) }

            DevSeedAccountLines.createWithStatement(
                subcategoryLookup: DevSeedService.subcategoryLookup(from: subcategorias), in: context)

            let movimientos = try context.fetch(FetchDescriptor<TransactionItem>())
            let ingresosSembrados = movimientos.filter { $0.amount > 0 }
            #expect(ingresosSembrados.count == 4)
            #expect(ingresosSembrados.allSatisfy { $0.subcategory?.name == sueldo.name })
            let gastosSembrados = movimientos.filter { $0.amount < 0 }
            #expect(gastosSembrados.count == 11)
            #expect(gastosSembrados.allSatisfy { $0.subcategory?.name == mercado.name })

            // Lo que ve la prueba de interfaz: con una línea de ingreso, «Crear mi plan» está sin preguntar nada.
            let plan = CashFlowPlanViewModel()
            plan.generateSuggestions(
                transactions: movimientos, scheduledPayments: [], categories: [ingresos, compras], currencyCode: "PEN")
            #expect(!CashFlowSetupLogic.asksForIncome(
                suggestedIncomeLines: plan.suggestedLines.filter(\.isIncome).count,
                suggestedLines: plan.suggestedLines.count))
        }
    }
}
