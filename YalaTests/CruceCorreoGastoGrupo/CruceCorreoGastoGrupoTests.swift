//
//  CruceCorreoGastoGrupoTests.swift
//  YalaTests
//
//  YAL-705: el cargo del banco frente a un gasto de grupo planificado. El caso de Jürgen: Movistar cobra S/ 89.90 e
//  «Internet» está planificado en S/ 89.00 entre dos (tu cuota, S/ 44.50). Pasa por el código real del correo
//  (`materialize`), la Bandeja (`InboxViewModel`), «Separar», la plantilla del formulario y la aprobación. La pareja de la
//  IA liviana se apunta a mano: aquí no se llama al modelo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Cruce del correo con un gasto de grupo planificado", .serialized, .lastUsedAccountIsolated)
@MainActor
struct CruceCorreoGastoGrupoTests {

    init() { iCloudSyncService.shared._testReset() }

    // MARK: - Andamio

    private struct Escena {
        let context: ModelContext
        let group: SplitGroup
        let members: [SplitMember]
        let account: Account
        let payment: ScheduledPayment
        let defaults: UserDefaults
    }

    private func dia(_ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func montar(_ splitType: SplitType = .equal, share: Double = 44.50, total: Double = 89) throws -> Escena {
        let context = try makeTestContext()
        let group = SplitGroup(name: "Casa", currencyCode: "PEN")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        context.insert(me); context.insert(ana)
        let account = makeTestAccount(context: context, name: "BCP Crédito", currencyCode: "PEN")
        let payment = ScheduledPayment(name: "Internet", amount: share, currencyCode: "PEN", account: account,
                                       nextDueDate: dia(11, 20), dayOfMonth: 20)
        payment.groupZoneID = group.cloudKitZoneID
        payment.splitTotalAmount = total
        payment.splitType = splitType.rawValue
        payment.setSplitConfig(participantIDs: [me.id, ana.id],
                               values: splitType == .exact ? [me.id: share, ana.id: total - share] : [:])
        context.insert(payment)
        try context.save()
        return Escena(context: context, group: group, members: [me, ana], account: account, payment: payment,
                      defaults: makeIsolatedDefaults())
    }

    @discardableResult
    private func vence(_ e: Escena) throws -> InboxDraft {
        let draft = ScheduledPaymentDraftService.createDraftForOccurrence(
            from: e.payment, date: e.payment.nextDueDate, context: e.context)
        try e.context.save()
        return draft
    }

    private func correo(_ amount: Double, _ date: String, _ e: Escena, merchant: String = "MOVISTAR",
                        currency: String = "PEN") throws {
        // Llega el mismo día del cargo: una fecha posterior a la recepción no se cree.
        let recibido = try #require(ISO8601DateFormatter().date(from: "\(date)T23:00:00Z"))
        let json: [String: Any] = [
            "id": UUID().uuidString, "received_at_ms": recibido.timeIntervalSince1970 * 1000, "kind": "expense",
            "amount": amount, "currency": currency, "merchant": merchant, "date": date, "bank": "BCP",
            "account_last4": "4821",
        ]
        let dto = try JSONDecoder().decode(BankEmailDraftDTO.self, from: JSONSerialization.data(withJSONObject: json))
        let count = BankEmailDraftService.materialize([dto], context: e.context,
                                                      defaults: makeIsolatedDefaults(prefix: "materializeAislado"))
        #expect(count == 1)
    }

    private func pendientes(_ e: Escena) throws -> [InboxDraft] {
        try e.context.fetch(FetchDescriptor<InboxDraft>()).filter { $0.status == .pending }
    }

    /// Lo que la IA liviana deja apuntado cuando dice que el correo es ese gasto.
    private func apuntarIA(_ e: Escena) throws {
        let draft = try #require(try pendientes(e).first { $0.sourceType == .emailAlert })
        BandejaIAParejas.apuntar(draftKey: BandejaIAParejas.clave(of: draft), paymentID: e.payment.id, e.defaults)
    }

    private func bandeja(_ e: Escena) -> InboxViewModel {
        let vm = InboxViewModel()
        vm.distinctDefaults = e.defaults
        vm.setContext(e.context)
        return vm
    }

    private func registro(_ draft: InboxDraft) throws -> InboxJoinRecord {
        guard case .record(let record) = InboxJoinRecord.read(draft.joinRecordRaw) else {
            throw CocoaError(.coderValueNotFound)
        }
        return record
    }

    private func plantilla(_ draft: InboxDraft, _ e: Escena) throws -> GroupExpensePrefillTemplate {
        GroupScheduledExpenseTemplateLogic.buildTemplate(
            payment: e.payment, draftDate: draft.effectiveDate, realTotal: try registro(draft).groupRealTotal,
            fallbackAccount: draft.account)
    }

    /// Movistar 89.90 ya confirmado como «Internet».
    private func confirmado(_ e: Escena) throws -> InboxDraft {
        let holder = try vence(e)
        try correo(89.90, "2026-11-20", e)
        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        #expect(InboxArrivalJoin.confirmPlanned(question.arriving, paymentID: e.payment.id, context: e.context))
        return holder
    }

    // MARK: - La primera vez

    @Test("Movistar 89.90 frente a Internet 89.00: no se une solo; pregunta con el total real y la cuota nueva")
    func primeraVez_pregunta() throws {
        let e = try montar()
        let holder = try vence(e)
        try correo(89.90, "2026-11-20", e)
        #expect(try pendientes(e).count == 2)
        #expect(bandeja(e).plannedQuestions.isEmpty, "los nombres no se parecen: sin la IA no hay pareja")

        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        #expect(question.isGroup)
        #expect(question.paymentName == "Internet")
        #expect(question.plannedDraft === holder)
        let detail = try #require(question.groupDetail)
        #expect(detail.contains("89.90") || detail.contains("89,90"))
        #expect(detail.contains("44.95") || detail.contains("44,95"))
    }

    @Test("Se compara con el total, no con la cuota: un cargo igual a la cuota no es ese gasto")
    func laCuotaNoCasa() throws {
        let e = try montar()
        try vence(e)
        try correo(44.50, "2026-11-20", e, merchant: "INTERNET")
        #expect(bandeja(e).plannedQuestions.isEmpty)
    }

    @Test("La IA liviana recibe el total del grupo")
    func laIAVeElTotal() throws {
        let e = try montar()
        try vence(e)
        var targets = InboxPlannedTargets(pending: try pendientes(e), context: e.context)
        let planned = try #require(targets.all().first?.planned)
        #expect(planned.amount == -89)
        #expect(planned.currencyCode == "PEN")
    }

    // MARK: - Confirmar

    @Test("«Sí»: el borrador del grupo se queda con la cuota nueva, las dos fuentes y el total real para el formulario")
    func confirmar_unePrellenaYSepara() throws {
        let e = try montar()
        let holder = try confirmado(e)
        #expect(try pendientes(e).count == 1)
        #expect(holder.sourceType == .groupScheduledExpense)
        #expect(holder.amount == -44.95)
        #expect(holder.note == "Internet")
        #expect(holder.needsUserInput.isEmpty, "no le falta nada: lo pide su formulario")
        #expect(holder.splitGroupZoneID == e.group.cloudKitZoneID)
        #expect(holder.joinedSources?.count == 2)
        #expect(try registro(holder).groupRealTotal == 89.90)
        #expect(e.payment.splitTotalAmount == 89, "el planificado no se toca")

        let template = try plantilla(holder, e)
        #expect(template.totalAmount == 89.90)
        #expect(template.totalBeforeCharge == 89)
        #expect(!GroupScheduledExpenseTemplateLogic.showsExactTotalNotice(template, splitType: .equal, isBalanced: false))

        let separated = try #require(InboxArrivalJoin.separate(holder, context: e.context))
        #expect(separated.map(\.amount) == [-89.90])
        #expect(holder.amount == -44.50)
        #expect(holder.needsUserInput.isEmpty)
        #expect(holder.joinRecordRaw == nil)
    }

    @Test("Una segunda fuente del mismo cargo se une también, sin pisar la cuota con el total")
    func segundaFuente() throws {
        let e = try montar()
        let holder = try confirmado(e)
        let applePay = InboxDraft(note: "Movistar", amount: -89.90, date: dia(11, 20, 9), account: e.account,
                                  sourceType: .applePay, rawText: "S/89.90", needsUserInput: [], status: .pending)
        e.context.insert(applePay)
        let outcome = InboxArrivalJoin.joinBeforeSave(
            [InboxArrivalJoin.Arrival(draft: applePay, currencyCode: "PEN")], context: e.context)
        #expect(outcome.absorbed.count == 1)
        #expect(holder.amount == -44.95)
        #expect(holder.joinedSources?.count == 3)
        #expect(holder.needsUserInput.isEmpty)
    }

    // MARK: - El mes siguiente

    @Test("Aprobado, lo aprendido se queda: el mes siguiente Movistar 89.90 se une solo; con otro monto pregunta")
    func mesSiguiente() throws {
        let e = try montar()
        let holder = try confirmado(e)
        ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved(
            draft: holder, expenseID: UUID().uuidString, context: e.context)
        #expect(try pendientes(e).isEmpty)
        #expect(Calendar.current.component(.month, from: e.payment.nextDueDate) == 12)

        // La marca no se ve en Archivados ni cuenta el pago por su lado.
        #expect(holder.status == .approved)
        #expect(!holder.isShownInArchive)
        #expect(holder.splitGroupZoneID == nil)
        let paid = ScheduledPaymentPaidStatusHelper.loadPaidAmounts(
            for: [e.payment], interval: DateInterval(start: dia(11, 1), end: Date.distantFuture), context: e.context)
        #expect(paid.isEmpty)

        let next = try vence(e)
        try correo(89.90, "2026-12-20", e)
        #expect(try pendientes(e).count == 1, "aprendido el comercio y confirmado el monto: se une solo")
        #expect(next.amount == -44.95)

        // Otro monto, dentro de lo dudoso: se pregunta sin la IA, porque el comercio ya está aprendido.
        _ = try #require(InboxArrivalJoin.separate(next, context: e.context))
        for draft in try pendientes(e) where draft.sourceType == .emailAlert { e.context.delete(draft) }
        try e.context.save()
        try correo(95, "2026-12-20", e)
        #expect(try pendientes(e).count == 2)
        #expect(bandeja(e).plannedQuestions.map(\.paymentID) == [e.payment.id])
    }

    @Test("Sin nada unido, aprobar borra el borrador como siempre")
    func aprobarSinUnir_borra() throws {
        let e = try montar()
        let holder = try vence(e)
        ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved(
            draft: holder, expenseID: UUID().uuidString, context: e.context)
        #expect(try e.context.fetchCount(FetchDescriptor<InboxDraft>()) == 0)
    }

    // MARK: - La ocurrencia que se paga

    private func aprobar(_ draft: InboxDraft, _ e: Escena) {
        ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved(
            draft: draft, expenseID: UUID().uuidString, context: e.context)
    }

    private func semanal(_ e: Escena, dias: String, desde: Date) throws {
        e.payment.recurrenceType = RecurrenceType.weekly.rawValue
        e.payment.recurrenceInterval = 1
        e.payment.selectedWeekdays = dias
        e.payment.nextDueDate = desde
        try e.context.save()
    }

    @Test("Lunes y jueves: el lunes cobrado con fecha del jueves no tapa el jueves")
    func laMarcaNoTapaOtraOcurrencia() throws {
        let e = try montar()
        try semanal(e, dias: "2,5", desde: dia(11, 16))
        let lunes = try vence(e)
        try correo(89.90, "2026-11-19", e)
        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        #expect(InboxArrivalJoin.confirmPlanned(question.arriving, paymentID: e.payment.id, context: e.context))
        aprobar(lunes, e)
        #expect(Calendar.current.isDate(e.payment.nextDueDate, inSameDayAs: dia(11, 19)))

        ScheduledPaymentDraftService.processDuePayments(context: e.context)
        let jueves = try #require(try pendientes(e).first)
        #expect(Calendar.current.isDate(try #require(jueves.date), inSameDayAs: dia(11, 19)))
    }

    @Test("Deshacer un salto recrea el pendiente aunque el mes tenga una marca aprobada")
    func laMarcaNoImpideDeshacerUnSalto() throws {
        let e = try montar()
        try semanal(e, dias: "3", desde: dia(11, 3))
        let primero = try vence(e)
        try correo(89.90, "2026-11-03", e)
        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        #expect(InboxArrivalJoin.confirmPlanned(question.arriving, paymentID: e.payment.id, context: e.context))
        aprobar(primero, e)
        #expect(try pendientes(e).isEmpty)
        ScheduledPaymentDraftService.recreateDraftIfNeeded(for: e.payment, date: dia(11, 10), context: e.context)
        #expect(try pendientes(e).count == 1)
    }

    @Test("Un pendiente atrasado que absorbe el cargo de otro día no se come la próxima fecha")
    func atrasado_noAvanzaLaProxima() throws {
        let e = try montar()
        let atrasado = try vence(e)
        e.payment.nextDueDate = dia(12, 20)
        try e.context.save()
        try correo(89.90, "2026-11-21", e)
        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        #expect(InboxArrivalJoin.confirmPlanned(question.arriving, paymentID: e.payment.id, context: e.context))
        aprobar(atrasado, e)
        #expect(Calendar.current.isDate(e.payment.nextDueDate, inSameDayAs: dia(12, 20)))
    }

    @Test("Lunes atrasado con el cargo del jueves: el jueves sigue pendiente")
    func atrasadoConElCargoDeLaProximaFecha() throws {
        let e = try montar()
        try semanal(e, dias: "2,5", desde: dia(11, 16))
        let lunes = try vence(e)
        e.payment.nextDueDate = dia(11, 19)
        try e.context.save()
        try correo(89.90, "2026-11-19", e)
        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        #expect(InboxArrivalJoin.confirmPlanned(question.arriving, paymentID: e.payment.id, context: e.context))
        aprobar(lunes, e)
        ScheduledPaymentDraftService.processDuePayments(context: e.context)
        let jueves = try #require(try pendientes(e).first)
        #expect(Calendar.current.isDate(try #require(jueves.date), inSameDayAs: dia(11, 19)))
    }

    @Test("De un grupo archivado no se pregunta ni se une")
    func grupoArchivado_fuera() throws {
        let e = try montar()
        try vence(e)
        e.group.isArchived = true
        try correo(89.90, "2026-11-20", e)
        try apuntarIA(e)
        #expect(bandeja(e).plannedQuestions.isEmpty)
    }

    // MARK: - «No»

    @Test("«No»: no se vuelve a preguntar por esa pareja")
    func negar() throws {
        let e = try montar()
        try vence(e)
        try correo(89.90, "2026-11-20", e)
        try apuntarIA(e)
        let question = try #require(bandeja(e).plannedQuestions.first)
        InboxPlannedDistinct.markDistinct([question.arriving], paymentID: e.payment.id, e.defaults)
        #expect(bandeja(e).plannedQuestions.isEmpty)
        #expect(try pendientes(e).count == 2)
    }

    // MARK: - Montos exactos y otra moneda

    @Test("Reparto exacto: la cuota no cambia sola y el formulario avisa hasta que los montos suman el total nuevo")
    func exacto_avisa() throws {
        let e = try montar(.exact)
        let holder = try confirmado(e)
        #expect(holder.amount == -44.50)
        let template = try plantilla(holder, e)
        let vm = GroupExpenseViewModel(group: e.group, members: e.members, memberNameLookup: [:])
        vm.setContext(e.context)
        vm.applyTemplate(template)
        #expect(vm.amount == 89.90)
        #expect(!vm.isSharesBalanced)
        #expect(GroupScheduledExpenseTemplateLogic.showsExactTotalNotice(
            template, splitType: vm.splitType, isBalanced: vm.isSharesBalanced))

