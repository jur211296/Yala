//
//  AsociarOcurrenciaAtrasadaTests.swift
//  YalaTests
//
//  Hallazgos de cierres de 2.3.1 sobre pagos planificados:
//  - asociar un registro a una ocurrencia ATRASADA («Ya lo pagué», desde la vista del pago o desde la Bandeja con la
//    misma hoja) avanzaba igual la próxima fecha y se comía la ocurrencia siguiente. Ahora avanza con la misma regla
//    que aprobar el pendiente (`approvalAdvancesPointer`), y la fecha de pago no retrocede;
//  - con un pago de lunes y jueves, descartar o aprobar el pendiente atrasado de un jueves actuaba sobre el lunes;
//  - asociar deja intactos los pendientes de las demás fechas (ya lo arregló el lote E; aquí, con varios días).
//
//  En fichero propio: `makeTestContext()` se comparte por fichero y vacía el store en cada llamada.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Pagos planificados · asociar o resolver una ocurrencia atrasada", .serialized)
@MainActor
struct AsociarOcurrenciaAtrasadaTests {

    private let calendar = Calendar.current

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    private func pending(_ context: ModelContext, _ payment: ScheduledPayment, on date: Date) -> InboxDraft {
        let draft = InboxDraft(note: payment.name, amount: payment.amount, date: date, sourceType: .scheduledPayment)
        draft.sourceScheduledPaymentID = payment.id.uuidString
        context.insert(draft)
        return draft
    }

    private func viewModel(_ context: ModelContext) -> ScheduledPaymentsViewModel {
        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        return viewModel
    }

    // MARK: - Mensual: la ocurrencia atrasada no mueve la próxima fecha

    private func internet(_ context: ModelContext, lastPaid: Date? = nil) throws -> ScheduledPayment {
        let payment = ScheduledPayment(
            name: "Internet", amount: 99, currencyCode: "PEN", recurrenceType: RecurrenceType.monthly.rawValue,
            nextDueDate: try day(2026, 12, 15), dayOfMonth: 15)
        payment.lastPaidDate = lastPaid
        context.insert(payment)
        return payment
    }

