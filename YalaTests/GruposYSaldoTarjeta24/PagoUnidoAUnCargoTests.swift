//
//  PagoUnidoAUnCargoTests.swift
//  YalaTests / GruposYSaldoTarjeta24
//
//  Un pago planificado atrasado que ya absorbió el cargo del banco lleva la fecha del cargo, no la suya (YAL-748). Descartarlo,
//  devolverlo o aprobarlo no puede saltarse la próxima fecha, en los de grupo y en los personales; y guardarlo como gasto de
//  grupo quita también el aviso y la tarjeta del cargo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Grupos y saldo · pago unido a un cargo", .serialized, .lastUsedAccountIsolated)
@MainActor
struct PagoUnidoAUnCargoTests {

    init() { iCloudSyncService.shared._testReset() }

    private struct Escena {
        let context: ModelContext
        let account: Account
        let payment: ScheduledPayment
        let deGrupo: Bool
    }

    private func dia(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func esDia(_ date: Date?, _ month: Int, _ day: Int) -> Bool {
        date.map { Calendar.current.isDate($0, inSameDayAs: dia(month, day)) } ?? false
    }

    private func montar(deGrupo: Bool) throws -> Escena {
        let context = try makeTestContext()
        DraftService.shared.setContext(context)
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let categoria = Category(name: "Casa", colorHex: "#5457E8", isIncome: false)
        context.insert(categoria)
        let sub = Subcategory(name: "Internet", category: categoria)
        context.insert(sub)
        let payment = ScheduledPayment(name: "Internet", amount: 89.90, currencyCode: "PEN", account: account,
                                       subcategory: sub, nextDueDate: dia(11, 20), dayOfMonth: 20)
        if deGrupo {
            let group = SplitGroup(name: "Casa", currencyCode: "PEN")
            context.insert(group)
            let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
            context.insert(me)
            payment.groupZoneID = group.cloudKitZoneID
            payment.splitTotalAmount = 89.90
        }
        context.insert(payment)
        try context.save()
        return Escena(context: context, account: account, payment: payment, deGrupo: deGrupo)
    }

    /// El borrador del 20-nov, descartado (la próxima fecha pasa al 20-dic) y devuelto a pendientes.
    private func atrasado(_ e: Escena) throws -> InboxDraft {
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(
            from: e.payment, date: e.payment.nextDueDate, context: e.context)
        try e.context.save()
        #expect(draft.sourceType == (e.deGrupo ? .groupScheduledExpense : .scheduledPayment))
        try DraftService.shared.rejectDraft(draft)
        #expect(esDia(e.payment.nextDueDate, 12, 20))
        try DraftService.shared.returnToPending(draft)
        #expect(!e.payment.isDateSkipped(dia(11, 20)))
        return draft
    }

    private let cargoCreado = Date(timeIntervalSince1970: 1_795_300_000)

    /// El cargo del 21-nov, unido como lo deja la unión: el borrador toma la fecha del banco y recuerda la suya.
    private func unirCargo(_ draft: InboxDraft, _ e: Escena, el fecha: Date? = nil) throws {
        let fecha = fecha ?? dia(11, 21)
        func campos(_ fecha: Date?, _ nota: String) -> InboxJoinRecord.Fields {
            .init(note: nota, amount: draft.amount, date: fecha, accountShortcutID: e.account.shortcutID,
                  subcategoryShortcutID: draft.subcategory?.shortcutID, cachedCurrencyCode: "PEN")
        }
        let cargo = InboxJoinRecord.Member(
            facts: .init(source: InboxMatchLogic.Source.applePay.rawValue, currencyCode: "PEN", last4: nil, hasExactTime: true),
            fields: campos(fecha, "MOVISTAR"), sourceTypeRaw: DraftSourceType.applePay.rawValue,
            createdAt: cargoCreado, rawText: nil, evidence: nil, confidenceAmount: nil, confidenceDate: nil,
            confidenceMerchant: nil, confidenceSubcategory: nil, joinedAt: fecha)
        let record = InboxJoinRecord(
            version: InboxJoinRecord.currentVersion,
            holderSource: .init(source: InboxMatchLogic.Source.planned.rawValue, currencyCode: "PEN", last4: nil,
                                hasExactTime: false),
            holderBefore: campos(draft.date, draft.note), holderAfter: campos(fecha, draft.note), members: [cargo])
        draft.joinRecordRaw = try #require(record.encoded())
        draft.date = fecha
        try e.context.save()
    }

    @Test("El caso del ticket: descartarlo otra vez salta noviembre, no diciembre", arguments: [true, false])
    func descartar(deGrupo: Bool) throws {
        let e = try montar(deGrupo: deGrupo)
        let draft = try atrasado(e)
        try unirCargo(draft, e)
        try DraftService.shared.rejectDraft(draft)
        #expect(e.payment.isDateSkipped(dia(11, 20)))
        #expect(!e.payment.isDateSkipped(dia(12, 20)))
        #expect(esDia(e.payment.nextDueDate, 12, 20))
        #expect(esDia(draft.date, 11, 21), "conserva la fecha del cargo")

        // Y devolverlo deshace noviembre, que es lo que se había saltado.
        try DraftService.shared.returnToPending(draft)
        #expect(!e.payment.isDateSkipped(dia(11, 20)))
        #expect(esDia(e.payment.nextDueDate, 12, 20))
    }

    @Test("Borrarlo tampoco se lleva diciembre", arguments: [true, false])
    func borrar(deGrupo: Bool) throws {
        let e = try montar(deGrupo: deGrupo)
        let draft = try atrasado(e)
        try unirCargo(draft, e)
        try DraftService.shared.deleteDraft(draft)
        #expect(e.payment.isDateSkipped(dia(11, 20)) && !e.payment.isDateSkipped(dia(12, 20)))
        #expect(esDia(e.payment.nextDueDate, 12, 20))
    }

    @Test("Uno personal: aprobarlo deja diciembre pendiente")
    func aprobarPersonal() throws {
        let e = try montar(deGrupo: false)
        let draft = try atrasado(e)
        try unirCargo(draft, e)
        let tx = try DraftService.shared.approveDraft(draft, currencyConverter: CurrencyConverter())
        #expect(esDia(tx.date, 11, 21))
        #expect(esDia(e.payment.nextDueDate, 12, 20), "antes pasaba al 20 de enero")
    }

    @Test("El que está al día sigue igual: descartarlo salta el suyo y avanza")
    func alDia() throws {
        let e = try montar(deGrupo: true)
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(
            from: e.payment, date: e.payment.nextDueDate, context: e.context)
        try unirCargo(draft, e)
        try DraftService.shared.rejectDraft(draft)
        #expect(e.payment.isDateSkipped(dia(11, 20)))
        #expect(esDia(e.payment.nextDueDate, 12, 20))
    }

    @Test("Descartado en el otro teléfono: el barrido lo archiva por su fecha, no por la del cargo")
    func descartadoEnOtroTelefono() throws {
        let e = try montar(deGrupo: true)
        let draft = try atrasado(e)
        try unirCargo(draft, e)
        e.payment.skipDate(dia(11, 20))
        try e.context.save()
        ScheduledPaymentDraftService.processDuePayments(context: e.context)
        #expect(draft.status == .rejected)
    }

    @Test("Un adelanto unido: descartarlo salta la próxima fecha y devolverlo la deshace")
    func adelanto() throws {
        let e = try montar(deGrupo: false)
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(from: e.payment, date: dia(11, 3), context: e.context)
        try unirCargo(draft, e)
        try DraftService.shared.rejectDraft(draft)
        #expect(e.payment.isDateSkipped(dia(11, 20)))
        try DraftService.shared.returnToPending(draft)
        #expect(!e.payment.isDateSkipped(dia(11, 20)))
        #expect(esDia(draft.date, 11, 21))
    }

    @Test("«Ya lo apunté» desde un atrasado unido: diciembre sigue pendiente")
    func asociarUnRegistro() throws {
        let e = try montar(deGrupo: false)
        let draft = try atrasado(e)
        try unirCargo(draft, e)
        let tx = TransactionItem(date: dia(11, 21), amount: -89.90, currencyCode: "PEN", account: e.account)
        e.context.insert(tx)
        try e.context.save()
        let vm = ScheduledPaymentsViewModel()
        vm.setContext(e.context)
        vm.associateTransaction(tx, to: e.payment, occurrence: draft.scheduledOccurrenceDate)
        #expect(esDia(e.payment.nextDueDate, 12, 20), "antes pasaba al 20 de enero")
        #expect(draft.status == .rejected)

        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let hoja = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Inbox/InboxDraftEditSheet.swift"),
                              encoding: .utf8)
        #expect(hoja.contains("InboxLinkExistingTarget(payment: payment, occurrence: draft.scheduledOccurrenceDate)"))
    }

