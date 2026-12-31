//
//  MovimientosDeMetaTests.swift
//  YalaTests
//
//  PRE-45 (YAL-889): qué subió y qué bajó una meta, como «Movimientos» de Yala web.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Paridad 4 · Movimientos de una meta", .serialized)
struct MovimientosDeMetaTests {

    private static func dia(_ mes: Int, _ dia: Int, hora: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: hora)) ?? .distantPast
    }

    private let cuenta = UUID()

    private func ajuste(_ tipo: MetasCalculo.Ajuste.Tipo, _ monto: Int64, _ fecha: Date) -> MetasCalculo.Ajuste {
        .init(tipo: tipo, cuenta: cuenta, monto: monto, fecha: fecha)
    }

    private func meta(_ ajustes: [MetasCalculo.Ajuste]) -> MetasCalculo.Meta {
        .init(id: UUID(), objetivo: 100_000, montoMensual: 0, cuentas: [cuenta], creada: Self.dia(10, 1), ajustes: ajustes)
    }

    /// El ejemplo del ticket: agregar S/ 200, retirar S/ 50, usar S/ 30 y un interés de S/ 1.
    @Test func elEjemploDelTicket_cuatroMovimientosConSigno_delMasRecienteAlMasAntiguo() {
        let filas = MovimientosDeMeta.calcular(meta: meta([
            ajuste(.agregar, 20_000, Self.dia(11, 2)),
            ajuste(.retirar, -5_000, Self.dia(11, 9)),
            ajuste(.usar, -3_000, Self.dia(12, 4)),
            ajuste(.interes, 100, Self.dia(12, 30)),
        ]), repartidoPorMes: [:])
        #expect(filas.map(\.importe) == [1, -30, -50, 200])
        #expect(filas.map(\.tipo) == [.ajuste(.interes), .ajuste(.usar), .ajuste(.retirar), .ajuste(.agregar)])
        #expect(filas.allSatisfy { $0.cuenta == cuenta })
        #expect(Set(filas.map(\.id)).count == 4)
    }

    @Test func loQueEntro_vaUnaVezPorMes_sinCuenta_yLosMesesSinNadaNoSalen() {
        let noviembre = MetasCalculo.Mes.de(Self.dia(11, 15), calendar: .current)
        let diciembre = MetasCalculo.Mes.de(Self.dia(12, 15), calendar: .current)
        let octubre = MetasCalculo.Mes.de(Self.dia(10, 15), calendar: .current)
        let filas = MovimientosDeMeta.calcular(
            meta: meta([ajuste(.agregar, 1_000, Self.dia(11, 20))]),
            repartidoPorMes: [diciembre: 30_000, octubre: 0, noviembre: 20_000])
        #expect(filas.map(\.tipo) == [.entro(diciembre), .ajuste(.agregar), .entro(noviembre)])
        #expect(filas.map(\.importe) == [300, 10, 200])
        #expect(filas.first?.cuenta == nil)
        #expect(filas.first?.fecha == Self.dia(12, 1, hora: 0))
    }

    @Test func dosDelMismoDia_conservanSuOrden_seaCualSeaLaHora() {
        let filas = MovimientosDeMeta.calcular(meta: meta([
            ajuste(.agregar, 100, Self.dia(11, 2, hora: 9)), ajuste(.retirar, -200, Self.dia(11, 2, hora: 18)),
        ]), repartidoPorMes: [:])
        #expect(filas.map(\.importe) == [1, -2])
    }

    @Test func sinMovimientos_noHayFilas() {
        #expect(MovimientosDeMeta.calcular(meta: meta([]), repartidoPorMes: [:]).isEmpty)
    }

    /// Una cuenta archivada sale de la lectura de Metas, pero su movimiento sigue diciendo su nombre y su divisa.
    @Test func laCuentaArchivada_conservaSuNombreYSuDivisa() throws {
        let context = try makeTestContext()
        let archivada = Account(name: "Vieja", currencyCode: "USD", colorHex: "#111111", iconName: "banknote", type: "savings")
        archivada.isArchived = true
        context.insert(archivada)
        try context.save()
        let filas = [MovimientoDeMeta(id: 0, tipo: .ajuste(.agregar), fecha: .now, cuenta: archivada.shortcutID, importe: 5)]
        #expect(MovimientosDeMeta.cuentas(de: filas, context: context)
                == [archivada.shortcutID: .init(nombre: "Vieja", divisa: "USD")])
    }
}
