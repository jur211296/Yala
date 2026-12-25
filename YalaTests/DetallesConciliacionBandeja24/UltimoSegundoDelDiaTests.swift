//
//  UltimoSegundoDelDiaTests.swift
//  YalaTests
//
//  Un gasto apuntado entre las 23:59:59 y la medianoche no caía en ningún período (card YAL-747): los períodos cierran a las
//  23:59:59 en punto y el siguiente empieza a las 00:00. Se guarda a las 23:59:59.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct UltimoSegundoDelDiaTests {

    private static let calendario = Calendar.current

    /// El 30 de noviembre de 2026, el último día del mes, a esa hora y con esa fracción.
    private static func hora(_ h: Int, _ m: Int, _ s: Int, fraccion: Double = 0) throws -> Date {
        try #require(calendario.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: h, minute: m, second: s)))
            .addingTimeInterval(fraccion)
    }
    private static func medianoche() throws -> Date {
        try #require(calendario.date(from: DateComponents(year: 2026, month: 12, day: 1)))
    }

    @Test("Solo se mueve lo que cae después de las 23:59:59 en punto")
    func soloElUltimoSegundo() throws {
        let cierre = try Self.hora(23, 59, 59)
        for fraccion in [0.001, 0.5, 0.999] {
            #expect(FechaDeRegistro.guardable(cierre.addingTimeInterval(fraccion)) == cierre)
        }
        let iguales = [cierre, try Self.hora(23, 59, 58, fraccion: 0.9), try Self.hora(12, 30, 15, fraccion: 0.25),
                       try Self.hora(0, 0, 0), try Self.medianoche()]
        for igual in iguales {
            #expect(FechaDeRegistro.guardable(igual) == igual)
        }
    }

    @Test("Los días del cambio de hora, que miden 23 y 25 horas, también")
    func conCambioDeHora() throws {
        var madrid = Calendar(identifier: .gregorian)
        madrid.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        for (mes, dia) in [(3, 29), (10, 25)] {
            let cierre = try #require(madrid.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: 23, minute: 59, second: 59)))
            #expect(FechaDeRegistro.guardable(cierre.addingTimeInterval(0.7), calendar: madrid) == cierre)
            #expect(FechaDeRegistro.guardable(cierre.addingTimeInterval(1), calendar: madrid) == cierre.addingTimeInterval(1))
        }
    }

    // Mutante: `self.date = date` en el `init` → 0 períodos.
    @Test("El gasto cae en un período y solo en uno, y lo de medianoche tampoco se cuenta dos veces")
    func enUnSoloPeriodo() throws {
        let tarde = TransactionItem(date: try Self.hora(23, 59, 59, fraccion: 0.5), amount: -100, currencyCode: "PEN")
        let deMedianoche = TransactionItem(date: try Self.medianoche(), amount: -50, currencyCode: "PEN")
        let ahora = try Self.medianoche().addingTimeInterval(12 * 3_600)
        let noviembre = DetailPeriod.lastMonth.dateInterval(now: ahora)
        let diciembre = DetailPeriod.thisMonth.dateInterval(now: ahora)
        #expect(noviembre.contains(tarde.date) && !diciembre.contains(tarde.date))
        #expect(diciembre.contains(deMedianoche.date) && !noviembre.contains(deMedianoche.date))
        // El mismo día, con la hora de ahora: «Hoy», «Este mes», «Todo el tiempo».
        let enElSegundo = try Self.hora(23, 59, 59, fraccion: 0.6)
        for periodo in [DetailPeriod.thisWeek, .last7Days, .last30Days, .thisMonth, .thisYear, .allTime] {
            #expect(periodo.dateInterval(now: enElSegundo).contains(tarde.date), "\(periodo)")
        }
        let gasto = SplitExpense(amount: 100, currencyCode: "PEN", date: try Self.hora(23, 59, 59, fraccion: 0.5))
        #expect(noviembre.contains(gasto.date))
    }

    /// Los sitios que escriben la fecha de un registro ya creado: sin el ajuste, editar o sincronizar con el grupo devolvía la
    /// fracción que quitó el `init`.
    @Test("Quien cambia la fecha de un registro la guarda ajustada")
    func losQueLaEscriben() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for (fichero, veces) in [("Yala/App/ViewModels/NewTransactionViewModel.swift", 3), ("Yala/Services/Groups/GroupTransactionBridge.swift", 4),
                                 ("Yala/Services/Groups/GroupTransactionBridge+SplitLines.swift", 2),
                                 ("Yala/Services/Groups/GroupTransactionBridge+Receivables.swift", 1),
                                 ("Yala/Services/Groups/GroupExpenseService.swift", 1), ("Yala/Models/TransactionItem.swift", 1),
                                 ("Yala/Models/SplitExpense.swift", 1)] {
            let codigo = try String(contentsOf: raiz.appendingPathComponent(fichero), encoding: .utf8)
            #expect(codigo.components(separatedBy: "FechaDeRegistro.guardable(").count - 1 == veces, "\(fichero)")
            #expect(!codigo.contains(".date = expense.date\n") && !codigo.contains("ransaction.date = transactionDate\n"), "\(fichero)")
        }
    }
}