    @Test func asociarLaOcurrenciaAtrasada_noAdelantaLaProximaFecha() throws {
        let context = try makeTestContext()
        let payment = try internet(context)
        let november = try day(2026, 11, 15)
        let overdue = pending(context, payment, on: november)
        let record = TransactionItem(date: november, amount: -99, currencyCode: "PEN", note: "Internet")
        context.insert(record)
        try context.save()

        viewModel(context).associateTransaction(record, to: payment, occurrence: november)

        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: try day(2026, 12, 15)),
                "Asociar noviembre adelantó la próxima fecha y se comió diciembre.")
        #expect(overdue.status == .rejected)
        #expect(record.scheduledPaymentID == payment.id.uuidString)
    }

    @Test func asociarLaProximaFecha_siLaAdelanta() throws {
        let context = try makeTestContext()
        let payment = try internet(context)
        let december = try day(2026, 12, 15)
        let record = TransactionItem(date: december, amount: -99, currencyCode: "PEN", note: "Internet")
        context.insert(record)
        try context.save()

        viewModel(context).associateTransaction(record, to: payment, occurrence: december)

        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: try day(2027, 1, 15)))
    }

    /// Un adelanto: la ocurrencia atrasada ya estaba saltada, así que el registro paga la próxima fecha (como aprobar).
    @Test func asociarUnaOcurrenciaYaSaltada_adelantaComoUnPagoAdelantado() throws {
        let context = try makeTestContext()
        let payment = try internet(context)
        let november = try day(2026, 11, 15)
        payment.skipDate(november)
        let record = TransactionItem(date: november, amount: -99, currencyCode: "PEN", note: "Internet")
        context.insert(record)
        try context.save()

        viewModel(context).associateTransaction(record, to: payment, occurrence: november)

        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: try day(2027, 1, 15)))
    }

    @Test func asociarLaAtrasada_noRetrocedeLaFechaDePago() throws {
        let context = try makeTestContext()
        let lastPaid = try day(2026, 11, 20)
        let payment = try internet(context, lastPaid: lastPaid)
        let november = try day(2026, 11, 15)
        let record = TransactionItem(date: november, amount: -99, currencyCode: "PEN", note: "Internet")
        context.insert(record)
        try context.save()

        viewModel(context).associateTransaction(record, to: payment, occurrence: november)

        #expect(payment.lastPaidDate == lastPaid, "La fecha de pago volvió al 15 de noviembre.")
    }

    // MARK: - Lunes y jueves

    /// Próxima fecha: lunes 7 de diciembre de 2026. Pendientes: el jueves 3 (atrasado) y el lunes 7.
    private struct LunesYJueves {
        let payment: ScheduledPayment
        let thursdayDraft: InboxDraft
        let mondayDraft: InboxDraft
        let thursday: Date
        let monday: Date
    }

    private func lunesYJueves(_ context: ModelContext) throws -> LunesYJueves {
        let monday = try day(2026, 12, 7)
        let thursday = try day(2026, 12, 3)
        let payment = ScheduledPayment(
            name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: RecurrenceType.weekly.rawValue,
            nextDueDate: monday, selectedWeekdays: "2,5")
        context.insert(payment)
        let fixture = LunesYJueves(
            payment: payment, thursdayDraft: pending(context, payment, on: thursday),
            mondayDraft: pending(context, payment, on: monday), thursday: thursday, monday: monday)
        try context.save()
        return fixture
    }

    @Test func lunesYJueves_asociarElJuevesAtrasado_dejaLaFechaYElPendienteDelLunes() throws {
        let context = try makeTestContext()
        let fixture = try lunesYJueves(context)
        let record = TransactionItem(date: fixture.thursday, amount: -40, currencyCode: "PEN", note: "Clases")
        context.insert(record)

        viewModel(context).associateTransaction(record, to: fixture.payment, occurrence: fixture.thursday)

        #expect(fixture.thursdayDraft.status == .rejected)
        #expect(fixture.mondayDraft.status == .pending, "Asociar el jueves se llevó el pendiente del lunes.")
        #expect(calendar.isDate(fixture.payment.nextDueDate, inSameDayAs: fixture.monday),
                "Asociar el jueves atrasado adelantó la próxima fecha y se comió el lunes.")
    }

    /// Revisor, ronda 1 (H1): el registro se pagó tarde, el martes 8, después de la próxima fecha. Si la fecha de pago
    /// quedara en el 8, el arranque siguiente (`processDuePayments`: «ya pagado ese día o después») saltaría el lunes 7.
    @Test func lunesYJueves_asociarElJuevesConUnRegistroPosterior_noDejaLaFechaDePagoEncimaDeLaProxima() throws {
        let context = try makeTestContext()
        let fixture = try lunesYJueves(context)
        let record = TransactionItem(date: try day(2026, 12, 8), amount: -40, currencyCode: "PEN", note: "Clases")
        context.insert(record)

        viewModel(context).associateTransaction(record, to: fixture.payment, occurrence: fixture.thursday)

        #expect(calendar.isDate(fixture.payment.nextDueDate, inSameDayAs: fixture.monday))
        let lastPaid = try #require(fixture.payment.lastPaidDate)
        #expect(calendar.startOfDay(for: lastPaid) < calendar.startOfDay(for: fixture.payment.nextDueDate),
                "La fecha de pago quedó en el 8: el próximo arranque se come el lunes 7.")
    }

    /// Revisor, ronda 1 (H2): lunes y martes. El martes 1 ya tiene su registro; asociar el lunes 30, atrasado y sin
    /// cubrir, no puede leer el del martes como si cubriera el lunes y adelantar la próxima fecha.
    @Test func lunesYMartes_elRegistroDelMartesNoCubreElLunes() throws {
        let context = try makeTestContext()
        let monday = try day(2026, 12, 7)
        let payment = ScheduledPayment(
            name: "Gimnasio", amount: 15, currencyCode: "PEN", recurrenceType: RecurrenceType.weekly.rawValue,
            nextDueDate: monday, selectedWeekdays: "2,3")
        context.insert(payment)
        let tuesday = TransactionItem(date: try day(2026, 12, 1), amount: -15, currencyCode: "PEN", note: "Gimnasio")
        tuesday.scheduledPaymentID = payment.id.uuidString
        context.insert(tuesday)
        let mondayOverdue = try day(2026, 11, 30)
        let record = TransactionItem(date: mondayOverdue, amount: -15, currencyCode: "PEN", note: "Gimnasio")
        context.insert(record)
        try context.save()

        viewModel(context).associateTransaction(record, to: payment, occurrence: mondayOverdue)

        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: monday),
                "El registro del martes 1 contó como el del lunes 30 y se comió el lunes 7.")
    }

    @Test func lunesYJueves_rechazarElJuevesAtrasado_saltaElJuevesNoElLunes() throws {
        let context = try makeTestContext()
        let fixture = try lunesYJueves(context)
        DraftService.shared.setContext(context)
        defer { DraftService.shared.setContext(nil) }

        try DraftService.shared.rejectDraft(fixture.thursdayDraft)

        #expect(fixture.payment.isDateSkipped(fixture.thursday))
        #expect(!fixture.payment.isDateSkipped(fixture.monday), "Descartar el jueves saltó el lunes.")
        #expect(fixture.mondayDraft.status == .pending)
    }

    @Test func lunesYJueves_aprobarElJuevesAtrasado_noAdelantaLaProximaFecha() throws {
        let context = try makeTestContext()
        let fixture = try lunesYJueves(context)

        ScheduledPaymentDraftService.handleDraftApproved(draft: fixture.thursdayDraft, context: context)

        #expect(calendar.isDate(fixture.payment.nextDueDate, inSameDayAs: fixture.monday),
                "Aprobar el jueves atrasado adelantó la próxima fecha y se comió el lunes.")
    }
}
