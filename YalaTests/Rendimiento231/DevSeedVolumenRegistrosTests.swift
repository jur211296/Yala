//
//  DevSeedVolumenRegistrosTests.swift
//  YalaTests
//
//  La semilla de volumen de los tirones de 2.3.1 (`-uitest -uitest-seed-volumen`): el plan de relleno cuadra exacto con
//  lo que falta, es determinista y se reparte como un uso real. Y una prueba de rendimiento con `measure` sobre ese
//  volumen: agrupar por día y por mes los 3.100 registros, el trabajo que la lista de Registros hace en su `body`.
//

#if DEBUG
import Foundation
import Testing
import XCTest

@testable import Yala

@MainActor
@Suite("Tirones 2.3.1 · semilla de volumen")
struct DevSeedVolumenRegistrosPlanTests {

    typealias Plan = DevSeedVolumenRegistros.Plan

    @Test("Lo que falta hasta el objetivo, nunca negativo", arguments: [(0, 3_100, 3_100), (2_313, 3_100, 787), (16_004, 3_100, 0)])
    func faltan(actuales: Int, objetivo: Int, esperado: Int) {
        #expect(Plan.faltan(actuales: actuales, objetivo: objetivo) == esperado)
    }

    @Test("Las filas que deja el plan son exactamente las pedidas (una transferencia son dos)", arguments: [1, 2, 25, 787, 3_100])
    func filasExactas(cantidad: Int) {
        let plan = Plan.registros(cantidad: cantidad, dias: 547)
        #expect(Plan.filas(de: plan) == cantidad)
    }

    @Test("Determinista, dentro de los días pedidos, con notas y transferencias")
    func reparto() {
        let a = Plan.registros(cantidad: 787, dias: 547)
        let b = Plan.registros(cantidad: 787, dias: 547)
        #expect(a == b)
        #expect(a.allSatisfy { (0..<547).contains($0.diasAtras) && $0.monto > 0 })
        #expect(a.contains { $0.esTransferencia })
        let conNota = a.filter { $0.nota != nil }.count
        #expect(conNota >= a.count / 5 && conNota <= a.count / 3, "una de cada cuatro lleva nota")
        #expect(Set(a.map(\.diasAtras)).count > 300, "repartidos en el tiempo, no amontonados")
    }

    @Test("Sin nada que sembrar, plan vacío")
    func vacio() {
        #expect(Plan.registros(cantidad: 0, dias: 547).isEmpty)
        #expect(Plan.registros(cantidad: 10, dias: 0).isEmpty)
    }
}

/// `measure` sobre el volumen de la semilla. No fija un umbral (la línea base la guarda Xcode por máquina): deja el
/// número a la vista en cada corrida del gate, para que una regresión del agrupado de Registros se note.
final class Rendimiento231AgrupadoRegistrosPerformanceTests: XCTestCase {

    @MainActor
    func test_agruparTresMilCienRegistrosPorDiaYMes() {
        let calendar = Calendar(identifier: .gregorian)
        let hoy = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_796_400_000))
        let plan = DevSeedVolumenRegistros.Plan.registros(cantidad: 3_100, dias: 547)
        let porDia = Dictionary(grouping: plan, by: { $0.diasAtras })
            .sorted { $0.key < $1.key }
            .map { (dia, registros) in
                (date: calendar.date(byAdding: .day, value: -dia, to: hoy) ?? hoy, records: registros)
            }
        var meses = 0
        measure {
            let resultado = RecordsMonthSectionsLogic.months(porDia, calendar: calendar) { registros in
                registros.reduce(0) { $0 + $1.monto }
            }
            meses = resultado.count
        }
        XCTAssertGreaterThanOrEqual(meses, 18, "18 meses de relleno: al menos 18 meses en la lista")
    }
}
#endif
