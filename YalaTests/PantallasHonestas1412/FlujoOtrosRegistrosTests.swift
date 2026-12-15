//
//  FlujoOtrosRegistrosTests.swift
//  YalaTests
//
//  YAL-444 (14-dic-2026): en Flujo de caja › «Gastos no considerados», tocar una subcategoría enseña los registros del
//  mes que suman su monto. La lista sale de `FlujoOtrosRegistros` y su total tiene que ser el de la fila
//  (`OtherSubcategoryItem`, que arma el motor). Escenario: «Regalos» con dos subcategorías sin línea («Detalles» y
//  «Cumpleaños») y «Comida» con línea; registros en octubre y noviembre.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Flujo de caja · registros de una fila de no considerados", .serialized)
@MainActor
struct FlujoOtrosRegistrosTests {

    private static let calendario = Calendar.current

    private static func fecha(_ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: m, day: d, hour: 12)) ?? .distantPast
    }

    private static let ahora = fecha(11, 20)

    private struct Escenario {
        let context: ModelContext
        let plan: CashFlowPlan
        let lineas: [CashFlowLine]
        let detalles: Subcategory
        let cumple: Subcategory
        let regalos: Yala.Category
        let comida: Yala.Category
        let transacciones: [TransactionItem]
    }

    private func escenario() throws -> Escenario {
        let context = try makeTestContext()
        let regalos = Yala.Category(name: "PRUEBA-Regalos", colorHex: "#FF4DA6", isIncome: false)
        let comida = Yala.Category(name: "PRUEBA-Comida", colorHex: "#00C2CB", isIncome: false)
        context.insert(regalos)
        context.insert(comida)
        let detalles = Subcategory(name: "PRUEBA-Detalles", colorHex: "#FF0000", category: regalos)
        let cumple = Subcategory(name: "PRUEBA-Cumpleaños", colorHex: "#FF0000", category: regalos)
        context.insert(detalles)
        context.insert(cumple)
        func gasto(_ monto: Double, _ fecha: Date, _ cat: Yala.Category, _ sub: Subcategory? = nil) {
            let tx = TransactionItem(date: fecha, amount: -monto, currencyCode: "PEN", category: cat)
            tx.preferredCurrencyCode = "PEN"
            tx.amountInPreferredCurrency = -monto
            tx.subcategory = sub
            context.insert(tx)
        }
        // Octubre: el mes cerrado (sin proyección).
        gasto(1_200.30, Self.fecha(10, 3), regalos, detalles)
        gasto(2_240.00, Self.fecha(10, 18), regalos, detalles)
        gasto(80, Self.fecha(10, 9), regalos, cumple)
        gasto(55, Self.fecha(10, 12), regalos)              // en la madre, sin subcategoría
        gasto(300, Self.fecha(10, 7), comida)               // tiene línea: no es «no considerado»
        // Noviembre, el mes en curso.
        gasto(90, Self.fecha(11, 4), regalos, detalles)
        let plan = CashFlowPlan(name: "PRUEBA-Plan")
        context.insert(plan)
        let linea = CashFlowLine(name: "PRUEBA-Comida", isIncome: false, sortOrder: 0, estimationMethod: .average6m,
                                 category: comida)
        context.insert(linea)
        linea.plan = plan
        try context.save()
        return Escenario(context: context, plan: plan, lineas: [linea], detalles: detalles, cumple: cumple,
                         regalos: regalos, comida: comida,
                         transacciones: try context.fetch(FetchDescriptor<TransactionItem>()))
    }

    private func proyeccion(_ e: Escenario) -> CashFlowProjection {
        CashFlowProjectionCalculator.calculate(
            plan: e.plan, lines: e.lineas, transactions: e.transacciones, allExpenseCategories: [e.regalos, e.comida],
            scheduledPayments: [], monthsBack: 1, monthsAhead: 0, currencyCode: "PEN",
            converter: MockCurrencyConverter(), now: Self.ahora, calendar: Self.calendario)
    }

    private func registros(_ e: Escenario, base: FlujoProyeccionInteligente.Clave.Base, mes: Date)
        -> [FlujoDetalleLineaLogica.Registro] {
        FlujoOtrosRegistros.registros(
            base: base, esIngreso: false, mes: mes, lineas: e.lineas.map { FlujoMotorMesEntrada.linea($0) },
            transactions: e.transacciones, currencyCode: "PEN", adjustment: .none, converter: MockCurrencyConverter(),
            now: Self.ahora, calendar: Self.calendario)
    }

    @Test func laListaSumaLoMismoQueLaFila() throws {
        let e = try escenario()
        let meses = proyeccion(e).months
        let octubre = try #require(meses.first { Self.calendario.component(.month, from: $0.date) == 10 })
        let otros = try #require(octubre.otherExpenses)
        let fila = try #require(otros.items.first { $0.base == .subcategoria(e.detalles.persistentModelID) })
        #expect(abs(fila.total - 3_440.30) < 0.005, "Control: la fila de «Detalles» en octubre.")

        let lista = registros(e, base: fila.base, mes: octubre.date)
        #expect(lista.count == 2)
        #expect(abs(lista.reduce(0) { $0 + $1.importe } - fila.total) < 0.005, "La lista no suma el monto de la fila.")
        #expect(lista.map(\.transaction.date) == lista.map(\.transaction.date).sorted(by: >), "Del más reciente al más viejo.")

        // Cada fila de la hoja, con su lista: las sumas cuadran en todas.
        for item in otros.items {
            let suya = registros(e, base: item.base, mes: octubre.date)
            #expect(abs(suya.reduce(0) { $0 + $1.importe } - item.total) < 0.005, "\(item.name) no cuadra.")
        }
    }

    @Test func soloEntraLoDeEsaPartidaYDeEseMes() throws {
        let e = try escenario()
        let octubre = Self.fecha(10, 1)
        let detalles = registros(e, base: .subcategoria(e.detalles.persistentModelID), mes: octubre)
        #expect(detalles.allSatisfy { $0.transaction.subcategory?.name == "PRUEBA-Detalles" })
        #expect(!detalles.contains { Self.calendario.component(.month, from: $0.transaction.date) == 11 })

        let madre = registros(e, base: .categoria(e.regalos.persistentModelID), mes: octubre)
        #expect(madre.count == 1, "Lo anotado en la madre sin subcategoría va en su propia fila.")
        #expect(madre.first?.transaction.subcategory == nil)

        // Comida tiene línea en el plan: no es «no considerada» y su partida no lista nada.
        #expect(registros(e, base: .categoria(e.comida.persistentModelID), mes: octubre).isEmpty)
    }

    @Test func laHojaAbreLosRegistrosYElMasSigueAparte() throws {
        let hoja = PantallasHonestasTests.codigo(try PantallasHonestasTests.fuente(
            "Yala/App/Views/Reports/CashFlow/CashFlowOthersSheet.swift"))
        #expect(hoja.contains("NavigationLink(value: RegistrosDeFila(itemID: item.id))"))
        #expect(hoja.contains("CashFlowOthersRecordsView("))
        // El + sigue siendo su propio botón, fuera de la etiqueta del enlace.
        let enlace = try #require(hoja.range(of: "NavigationLink(value: RegistrosDeFila"))
        let finEnlace = try #require(hoja.range(of: ".accessibilityIdentifier(\"cashflow_others_item\")"))
        let mas = try #require(hoja.range(of: "promote(item)"))
        #expect(enlace.lowerBound < finEnlace.lowerBound && finEnlace.lowerBound < mas.lowerBound)
        let vista = PantallasHonestasTests.codigo(try PantallasHonestasTests.fuente(
            "Yala/App/Views/Reports/CashFlow/CashFlowOthersRecordsView.swift"))
        #expect(vista.contains("FlujoDetalleLineaRegistrosView("), "No reusa la lista del detalle de una línea.")
        #expect(vista.contains("FlujoOtrosRegistros.registros("))
    }
}
