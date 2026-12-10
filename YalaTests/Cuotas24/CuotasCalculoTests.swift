//
//  CuotasCalculoTests.swift
//  YalaTests
//
//  El método francés de Cuotas 2.4 (lote P04): la cuota en céntimos, el interés por fila y la última cuota que absorbe el
//  residuo. Los números de referencia son los del ticket: S/ 10,000 a TEA 18.5 % en 24 cuotas = S/ 494.88 al mes y
//  S/ 1,877.09 de interés. Sin intereses, partes iguales con el residuo en la última.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas 2.4 · cálculo")
struct CuotasCalculoTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    // MARK: - Método francés

    @Test func prestamo10000_TEA18_5_en24_cuotaEs494_88_eInteres1877_09() throws {
        let plan = try #require(CuotasCalculo.plan(monto: 10_000, tea: 0.185, cuotas: 24))
        #expect(CuotasCalculo.cents(plan.cuota) == 49_488)
        #expect(CuotasCalculo.cents(plan.interesTotal) == 187_709)
        #expect(plan.filas.count == 24)
    }

    @Test func laUltimaCuota_absorbeElResiduo_yElSaldoQuedaEnCero() throws {
        let plan = try #require(CuotasCalculo.plan(monto: 10_000, tea: 0.185, cuotas: 24))
        let ultima = try #require(plan.filas.last)
        #expect(CuotasCalculo.cents(ultima.cuota) == 49_485)
        #expect(CuotasCalculo.cents(ultima.saldo) == 0)
        let capital = plan.filas.reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.capital) }
        #expect(capital == 1_000_000)
        // Lo pagado = capital + interés, al céntimo.
        #expect(CuotasCalculo.cents(plan.totalPagado) == 1_000_000 + 187_709)
    }

    @Test func cadaFila_cuotaEsInteresMasCapital() throws {
        let plan = try #require(CuotasCalculo.plan(monto: 3_499.90, tea: 0.42, cuotas: 12))
        for fila in plan.filas {
            #expect(CuotasCalculo.cents(fila.cuota) == CuotasCalculo.cents(fila.interes) + CuotasCalculo.cents(fila.capital))
        }
    }

    @Test func sinIntereses_partesIguales_yLaUltimaCuadraLosCentimos() throws {
        let plan = try #require(CuotasCalculo.plan(monto: 1_199.90, tea: 0, cuotas: 6))
        #expect(plan.filas.prefix(5).allSatisfy { CuotasCalculo.cents($0.cuota) == 19_998 })
        #expect(CuotasCalculo.cents(try #require(plan.filas.last).cuota) == 20_000)
        #expect(plan.interesTotal == 0)
        #expect(CuotasCalculo.cents(plan.totalPagado) == 119_990)
    }

    @Test func entradasInvalidas_noDanPlan() {
        #expect(CuotasCalculo.plan(monto: 0, tea: 0.1, cuotas: 12) == nil)
        #expect(CuotasCalculo.plan(monto: -50, tea: 0.1, cuotas: 12) == nil)
        #expect(CuotasCalculo.plan(monto: 100, tea: 0.1, cuotas: 0) == nil)
        #expect(CuotasCalculo.plan(monto: 100, tea: 0.1, cuotas: 361) == nil)
        #expect(CuotasCalculo.plan(monto: .nan, tea: 0.1, cuotas: 12) == nil)
    }

    // MARK: - TCEA

    @Test func tcea_conLaCuotaDelBanco_esMayorQueLaTEA() throws {
        let tcea = try #require(CuotasCalculo.tcea(monto: 10_000, cuota: 503.20, cuotas: 24))
        #expect(abs(tcea - 0.20528) < 0.0005)
        #expect(tcea > 0.185)
    }

    @Test func tcea_conLaCuotaCalculada_vuelveALaTEA() throws {
        let tcea = try #require(CuotasCalculo.tcea(monto: 10_000, cuota: 494.88, cuotas: 24))
        #expect(abs(tcea - 0.185) < 0.0005)
    }

    @Test func tcea_sinIntereses_esCero() {
        #expect(CuotasCalculo.tcea(monto: 1_200, cuota: 200, cuotas: 6) == 0)
    }

    // MARK: - Meses

    @Test func meses_cuentaMesesDeCalendario_noDias() {
        #expect(CuotasCalculo.meses(desde: date(2026, 1, 31), hasta: date(2026, 2, 1), calendar: calendar) == 1)
        #expect(CuotasCalculo.meses(desde: date(2026, 12, 5), hasta: date(2027, 3, 28), calendar: calendar) == 3)
        #expect(CuotasCalculo.meses(desde: date(2026, 5, 5), hasta: date(2026, 4, 5), calendar: calendar) == -1)
    }

    @Test func fechaDeCuota_conservaElDia_yCruzaElAño() {
        #expect(CuotasCalculo.fecha(cuota: 1, primera: date(2026, 11, 5), calendar: calendar) == date(2026, 11, 5))
        #expect(CuotasCalculo.fecha(cuota: 3, primera: date(2026, 11, 5), calendar: calendar) == date(2027, 1, 5))
    }
}
