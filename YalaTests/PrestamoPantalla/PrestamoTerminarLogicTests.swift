//
//  PrestamoTerminarLogicTests.swift
//  YalaTests
//
//  «Terminar el préstamo» y las cifras de la pantalla propia del préstamo (YAL-394), sin datos: qué capital se paga, qué
//  interés se ahorra, qué fecha lo da por terminado y qué filas del calendario se ven. Lógica pura.
//

import Foundation
import Testing

@testable import Yala

@Suite("Préstamo · Terminar y cifras de la pantalla")
struct PrestamoTerminarLogicTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return c
    }()

    /// 10,000 al 18.5 % en 24 cuotas, la primera el 15 de mayo de 2026.
    private func datos() throws -> PrestamoBancoLogic.Datos {
        let primera = try #require(calendar.date(from: DateComponents(year: 2026, month: 5, day: 15)))
        let plan = try #require(CuotasCalculo.plan(monto: 10_000, tea: 0.185, cuotas: 24))
        return try #require(PrestamoBancoLogic.datos(
            principal: 10_000, annualRate: 0.185, count: 24, firstDue: primera, amount: plan.cuota))
    }

    private func proxima(_ d: PrestamoBancoLogic.Datos, pagadas: Int) -> Date {
        PrestamoBancoLogic.proximoVencimiento(d, pagadas: pagadas, calendar: calendar)
    }

    @Test("con 8 de 24 pagadas, el capital es el saldo tras la cuota 8, al centavo")
    func capitalEsElSaldoTrasLaOctava() throws {
        let d = try datos()
        let filas = try #require(d.plan).filas
        let plan = try #require(PrestamoTerminarLogic.plan(d, nextDueDate: proxima(d, pagadas: 8), calendar: calendar))
        #expect(CuotasCalculo.cents(plan.capital) == CuotasCalculo.cents(filas[7].saldo))
        #expect(plan.cuotasQueFaltan == 16)
        // El interés que se ahorra es el de las 16 cuotas que faltan, sumado al centavo.
        let falta = filas.dropFirst(8).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.interes) }
        #expect(CuotasCalculo.cents(plan.interesQueSeAhorra) == falta)
        // Capital + interés que falta = lo que quedaba por pagar en cuotas (salvo el último centavo del redondeo).
        let cuotasQueFaltan = filas.dropFirst(8).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.cuota) }
        #expect(abs(CuotasCalculo.cents(plan.capital) + falta - cuotasQueFaltan) <= 1)
    }

    @Test("sin ninguna pagada, el capital es el monto prestado")
    func sinPagadasEsElMonto() throws {
        let d = try datos()
        let plan = try #require(PrestamoTerminarLogic.plan(d, nextDueDate: proxima(d, pagadas: 0), calendar: calendar))
        #expect(CuotasCalculo.cents(plan.capital) == 1_000_000)
        #expect(plan.cuotasQueFaltan == 24)
    }

    @Test("la fecha que lo termina es la que seguiría a la última cuota, y con ella el avance dice terminado")
    func laFechaQueLoTermina() throws {
        let d = try datos()
        let plan = try #require(PrestamoTerminarLogic.plan(d, nextDueDate: proxima(d, pagadas: 8), calendar: calendar))
        let esperada = try #require(calendar.date(from: DateComponents(year: 2028, month: 5, day: 15)))
        #expect(calendar.isDate(plan.proximaTrasLaUltima, inSameDayAs: esperada))
        #expect(plan.proximaTrasLaUltima > PrestamoBancoLogic.ultimoVencimiento(d, calendar: calendar))
        let avance = try #require(PrestamoBancoLogic.avance(d, nextDueDate: plan.proximaTrasLaUltima, calendar: calendar))
        #expect(avance.terminado)
        #expect(avance.pagadas == 24)
    }

    @Test("terminado, no hay nada que terminar")
    func terminadoNoTienePlan() throws {
        let d = try datos()
        let trasLaUltima = CuotasCalculo.fecha(cuota: 25, primera: d.primerVencimiento, calendar: calendar)
        #expect(PrestamoTerminarLogic.plan(d, nextDueDate: trasLaUltima, calendar: calendar) == nil)
        // Con la última cuota aún por pagar sí hay algo que terminar: su capital.
        let ultima = try #require(PrestamoTerminarLogic.plan(d, nextDueDate: proxima(d, pagadas: 23), calendar: calendar))
        #expect(ultima.cuotasQueFaltan == 1)
    }

    @Test("lo pagado es la suma de las cuotas pagadas")
    func pagado() throws {
        let d = try datos()
        let filas = PrestamoBancoLogic.calendario(d, calendar: calendar)
        let suma = filas.prefix(8).reduce(Int64(0)) { $0 + CuotasCalculo.cents($1.pago) }
        #expect(CuotasCalculo.cents(PrestamoTerminarLogic.pagado(d, pagadas: 8, calendar: calendar)) == suma)
        #expect(PrestamoTerminarLogic.pagado(d, pagadas: 0, calendar: calendar) == 0)
    }

    @Test("el calendario corto enseña las dos últimas pagadas, la próxima y la siguiente")
    func ventana() {
        #expect(PrestamoTerminarLogic.ventana(total: 24, pagadas: 8) == 6..<10)
        #expect(PrestamoTerminarLogic.ventana(total: 24, pagadas: 0) == 0..<4)
        #expect(PrestamoTerminarLogic.ventana(total: 24, pagadas: 24) == 20..<24)
        #expect(PrestamoTerminarLogic.ventana(total: 3, pagadas: 1) == 0..<3)
        #expect(PrestamoTerminarLogic.ventana(total: 0, pagadas: 0).isEmpty)
    }

    @Test("el historial empieza en la primera cuota, salvo una fecha con pago enlazado")
    func historial() throws {
        let d = try datos()
        let antes = try #require(calendar.date(from: DateComponents(year: 2026, month: 4, day: 15)))
        let conPago = try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: 15)))
        let primera = d.primerVencimiento
        let despues = proxima(d, pagadas: 1)
        let fechas = PrestamoTerminarLogic.historial(
            [conPago, antes, primera, despues], primera: primera,
            conPago: { calendar.isDate($0, inSameDayAs: conPago) }, calendar: calendar)
        #expect(fechas == [conPago, primera, despues])
    }

    @Test("estado de cada fila")
    func estadoDeFila() {
        #expect(PrestamoTerminarLogic.estado(numero: 8, pagadas: 8) == .pagada)
        #expect(PrestamoTerminarLogic.estado(numero: 9, pagadas: 8) == .proxima)
        #expect(PrestamoTerminarLogic.estado(numero: 10, pagadas: 8) == .pendiente)
    }
}
