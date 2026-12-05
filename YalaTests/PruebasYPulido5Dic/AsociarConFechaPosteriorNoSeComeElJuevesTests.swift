//
//  AsociarConFechaPosteriorNoSeComeElJuevesTests.swift
//  YalaTests
//
//  Lote de pruebas y pulido del 5-dic, punto 1. «Ya lo pagué → elegir el registro» (`associateTransaction`) tenía el
//  borde que el lote nocturno A arregló al aprobar: con un pago de lunes y jueves, un registro del sábado asociado al
//  lunes avanza la próxima fecha al jueves y dejaba la fecha de pago en el sábado, por encima del jueves. El arranque
//  siguiente (`processDuePayments`: «ya pagado ese día o después») saltaba el jueves sin dejar pendiente.
//  El sábado y no el miércoles ni el viernes: con un registro a un día del jueves el jueves se pierde igual, por otra
//  causa que este arreglo no toca. El arranque cuenta como cubierta la próxima fecha si hay un registro enlazado en su
//  ventana de miércoles a viernes (`hasLinkedTransaction`), aunque ese registro pagara el lunes. Ticket
//  `2026-12-05-pago-de-varios-dias-ventana-del-arranque-toma-el-registro-de-otro-dia` (revisor con checklist, 5-dic).
//
//  En fichero propio: `makeTestContext()` se comparte por fichero y vacía el store en cada llamada.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Pruebas y pulido 5-dic · asociar con fecha posterior no se come el jueves", .serialized)
@MainActor
struct AsociarConFechaPosteriorNoSeComeElJuevesTests {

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

    private func pending(of payment: ScheduledPayment, _ context: ModelContext) throws -> [InboxDraft] {
        let id = payment.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>())
            .filter { $0.sourceScheduledPaymentID == id && $0.status == .pending }
    }

    @Test("El lunes pagado con un registro del sábado deja pendiente el jueves")
    func asociarConRegistroPosterior_dejaElJueves() throws {
        let context = try makeTestContext()
        let lunes = mondayTwoWeeksAgo()
        let jueves = try #require(calendar.date(byAdding: .day, value: 3, to: lunes))
        let sabado = try #require(calendar.date(byAdding: .day, value: 5, to: lunes))
        let payment = ScheduledPayment(name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: "weekly",
                                       recurrenceInterval: 1, nextDueDate: lunes, selectedWeekdays: "2,5")
        context.insert(payment)
        try context.save()

        // El arranque deja el pendiente del lunes (y no el del jueves todavía: la próxima fecha es el lunes).
        ScheduledPaymentDraftService.processDuePayments(context: context)
        let draftLunes = try #require(try pending(of: payment, context).first)
        #expect(calendar.isDate(try #require(draftLunes.date), inSameDayAs: lunes))

        // La persona lo pagó el sábado y, desde «Ya lo pagué», elige ese registro para el lunes.
        let registro = TransactionItem(date: sabado, amount: -40, currencyCode: "PEN", note: "Clases")
        context.insert(registro)
        try context.save()
        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        viewModel.associateTransaction(registro, to: payment, occurrence: lunes)

        #expect(calendar.isDate(payment.nextDueDate, inSameDayAs: jueves), "Del lunes tiene que ir al jueves.")
        let lastPaid = try #require(payment.lastPaidDate)
        #expect(calendar.startOfDay(for: lastPaid) < calendar.startOfDay(for: jueves),
                "La fecha de pago quedó en el jueves o después: el arranque saltará el jueves.")
        #expect(registro.scheduledPaymentID == payment.id.uuidString)

        // El arranque siguiente deja el pendiente del jueves.
        ScheduledPaymentDraftService.processDuePayments(context: context)
        let pendientes = try pending(of: payment, context)
        #expect(pendientes.contains { calendar.isDate($0.date ?? .distantPast, inSameDayAs: jueves) },
                "El jueves se perdió sin pendiente.")
    }

    @Test("Un registro anterior a la próxima fecha conserva su fecha de pago")
    func asociarConRegistroDelMismoDia_noTocaLaFecha() throws {
        let context = try makeTestContext()
        let lunes = mondayTwoWeeksAgo()
        let martes = try #require(calendar.date(byAdding: .day, value: 1, to: lunes))
        let payment = ScheduledPayment(name: "Clases", amount: 40, currencyCode: "PEN", recurrenceType: "weekly",
                                       recurrenceInterval: 1, nextDueDate: lunes, selectedWeekdays: "2,5")
        context.insert(payment)
        let registro = TransactionItem(date: martes, amount: -40, currencyCode: "PEN", note: "Clases")
        context.insert(registro)
        try context.save()

        let viewModel = ScheduledPaymentsViewModel()
        viewModel.setContext(context)
        viewModel.associateTransaction(registro, to: payment, occurrence: lunes)

        // Martes queda por debajo del jueves: la fecha de pago es la del registro, como antes del arreglo.
        #expect(payment.lastPaidDate == martes)
    }
}
