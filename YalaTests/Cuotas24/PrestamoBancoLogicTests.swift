//
//  PrestamoBancoLogicTests.swift
//  YalaTests
//
//  Préstamos del banco en Planificados (Cuotas 2.4, lote P04): el pago planificado mensual que crean, «ya llevo
//  pagadas», la cuota del banco con su TCEA, el avance y el calendario. Fechas fijas en Lima.
//

import Foundation
import Testing

@testable import Yala

@Suite("Cuotas 2.4 · préstamo del banco")
struct PrestamoBancoLogicTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    /// S/ 10,000 a TEA 18.5 % en 24 cuotas, primera el 15 de enero de 2027.
    private func prestamo(cuota: Double = 494.88) -> PrestamoBancoLogic.Datos {
        PrestamoBancoLogic.datos(principal: 10_000, annualRate: 0.185, count: 24, firstDue: date(2027, 1, 15),
                                 amount: cuota)!
    }

    @Test func datos_exigenMontoCuotasYPrimerVencimiento() {
        #expect(PrestamoBancoLogic.datos(principal: nil, annualRate: 0.1, count: 12, firstDue: date(2027, 1, 1),
                                         amount: 100) == nil)
        #expect(PrestamoBancoLogic.datos(principal: 1_000, annualRate: 0.1, count: nil, firstDue: date(2027, 1, 1),
                                         amount: 100) == nil)
        #expect(PrestamoBancoLogic.datos(principal: 1_000, annualRate: 0.1, count: 12, firstDue: nil,
                                         amount: 100) == nil)
        #expect(PrestamoBancoLogic.datos(principal: 0, annualRate: 0.1, count: 12, firstDue: date(2027, 1, 1),
                                         amount: 100) == nil)
    }

    @Test func ultimoVencimiento_esLaCuota24_yVaEnEndDate() {
        #expect(PrestamoBancoLogic.ultimoVencimiento(prestamo(), calendar: calendar) == date(2028, 12, 15))
    }

    @Test func yaLlevoPagadas_elProximoVencimientoSalta() {
        let d = prestamo()
        #expect(PrestamoBancoLogic.proximoVencimiento(d, pagadas: 0, calendar: calendar) == date(2027, 1, 15))
        #expect(PrestamoBancoLogic.proximoVencimiento(d, pagadas: 7, calendar: calendar) == date(2027, 8, 15))
        // Nunca más allá de la última.
        #expect(PrestamoBancoLogic.proximoVencimiento(d, pagadas: 40, calendar: calendar) == date(2028, 12, 15))
    }

    @Test func pagadas_seLeeDelProximoVencimiento() {
        let d = prestamo()
        #expect(PrestamoBancoLogic.pagadas(d, nextDueDate: date(2027, 1, 15), calendar: calendar) == 0)
        #expect(PrestamoBancoLogic.pagadas(d, nextDueDate: date(2027, 8, 15), calendar: calendar) == 7)
        // Terminado: Planificados lo da por terminado porque su próxima fecha pasó la última cuota.
        #expect(PrestamoBancoLogic.pagadas(d, nextDueDate: date(2029, 1, 15), calendar: calendar) == 24)
    }

    /// Un préstamo PAUSADO conserva su próxima fecha: lleva las que lleva, no «todas». Con «apagado = terminado», el
    /// pausado en la cuota 8 salía con 24 de 24 y sin deuda.
    @Test func pausado_noCuentaComoTerminado() throws {
        let avance = try #require(PrestamoBancoLogic.avance(prestamo(), nextDueDate: date(2027, 8, 15),
                                                            calendar: calendar))
        #expect(avance.pagadas == 7)
        #expect(!avance.terminado)
        #expect(avance.debes > 0)
    }

    /// Una cuota atrasada sin pagar y la del mes en curso: mientras el pago no avance, la atrasada sigue pendiente.
    @Test func cuotaAtrasada_siguePendienteHastaQueAvanceElPago() {
        let d = prestamo()
        // Hoy es marzo de 2027 y el pago sigue en la cuota de febrero (la 2): solo la de enero cuenta como pagada.
        #expect(PrestamoBancoLogic.pagadas(d, nextDueDate: date(2027, 2, 15), calendar: calendar) == 1)
        #expect(PrestamoBancoLogic.numeroDeCuota(d, vencimiento: date(2027, 3, 15), calendar: calendar) == 3)
    }

    // MARK: - Guardar al editar

    private func calendario(_ pagadas: Int, cuotas: Int = 24) -> PrestamoBancoLogic.Calendario {
        PrestamoBancoLogic.Calendario(pagadas: pagadas, cuotas: cuotas, primerVencimiento: date(2027, 1, 15))
    }

    /// Hallazgo del revisor (gate del 10-dic): cambiarle el nombre a un préstamo terminado lo reactivaba con su última
    /// cuota ya vencida, que volvía a la Bandeja y podía duplicar el gasto.
    @Test func editarUnTerminadoSinTocarElCalendario_noLoReactiva() {
        let guardado = PrestamoBancoLogic.Guardado(proximo: date(2029, 1, 15), activo: false, pausado: false)
        let r = PrestamoBancoLogic.alGuardar(abierto: calendario(23), actual: calendario(23), guardado: guardado,
                                             calculado: date(2028, 12, 15))
        #expect(r.proximo == date(2029, 1, 15))
        #expect(!r.activo)
    }

    @Test func editarUnPausado_siguePausado_aunqueCambieElCalendario() {
        let guardado = PrestamoBancoLogic.Guardado(proximo: date(2027, 8, 15), activo: false, pausado: true)
        let igual = PrestamoBancoLogic.alGuardar(abierto: calendario(7), actual: calendario(7), guardado: guardado,
                                                 calculado: date(2027, 8, 15))
        #expect(!igual.activo)
        let otro = PrestamoBancoLogic.alGuardar(abierto: calendario(7), actual: calendario(9), guardado: guardado,
                                                calculado: date(2027, 10, 15))
        #expect(otro.proximo == date(2027, 10, 15))
        #expect(!otro.activo)
    }

    @Test func cambiarLasPagadas_recalculaLaFecha_yUnNuevoNaceActivo() {
        let guardado = PrestamoBancoLogic.Guardado(proximo: date(2027, 8, 15), activo: true, pausado: false)
        let r = PrestamoBancoLogic.alGuardar(abierto: calendario(7), actual: calendario(9), guardado: guardado,
                                             calculado: date(2027, 10, 15))
        #expect(r.proximo == date(2027, 10, 15))
        #expect(r.activo)
        let nuevo = PrestamoBancoLogic.alGuardar(abierto: nil, actual: calendario(0), guardado: nil,
                                                 calculado: date(2027, 1, 15))
        #expect(nuevo.proximo == date(2027, 1, 15))
        #expect(nuevo.activo)
    }

    @Test func numeroDeCuota_porMesDeVencimiento() {
        let d = prestamo()
        #expect(PrestamoBancoLogic.numeroDeCuota(d, vencimiento: date(2027, 8, 15), calendar: calendar) == 8)
        #expect(PrestamoBancoLogic.numeroDeCuota(d, vencimiento: date(2026, 12, 15), calendar: calendar) == nil)
        #expect(PrestamoBancoLogic.numeroDeCuota(d, vencimiento: date(2029, 1, 15), calendar: calendar) == nil)
    }

    @Test func avance_debesYElInteresQueFalta() throws {
        let d = prestamo()
        let inicio = try #require(PrestamoBancoLogic.avance(d, nextDueDate: date(2027, 1, 15),
                                                             calendar: calendar))
        #expect(inicio.debes == 10_000)
        #expect(CuotasCalculo.cents(inicio.interesQueFalta) == 187_709)
        #expect(inicio.actual == 1)

        let siete = try #require(PrestamoBancoLogic.avance(d, nextDueDate: date(2027, 8, 15),
                                                            calendar: calendar))
        #expect(siete.pagadas == 7)
        #expect(siete.actual == 8)
        #expect(siete.debes < 10_000 && siete.debes > 0)
        #expect(siete.interesQueFalta < inicio.interesQueFalta)

        let fin = try #require(PrestamoBancoLogic.avance(d, nextDueDate: date(2029, 1, 15),
                                                          calendar: calendar))
        #expect(fin.terminado)
        #expect(fin.debes == 0)
        #expect(fin.interesQueFalta == 0)
    }

    @Test func cuotaDelBanco_otrosCargosYTCEA() throws {
        let calculada = prestamo()
        #expect(!PrestamoBancoLogic.esCuotaDelBanco(calculada))
        #expect(PrestamoBancoLogic.otrosCargos(calculada) == 0)

        let delBanco = prestamo(cuota: 503.20)
        #expect(PrestamoBancoLogic.esCuotaDelBanco(delBanco))
        #expect(PrestamoBancoLogic.otrosCargos(delBanco) == 8.32)
        let tcea = try #require(PrestamoBancoLogic.tcea(delBanco))
        #expect(abs(tcea - 0.20528) < 0.0005)

        // El calendario cobra la cuota del banco cada mes; la última sigue absorbiendo el residuo.
        let filas = PrestamoBancoLogic.calendario(delBanco, calendar: calendar)
        #expect(filas.count == 24)
        #expect(filas.first?.pago == 503.20)
        #expect(CuotasCalculo.cents(try #require(filas.last).pago) == 49_485 + 832)
    }

    @Test func sinIntereses_cuotasIguales() throws {
        let d = try #require(PrestamoBancoLogic.datos(principal: 1_200, annualRate: nil, count: 12,
                                                      firstDue: date(2027, 1, 15), amount: 100))
        #expect(d.tea == 0)
        #expect(d.plan?.cuota == 100)
        #expect(!PrestamoBancoLogic.esCuotaDelBanco(d))
        #expect(PrestamoBancoLogic.tcea(d) == 0)
    }
}
