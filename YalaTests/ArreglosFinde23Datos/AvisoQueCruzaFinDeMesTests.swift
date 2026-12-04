//
//  AvisoQueCruzaFinDeMesTests.swift
//  YalaTests
//
//  Lote «Arreglos 2.3 (1 de 3)». El aviso «N días antes» de un pago planificado buscaba la fecha solo en el mes de HOY:
//  el 30 de noviembre no veía el pago del 1 de diciembre y su aviso «1 día antes» no salía. Ahora se busca en el mes de
//  la fecha avisada (`ScheduledPaymentUpcomingNoticeLogic.dueDates`). Fechas fijas, calendario de Lima.
//

import Foundation
import Testing
@testable import Yala

@Suite("Arreglos 2.3 · aviso «N días antes» que cruza el fin de mes")
struct AvisoQueCruzaFinDeMesTests {

    private static let lima: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return calendar
    }()

    private static func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 9) -> Date {
        lima.date(from: DateComponents(year: y, month: m, day: d, hour: hour)) ?? .distantPast
    }

    private static func monthly(day: Int, anchor: Date, createdAt: Date) -> ScheduledPaymentDateCalculator.PaymentParams {
        .init(isRecurring: true, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1,
              nextDueDate: anchor, createdAt: createdAt, endDate: nil, dayOfMonth: day,
              selectedWeekdays: nil, yearlyMonth: nil, yearlyDay: nil)
    }

    private static func dueDates(_ params: ScheduledPaymentDateCalculator.PaymentParams, daysBefore: Int, today: Date) -> [Date] {
        ScheduledPaymentUpcomingNoticeLogic.dueDates(params: params, daysBefore: daysBefore, today: today, calendar: lima)
    }

    @Test func treintaDeNoviembre_avisaDelPagoDelUnoDeDiciembre() {
        let params = Self.monthly(day: 1, anchor: Self.date(2026, 11, 1), createdAt: Self.date(2026, 6, 1))
        let dates = Self.dueDates(params, daysBefore: 1, today: Self.date(2026, 11, 30, hour: 20))
        #expect(dates.count == 1)
        #expect(dates.first.map { Self.lima.isDate($0, inSameDayAs: Self.date(2026, 12, 1)) } == true)
    }

    @Test func treintaYUnoDeDiciembre_avisaDelUnoDeEneroDelAnoSiguiente() {
        let params = Self.monthly(day: 1, anchor: Self.date(2026, 11, 1), createdAt: Self.date(2026, 6, 1))
        let dates = Self.dueDates(params, daysBefore: 1, today: Self.date(2026, 12, 31))
        #expect(dates.map { Self.lima.component(.month, from: $0) } == [1])
        #expect(dates.map { Self.lima.component(.year, from: $0) } == [2027])
    }

    @Test func veintiochoDeFebrero_avisaTresDiasAntesDelTresDeMarzo() {
        // 2027 no es bisiesto: del 28-feb al 3-mar hay 3 días.
        let params = Self.monthly(day: 3, anchor: Self.date(2027, 1, 3), createdAt: Self.date(2026, 6, 1))
        let dates = Self.dueDates(params, daysBefore: 3, today: Self.date(2027, 2, 28))
        #expect(dates.count == 1)
        #expect(dates.first.map { Self.lima.isDate($0, inSameDayAs: Self.date(2027, 3, 3)) } == true)
    }

    @Test func veintiseisDeFebrero_avisaTresDiasAntesDelUnoDeMarzo() {
        let params = Self.monthly(day: 1, anchor: Self.date(2027, 1, 1), createdAt: Self.date(2026, 6, 1))
        let dates = Self.dueDates(params, daysBefore: 3, today: Self.date(2027, 2, 26))
        #expect(dates.count == 1)
        #expect(dates.first.map { Self.lima.component(.month, from: $0) } == 3)
    }

    @Test func dentroDelMes_sigueAvisandoComoAntes_yNoDuplica() {
        let params = Self.monthly(day: 25, anchor: Self.date(2026, 11, 25), createdAt: Self.date(2026, 6, 1))
        #expect(Self.dueDates(params, daysBefore: 5, today: Self.date(2026, 11, 20)).count == 1)
        // Un día antes o después del aviso, nada: solo sale el día exacto.
        #expect(Self.dueDates(params, daysBefore: 5, today: Self.date(2026, 11, 19)).isEmpty)
        #expect(Self.dueDates(params, daysBefore: 5, today: Self.date(2026, 11, 21)).isEmpty)
    }

    @Test func cadaDiaDeDosSemanas_daUnSoloAvisoPorPago_yCruzaElMes() {
        // Pago semanal de los lunes (weekday 2). Del 24-nov al 7-dic, con aviso 2 días antes: avisan los sábados 28-nov
        // (lunes 30-nov) y 5-dic (lunes 7-dic); ningún día da dos fechas, y el 5-dic mira diciembre.
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            nextDueDate: Self.date(2026, 11, 2), createdAt: Self.date(2026, 6, 1), endDate: nil, dayOfMonth: nil,
            selectedWeekdays: "2", yearlyMonth: nil, yearlyDay: nil)
        var avisos: [Int] = []
        for offset in 0..<14 {
            let today = Self.lima.date(byAdding: .day, value: offset, to: Self.date(2026, 11, 24)) ?? .distantPast
            let dates = Self.dueDates(params, daysBefore: 2, today: today)
            #expect(dates.count <= 1)
            if !dates.isEmpty { avisos.append(Self.lima.component(.day, from: today)) }
        }
        #expect(avisos == [28, 5])
        // Y cruzando el mes: el sábado 31-jul-2027 avisa del lunes 2-ago.
        #expect(Self.dueDates(params, daysBefore: 2, today: Self.date(2027, 7, 31)).count == 1)
    }

    @Test func pagoDeUnaVezDelUnoDeDiciembre_avisaElTreintaDeNoviembre() {
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: false, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1,
            nextDueDate: Self.date(2026, 12, 1, hour: 0), createdAt: Self.date(2026, 11, 10), endDate: nil,
            dayOfMonth: nil, selectedWeekdays: nil, yearlyMonth: nil, yearlyDay: nil)
        #expect(Self.dueDates(params, daysBefore: 1, today: Self.date(2026, 11, 30)).count == 1)
    }

    /// Desde el 29-nov-2026 el tope es 30 (la antelación más larga del editor); 14 y 30 avisan y los fija
    /// `AvisosCatorceYTreintaDiasTests`. Aquí queda lo que sigue fuera: más de 30 y el cero.
    @Test func antelacionFueraDelTope_noAvisa_comoAntes() {
        let params = Self.monthly(day: 15, anchor: Self.date(2026, 12, 15), createdAt: Self.date(2026, 6, 1))
        #expect(Self.dueDates(params, daysBefore: 31, today: Self.date(2026, 11, 14)).isEmpty)
        #expect(Self.dueDates(params, daysBefore: 0, today: Self.date(2026, 12, 15)).isEmpty)
    }

    /// El servicio usa la lógica y lee lo pagado del mes de la fecha avisada, no del de hoy.
    @Test func elServicio_usaLaLogica_yLeeLoPagadoDelMesDeLaFecha() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Services/ScheduledPaymentNotificationService.swift")
        let source = try String(contentsOf: url, encoding: .utf8)
        let start = try #require(source.range(of: "private func notifyUpcomingPayments("))
        let end = try #require(source.range(of: "/// Notify OVERDUE payments", range: start.upperBound..<source.endIndex))
        let body = String(source[start.upperBound..<end.lowerBound])
        #expect(body.contains("ScheduledPaymentUpcomingNoticeLogic.dueDates("))
        #expect(!body.contains("paymentDatesInMonth("))
        #expect(body.contains("loadPaidStatus("))
        #expect(body.contains("month: date"))
    }
}
