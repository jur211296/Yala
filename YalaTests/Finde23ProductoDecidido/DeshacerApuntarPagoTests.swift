//
//  DeshacerApuntarPagoTests.swift
//  YalaTests
//
//  Decisión 24 de la revisión 2.3 (D1 + D2; lote 5 de 2.3): «Apuntarlo ahora» se puede deshacer y «Ya no está pagado»
//  pregunta qué hacer con el registro. Regresiones del borrado: el deshacer solo borra el registro que creó «Apuntar»,
//  dentro del plazo devuelve todo y sin deshacer no cambia nada.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Planificación · deshacer «Apuntarlo ahora» (D1)", .serialized)
@MainActor
struct DeshacerApuntarPagoTests {

    private struct Fixture {
        let context: ModelContext
        let payment: ScheduledPayment
        let today: Date
    }

    private func makeFixture() throws -> Fixture {
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let category = makeTestCategory(context: context, name: "Salud")
        let subcategory = makeTestSubcategory(context: context, name: "Gimnasio", category: category)
        let today = Calendar.current.startOfDay(for: .now)
        let payment = ScheduledPayment(
            name: "Gimnasio", amount: 150, currencyCode: "PEN", transactionType: "expense", isRecurring: true,
            recurrenceType: RecurrenceType.monthly.rawValue, recurrenceInterval: 1, nextDueDate: today,
            dayOfMonth: Calendar.current.component(.day, from: today))
        payment.account = account
        payment.subcategory = subcategory
        context.insert(payment)
        try context.save()
        DraftService.shared.setContext(context)
        return Fixture(context: context, payment: payment, today: today)
    }

    private func records(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
    }

    private func drafts(_ context: ModelContext) throws -> [InboxDraft] {
        try context.fetch(FetchDescriptor<InboxDraft>())
    }

