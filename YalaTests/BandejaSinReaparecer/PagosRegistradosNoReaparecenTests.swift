//
//  PagosRegistradosNoReaparecenTests.swift
//  YalaTests
//
//  Card YAL-380 (11-dic-2026). Medido en producción: un segundo dispositivo de la cuenta abrió Yala sin haber bajado la
//  nube y creó el borrador de Disney+, Supabase y Prime Video (ya pagados en el teléfono principal, con el importe del
//  banco y no el planificado) y otra copia del SUNAT pendiente. Las copias llegaron al principal y nada las quitaba.
//
//  Aquí: la copia que llega de otro teléfono se quita sola, lo dudoso no, el SUNAT pendiente se queda en uno, y el
//  arranque espera a la nube antes de crear borradores.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Bandeja sin reaparecer · pagos ya registrados", .serialized)
@MainActor
struct PagosRegistradosNoReaparecenTests {

    init() {
        iCloudSyncService.shared._testReset()
    }

    private let calendar = Calendar.current

    private func daysAgo(_ days: Int) -> Date {
        let today = calendar.startOfDay(for: .now)
        return calendar.date(byAdding: .day, value: -days, to: today) ?? today
    }

    private func withNothingOnScreen<T>(_ body: () throws -> T) rethrows -> T {
        let saved = ScheduledPaymentDraftService.inboxIsOnScreen
        ScheduledPaymentDraftService.inboxIsOnScreen = { false }
        defer { ScheduledPaymentDraftService.inboxIsOnScreen = saved }
        return try body()
    }

    /// Una suscripción en USD que vencía hace 3 días, por 20,78 (el importe planificado).
    private func insertSubscription(_ context: ModelContext, name: String = "Disney+") -> ScheduledPayment {
        let account = Account(name: "BCP Crédito", currencyCode: "USD", colorHex: "#000000", iconName: "creditcard",
                              type: "credit")
        context.insert(account)
        let due = daysAgo(3)
        let payment = ScheduledPayment(
            name: name, amount: 20.78, currencyCode: "USD", account: account, nextDueDate: due,
            dayOfMonth: calendar.component(.day, from: due), paymentCategory: PaymentCategory.subscription.rawValue,
            isActive: true)
        context.insert(payment)
        return payment
    }

    /// Lo que deja pagarla en el teléfono principal: el registro del banco (20,42, otro importe por el tipo de cambio)
    /// enlazado al pago, la fecha de pago y la próxima fecha ya avanzada.
    @discardableResult
    private func payOnTheMainPhone(_ payment: ScheduledPayment, _ context: ModelContext,
                                   amount: Double = -20.42) -> TransactionItem {
        let due = payment.nextDueDate
        let record = TransactionItem(
            date: calendar.date(byAdding: .hour, value: 12, to: due) ?? due, amount: amount, currencyCode: "USD",
            note: payment.name, account: payment.account)
        record.scheduledPaymentID = payment.id.uuidString
        context.insert(record)
        payment.lastPaidDate = due
        ScheduledPaymentDraftService.advanceToNextDueDate(payment: payment)
        return record
    }

    /// El borrador que creó el OTRO teléfono para esa ocurrencia, tal como llega por la nube: importe planificado, fecha
    /// del vencimiento, sin tocar.
    private func otherPhonesCopy(of payment: ScheduledPayment, occurrence: Date, createdAt: Date = .now) -> InboxDraft {
        let draft = InboxDraft(
            note: payment.name, amount: -abs(payment.amount), date: occurrence, account: payment.account,
            sourceType: payment.paymentCategory == PaymentCategory.subscription.rawValue ? .subscription : .scheduledPayment,
            status: .pending)
        draft.sourceScheduledPaymentID = payment.id.uuidString
        draft.createdAt = createdAt
        draft.updatedAt = createdAt
        return draft
    }

