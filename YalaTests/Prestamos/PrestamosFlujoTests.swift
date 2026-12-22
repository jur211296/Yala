//
//  PrestamosFlujoTests.swift
//  YalaTests
//
//  Préstamos con personas (2.4), criterio 7: el Flujo de caja proyecta lo que falta devolver en la fecha acordada y lo
//  quita al saldarse. Puro, con un «ahora» fijo y el calendario de Lima.
//

import Foundation
import Testing

@testable import Yala

@Suite("Préstamos con personas · flujo de caja")
@MainActor
struct PrestamosFlujoTests {

    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return cal
    }()

    private func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Self.calendario.date(from: DateComponents(year: y, month: m, day: d, hour: 10)) ?? .distantPast
    }

    private struct Identidad: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }

    private func prestamo(_ sentido: PrestamosLogic.Sentido, monto: Int, abonado: Int = 0,
                          acordada: Date?) -> PrestamosLogic.Prestamo {
        PrestamosLogic.Prestamo(
            id: UUID(), sentido: sentido, montoCentimos: monto, abonadoCentimos: abonado, divisa: "PEN",
            fecha: dia(2026, 12, 1), fechaAcordada: acordada, recordarme: true, nota: nil, abonos: [])
    }

    private func filas(_ prestamos: [PrestamosLogic.Prestamo]) -> [PrestamosEnFlujo.Fila] {
        let ahora = dia(2026, 12, 1)
        return PrestamosEnFlujo.filas(
            PrestamosLogic.lineasFlujo(persona: "Diego", prestamos: prestamos, ahora: ahora, calendar: Self.calendario),
            divisa: "PEN", converter: Identidad(), ahora: ahora, hasta: dia(2027, 2, 28), enElSaldo: [],
            calendar: Self.calendario)
    }

    @Test("«Le presté» con fecha entra como ingreso de lo que falta, en su día")
    func lePresteEntraEnSuFecha() throws {
        let fecha = dia(2027, 1, 15)
        let resultado = filas([prestamo(.lePreste, monto: 50_000, abonado: 15_000, acordada: fecha)])
        let unica = try #require(resultado.first)
        #expect(resultado.count == 1)
        #expect(unica.entra == 350)
        #expect(unica.sale == 0)
        #expect(unica.dia == Self.calendario.startOfDay(for: fecha))
    }

    @Test("«Me prestó» con fecha sale como gasto")
    func mePrestoEsGasto() throws {
        let unica = try #require(filas([prestamo(.mePresto, monto: 20_000, acordada: dia(2027, 1, 5))]).first)
        #expect(unica.sale == 200)
        #expect(unica.entra == 0)
    }

    @Test("Saldado o fuera del horizonte: no se proyecta. Sin fecha: se enseña y no cuenta")
    func loQueNoSeProyecta() {
        #expect(filas([prestamo(.lePreste, monto: 50_000, abonado: 50_000, acordada: dia(2027, 1, 15))]).isEmpty)
        #expect(filas([prestamo(.lePreste, monto: 50_000, acordada: nil)]).map(\.cuenta) == [false])
        #expect(filas([prestamo(.lePreste, monto: 50_000, acordada: dia(2026, 11, 20))]).isEmpty)
        #expect(filas([prestamo(.lePreste, monto: 50_000, acordada: dia(2027, 3, 1))]).isEmpty)
    }
}