    private func record(_ f: Fixture, amount: Double = 150) throws -> (TransactionItem, RecordedPaymentUndo) {
        try #require(try ScheduledPaymentPayNow.recordPaymentNowUndoable(
            f.payment, occurrence: f.today, amount: amount, draftService: .shared, currencyConverter: CurrencyConverter(),
            context: f.context))
    }

    @Test func undo_deletesTheRecord_andTheDateIsDueAgain() throws {
        let f = try makeFixture()
        defer { DraftService.shared.setContext(nil) }
        let before = (f.payment.nextDueDate, f.payment.lastPaidDate)
        let (_, undo) = try record(f)
        #expect(try records(f.context).count == 1)
        #expect(f.payment.nextDueDate > f.today, "Apuntar mueve el pago a su próxima fecha.")
        #expect(undo.accountName == "BCP")
        #expect(undo.amount == 150)

        #expect(ScheduledPaymentPayNow.undoRecordedPayment(undo, context: f.context))
        #expect(try records(f.context).isEmpty, "Deshacer borra el registro creado.")
        #expect(f.payment.nextDueDate == before.0, "El pago vuelve a la fecha que tenía.")
        #expect(f.payment.lastPaidDate == before.1)
        #expect(try drafts(f.context).isEmpty, "El borrador creado para apuntar no se queda en la Bandeja.")
    }

    @Test func undo_neverDeletesARecordThatApuntarDidNotCreate() throws {
        let f = try makeFixture()
        defer { DraftService.shared.setContext(nil) }
        // Un registro del mismo día, enlazado al mismo pago (otro camino, p. ej. la Bandeja): no es el del «Apuntar».
        let other = TransactionItem(date: f.today, amount: -150, currencyCode: "PEN")
        other.scheduledPaymentID = f.payment.id.uuidString
        other.note = "Pagado a mano"
        f.context.insert(other)
        try f.context.save()
        let (created, undo) = try record(f)
        #expect(try records(f.context).count == 2)

        ScheduledPaymentPayNow.undoRecordedPayment(undo, context: f.context)
        let left = try records(f.context)
        #expect(left.count == 1)
        #expect(left.first?.note == "Pagado a mano", "Solo se borró el registro que creó «Apuntar».")
        #expect(left.first?.persistentModelID != created.persistentModelID)
    }

    @Test func undo_ofADraftThatWaitedInTheInbox_putsItBackAsItWas() throws {
        let f = try makeFixture()
        defer { DraftService.shared.setContext(nil) }
        // El borrador que deja el vencimiento: ya esperaba en la Bandeja, sin monto propio.
        let waiting = ScheduledPaymentDraftService.createDraftForOccurrence(from: f.payment, date: f.today, context: f.context)
        let amountBefore = waiting.amount
        try f.context.save()
        let (_, undo) = try record(f, amount: 180)
        #expect(!undo.draftWasNew)
        #expect(waiting.status == .approved)

        ScheduledPaymentPayNow.undoRecordedPayment(undo, context: f.context)
        #expect(waiting.status == .pending, "Vuelve a la Bandeja, como estaba antes de apuntar.")
        #expect(waiting.approvedTransaction == nil)
        #expect(waiting.amount == amountBefore, "Sin el monto elegido al apuntar.")
        #expect(try drafts(f.context).count == 1)
    }

    @Test func undo_afterTheRecordWasDeletedElsewhere_changesNothing() throws {
        let f = try makeFixture()
        defer { DraftService.shared.setContext(nil) }
        let (created, undo) = try record(f)
        let movedTo = f.payment.nextDueDate
        f.context.delete(created)
        try f.context.save()

        #expect(!ScheduledPaymentPayNow.undoRecordedPayment(undo, context: f.context))
        #expect(f.payment.nextDueDate == movedTo, "Sin registro que borrar, el pago no se toca.")
    }

    @Test func undo_afterThePaymentMovedAgain_leavesTheNewDate() throws {
        let f = try makeFixture()
        defer { DraftService.shared.setContext(nil) }
        let (_, undo) = try record(f)
        // Otro cambio después de apuntar (un salto, otra fecha pagada): volver atrás se lo comería.
        let later = try #require(Calendar.current.date(byAdding: .month, value: 3, to: f.today))
        f.payment.nextDueDate = later
        try f.context.save()

        ScheduledPaymentPayNow.undoRecordedPayment(undo, context: f.context)
        #expect(try records(f.context).isEmpty, "El registro se borra igual.")
        #expect(f.payment.nextDueDate == later, "La fecha que puso otro se queda.")
    }

    @Test func restoredSchedule_onlyWhenNobodyMovedIt() throws {
        let f = try makeFixture()
        defer { DraftService.shared.setContext(nil) }
        let (_, undo) = try record(f)
        #expect(RecordedPaymentUndoLogic.restoredSchedule(
            undo, currentNextDueDate: undo.recordedNextDueDate, currentLastPaidDate: undo.recordedLastPaidDate)
            == .init(nextDueDate: undo.previousNextDueDate, lastPaidDate: undo.previousLastPaidDate))
        #expect(RecordedPaymentUndoLogic.restoredSchedule(
            undo, currentNextDueDate: undo.recordedNextDueDate.addingTimeInterval(86_400),
            currentLastPaidDate: undo.recordedLastPaidDate) == nil)
    }
}

@Suite("Planificación · qué registros deja ir «Ya no está pagado» (D2)")
struct UnpaidRecordsLogicTests {

    @Test func onlyTheRecordsOfThatDay_andDeleteOnlyIfAllCanBe() throws {
        // Sin contenedor de SwiftData: la regla es genérica sobre el identificador (crear contenedores en un test
        // tumbaba el proceso de pruebas, regla de `testing.md`).
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let otherDay = try #require(calendar.date(byAdding: .day, value: -3, to: day))
        let linked: [(id: Int, date: Date, deletable: Bool)] = [
            (1, day, true), (2, day.addingTimeInterval(3_600), true), (3, otherDay, true),
        ]

        let result = RecordedPaymentUndoLogic.unpaidRecords(linked: linked, on: day, calendar: calendar)
        #expect(Set(result.ids) == [1, 2])
        #expect(result.allDeletable)

        var withGroup = linked
        withGroup[1].deletable = false
        #expect(!RecordedPaymentUndoLogic.unpaidRecords(linked: withGroup, on: day, calendar: calendar).allDeletable,
                "Uno de grupo se borra desde su grupo: no se ofrece borrar.")
        let none: [(id: Int, date: Date, deletable: Bool)] = []
        #expect(!RecordedPaymentUndoLogic.unpaidRecords(linked: none, on: day, calendar: calendar).allDeletable)
    }
}

