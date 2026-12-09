//
//  PagoSemanalVariosDiasAprobarTests.swift
//  YalaTests
//
//  Lote nocturno A de 2.3.1 · revisor con checklist, ronda 1. Con el avance al siguiente día elegido, la próxima fecha
//  queda a 3 o 4 días. Aprobar el pendiente del lunes con la fecha cambiada al viernes dejaba la fecha de pago en el
//  viernes, por encima del jueves, y el arranque siguiente saltaba el jueves sin pendiente («ya pagado ese día o
//  después»). La fecha de pago queda en la ocurrencia resuelta.
//
//  El «arranque» es `processDuePayments`, lo que corre `AppBootstrapper`. `makeTestContext()` reusa el container por
//  fichero ⇒ `.serialized`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote nocturno A · aprobar el lunes con fecha posterior no se come el jueves", .serialized)
@MainActor
struct PagoSemanalVariosDiasAprobarTests {

    init() {
        // Quiescencia: status .idle + sin import ⇒ `processDuePayments` no difiere.
        iCloudSyncService.shared._testReset()
    }

    private let calendar = Calendar.current

    /// El lunes de hace dos semanas: su jueves y su viernes ya pasaron.
    private func mondayTwoWeeksAgo() -> Date {
        let today = calendar.startOfDay(for: .now)
        let back = (calendar.component(.weekday, from: today) - 2 + 7) % 7 + 14
        return calendar.date(byAdding: .day, value: -back, to: today) ?? today
    }

    private func pending(of payment: ScheduledPayment, _ context: ModelContext) throws -> [InboxDraft] {
        let id = payment.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>())
            .filter { $0.sourceScheduledPaymentID == id && $0.status == .pending }
    }

    @Test("El lunes aprobado con la fecha del viernes deja pendiente el jueves")
    func aprobarConFechaPosterior_dejaElJueves() throws {
        let context = try makeTestContext()
        let lunes = mondayTwoWeeksAgo()
        let jueves = try #require(calendar.date(byAdding: .day, value: 3, to: lunes))
        let viernes = try #require(calendar.date(byAdding: .day, value: 4, to: lunes))
        let payment = ScheduledPayment(name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: "weekly",
                                       recurrenceInterval: 1, nextDueDate: lunes, selectedWeekdays: "2,5")
        context.insert(payment)
        try context.save()

        ScheduledPaymentDraftService.processDuePayments(context: context)
        let draftLunes = try #require(try pending(of: payment, context).first)
        #expect(calendar.isDate(try #require(draftLunes.date), inSameDayAs: lunes))

        // La persona lo pagó el viernes y lo aprueba con esa fecha.
        draftLunes.date = viernes
        draftLunes.status = .approved
        ScheduledPaymentDraftService.handleDraftApproved(draft: draftLunes, context: context)
        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: jueves), "Del lunes tiene que ir al jueves.")
        let lastPaid = try #require(payment.lastPaidDate)
        #expect(calendar.startOfDay(for: lastPaid) < calendar.startOfDay(for: jueves),
                "La fecha de pago quedó en el jueves o después: el arranque saltará el jueves.")

        ScheduledPaymentDraftService.processDuePayments(context: context)
        let pendientes = try pending(of: payment, context)
        #expect(pendientes.contains { calendar.isDate($0.date ?? .distantPast, inSameDayAs: jueves) },
                "El jueves se perdió sin pendiente.")
    }

    @Test("La fecha de pago nunca baja de la que ya tenía, ni se toca si queda antes de la próxima fecha")
    func fechaDePago_reglaPura() throws {
        let lunes = mondayTwoWeeksAgo()
        let jueves = try #require(calendar.date(byAdding: .day, value: 3, to: lunes))
        let viernes = try #require(calendar.date(byAdding: .day, value: 4, to: lunes))
        let martes = try #require(calendar.date(byAdding: .day, value: 1, to: lunes))
        typealias S = ScheduledPaymentDraftService
        // Por encima de la próxima fecha: baja a la ocurrencia resuelta.
        #expect(S.paidDateBelowNextDue(viernes, previous: nil, resolved: lunes, nextDue: jueves) == lunes)
        // Con una fecha de pago anterior más reciente que la ocurrencia, se queda esa.
        #expect(S.paidDateBelowNextDue(viernes, previous: martes, resolved: lunes, nextDue: jueves) == martes)
        // Por debajo de la próxima fecha: no se toca.
        #expect(S.paidDateBelowNextDue(martes, previous: nil, resolved: lunes, nextDue: jueves) == martes)
        // Si la anterior ya estaba en la próxima fecha o después, no se baja.
        #expect(S.paidDateBelowNextDue(viernes, previous: viernes, resolved: lunes, nextDue: jueves) == viernes)
    }
}
