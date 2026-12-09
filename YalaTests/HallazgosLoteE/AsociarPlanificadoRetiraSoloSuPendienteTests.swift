//
//  AsociarPlanificadoRetiraSoloSuPendienteTests.swift
//  YalaTests
//
//  Lote E de hallazgos 2.3.1 · asociar un registro a un pago planificado («Ya lo pagué», desde la vista del pago o desde
//  la Bandeja) descartaba TODOS los pendientes de ese pago, no solo el de la fecha asociada. Saltar una fecha hacía lo
//  mismo, y «Deshacer» el salto solo devolvía el suyo. Ahora se retira solo el pendiente de esa ocurrencia.
//
//  En fichero propio: `makeTestContext()` se comparte por fichero y vacía el store en cada llamada.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Lote E 2.3.1 · asociar o saltar retira solo el pendiente de esa fecha", .serialized)
@MainActor
struct AsociarPlanificadoRetiraSoloSuPendienteTests {

    private let calendar = Calendar.current

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    // MARK: - Lógica pura

    private func schedule(pointer: Date) -> ScheduledDraftOccurrenceLogic.Schedule {
        ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1,
            dayOfMonth: 15, nextDueDate: pointer, lastPaidDate: nil)
    }

    @Test func soloElPendienteQueRetieneEsaOcurrencia() throws {
        let pointer = try day(2026, 12, 15)
        let overdue = try day(2026, 11, 15)
        let plan = schedule(pointer: pointer)

        // Asociar la de diciembre: se retira el de diciembre, no el de noviembre.
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(draftDate: pointer, occurrence: pointer, schedule: plan))
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(draftDate: overdue, occurrence: pointer, schedule: plan))
        // Asociar la de noviembre: al revés.
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(draftDate: overdue, occurrence: overdue, schedule: plan))
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(draftDate: pointer, occurrence: overdue, schedule: plan))
    }

    @Test func elAdelantoYLaFechaEditadaCuentanComoLaProximaFecha() throws {
        let pointer = try day(2026, 12, 15)
        let plan = schedule(pointer: pointer)
        // Un adelanto va fechado hoy y un pendiente de la Bandeja puede tener la fecha editada: retienen la próxima fecha.
        let offCalendar = try day(2026, 12, 3)
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(draftDate: offCalendar, occurrence: pointer, schedule: plan))
        // Y asociarlo desde la Bandeja con su propia fecha retira ese mismo pendiente.
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: offCalendar, occurrence: offCalendar, schedule: plan))
    }

    /// Revisor, ronda 1: en la Bandeja la persona cambia la fecha del pendiente al día en que pagó de verdad, DESPUÉS de
    /// la próxima fecha, y lo asocia con esa fecha. Ese pendiente es el que se resuelve y tiene que retirarse.
    @Test func laFechaEditadaDespuesDeLaProxima_retiraEsePendiente() throws {
        let pointer = try day(2026, 12, 15)
        let plan = schedule(pointer: pointer)
        let paidLate = try day(2026, 12, 18)
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: paidLate, occurrence: paidLate, schedule: plan))
        // Y no se lleva el de una ocurrencia atrasada.
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: try day(2026, 11, 15), occurrence: paidLate, schedule: plan))
    }

    /// Revisor, ronda 1: un adelanto va fechado hoy, y si hoy es una ocurrencia ya pagada (o saltada) el pendiente es
    /// el de la próxima fecha, no el de hoy.
    @Test func unAdelantoFechadoEnUnDiaYaCubierto_cuentaComoLaProximaFecha() throws {
        let monday = try day(2026, 12, 7)
        let nextMonday = try day(2026, 12, 14)
        let weekly = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            dayOfMonth: nil, nextDueDate: nextMonday, lastPaidDate: monday)
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: monday, occurrence: nextMonday, schedule: weekly), "Pagado ese día: el adelanto es del 14.")

        let unpaid = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            dayOfMonth: nil, nextDueDate: nextMonday, lastPaidDate: nil)
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: monday, occurrence: nextMonday, schedule: unpaid,
            isAccountedFor: { calendar.isDate($0, inSameDayAs: monday) }), "Saltado ese día: el adelanto es del 14.")
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: monday, occurrence: nextMonday, schedule: unpaid),
                "Sin cubrir, el pendiente del lunes 7 es de su propia ocurrencia y se queda.")
    }

    @Test func semanal_unaOcurrenciaFuturaNoRetiraNada() throws {
        let nextMonday = try day(2026, 12, 14)
        let weekly = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            dayOfMonth: nil, nextDueDate: nextMonday, lastPaidDate: nil)
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: nextMonday, occurrence: try day(2026, 12, 21), schedule: weekly))
    }

    /// Revisor, ronda 2: un pago de lunes y jueves (el calendario de aquí no sabe de `selectedWeekdays`). Saltar o
    /// asociar el jueves no puede llevarse el pendiente del lunes, que «Deshacer» no devolvería.
    @Test func lunesYJueves_elJuevesNoSeLlevaElPendienteDelLunes() throws {
        let monday = try day(2026, 12, 7)
        let weekly = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            dayOfMonth: nil, nextDueDate: monday, lastPaidDate: nil)
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: monday, occurrence: try day(2026, 12, 10), schedule: weekly))
    }

    /// Revisor, ronda 2: en la Bandeja la persona paga una semana tarde y edita la fecha justo a la ocurrencia siguiente.
    @Test func fechaEditadaQueCaeEnUnaOcurrenciaPosterior_retiraEsePendiente() throws {
        let monday = try day(2026, 12, 7)
        let editedToNextMonday = try day(2026, 12, 14)
        let weekly = ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: true, recurrenceType: RecurrenceType.weekly.rawValue, recurrenceInterval: 1,
            dayOfMonth: nil, nextDueDate: monday, lastPaidDate: nil)
        #expect(ScheduledDraftOccurrenceLogic.retiresOnResolving(
            draftDate: editedToNextMonday, occurrence: editedToNextMonday, schedule: weekly))
    }

    @Test func unaOcurrenciaFuturaNoRetiraNada() throws {
        let pointer = try day(2026, 12, 15)
        let plan = schedule(pointer: pointer)
        let january = try day(2027, 1, 15)
        #expect(!ScheduledDraftOccurrenceLogic.retiresOnResolving(draftDate: pointer, occurrence: january, schedule: plan),
                "Saltar enero se llevaba el pendiente de diciembre.")
    }

    // MARK: - Lo que ve la persona en la Bandeja

    private struct Fixture {
        let context: ModelContext
        let payment: ScheduledPayment
        let viewModel: ScheduledPaymentsViewModel
        let pointerDraft: InboxDraft
        let overdueDraft: InboxDraft
        let pointer: Date
        let overdue: Date
    }

    private func makeFixture() throws -> Fixture {
        let context = try makeTestContext()
        let pointer = try day(2026, 12, 15)
        let overdue = try day(2026, 11, 15)
        let payment = ScheduledPayment(
            name: "Internet", amount: 99, currencyCode: "PEN", isRecurring: true,
            recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1, nextDueDate: pointer, dayOfMonth: 15)
        context.insert(payment)
        let pointerDraft = InboxDraft(note: "Internet", amount: 99, date: pointer, sourceType: .scheduledPayment)
        pointerDraft.sourceScheduledPaymentID = payment.id.uuidString
        // El de noviembre volvió a pendientes desde Archivados: retiene su propia ocurrencia.
        let overdueDraft = InboxDraft(note: "Internet", amount: 99, date: overdue, sourceType: .scheduledPayment)
        overdueDraft.sourceScheduledPaymentID = payment.id.uuidString
        context.insert(pointerDraft)
        context.insert(overdueDraft)
        try context.save()
        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        return Fixture(context: context, payment: payment, viewModel: viewModel, pointerDraft: pointerDraft,
                       overdueDraft: overdueDraft, pointer: pointer, overdue: overdue)
    }

    @Test func asociarUnRegistro_dejaPendienteElDeOtraFecha() throws {
        let fixture = try makeFixture()
        let record = TransactionItem(date: fixture.pointer, amount: -99, currencyCode: "PEN", note: "Internet")
        fixture.context.insert(record)

        fixture.viewModel.associateTransaction(record, to: fixture.payment, occurrence: fixture.pointer)

        #expect(fixture.pointerDraft.status == .rejected, "El pendiente de la fecha asociada sobra.")
        #expect(fixture.overdueDraft.status == .pending, "Asociar diciembre se llevó también el pendiente de noviembre.")
        #expect(record.scheduledPaymentID == fixture.payment.id.uuidString)
    }

    @Test func asociarLaFechaAtrasada_dejaPendienteLaProxima() throws {
        let fixture = try makeFixture()
        let record = TransactionItem(date: fixture.overdue, amount: -99, currencyCode: "PEN", note: "Internet")
        fixture.context.insert(record)

        fixture.viewModel.associateTransaction(record, to: fixture.payment, occurrence: fixture.overdue)

        #expect(fixture.overdueDraft.status == .rejected)
        #expect(fixture.pointerDraft.status == .pending, "Asociar noviembre se llevó el pendiente de diciembre.")
    }

    @Test func saltarUnaFecha_dejaPendienteLaOtra() throws {
        let fixture = try makeFixture()

        fixture.viewModel.skipOccurrence(payment: fixture.payment, date: fixture.overdue)

        #expect(fixture.overdueDraft.status == .rejected)
        #expect(fixture.pointerDraft.status == .pending,
                "Saltar noviembre se llevó el pendiente de diciembre, y «Deshacer» no lo devuelve.")
    }

    /// El cable de las dos entradas: la hoja «Ya lo pagué» (vista del pago y Bandeja) pasa su ocurrencia.
    @Test func laHojaPasaSuOcurrencia() throws {
        let source = LoteERepo.codeOnly(
            try LoteERepo.text("Yala/App/Views/Planning/Components/ScheduledPaymentPaidSheet.swift"))
        #expect(source.contains("viewModel.associateTransaction(tx, to: payment, occurrence: occurrence)"))
    }
}