    @Test("Lunes atrasado con el cargo del jueves: resolver el jueves no retira el lunes")
    func resolverLaProximaNoRetiraElAtrasado() throws {
        let e = try montar(deGrupo: false)
        e.payment.recurrenceType = RecurrenceType.weekly.rawValue
        e.payment.recurrenceInterval = 1
        e.payment.selectedWeekdays = "2,5"
        e.payment.nextDueDate = dia(11, 16)
        let lunes = ScheduledPaymentDraftService.createDraftForOccurrence(from: e.payment, date: dia(11, 16), context: e.context)
        try unirCargo(lunes, e, el: dia(11, 19))
        e.payment.nextDueDate = dia(11, 19)
        let tx = TransactionItem(date: dia(11, 19), amount: -89.90, currencyCode: "PEN", account: e.account)
        e.context.insert(tx)
        try e.context.save()
        let vm = ScheduledPaymentsViewModel()
        vm.setContext(e.context)
        vm.associateTransaction(tx, to: e.payment, occurrence: dia(11, 19))
        #expect(lunes.status == .pending)
    }

    // MARK: - El aviso y la tarjeta del cargo

    @MainActor private final class Recibidas {
        var avisos: [Set<String>] = []
        var tarjetas: [Set<String>] = []
    }

    private func escuchando(_ body: () throws -> Void) rethrows -> Recibidas {
        let recibidas = Recibidas()
        DraftService.shared.onNoticeKeysForTests = { recibidas.avisos.append($0) }
        DraftService.shared.onLiveCardKeysForTests = { recibidas.tarjetas.append($0) }
        defer {
            DraftService.shared.onNoticeKeysForTests = nil
            DraftService.shared.onLiveCardKeysForTests = nil
        }
        try body()
        return recibidas
    }

