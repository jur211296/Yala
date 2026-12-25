//
//  PrestamoTerminarService.swift
//  Yala
//
//  «Terminar el préstamo» con datos (YAL-394): registra hoy un gasto por el capital pendiente, con la cuenta y la
//  categoría del préstamo, y deja el préstamo terminado y apagado. Qué cifra y qué fecha lo decide
//  `PrestamoTerminarLogic.plan`; aquí solo se escribe.
//
//  El gasto se aprueba por el camino de la Bandeja (`DraftService.approveDraft`): moneda convertida si la cuenta es de
//  otra, registro enlazado al pago y fecha pagada, igual que «Ya lo pagué». Después se escribe «terminado» encima del
//  avance que hace la aprobación, y se retiran los borradores del préstamo que esperaban en la Bandeja por una cuota que
//  el pago final cubre (de la próxima cuota en adelante). El pendiente de una cuota ATRASADA se queda: el capital la da
//  por pagada (está antes de `nextDueDate`), así que el pago final no la cubre y la persona tiene que poder apuntarla.
//

import Foundation
import SwiftData

@MainActor
enum PrestamoTerminarService {

    enum Fallo: Error, Equatable {
        /// El préstamo ya no tiene nada que terminar (terminado, o sin datos de préstamo).
        case nadaQueTerminar
        /// Un préstamo de un grupo no se paga por aquí (`DraftService` lo rechazaría).
        case esDeUnGrupo
    }

    /// Termina el préstamo. Devuelve el registro creado. Lanza si no hay nada que terminar o si la aprobación falla; en
    /// ese caso el préstamo no cambia y el borrador creado se retira. Son dos guardados: si fallara el segundo (el de
    /// «terminado»), el gasto ya quedó registrado por la aprobación y el préstamo sigue en marcha con la próxima cuota
    /// avanzada; volver a terminarlo pagaría el capital que quedaba tras esa cuota.
    @discardableResult
    static func terminar(
        _ payment: ScheduledPayment,
        note: String,
        draftService: DraftService,
        currencyConverter: CurrencyConverter,
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> TransactionItem {
        guard !payment.isGroupPayment else { throw Fallo.esDeUnGrupo }
        guard let datos = PrestamoBancoLogic.datos(
            principal: payment.loanPrincipal, annualRate: payment.loanAnnualRate,
            count: payment.loanInstallmentCount, firstDue: payment.loanFirstDueDate, amount: payment.amount),
              let plan = PrestamoTerminarLogic.plan(datos, nextDueDate: payment.nextDueDate, calendar: calendar)
        else { throw Fallo.nadaQueTerminar }

        let today = calendar.startOfDay(for: now)
        // Antes de aprobar, que avanza `nextDueDate`: qué cuota retiene cada pendiente se mide contra la de ahora.
        let schedule = payment.occurrenceSchedule
        let vigente = calendar.startOfDay(for: payment.nextDueDate)
        let pendientes = try pendingDrafts(of: payment, context: context).filter { pendiente in
            let ocurrencia = ScheduledDraftOccurrenceLogic.heldOccurrence(
                draftDate: pendiente.date == nil ? today : pendiente.scheduledOccurrenceDate, schedule: schedule, calendar: calendar)
            return calendar.startOfDay(for: ocurrencia) >= vigente
        }
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(from: payment, date: today, context: context)
        draft.amount = -abs(plan.capital)
        draft.note = note
        if draft.account == nil { draft.account = payment.account }
        if draft.subcategory == nil { draft.subcategory = payment.subcategory }

        let transaction: TransactionItem
        do {
            transaction = try draftService.approveDraft(draft, currencyConverter: currencyConverter)
        } catch {
            context.delete(draft)
            throw error
        }

        for pendiente in pendientes where !pendiente.isDeleted {
            context.delete(pendiente)
        }
        payment.nextDueDate = plan.proximaTrasLaUltima
        payment.isActive = false
        // La fecha de pago no retrocede: la aprobación ya escribió la mayor (`recordPaidOccurrence`).
        payment.lastPaidDate = max(payment.lastPaidDate ?? today, today)
        try context.save()
        ScheduledPaymentNotificationService.shared.requestSummaryReplan()
        return transaction
    }

    /// Los borradores del préstamo que esperan en la Bandeja.
    private static func pendingDrafts(of payment: ScheduledPayment, context: ModelContext) throws -> [InboxDraft] {
        let paymentID = payment.id.uuidString
        let descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { draft in
                draft.sourceScheduledPaymentID == paymentID && draft.statusRaw == "pending"
            }
        )
        return try context.fetch(descriptor)
    }
}
