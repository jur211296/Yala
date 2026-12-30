//
//  ParidadPagosFechasTests.swift
//  YalaTests
//
//  Paridad app y web, pagos planificados (YAL-823). Los mismos ejemplos y las mismas fechas que
//  `webapp/test/paridad-pagos/fechas.test.ts`: si uno de los dos cambia, el otro lo dice.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct ParidadPagosFechasTests {

    /// Lima con la semana del teléfono en domingo, como en Perú: el cálculo no debe mirarla.
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        calendar.firstWeekday = 1
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(Self.calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func params(
        type: String, interval: Int = 1, next: Date, dayOfMonth: Int? = nil, weekdays: String? = nil,
        start: Date? = nil, today: Date = .now, linked: ((Date) -> Bool)? = nil, firstWeekday: Int = 2
    ) -> ScheduledPaymentDateCalculator.PaymentParams {
        .init(isRecurring: true, recurrenceType: type, recurrenceInterval: interval, nextDueDate: next,
              createdAt: .distantPast, endDate: nil, dayOfMonth: dayOfMonth, selectedWeekdays: weekdays,
              yearlyMonth: nil, yearlyDay: nil, startDate: start, today: today, hasLinkedTransactionOn: linked,
              firstWeekday: firstWeekday)
    }

    private func days(_ params: ScheduledPaymentDateCalculator.PaymentParams, _ month: Date) -> [Int] {
        ScheduledPaymentDateCalculator.paymentDatesInMonth(params: params, month: month, calendar: Self.calendar)
            .map { Self.calendar.component(.day, from: $0) }
    }

    // MARK: - PAGO-08

    @Test("Cada 2 semanas, domingo y miércoles: manda la semana de Yala, no la del teléfono",
          arguments: [(2, [3, 13, 17, 27, 31]), (1, [10, 13, 24, 27])])
    func cadaDosSemanasConDomingo(firstWeekday: Int, esperado: [Int]) throws {
        let pago = params(type: "weekly", interval: 2, next: try day(2026, 12, 30), weekdays: "1,4", firstWeekday: firstWeekday)
        #expect(days(pago, try day(2027, 1, 1)) == esperado)
    }

    @Test("Sin decir la semana, es la del ajuste de Yala")
    func laSemanaPorDefectoEsLaDeYala() throws {
        let pago = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true, recurrenceType: "weekly", recurrenceInterval: 2, nextDueDate: try day(2026, 12, 30),
            createdAt: .distantPast, endDate: nil, dayOfMonth: nil, selectedWeekdays: "1,4", yearlyMonth: nil, yearlyDay: nil)
        #expect(pago.firstWeekday == userConfiguredCalendar().firstWeekday)
    }

    @Test("Avanzar de una fecha a la siguiente recorre las mismas que el calendario")
    func avanzarSigueElMismoCalendario() throws {
        var fecha = try day(2026, 12, 30)
        var recorridas: [Int] = []
        for _ in 0..<5 {
            fecha = try #require(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
                after: fecha, selectedWeekdays: "1,4", interval: 2, calendar: Self.calendar, firstWeekday: 2))
            recorridas.append(Self.calendar.component(.day, from: fecha))
        }
        #expect(recorridas == [3, 13, 17, 27, 31])
    }

    @Test("Y la vuelta atrás de un borrador atrasado, también")
    func laVueltaAtrasSigueElMismoCalendario() throws {
        let agenda = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: "weekly", recurrenceInterval: 2, dayOfMonth: nil,
            nextDueDate: try day(2027, 1, 13), lastPaidDate: nil, selectedWeekdays: "1,4")
        let esOcurrencia = { (fecha: Date, semana: Int) in
            ScheduledDraftOccurrenceLogic.isOccurrence(
                fecha, before: agenda.nextDueDate, schedule: agenda, calendar: Self.calendar, firstWeekday: semana)
        }
        #expect(esOcurrencia(try day(2027, 1, 3), 2))
        #expect(!esOcurrencia(try day(2027, 1, 3), 1))
        #expect(esOcurrencia(try day(2026, 12, 30), 2))
    }

    @Test("Un adelanto en un día que no toca avanza la próxima fecha: no se lee como un atrasado")
    func unAdelantoAvanza() throws {
        // Semana en lunes: tras el 3-ene toca el 13-ene. El domingo 10 no toca, así que lo fechado ahí es el adelanto del 13.
        let agenda = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: "weekly", recurrenceInterval: 2, dayOfMonth: nil,
            nextDueDate: try day(2027, 1, 13), lastPaidDate: nil, selectedWeekdays: "1,4")
        #expect(!ScheduledDraftOccurrenceLogic.isOccurrence(
            try day(2027, 1, 10), before: agenda.nextDueDate, schedule: agenda, calendar: Self.calendar, firstWeekday: 2))
        let siguiente = ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: agenda.nextDueDate, selectedWeekdays: "1,4", interval: 2, calendar: Self.calendar, firstWeekday: 2)
        #expect(siguiente == (try day(2027, 1, 17)))
    }

    // MARK: - PAGO-01, PAGO-03 y PAGO-18: lo que la web copia de la app

    @Test("Un pago que empieza el 29 de enero no sale el 29 de diciembre; con un registro enlazado, sí")
    func empiezaMasAdelante() throws {
        let hoy = try day(2026, 12, 29)
        let inicio = try day(2027, 1, 29)
        #expect(days(params(type: "monthly", next: inicio, dayOfMonth: 29, start: inicio, today: hoy), hoy).isEmpty)
        #expect(days(params(type: "monthly", next: inicio, dayOfMonth: 29, start: inicio, today: hoy, linked: { _ in true }), hoy) == [29])
    }

    @Test("Un pago del 31 con próxima fecha 28 de febrero vuelve al 31 en marzo")
    func elDia31SeConserva() throws {
        let pago = params(type: "monthly", next: try day(2027, 2, 28), dayOfMonth: 31)
        #expect(days(pago, try day(2027, 3, 1)) == [31])
        #expect(days(pago, try day(2027, 4, 1)) == [30])
    }

    @Test("El primer vencimiento sale de los días elegidos, no de la fecha de inicio")
    func primerVencimiento() throws {
        let inicio = try day(2027, 2, 10)
        let mensual = ScheduledPaymentEditorViewModel.firstDueDate(
            start: inicio, recurrenceType: .monthly, recurrenceInterval: 1, dayOfMonth: 31, weekdays: "",
            yearlyMonth: nil, yearlyDay: nil, endDate: nil, calendar: Self.calendar)
        let semanal = ScheduledPaymentEditorViewModel.firstDueDate(
            start: inicio, recurrenceType: .weekly, recurrenceInterval: 1, dayOfMonth: nil, weekdays: "2,5",
            yearlyMonth: nil, yearlyDay: nil, endDate: nil, calendar: Self.calendar)
        #expect(mensual == (try day(2027, 2, 28)))
        #expect(semanal == (try day(2027, 2, 11)))
    }
}
