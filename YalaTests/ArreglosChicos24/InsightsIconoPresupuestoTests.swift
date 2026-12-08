//
//  InsightsIconoPresupuestoTests.swift
//  YalaTests
//
//  Card osef (8-dic-2026, ticket `insights-precomputed-icon-lookup`): en Estadísticas › Resumen, un presupuesto salía
//  con el icono genérico al abrir la app en frío, porque `InsightsCalculator` leía la relación de subcategorías
//  (`Budget.displayProperties`), que puede llegar vacía, y no el espejo CSV que viaja con el presupuesto. El escenario es
//  ese: relación vacía y espejo con la subcategoría. Suite en su propio fichero: pide `makeTestContext()`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Insights · el icono del presupuesto sale del espejo CSV", .serialized)
@MainActor
struct InsightsIconoPresupuestoTests {

    private func presupuestoConRelacionVacia() throws -> Budget {
        let context = try makeTestContext()
        let categoria = makeTestCategory(context: context, name: "Comida")
        let subcategoria = makeTestSubcategory(context: context, name: "Mercado", category: categoria)
        let budget = makeTestBudget(context: context, name: "PRUEBA-Mercado", limitAmount: 500,
                                    subcategories: [],
                                    subcategoryIDs: CSVMirrorCodec.encode([subcategoria.shortcutID]))
        try context.save()
        return budget
    }

    @Test("la relación vacía da el icono genérico; el lookup, el de la subcategoría")
    func lookup_leeElEspejo() throws {
        let budget = try presupuestoConRelacionVacia()
        // Control del escenario: la ruta vieja da el genérico.
        #expect(budget.displayProperties.icon == "chart.pie.fill")
        let lookup = InsightsViewModel.budgetDisplayLookup([budget])
        #expect(lookup[budget.persistentModelID]?.icon == "cart.fill")
    }

    @Test("«Tus presupuestos» de Resumen pinta el icono de la subcategoría")
    func resumen_pintaElIconoBueno() throws {
        let budget = try presupuestoConRelacionVacia()
        let vm = InsightsViewModel()
        vm.calculateInsightsData(
            transactions: [], accounts: [], categories: [],
            budgets: [budget], scheduledPayments: [],
            period: .thisMonth, criteria: .empty, currencyCode: "PEN",
            customRange: nil, comparisonMode: .month
        )
        let fila = try #require(vm.insightData?.commitments.budgets.first)
        #expect(fila.icon == "cart.fill")
    }

    @Test("sin lookup (tests, previews) el calculador sigue con la ruta de siempre")
    func sinLookup_cayeAlDeSiempre() throws {
        let budget = try presupuestoConRelacionVacia()
        let data = InsightsCalculator.calculate(
            transactions: [], accounts: [], categories: [], budgets: [budget], scheduledPayments: [],
            period: .thisMonth, criteria: .empty, currencyCode: "PEN", customRange: nil)
        #expect(data.commitments.budgets.first?.icon == "chart.pie.fill")
    }
}
