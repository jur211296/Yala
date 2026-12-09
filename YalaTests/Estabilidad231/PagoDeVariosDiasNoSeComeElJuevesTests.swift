//
//  PagoDeVariosDiasNoSeComeElJuevesTests.swift
//  YalaTests
//
//  Lote de estabilidad 2.3.1, punto 3. Pago de lunes y jueves: la persona paga el lunes con retraso (miércoles o
//  viernes) y enlaza ese registro al lunes. El arranque siguiente preguntaba por el jueves con una ventana de miércoles
//  a viernes (`hasLinkedTransaction`), encontraba el registro del lunes y daba el jueves por pagado sin dejar pendiente.
//  Ticket `2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia`.
//
//  Molde: `PruebasYPulido5Dic/AsociarConFechaPosteriorNoSeComeElJuevesTests`. En fichero propio: `makeTestContext()` se
//  comparte por fichero y vacía el store en cada llamada.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Estabilidad 2.3.1 · el lunes pagado tarde no se come el jueves", .serialized)
@MainActor
struct PagoDeVariosDiasNoSeComeElJuevesTests {

    init() {
        // Quiescencia: status .idle + sin import ⇒ `processDuePayments` no difiere.
        iCloudSyncService.shared._testReset()
    }

    private let calendar = Calendar.current

    /// El lunes de hace dos semanas: su jueves y su viernes ya pasaron, así que el arranque los procesa.
    private func mondayTwoWeeksAgo() -> Date {
        let today = calendar.startOfDay(for: .now)
        let back = (calendar.component(.weekday, from: today) - 2 + 7) % 7 + 14
        return calendar.date(byAdding: .day, value: -back, to: today) ?? today
    }

    private func day(_ offset: Int, from date: Date) throws -> Date {
        try #require(calendar.date(byAdding: .day, value: offset, to: date))
    }

    private func pending(of payment: ScheduledPayment, _ context: ModelContext) throws -> [InboxDraft] {
        let id = payment.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>())
            .filter { $0.sourceScheduledPaymentID == id && $0.status == .pending }
    }

    private func makePayment(_ context: ModelContext, nextDue: Date) throws -> ScheduledPayment {
        let payment = ScheduledPayment(name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: "weekly",
                                       recurrenceInterval: 1, nextDueDate: nextDue, selectedWeekdays: "2,5")
        context.insert(payment)
        try context.save()
        return payment
    }

    /// «Ya lo pagué → elegir el registro» para el lunes con un registro fechado `daysAfterMonday` después.
    private func associateLateMonday(daysAfterMonday: Int) throws -> (ModelContext, ScheduledPayment, Date) {
        let context = try makeTestContext()
        let lunes = mondayTwoWeeksAgo()
        let payment = try makePayment(context, nextDue: lunes)
        ScheduledPaymentDraftService.processDuePayments(context: context)
        #expect(try pending(of: payment, context).count == 1, "El arranque deja el pendiente del lunes.")

        let registro = TransactionItem(date: try day(daysAfterMonday, from: lunes), amount: -40, currencyCode: "PEN",
                                       note: "Clases")
        context.insert(registro)
        try context.save()
        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        viewModel.associateTransaction(registro, to: payment, occurrence: lunes)
        return (context, payment, lunes)
    }

    @Test("El lunes pagado con un registro del miércoles deja pendiente el jueves")
    func registroDelMiercoles_dejaElJueves() throws {
        let (context, payment, lunes) = try associateLateMonday(daysAfterMonday: 2)
        let jueves = try day(3, from: lunes)
        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: jueves), "Del lunes tiene que ir al jueves.")

        ScheduledPaymentDraftService.processDuePayments(context: context)

        #expect(try pending(of: payment, context).contains { calendar.isDate($0.date ?? .distantPast, inSameDayAs: jueves) },
                "El registro del miércoles pagó el lunes: el jueves tiene que quedar pendiente.")
        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: jueves), "La próxima fecha no puede saltar el jueves.")
    }

    @Test("El lunes pagado con un registro del viernes deja pendiente el jueves")
    func registroDelViernes_dejaElJueves() throws {
        let (context, payment, lunes) = try associateLateMonday(daysAfterMonday: 4)
        let jueves = try day(3, from: lunes)
        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: jueves), "Del lunes tiene que ir al jueves.")

        ScheduledPaymentDraftService.processDuePayments(context: context)

        #expect(try pending(of: payment, context).contains { calendar.isDate($0.date ?? .distantPast, inSameDayAs: jueves) },
                "El registro del viernes pagó el lunes: el jueves tiene que quedar pendiente.")
    }

    @Test("Aprobar el pendiente del lunes con fecha del miércoles deja pendiente el jueves")
    func aprobarConFechaDelMiercoles_dejaElJueves() throws {
        let context = try makeTestContext()
        let lunes = mondayTwoWeeksAgo()
        let miercoles = try day(2, from: lunes)
        let jueves = try day(3, from: lunes)
        let payment = try makePayment(context, nextDue: lunes)
        ScheduledPaymentDraftService.processDuePayments(context: context)
        let draft = try #require(try pending(of: payment, context).first)

        // La persona cambia la fecha al miércoles, el día que pagó, y lo aprueba.
        draft.date = miercoles
        let registro = TransactionItem(date: miercoles, amount: -40, currencyCode: "PEN", note: "Clases")
        context.insert(registro)
        draft.approvedTransaction = registro
        draft.status = .approved
        ScheduledPaymentDraftService.handleDraftApproved(draft: draft, context: context)
        try context.save()
        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: jueves))

        ScheduledPaymentDraftService.processDuePayments(context: context)

        #expect(try pending(of: payment, context).contains { calendar.isDate($0.date ?? .distantPast, inSameDayAs: jueves) },
                "Aprobado con fecha del miércoles, el jueves tiene que quedar pendiente.")
    }

    @Test("El jueves pagado por adelantado el miércoles, con el lunes pagado el lunes, sigue contando")
    func juevesAdelantadoConLunesAlDia_noDejaPendiente() throws {
        let context = try makeTestContext()
        let lunes = mondayTwoWeeksAgo()
        let miercoles = try day(2, from: lunes)
        let jueves = try day(3, from: lunes)
        // El lunes ya se pagó el lunes; la próxima fecha quedó en el jueves (otro teléfono, puntero sin mover).
        let payment = try makePayment(context, nextDue: jueves)
        payment.lastPaidDate = lunes
        let id = payment.id.uuidString
        let delLunes = TransactionItem(date: lunes, amount: -40, currencyCode: "PEN", note: "Clases")
        delLunes.scheduledPaymentID = id
        let delJueves = TransactionItem(date: miercoles, amount: -40, currencyCode: "PEN", note: "Clases")
        delJueves.scheduledPaymentID = id
        context.insert(delLunes)
        context.insert(delJueves)
        try context.save()

        ScheduledPaymentDraftService.processDuePayments(context: context)

        #expect(try pending(of: payment, context).allSatisfy { !calendar.isDate($0.date ?? .distantPast, inSameDayAs: jueves) },
                "El registro del miércoles es el adelanto del jueves: no tiene que salir pendiente.")
        #expect(payment.nextDueDate > jueves, "La ventana de ±1 día sigue dando el jueves por pagado.")
    }
}
