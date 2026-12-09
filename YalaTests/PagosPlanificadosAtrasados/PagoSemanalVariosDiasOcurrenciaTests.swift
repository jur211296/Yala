//
//  PagoSemanalVariosDiasOcurrenciaTests.swift
//  YalaTests
//
//  Hallazgo de cierres de 2.3.1 · el cálculo de qué ocurrencia retiene un pendiente no conocía los días elegidos de un
//  pago semanal de varios días: con un pago de lunes y jueves, un pendiente atrasado de un jueves («Pagar ahora» o la
//  Bandeja lo fechan en cualquier día del calendario) se leía como de la próxima fecha. Descartarlo saltaba el lunes,
//  aprobarlo adelantaba la próxima fecha y el barrido lo archivaba por el salto de otro día.
//
//  Lógica pura, sin contexto: el calendario sale de un `ScheduledPayment` en memoria (`occurrenceSchedule`).
//

import Foundation
import Testing
@testable import Yala

@Suite("Pagos planificados · un pago semanal de varios días lee el pendiente atrasado de su día")
struct PagoSemanalVariosDiasOcurrenciaTests {

    private let calendar = Calendar.current

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    /// Lunes y jueves (`2,5`: domingo es 1). Próxima fecha: lunes 7 de diciembre de 2026.
    private func lunesYJueves(interval: Int = 1, weekdays: String = "2,5") throws -> ScheduledDraftOccurrenceLogic.Schedule {
        ScheduledPayment(
            name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: RecurrenceType.weekly.rawValue,
            recurrenceInterval: interval, nextDueDate: try day(2026, 12, 7), selectedWeekdays: weekdays
        ).occurrenceSchedule
    }

    @Test func elJuevesAtrasadoRetieneSuPropiaOcurrencia() throws {
        let thursday = try day(2026, 12, 3)
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: thursday, schedule: try lunesYJueves()) == thursday,
                "El jueves 3 se leía como el lunes 7, la próxima fecha.")
    }

    @Test func descartarElJuevesAtrasado_saltaElJueves() throws {
        let thursday = try day(2026, 12, 3)
        #expect(ScheduledDraftOccurrenceLogic.occurrenceToSkipOnDismiss(
            draftDate: thursday, schedule: try lunesYJueves()) == thursday,
                "Descartar el jueves saltaba el lunes 7.")
    }

    @Test func aprobarElJuevesAtrasado_noAdelantaLaProximaFecha() throws {
        #expect(!ScheduledDraftOccurrenceLogic.approvalAdvancesPointer(
            draftDate: try day(2026, 12, 3), schedule: try lunesYJueves(), isAccountedFor: { _ in false }),
                "Aprobar el jueves atrasado se comía el lunes 7.")
    }

    @Test func unMiercolesNoEsOcurrencia() throws {
        // Fecha editada a un día fuera del calendario: sigue siendo un adelanto de la próxima fecha, como antes.
        let pointer = try day(2026, 12, 7)
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: try day(2026, 12, 2), schedule: try lunesYJueves())
                == pointer)
    }

    @Test func unJuevesPosteriorALaProximaFecha_sigueSiendoLaProximaFecha() throws {
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: try day(2026, 12, 10), schedule: try lunesYJueves())
                == (try day(2026, 12, 7)))
    }

    /// Con un solo día elegido no cambia nada: el jueves de un pago de los lunes es un adelanto de la próxima fecha.
    @Test func conUnSoloDia_comoAntes() throws {
        let soloLunes = try lunesYJueves(weekdays: "2")
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: try day(2026, 12, 3), schedule: soloLunes)
                == (try day(2026, 12, 7)))
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: try day(2026, 11, 30), schedule: soloLunes)
                == (try day(2026, 11, 30)))
    }

    /// Cada dos semanas: el jueves de la semana que no toca no es ocurrencia; el de dos semanas antes, sí.
    @Test func cadaDosSemanas_soloLosJuevesDeLasSemanasQueTocan() throws {
        let quincenal = try lunesYJueves(interval: 2)
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: try day(2026, 12, 3), schedule: quincenal)
                == (try day(2026, 12, 7)))
        let thursday = try day(2026, 11, 26)
        #expect(ScheduledDraftOccurrenceLogic.heldOccurrence(draftDate: thursday, schedule: quincenal) == thursday)
    }

    /// Paridad con el calendario que pinta Planificación y que usa «Pagar ahora»: antes de la próxima fecha, un día es
    /// ocurrencia aquí si y solo si `ScheduledPaymentDateCalculator` lo da como fecha del pago.
    @Test(arguments: [1, 2, 3])
    func coincideConElCalendarioDePlanificacion(interval: Int) throws {
        let pointer = try day(2026, 12, 7)
        let params = ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: interval,
            nextDueDate: pointer, createdAt: try day(2025, 1, 1), endDate: nil, dayOfMonth: nil,
            selectedWeekdays: "2,5", yearlyMonth: nil, yearlyDay: nil, today: try day(2025, 1, 1))
        var calendarDays = Set<Date>()
        for month in [try day(2026, 9, 1), try day(2026, 10, 1), try day(2026, 11, 1), try day(2026, 12, 1)] {
            calendarDays.formUnion(ScheduledPaymentDateCalculator.paymentDatesInMonth(params: params, month: month))
        }
        let schedule = try lunesYJueves(interval: interval)
        var cursor = try day(2026, 9, 1)
        var checked = 0
        while cursor < pointer {
            let isOccurrence = ScheduledDraftOccurrenceLogic.isOccurrence(cursor, before: pointer, schedule: schedule)
            #expect(isOccurrence == calendarDays.contains(cursor), "Día \(cursor), cada \(interval) semanas.")
            checked += 1
            cursor = try #require(calendar.date(byAdding: .day, value: 1, to: cursor))
        }
        #expect(checked > 90, "El barrido no recorrió los tres meses.")
        #expect(calendarDays.count > 8, "El calendario de control salió vacío.")
    }
}
