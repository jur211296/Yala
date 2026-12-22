//
//  PrestamosFlujoFilasTests.swift
//  YalaTests / PrestamosFlujo20261221
//
//  YAL-126: las filas de los préstamos en el mes del flujo de caja. El orden (con fecha primero, sin fecha al final), la
//  conversión y el cableado de la pantalla.
//

import Foundation
import Testing

@testable import Yala

@Suite("Préstamos en el flujo · las filas")
@MainActor
struct PrestamosFlujoFilasTests {

    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return cal
    }()

    private func dia(_ m: Int, _ d: Int, hora: Int = 10) -> Date {
        Self.calendario.date(from: DateComponents(year: 2026, month: m, day: d, hour: hora)) ?? .distantPast
    }

    /// Cada dólar vale 3.
    private struct TresPorDolar: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount * 3 }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount * 3 }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount * 3, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount * 3, .exact) }
    }

    private func linea(_ persona: String, _ centimos: Int, divisa: String = "PEN", fecha: Date, sinFecha: Bool = false)
        -> PrestamosLogic.LineaFlujo {
        PrestamosLogic.LineaFlujo(
            id: UUID(), persona: persona, sentido: centimos > 0 ? .lePreste : .mePresto, centimos: centimos,
            divisa: divisa, fecha: fecha, sinFecha: sinFecha)
    }

    private func filas(_ lineas: [PrestamosLogic.LineaFlujo], enElSaldo: Set<UUID> = []) -> [PrestamosEnFlujo.Fila] {
        PrestamosEnFlujo.filas(
            lineas, divisa: "PEN", converter: TresPorDolar(), ahora: dia(12, 15), hasta: dia(12, 31, hora: 23),
            enElSaldo: enElSaldo, calendar: Self.calendario)
    }

    @Test func porDia_yLoSinFechaAlFinal() {
        let resultado = filas([
            linea("Ana", 10_000, fecha: dia(12, 31), sinFecha: true),
            linea("Beto", 20_000, fecha: dia(12, 28)),
            linea("mamá", -30_000, fecha: dia(12, 20)),
        ])
        #expect(resultado.map(\.persona) == ["mamá", "Beto", "Ana"])
        #expect(resultado.map(\.cuenta) == [true, true, false])
        #expect(resultado.map(\.sale) == [300, 0, 0])
        #expect(resultado.map(\.entra) == [0, 200, 100])
    }

    @Test func enOtraDivisa_seConvierteYVaAproximado() {
        let resultado = filas([linea("Beto", 10_000, divisa: "USD", fecha: dia(12, 28))])
        #expect(resultado.map(\.importe) == [300])
        #expect(resultado.map(\.esAproximado) == [true])
    }

    @Test func dicenSiElSaldoYaLasCuenta() {
        let dentro = linea("Beto", 10_000, fecha: dia(12, 28)), fuera = linea("Ana", 10_000, fecha: dia(12, 29))
        #expect(filas([dentro, fuera], enElSaldo: [dentro.id]).map(\.yaEnElSaldo) == [true, false])
    }

    /// La pantalla pinta las filas en los dos lados, con fecha y sin ella.
    @Test func laPantallaPintaLosDosLados() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let vista = try String(contentsOf: root.appending(
            path: "Yala/App/Views/Reports/CashFlow/CashFlowMonthDetailView.swift"), encoding: .utf8)
        for llamada in ["loanRows(.lePreste, dated: true)", "loanRows(.lePreste, dated: false)",
                        "loanRows(.mePresto, dated: true)", "loanRows(.mePresto, dated: false)"] {
            #expect(vista.components(separatedBy: llamada).count == 2, "Falta \(llamada)")
        }
    }
}
