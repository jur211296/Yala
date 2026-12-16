//
//  LoteL29CrearPlanTests.swift
//  YalaTests
//
//  Lote L29 · YAL-93: «Crear mi plan» propone lo mismo con los mismos datos. Dos causas, las dos fijadas aquí:
//  - La semilla pedía las subcategorías por nombre y hay nombres repetidos («Otros» de Compras y de Hogar). Ganaba la
//    última leída del almacén, que no promete orden: las compras «Otros» caían unas veces en Hogar y otras en Compras, y
//    la propuesta cambiaba (`DevSeedService.subcategoryLookup`).
//  - La propuesta sale de un diccionario cuyo orden cambia en cada proceso y se ordenaba solo por monto: con montos
//    iguales, el orden de las líneas dependía de ese diccionario (`FlujoCrearPlanLogica.ordenDeLaPropuesta`).
//  Cada caso repite la corrida 5 veces con la entrada barajada y exige el mismo resultado.
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct LoteL29CrearPlanTests {

    private let calendar = Calendar.current
    private let corridas = 5

    private func linea(_ nombre: String, _ monto: Double, categoria: YalaCategory, ingreso: Bool = false) -> SuggestedLine {
        SuggestedLine(
            category: categoria, subcategory: nil, scheduledPayment: nil, name: nombre, isIncome: ingreso,
            suggestedAmount: monto, estimationMethod: .average6m, monthsWithActivity: 4, isSelected: true
        )
    }

    // MARK: - Orden de la propuesta

    @Test("Con montos iguales el orden no depende de cómo lleguen las líneas")
    func ordenEstableConEmpates() {
        let hogar = YalaCategory(name: "Hogar", colorHex: "#000000", isIncome: false, sortOrder: 4)
        let compras = YalaCategory(name: "Compras", colorHex: "#000000", isIncome: false, sortOrder: 1)
        let sueldo = YalaCategory(name: "Ingresos", colorHex: "#000000", isIncome: true, sortOrder: 9)
        let lineas = [
            linea("Otros", 110.6, categoria: hogar),
            linea("Otros", 110.6, categoria: compras),
            linea("Luz", 110.6, categoria: hogar),
            linea("Alquiler", 2_200, categoria: hogar),
            linea("Sueldo", 5_000, categoria: sueldo, ingreso: true),
        ]
        var resultados: Set<[String]> = []
        for _ in 0..<corridas {
            let orden = FlujoCrearPlanLogica.ordenDeLaPropuesta(lineas.shuffled())
            resultados.insert(orden.map { "\($0.category?.name ?? "") › \($0.name)" })
        }
        #expect(resultados.count == 1)
        #expect(resultados.first == [
            "Ingresos › Sueldo", "Hogar › Alquiler", "Hogar › Luz", "Compras › Otros", "Hogar › Otros",
        ])
    }

    @Test("La propuesta entera sale igual en 5 corridas con los movimientos barajados")
    func propuestaIgualEnCincoCorridas() throws {
        let monthStart = try #require(calendar.date(from: calendar.dateComponents([.year, .month], from: Date.now)))
        func fecha(_ mesesAtras: Int) throws -> Date {
            let inicio = try #require(calendar.date(byAdding: .month, value: -mesesAtras, to: monthStart))
            return try #require(calendar.date(byAdding: .day, value: 10, to: inicio))
        }
        let hogar = YalaCategory(name: "Hogar", colorHex: "#000000", isIncome: false, sortOrder: 4)
        let compras = YalaCategory(name: "Compras", colorHex: "#000000", isIncome: false, sortOrder: 1)
        let otrosHogar = Subcategory(name: "Otros", colorHex: "#000000", category: hogar)
        let otrosCompras = Subcategory(name: "Otros", colorHex: "#000000", category: compras)
        let luz = Subcategory(name: "Luz", colorHex: "#000000", category: hogar)
        var movimientos: [TransactionItem] = []
        for mes in 1...5 {
            for sub in [otrosHogar, otrosCompras, luz] {
                let tx = TransactionItem(
                    date: try fecha(mes), amount: -100, currencyCode: "USD", note: "", category: sub.category,
                    tags: [], amountInPreferredCurrency: -100
                )
                tx.preferredCurrencyCode = "USD"
                tx.subcategory = sub
                movimientos.append(tx)
            }
        }
        var resultados: Set<[String]> = []
        for _ in 0..<corridas {
            let viewModel = CashFlowPlanViewModel()
            viewModel.generateSuggestions(
                transactions: movimientos.shuffled(), scheduledPayments: [], categories: [hogar, compras],
                currencyCode: "USD"
            )
            resultados.insert(viewModel.suggestedLines.map {
                "\($0.category?.name ?? "") › \($0.name) · \($0.suggestedAmount) · \($0.isSelected)"
            })
        }
        #expect(resultados.count == 1, "La propuesta cambió entre corridas: \(resultados)")
        #expect(resultados.first?.count == 3)
    }

    // MARK: - Semilla

    @Test("La semilla da siempre la misma subcategoría para un nombre repetido")
    func semillaEstableConNombresRepetidos() {
        let compras = YalaCategory(name: "Compras", colorHex: "#000000", isIncome: false, sortOrder: 1)
        let hogar = YalaCategory(name: "Hogar", colorHex: "#000000", isIncome: false, sortOrder: 4)
        let ingresos = YalaCategory(name: "Ingresos", colorHex: "#000000", isIncome: true, sortOrder: 9)
        let otros = YalaCategory(name: "Otros", colorHex: "#000000", isIncome: false, sortOrder: 100)
        let subcategorias = [
            Subcategory(name: "Ropa", colorHex: "#000000", sortOrder: 0, category: compras),
            Subcategory(name: "Otros", colorHex: "#000000", sortOrder: 4, category: compras),
            Subcategory(name: "Alquiler", colorHex: "#000000", sortOrder: 0, category: hogar),
            Subcategory(name: "Otros", colorHex: "#000000", sortOrder: 2, category: hogar),
            Subcategory(name: "Transferencia entre cuentas", colorHex: "#000000", sortOrder: 8, category: ingresos),
            Subcategory(name: "Transferencia entre cuentas", colorHex: "#000000", sortOrder: 1, category: otros),
        ]
        var ganadoras: Set<[String]> = []
        for _ in 0..<corridas {
            let mapa = DevSeedService.subcategoryLookup(from: subcategorias.shuffled())
            ganadoras.insert(["Otros", "Transferencia entre cuentas", "Ropa", "Alquiler"].map {
                "\($0) › \(mapa[$0]?.category?.name ?? "nada")"
            })
        }
        #expect(ganadoras.count == 1)
        #expect(ganadoras.first == [
            "Otros › Compras", "Transferencia entre cuentas › Ingresos", "Ropa › Compras", "Alquiler › Hogar",
        ])
    }
}
