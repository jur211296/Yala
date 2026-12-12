//
//  PrestamoFilaLogicTests.swift
//  YalaTests
//
//  La fila del préstamo del banco en Planificados (ticket `2026-12-11-prestamo-como-recurrente`, punto 1A): qué cuota es
//  la de esa fecha, cuánto debes HOY y la barra. El saldo esperado se calculó aparte con el mismo método francés (TEM =
//  1.185^(1/12) − 1, cuota redondeada al céntimo, interés por fila al céntimo): S/ 10,000 al 18.5 % en 24 cuotas da
//  S/ 494.88 de cuota y, con 8 pagadas, S/ 7,035.97 de capital pendiente.
//

import Foundation
import Testing
@testable import Yala

@Suite("Préstamo · la fila en Planificados")
struct PrestamoFilaLogicTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: y, month: m, day: d)))
    }

    /// S/ 10,000 a TEA 18.5 % en 24 cuotas, primera el 15 de enero de 2027; la fila es la del `dueDate`, y lo que va
    /// pagado lo dice `nextDueDate`.
    private func fila(dueDate: Date, nextDueDate: Date, principal: Double? = 10_000,
                      count: Int? = 24) throws -> PrestamoFilaLogic.Fila? {
        PrestamoFilaLogic.fila(principal: principal, annualRate: 0.185, count: count, firstDue: try date(2027, 1, 15),
                               amount: 494.88, dueDate: dueDate, nextDueDate: nextDueDate, calendar: calendar)
    }

    @Test func recienCreado_cuota1_debesElMontoEntero_barraVacia() throws {
        let f = try #require(try fila(dueDate: date(2027, 1, 15), nextDueDate: date(2027, 1, 15)))
        #expect(f.cuota == 1)
        #expect(f.cuotas == 24)
        #expect(f.debes == 10_000)
        #expect(f.fraccion == 0)
        #expect(!f.terminado)
    }

    @Test func conOchoPagadas_cuota9_debesElSaldoExacto() throws {
        let f = try #require(try fila(dueDate: date(2027, 9, 15), nextDueDate: date(2027, 9, 15)))
        #expect(f.cuota == 9)
        #expect(abs(f.debes - 7_035.97) < 0.005, "Debes \(f.debes), no 7,035.97")
        #expect(f.fraccion == 8.0 / 24.0)
    }

    /// La cuota es la de la fecha de la fila; lo que debes y la barra, los de hoy. Mirando un mes futuro, la fila dice la
    /// cuota de ese mes y lo que debes ahora (no una proyección).
    @Test func mesFuturo_cuotaDeEseMes_debesDeHoy() throws {
        let hoy = try #require(try fila(dueDate: date(2027, 9, 15), nextDueDate: date(2027, 9, 15)))
        let futuro = try #require(try fila(dueDate: date(2027, 12, 15), nextDueDate: date(2027, 9, 15)))
        #expect(futuro.cuota == 12)
        #expect(futuro.debes == hoy.debes)
        #expect(futuro.fraccion == hoy.fraccion)
    }

    /// La cuota ya pagada de este mes sigue en la lista («Pagado»): dice su número, y lo que debes ya baja.
    @Test func cuotaPagadaDelMes_diceSuNumero_yDebesYaBaja() throws {
        let f = try #require(try fila(dueDate: date(2027, 9, 15), nextDueDate: date(2027, 10, 15)))
        #expect(f.cuota == 9)
        #expect(f.debes < 7_035.97)
        #expect(f.fraccion == 9.0 / 24.0)
    }

    @Test func todasPagadas_terminado_debesCero_barraLlena() throws {
        let f = try #require(try fila(dueDate: date(2028, 12, 15), nextDueDate: date(2029, 1, 15)))
        #expect(f.terminado)
        #expect(f.debes == 0)
        #expect(f.fraccion == 1)
        #expect(f.cuota == 24)
    }

    @Test func fechaFueraDelPrestamo_sinNumeroDeCuota() throws {
        let f = try #require(try fila(dueDate: date(2026, 12, 15), nextDueDate: date(2027, 1, 15)))
        #expect(f.cuota == nil)
    }

    /// Un pago planificado normal (sin datos de préstamo) no lleva etiqueta ni barra: un préstamo creado antes de este
    /// cambio sí, porque ya guarda sus `loan*` (no hay migración).
    @Test func sinDatosDePrestamo_noEsPrestamo() throws {
        #expect(try fila(dueDate: date(2027, 1, 15), nextDueDate: date(2027, 1, 15), principal: nil) == nil)
        #expect(try fila(dueDate: date(2027, 1, 15), nextDueDate: date(2027, 1, 15), count: nil) == nil)
        #expect(try fila(dueDate: date(2027, 1, 15), nextDueDate: date(2027, 1, 15), principal: 0) == nil)
    }

    /// El texto de la fila arma «Cuota k de n · Debes …» con las piezas de Cuotas 2.4 y dice «Terminado» al final.
    @Test @MainActor func texto_cuotaYDebes_oTerminado() throws {
        let prefs = AppPreferences(defaults: makeIsolatedDefaults())
        let activa = PrestamoFilaLogic.Fila(cuota: 9, cuotas: 24, debes: 7_035.97, fraccion: 8.0 / 24.0, terminado: false)
        let texto = ScheduledPaymentRowView.prestamoLineText(activa, currencyCode: "PEN", appPreferences: prefs)
        #expect(texto.hasPrefix(Cuotas24Text.prestamoRowProgress(9, 24) + " · "))
        #expect(texto.contains("7,035.97") || texto.contains("7.035,97") || texto.contains("7 035,97"),
                "«\(texto)» no dice lo que debes.")

        let terminada = PrestamoFilaLogic.Fila(cuota: 24, cuotas: 24, debes: 0, fraccion: 1, terminado: true)
        #expect(ScheduledPaymentRowView.prestamoLineText(terminada, currencyCode: "PEN", appPreferences: prefs)
                == Cuotas24Text.prestamoRowFinished)

        let fuera = PrestamoFilaLogic.Fila(cuota: nil, cuotas: 24, debes: 7_035.97, fraccion: 8.0 / 24.0,
                                           terminado: false)
        #expect(ScheduledPaymentRowView.prestamoLineText(fuera, currencyCode: "PEN", appPreferences: prefs)
                == Cuotas24Text.prestamoRowOwe(prefs.currency(7_035.97, currencyCode: "PEN", forceFullPrecision: true)))
    }
}
