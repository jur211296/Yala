//
//  PagoSemanalVariosDiasTests.swift
//  YalaTests
//
//  Lote nocturno A de 2.3.1 · un pago semanal de lunes y jueves avanzaba de lunes en lunes: `advanceToNextDueDate`
//  sumaba semanas enteras sin mirar los días elegidos, y solo el lunes dejaba pendiente y aviso. Ahora avanza al
//  siguiente día elegido con la regla de `ScheduledPaymentDateCalculator.weeklyDates`, y la vuelta atrás de
//  `ScheduledDraftOccurrenceLogic` sigue reconociendo cada día como ocurrencia.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote nocturno A · un pago de lunes y jueves vence en sus dos días")
@MainActor
struct PagoSemanalVariosDiasTests {

    private func calendar(firstWeekday: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    private func day(_ calendar: Calendar, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        // Una fecha gregoriana completa siempre resuelve; si no, `distantPast` pone en rojo cualquier comparación.
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    /// Lunes 7-dic-2026, pago de lunes (2) y jueves (5).
    @Test("Cada semana: lunes → jueves → lunes, con la hora intacta")
    func cadaSemana_vaPorSusDias() throws {
        let cal = calendar(firstWeekday: 2)
        let lunes = day(cal, 12, 7)
        let jueves = try #require(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: lunes, selectedWeekdays: "2,5", interval: 1, calendar: cal))
        #expect(jueves == day(cal, 12, 10))
        let siguienteLunes = try #require(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: jueves, selectedWeekdays: "2,5", interval: 1, calendar: cal))
        #expect(siguienteLunes == day(cal, 12, 14))
    }

    @Test("Cada dos semanas: el jueves de la misma semana y luego el lunes de dos semanas después",
          arguments: [1, 2])
    func cadaDosSemanas_saltaLaSemanaQueNoToca(firstWeekday: Int) throws {
        let cal = calendar(firstWeekday: firstWeekday)
        let lunes = day(cal, 12, 7)
        let jueves = try #require(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: lunes, selectedWeekdays: "2,5", interval: 2, calendar: cal))
        #expect(jueves == day(cal, 12, 10))
        let lunesQueToca = try #require(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: jueves, selectedWeekdays: "2,5", interval: 2, calendar: cal))
        #expect(lunesQueToca == day(cal, 12, 21), "El lunes 14 cae en la semana que no toca.")
    }

    @Test("Con un solo día elegido no cambia nada: el paso de semanas de siempre")
    func unSoloDia_devuelveNil() {
        let cal = calendar(firstWeekday: 2)
        #expect(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: day(cal, 12, 7), selectedWeekdays: "2", interval: 1, calendar: cal) == nil)
        #expect(ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: day(cal, 12, 7), selectedWeekdays: nil, interval: 1, calendar: cal) == nil)
    }

    @Test("Lo que pinta el calendario de Planificación y lo que avanza el pago son los mismos días")
    func coincideConElCalendario() throws {
        let cal = calendar(firstWeekday: 2)
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 2,
            nextDueDate: day(cal, 12, 7), createdAt: day(cal, 11, 1), endDate: nil, dayOfMonth: nil,
            selectedWeekdays: "2,5", yearlyMonth: nil, yearlyDay: nil, today: day(cal, 12, 1))
        let pintados = ScheduledPaymentDateCalculator.paymentDatesInMonth(
            params: params, month: day(cal, 12, 1), calendar: cal).map { cal.startOfDay(for: $0) }
        var avanzados: [Date] = [cal.startOfDay(for: day(cal, 12, 7))]
        var puntero = day(cal, 12, 7)
        while let next = ScheduledPaymentDateCalculator.nextMultiWeekdayDate(
            after: puntero, selectedWeekdays: "2,5", interval: 2, calendar: cal),
              cal.component(.month, from: next) == 12 {
            avanzados.append(cal.startOfDay(for: next))
            puntero = next
        }
        #expect(avanzados == pintados.filter { $0 >= cal.startOfDay(for: day(cal, 12, 7)) })
    }

    @Test("El pago avanza del lunes al jueves y la vuelta atrás reconoce el lunes")
    func elServicioAvanzaAlJueves() throws {
        let cal = Calendar.current
        let lunes = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9)))
        let payment = ScheduledPayment(name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: "weekly",
                                       recurrenceInterval: 1, nextDueDate: lunes, selectedWeekdays: "2,5")
        ScheduledPaymentDraftService.advanceToNextDueDate(payment: payment)
        #expect(cal.component(.weekday, from: payment.nextDueDate) == 5, "Del lunes debe ir al jueves, no al otro lunes.")
        #expect(cal.dateComponents([.day], from: lunes, to: payment.nextDueDate).day == 3)
        #expect(ScheduledDraftOccurrenceLogic.isOccurrence(
            lunes, before: payment.nextDueDate, schedule: payment.occurrenceSchedule, calendar: cal),
                "El lunes atrasado tiene que seguir siendo una ocurrencia del pago.")

        ScheduledPaymentDraftService.advanceToNextDueDate(payment: payment)
        #expect(cal.dateComponents([.day], from: lunes, to: payment.nextDueDate).day == 7)
    }

    @Test("Un pago de un solo día sigue avanzando una semana")
    func unSoloDia_avanzaUnaSemana() throws {
        let cal = Calendar.current
        let lunes = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9)))
        let payment = ScheduledPayment(name: "Gym", amount: 40, currencyCode: "PEN", recurrenceType: "weekly",
                                       recurrenceInterval: 1, nextDueDate: lunes, selectedWeekdays: "2")
        ScheduledPaymentDraftService.advanceToNextDueDate(payment: payment)
        #expect(cal.dateComponents([.day], from: lunes, to: payment.nextDueDate).day == 7)
    }
}