        vm.exactAmounts[e.members[1].id.uuidString] = "45.40"
        #expect(vm.isSharesBalanced)
        #expect(!GroupScheduledExpenseTemplateLogic.showsExactTotalNotice(
            template, splitType: vm.splitType, isBalanced: vm.isSharesBalanced))
    }

    @Test("Cuota y total: proporción al céntimo, y otra moneda no pisa lo planificado")
    func reglaDeLaCuota() {
        let equal = GastoDeGrupoPlanificado(total: 89, currencyCode: "PEN", isExact: false)
        #expect(equal.share(planned: 44.50, realTotal: 89.90) == 44.95)
        #expect(equal.share(planned: -44.50, realTotal: nil) == 44.50)
        #expect(equal.realTotal(from: .init(amount: -89.90, currencyCode: "PEN")) == 89.90)
        #expect(equal.realTotal(from: .init(amount: -89.90, currencyCode: nil)) == 89.90)
        #expect(equal.realTotal(from: .init(amount: -24, currencyCode: "USD")) == nil)
        let thirds = GastoDeGrupoPlanificado(total: 90, currencyCode: "PEN", isExact: false)
        #expect(thirds.share(planned: 30, realTotal: 100) == 33.33)
    }

    // MARK: - Los personales, igual

    @Test("Un planificado personal fijo con otro monto ya confirmado sigue preguntando")
    func personal_sinCambios() {
        let arrival = BandejaPlanificadoMatchLogic.Arrival(
            amount: -44.90, currencyCode: "PEN", date: dia(11, 20), merchants: ["NETFLIX.COM"], sources: [.bankEmail])
        func planned(_ confirmed: [Double]) -> BandejaPlanificadoMatchLogic.Planned {
            .init(paymentID: UUID(), name: "Netflix", aliases: ["NETFLIX.COM"], amount: -39.90, currencyCode: "PEN",
                  isEstimate: false, occurrence: dia(11, 20), confirmedAmounts: confirmed)
        }
        #expect(BandejaPlanificadoMatchLogic.compare(arrival, planned([])).level == .doubtful)
        #expect(BandejaPlanificadoMatchLogic.compare(arrival, planned([44.90])).level == .strong)
    }
}
