//
//  GastoDelMesHastaHoyTests.swift
//  YalaTests
//
//  «Tu gasto del mes» cuenta hasta hoy, como la web (PANEL-11; decisión de Jürgen del 2026-12-29). El gemelo de la web es
//  `webapp/test/panel-tarjetas.test.ts`.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Paridad del Panel · Tu gasto del mes hasta hoy", .serialized)
struct GastoDelMesHastaHoyTests {

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }()

    private static func date(_ day: Int, hour: Int = 12, month: Int = 12, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    /// El ejemplo del ticket: el 29 registras un gasto de 200 con fecha 31. No suma el 29 ni el 30; el 31, sí.
    @Test(arguments: [(29, 50.0), (30, 50.0), (31, 250.0)])
    func loDeLosProximosDias_noSumaHastaQueLlega(hoy: Int, esperado: Double) throws {
        let context = try makeTestContext()
        let comida = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
        let bcp = Account(
            name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "building.columns", type: "checking")
        context.insert(comida)
        context.insert(bcp)
        let gastos = [(-50.0, Self.date(29)), (-200.0, Self.date(31))].map { importe, dia in
            TransactionItem(
                date: dia, amount: importe, currencyCode: "PEN", note: "Wong", category: comida, account: bcp,
                amountInPreferredCurrency: importe, preferredCurrencyCode: "PEN")
        }
        gastos.forEach(context.insert)
        try context.save()

        let mes = try #require(GastoDelMesCalculo.mes(de: Self.date(hoy), calendar: Self.calendar))
        let resultado = GastoDelMesCalculo.calcular(
            movimientos: gastos, mes: mes,
            cuentasElegibles: GastoDelMesCalculo.cuentasElegibles([bcp], incluidas: [], excluidas: []), divisa: "PEN")
        #expect(abs(resultado.total - esperado) < 0.001)
    }

    @Test func elMes_vaDelDia1AlFinalDeHoy() throws {
        let mes = try #require(GastoDelMesCalculo.mes(de: Self.date(29, hour: 9), calendar: Self.calendar))
        #expect(mes.start == Self.date(1, hour: 0))
        #expect(mes.contains(Self.date(29, hour: 23)), "lo de hoy más tarde cuenta")
        #expect(!mes.contains(Self.date(30, hour: 0)), "mañana a medianoche, no")
    }

    @Test func elPrimerDiaDelMes_soloCuentaEseDia() throws {
        let mes = try #require(
            GastoDelMesCalculo.mes(de: Self.date(1, hour: 0, month: 1, year: 2027), calendar: Self.calendar))
        #expect(mes.start == Self.date(1, hour: 0, month: 1, year: 2027))
        #expect(mes.end == Self.date(2, hour: 0, month: 1, year: 2027).addingTimeInterval(-1))
    }
}