    private func pending(of payment: ScheduledPayment, _ context: ModelContext) throws -> [InboxDraft] {
        let id = payment.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>()).filter {
            $0.sourceScheduledPaymentID == id && $0.status == .pending && !$0.isDeleted
        }
    }

    // MARK: - Dos teléfonos

    @Test func copiaDeOtroTelefono_deUnaSuscripcionYaPagadaConOtroImporte_seQuitaSola() throws {
        let context = try makeTestContext()
        let payment = insertSubscription(context)
        let occurrence = payment.nextDueDate
        payOnTheMainPhone(payment, context)
        context.insert(otherPhonesCopy(of: payment, occurrence: occurrence))
        try context.save()
        #expect(try pending(of: payment, context).count == 1)

        let created = withNothingOnScreen { ScheduledPaymentDraftService.processDuePayments(context: context) }

        #expect(created == 0)
        #expect(try pending(of: payment, context).isEmpty)
        // El registro del banco sigue ahí: solo se fue la copia.
        let id = payment.id.uuidString
        #expect(try context.fetch(FetchDescriptor<TransactionItem>()).filter { $0.scheduledPaymentID == id }.count == 1)
    }

    @Test func planificadoYaPagado_alAbrirLaBandeja_seQuita() throws {
        let context = try makeTestContext()
        let payment = insertSubscription(context, name: "Supabase")
        let occurrence = payment.nextDueDate
        payOnTheMainPhone(payment, context, amount: -82.74)
        context.insert(otherPhonesCopy(of: payment, occurrence: occurrence))
        try context.save()

        // Con la Bandeja a la vista el barrido de `processDuePayments` espera; el de su apertura, no.
        let saved = ScheduledPaymentDraftService.inboxIsOnScreen
        ScheduledPaymentDraftService.inboxIsOnScreen = { true }
        defer { ScheduledPaymentDraftService.inboxIsOnScreen = saved }
        #expect(ScheduledPaymentDraftService.retireDraftsOfPaidOccurrences(context: context) == 0)
        #expect(ScheduledPaymentDraftService.retireDraftsOfPaidOccurrences(context: context, whileInboxLoads: true) == 1)
        #expect(try pending(of: payment, context).isEmpty)
    }

    @Test func copiaEditadaPorLaPersona_seQueda() throws {
        let context = try makeTestContext()
        let payment = insertSubscription(context, name: "Prime Video")
        let occurrence = payment.nextDueDate
        payOnTheMainPhone(payment, context, amount: -7.68)
        let copy = otherPhonesCopy(of: payment, occurrence: occurrence)
        copy.updatedAt = copy.createdAt.addingTimeInterval(120)
        context.insert(copy)
        try context.save()

        withNothingOnScreen { _ = ScheduledPaymentDraftService.processDuePayments(context: context) }

        #expect(try pending(of: payment, context).count == 1)
    }

    @Test func pendienteDeUnaOcurrenciaSinPagar_seQueda() throws {
        let context = try makeTestContext()
        let payment = insertSubscription(context)
        withNothingOnScreen { _ = ScheduledPaymentDraftService.processDuePayments(context: context) }
        #expect(try pending(of: payment, context).count == 1)

        // Otra pasada (otro arranque) no la toca ni crea otra.
        withNothingOnScreen { _ = ScheduledPaymentDraftService.processDuePayments(context: context) }
        #expect(try pending(of: payment, context).count == 1)
    }

    /// Revisor con checklist, ronda 1: hoy vence y ya está pagado; «Adelantar» crea el pendiente de la siguiente fechado
    /// hoy. No es una copia y se queda.
    @Test func adelantoCreadoElDiaDeUnaOcurrenciaPagada_seQueda() throws {
        let context = try makeTestContext()
        let account = Account(name: "BCP Crédito", currencyCode: "USD", colorHex: "#000000", iconName: "creditcard",
                              type: "credit")
        context.insert(account)
        let today = calendar.startOfDay(for: .now)
        let payment = ScheduledPayment(
            name: "Disney+", amount: 20.78, currencyCode: "USD", account: account, nextDueDate: today,
            dayOfMonth: calendar.component(.day, from: today),
            paymentCategory: PaymentCategory.subscription.rawValue, isActive: true)
        context.insert(payment)
        payOnTheMainPhone(payment, context)
        let advanced = try #require(ScheduledPaymentDraftService.createAdvancedDraft(from: payment, context: context))
        try context.save()
        #expect(advanced.originReasonKey == PagoYaRegistradoLogic.marcaDeAdelanto)

        withNothingOnScreen { _ = ScheduledPaymentDraftService.processDuePayments(context: context) }
        #expect(ScheduledPaymentDraftService.retireDraftsOfPaidOccurrences(context: context, whileInboxLoads: true) == 0)

        #expect(try pending(of: payment, context).count == 1)
    }

    // MARK: - El mismo pago dos veces (SUNAT)

    @Test func mismoPagoDosVeces_sinPagar_quedaUno() throws {
        let context = try makeTestContext()
        let account = Account(name: "BCP", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "debit")
        context.insert(account)
        let due = daysAgo(1)
        let sunat = ScheduledPayment(
            name: "SUNAT", amount: 800, currencyCode: "PEN", account: account, nextDueDate: due,
            dayOfMonth: calendar.component(.day, from: due), paymentCategory: "recurring", isActive: true)
        context.insert(sunat)
        // El del teléfono principal (de ayer) y la copia del otro (de hoy), idénticos.
        context.insert(otherPhonesCopy(of: sunat, occurrence: due, createdAt: daysAgo(1).addingTimeInterval(6 * 3600)))
        context.insert(otherPhonesCopy(of: sunat, occurrence: due, createdAt: .now))
        try context.save()

        withNothingOnScreen { _ = ScheduledPaymentDraftService.processDuePayments(context: context) }

        let left = try pending(of: sunat, context)
        #expect(left.count == 1)
        // Se queda el más antiguo, el mismo que elegiría el otro teléfono.
        #expect(left.first.map { calendar.isDate($0.createdAt, inSameDayAs: daysAgo(1)) } == true)
    }

    // MARK: - Cableado

    private static func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func elArranqueEsperaALaNubeAntesDeCrearBorradores() throws {
        let boot = try Self.source("Yala/App/AppBootstrapper.swift")
        let step = try #require(boot.range(of: "// 4. Process due scheduled payments"))
        let tail = boot[step.upperBound...]
        let wait = try #require(tail.range(of: "await awaitPersonalStoreReady(for: context)"))
        let create = try #require(tail.range(of: "processDueScheduledPayments(context: context)"))
        #expect(wait.lowerBound < create.lowerBound)
        // Y el primer plano no lo adelanta mientras espera.
        #expect(boot.contains("if shouldProcessPayments, !bootDuePaymentsWaitingForStore {"))
    }

    @Test func laBandejaLimpiaAlAbrirse_antesDeCargar() throws {
        let inbox = try Self.source("Yala/App/ViewModels/InboxViewModel.swift")
        let retire = try #require(inbox.range(of: "retireCopiesOfRecordedPayments(context: context)\n            loadData()"))
        #expect(!retire.isEmpty)
        #expect(inbox.contains("retireDraftsOfPaidOccurrences(context: context, whileInboxLoads: true)"))
    }

    @Test func processDuePayments_barreAntesDeCrear() throws {
        let service = try Self.source("Yala/App/Services/ScheduledPaymentDraftService.swift")
        let sweep = try #require(service.range(of: "if retireDraftsOfPaidOccurrences(context: context) > 0"))
        let loop = try #require(service.range(of: "for payment in duePayments {"))
        #expect(sweep.lowerBound < loop.lowerBound)
    }
}