@Suite("Pro · el aviso antes de que termine la prueba")
struct AvisoFinDePruebaTests {

    @Test func aPurchaseThatStartsATrial_schedulesWithApplesDate() {
        let end = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(StoreKitManager.trialReminderChargeDate(isInTrial: true, trialEndDate: end) == end)
        #expect(StoreKitManager.trialReminderChargeDate(isInTrial: false, trialEndDate: end) == nil,
                "Una compra pagada (sin prueba) no agenda nada.")
        #expect(StoreKitManager.trialReminderChargeDate(isInTrial: true, trialEndDate: nil) == nil)
    }

    @Test func theReminder_isTwoDaysBefore_at10() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        let charge = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 29, hour: 18)))
        let reminder = try #require(SetupCompleteTrialOfferLogic.reminderDate(chargeDate: charge, calendar: calendar))
        let parts = calendar.dateComponents([.month, .day, .hour], from: reminder)
        #expect(parts.month == 12 && parts.day == 27 && parts.hour == 10)
    }

    @Test func cancellingOrPaying_removesTheReminder() {
        let charge = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(SetupCompleteTrialOfferLogic.reconcile(owed: true, isTrial: true, willAutoRenew: false, chargeDate: charge)
                == .removeAndForget, "Cancelar la renovación retira el aviso.")
        #expect(SetupCompleteTrialOfferLogic.reconcile(owed: true, isTrial: false, willAutoRenew: true, chargeDate: charge)
                == .removeAndForget, "Pasar a pago lo retira.")
        #expect(SetupCompleteTrialOfferLogic.reconcile(owed: true, isTrial: true, willAutoRenew: true, chargeDate: charge)
                == .ensure(chargeDate: charge))
    }

    @Test func everyTrialPurchase_goesThroughTheReminder() throws {
        let store = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Services/StoreKitManager.swift"), encoding: .utf8)
        let purchase = try #require(store.range(of: "func purchase(_ product: Product, con rebaja: RebajaDeCampana? = nil)"))
        let tail = store[purchase.upperBound...]
        let finish = try #require(tail.range(of: "await transaction.finish()"))
        let schedule = try #require(tail.range(of: "await scheduleTrialReminderAfterPurchase()"))
        #expect(finish.upperBound <= schedule.lowerBound, "Se agenda con la transacción ya aplicada.")
        #expect(store.contains("UserDefaults.standard.set(true, forKey: SetupCompleteTrialOfferLogic.reminderOwedKey)"),
                "Agendado, queda apuntado para que la reconciliación lo retire al cancelar o pagar.")
    }
}

@Suite("Ajustes · «Pagos que se repiten» tiene su fila")
struct AjustesPagosQueSeRepitenTests {

    @Test func theRowOpensThePushedScreen() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let profile = try String(contentsOf: root.appendingPathComponent("Yala/App/Views/Profile/ProfileView.swift"),
                                 encoding: .utf8)
        #expect(profile.contains("destination: .recurringProposals)"))
        #expect(profile.contains("RecurringProposalsSettingsView(presentation: .pushed)"))
        let footer = try String(contentsOf: root.appendingPathComponent(
            "Yala/App/Views/Planning/PagosRecurrentes/RecurringProposalsSettingsView.swift"), encoding: .utf8)
        #expect(footer.contains("struct RecurringProposalsFooterLink"), "El enlace del pie se queda.")
    }
}