    @Test("Guardar el gasto de grupo de un pago planificado cierra el aviso y la tarjeta del cargo que absorbió")
    func cierraAlGuardarElPlanificado() throws {
        let e = try montar(deGrupo: true)
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(
            from: e.payment, date: e.payment.nextDueDate, context: e.context)
        try unirCargo(draft, e)
        let suya = ClaveBorrador.de(draft.createdAt)
        let recibidas = escuchando {
            ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved(
                draft: draft, expenseID: UUID().uuidString, context: e.context)
        }
        for claves in [recibidas.avisos, recibidas.tarjetas] {
            #expect(claves.count == 1)
            #expect(claves.first?.contains(suya) == true && claves.first?.contains(ClaveBorrador.de(cargoCreado)) == true)
        }
    }

    @Test("Pasar un gasto personal a un grupo también los cierra")
    func cierraAlConvertir() throws {
        let e = try montar(deGrupo: false)
        let draft = InboxDraft(note: "Movistar", amount: -89.90, date: dia(11, 21), account: e.account,
                               sourceType: .applePay, status: .pending)
        e.context.insert(draft)
        try unirCargo(draft, e)
        let suya = ClaveBorrador.de(draft.createdAt)
        let recibidas = escuchando {
            DraftService.shared.handleDraftConvertedToGroupExpense(draft, context: e.context)
        }
        for claves in [recibidas.avisos, recibidas.tarjetas] {
            #expect(claves.count == 1)
            #expect(claves.first?.contains(suya) == true && claves.first?.contains(ClaveBorrador.de(cargoCreado)) == true)
        }
    }
}
