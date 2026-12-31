//
//  PronosticoPorTramosTests.swift
//  YalaTests / RendimientoArreglosResto (YAL-913, lote 4)
//
//  El pronóstico del mes en Flujo de caja se calcula por tramos y llega después de la tabla. Las cifras son las de
//  calcularlo de una vez, y cortado no devuelve nada a medias.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Arreglos del resto · pronóstico del mes por tramos", .serialized)
@MainActor
struct PronosticoPorTramosTests {

    private static let calendario = Calendar(identifier: .gregorian)
    /// Fijo y a mitad de mes: la corrida no depende del día ni de la hora.
    private static let ahora = calendario.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 12)) ?? .distantPast
    private static let conversor = MockCurrencyConverter(fixedRate: 3.5)

    private struct Escenario {
        let lineas: [CashFlowLine]
        let cuentas: [Account]
        let transacciones: [TransactionItem]
        let context: ModelContext
    }

    /// Más de dos trozos (`CesionDelHilo.cadaCuantos`), con una cuenta fuera del saldo.
    private func escenario(cuantas: Int = 700) throws -> Escenario {
        let context = try makeTestContext()
        let soles = makeTestAccount(context: context, name: "Soles", currencyCode: "PEN")
        let oculta = makeTestAccount(context: context, name: "Oculta", currencyCode: "USD")
        oculta.excludeFromStatistics = true
        let comida = makeTestCategory(context: context, name: "Comida")
        let ocio = makeTestCategory(context: context, name: "Ocio")
        var transacciones: [TransactionItem] = []
        for i in 0..<cuantas {
            let cuenta = i % 5 == 0 ? oculta : soles
            let tx = TransactionItem(
                date: Self.ahora.addingTimeInterval(-Double(i) * 43_200), amount: -Double(10 + i % 40),
                currencyCode: cuenta.currencyCode, note: "n\(i)", category: i % 3 == 0 ? ocio : comida, account: cuenta)
            context.insert(tx)
            transacciones.append(tx)
        }
        let lineas = [CashFlowLine(name: "Comida", sortOrder: 0, category: comida),
                      CashFlowLine(name: "Ocio", sortOrder: 1, category: ocio)]
        lineas.forEach(context.insert)
        try context.save()
        return Escenario(lineas: lineas, cuentas: [soles, oculta], transacciones: transacciones, context: context)
    }

    private func porTramos(_ e: Escenario, sigue: @escaping @MainActor () -> Bool = { true }) async throws
        -> PrediccionGastoEntrada.Flujo {
        try await PrediccionGastoEntrada.flujoPorTramos(
            lineasPlan: e.lineas, accounts: e.cuentas, historia: e.transacciones, includeGroups: true,
            currencyCode: "PEN", converter: Self.conversor, now: Self.ahora, calendar: Self.calendario,
            // Límite cero: cede en cada trozo.
            cesion: CesionDelHilo(limite: .zero, sigue: sigue),
            ajuste: { GroupBridgeStatsAdjustment.build(from: $0, context: e.context) })
    }

    private func resumen(_ flujo: PrediccionGastoEntrada.Flujo) -> [UUID: [String]] {
        flujo.porLinea.mapValues { $0.map { "\($0.mes)|\($0.dia)|\($0.importe)|\($0.nota ?? "")" } }
    }

    @Test("Las mismas cifras, en el mismo orden, que de una vez")
    func mismasCifras() async throws {
        let e = try escenario()
        let alcance = FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: e.cuentas, transactions: e.transacciones, includeGroups: true)?.transactions ?? e.transacciones
        let deUnaVez = PrediccionGastoEntrada.flujo(
            lineasPlan: e.lineas, transactions: alcance, historia: e.transacciones, currencyCode: "PEN",
            adjustment: GroupBridgeStatsAdjustment.build(from: e.transacciones, context: e.context),
            converter: Self.conversor, now: Self.ahora, calendar: Self.calendario)
        let tramos = try await porTramos(e)
        #expect(!deUnaVez.porLinea.isEmpty)
        #expect(resumen(tramos) == resumen(deUnaVez))
        #expect(tramos.primerMes == deUnaVez.primerMes)
    }

    @Test("Cortado a la mitad, no devuelve nada")
    func cortado() async throws {
        let e = try escenario()
        var cesiones = 0
        await #expect(throws: CancellationError.self) {
            _ = try await porTramos(e) {
                cesiones += 1
                return cesiones < 2
            }
        }
    }

    @Test("Borrar un registro entre dos tramos no lo lee ni lo cuenta")
    func borradoEntreTramos() async throws {
        let e = try escenario()
        let ultimo = try #require(e.transacciones.last)
        let nota = try #require(ultimo.note)
        var borrado = false
        let flujo = try await porTramos(e) {
            if !borrado {
                borrado = true
                e.context.delete(ultimo)
                do { try e.context.save() } catch { Issue.record(error) }
            }
            return true
        }
        #expect(borrado)
        #expect(!flujo.porLinea.values.joined().contains { $0.nota == nota })
    }
}
