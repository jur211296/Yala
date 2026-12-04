//
//  AvisosCatorceYTreintaDiasTests.swift
//  YalaTests
//
//  Arreglos chicos (29-nov-2026), punto 1. El editor de un pago ofrece avisar 14 y 30 días antes, y esas opciones se
//  guardaban pero nunca avisaban: `ScheduledPaymentUpcomingNoticeLogic` tenía un tope de 7 días. Ahora el tope es la
//  antelación más larga del editor y el aviso sale justo ese día, ni antes ni después. Fechas fijas, calendario de Lima.
//

import Foundation
import Testing
@testable import Yala

@Suite("Arreglos chicos · avisos de un pago a 14 y 30 días")
struct AvisosCatorceYTreintaDiasTests {

    private static let lima: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return calendar
    }()

    private static func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date {
        lima.date(from: DateComponents(year: y, month: m, day: d, hour: hour)) ?? .distantPast
    }

    private static func monthly(day: Int, anchor: Date) -> ScheduledPaymentDateCalculator.PaymentParams {
        .init(isRecurring: true, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1,
              nextDueDate: anchor, createdAt: date(2026, 6, 1), endDate: nil, dayOfMonth: day,
              selectedWeekdays: nil, yearlyMonth: nil, yearlyDay: nil)
    }

    private static func dueDates(_ params: ScheduledPaymentDateCalculator.PaymentParams, daysBefore: Int, today: Date) -> [Date] {
        ScheduledPaymentUpcomingNoticeLogic.dueDates(params: params, daysBefore: daysBefore, today: today, calendar: lima)
    }

    /// Recorre `dias` días desde `desde` y devuelve los días (del mes) en que el aviso sale.
    private static func diasConAviso(
        _ params: ScheduledPaymentDateCalculator.PaymentParams, daysBefore: Int, desde: Date, dias: Int
    ) -> [Date] {
        (0..<dias).compactMap { offset -> Date? in
            guard let today = lima.date(byAdding: .day, value: offset, to: desde) else { return nil }
            let dates = dueDates(params, daysBefore: daysBefore, today: today)
            #expect(dates.count <= 1, "un día no puede dar dos avisos del mismo pago")
            return dates.isEmpty ? nil : today
        }
    }

    @Test func catorceDiasAntes_avisaEseDia_ySoloEseDia() {
        // Pago del 15 de diciembre: el aviso «14 días antes» sale el 1 de diciembre.
        let params = Self.monthly(day: 15, anchor: Self.date(2026, 12, 15))
        let dias = Self.diasConAviso(params, daysBefore: 14, desde: Self.date(2026, 11, 20), dias: 20)
        #expect(dias.count == 1)
        #expect(dias.first.map { Self.lima.isDate($0, inSameDayAs: Self.date(2026, 12, 1)) } == true)
        let fechaAvisada = Self.dueDates(params, daysBefore: 14, today: Self.date(2026, 12, 1)).first
        #expect(fechaAvisada.map { Self.lima.isDate($0, inSameDayAs: Self.date(2026, 12, 15)) } == true)
    }

    @Test func treintaDiasAntes_avisaEseDia_yCruzaElMes() {
        // Pago del 10 de enero de 2027: «30 días antes» es el 11 de diciembre, que mira enero (otro mes y otro año).
        let params = Self.monthly(day: 10, anchor: Self.date(2026, 12, 10))
        let dias = Self.diasConAviso(params, daysBefore: 30, desde: Self.date(2026, 12, 1), dias: 20)
        #expect(dias.count == 1)
        #expect(dias.first.map { Self.lima.isDate($0, inSameDayAs: Self.date(2026, 12, 11)) } == true)
        let fechaAvisada = Self.dueDates(params, daysBefore: 30, today: Self.date(2026, 12, 11)).first
        #expect(fechaAvisada.map { Self.lima.component(.year, from: $0) } == 2027)
        #expect(fechaAvisada.map { Self.lima.component(.month, from: $0) } == 1)
        #expect(fechaAvisada.map { Self.lima.component(.day, from: $0) } == 10)
    }

    @Test func treintaDiasAntes_conFebreroEnMedio() {
        // Pago del 15 de marzo de 2027 (febrero de 28 días): 30 días antes es el 13 de febrero.
        let params = Self.monthly(day: 15, anchor: Self.date(2027, 1, 15))
        let dias = Self.diasConAviso(params, daysBefore: 30, desde: Self.date(2027, 2, 1), dias: 28)
        #expect(dias.map { Self.lima.component(.day, from: $0) } == [13])
    }

    @Test func pagoDeUnaVez_aCatorceYTreintaDias() {
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: false, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1,
            nextDueDate: Self.date(2027, 1, 20, hour: 0), createdAt: Self.date(2026, 11, 1), endDate: nil,
            dayOfMonth: nil, selectedWeekdays: nil, yearlyMonth: nil, yearlyDay: nil)
        #expect(Self.dueDates(params, daysBefore: 14, today: Self.date(2027, 1, 6)).count == 1)
        #expect(Self.dueDates(params, daysBefore: 30, today: Self.date(2026, 12, 21)).count == 1)
        #expect(Self.dueDates(params, daysBefore: 30, today: Self.date(2026, 12, 20)).isEmpty)
    }

    @Test func pagoSemanal_aCatorceDias_unAvisoPorSemana() {
        // Lunes (weekday 2). Con 14 días de antelación sale un aviso cada sábado-de-dos-semanas-antes: uno por lunes.
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            nextDueDate: Self.date(2026, 11, 2), createdAt: Self.date(2026, 6, 1), endDate: nil, dayOfMonth: nil,
            selectedWeekdays: "2", yearlyMonth: nil, yearlyDay: nil)
        let dias = Self.diasConAviso(params, daysBefore: 14, desde: Self.date(2026, 11, 23), dias: 21)
        // Los avisos caen en lunes también (14 días = dos semanas exactas).
        #expect(dias.count == 3)
        #expect(dias.allSatisfy { Self.lima.component(.weekday, from: $0) == 2 })
    }

    /// Toda antelación que ofrece el editor tiene que caber bajo el tope: si alguien añade «60» al picker sin subirlo,
    /// volvería exactamente este bug.
    @Test func todasLasOpcionesDelEditor_cabenBajoElTope() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Views/Planning/ScheduledPaymentEditorView.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        let start = try #require(source.range(of: "selection: $notifyDaysBefore"))
        let end = try #require(source.range(of: ".labelsHidden()", range: start.upperBound..<source.endIndex))
        let picker = String(source[start.upperBound..<end.lowerBound])
        let regex = try Regex(#"\.tag\((\d+)\)"#)
        let tags = picker.matches(of: regex).compactMap { Int(String($0.output[1].substring ?? "")) }
        #expect(tags.contains(14))
        #expect(tags.contains(30))
        #expect((tags.max() ?? 0) <= ScheduledPaymentUpcomingNoticeLogic.maxDaysBefore)
    }
}
