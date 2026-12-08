//
//  AprobarDosVecesTrasVaciarTests.swift
//  YalaTests
//
//  Lote L22 · dos cards que comparten el mismo final de dinero: tras «Vaciar datos», el dispositivo que vació y el que
//  recibe la señal puentean el mismo gasto o la misma liquidación antes de cruzarse por el espejo, y cada uno deja su
//  borrador en la Bandeja.
//  - card «Tras vaciar datos en un dispositivo, un gasto de grupo puede salir dos veces en el otro con dos borradores»
//    (ticket `wipe-division-complement-can-be-bridged-twice`);
//  - card «Si el dispositivo que vació repone justo cuando el otro deja de esperarle, un gasto o un pago de grupo sale dos
//    veces» (ticket `wipe-division-takeover-can-cross-a-late-origin-before-the-mirror`).
//
//  Lo que costaba dinero —aprobar los dos borradores y que el banco contara el gasto o el pago dos veces— lo cerraron
//  guardas posteriores a los tickets: la del segundo borrador de cuenta de un gasto (card 9o4n, `DraftService.hasRealLeg`) y
//  la marca de aprobación de una liquidación (`ensureSettlementNotAlreadyApproved`). Aquí se fijan en el escenario del
//  vaciado, con los dos borradores NO opt-in que dejan dos dispositivos.
//
//  Mutantes que estas pruebas tumban: quitar el `if try hasRealLeg(...)` de `approveGroupExpenseAccountDraft`, y hacer que
//  `ensureSettlementNotAlreadyApproved` salga sin mirar la marca.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("L22 · tras vaciar, aprobar los dos borradores de dos dispositivos no cuenta doble", .serialized,
       .privateSessionMarksIsolated)
@MainActor
struct AprobarDosVecesTrasVaciarTests {

    // MARK: - Infra (harness de `GroupExpenseSecondAccountDraftTests`)

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "L22AD-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "L22AD-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "L22AD-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private struct Fixture {
        let group: SplitGroup
        let me: SplitMember
        let ana: SplitMember
        let bank: Account
        let cash: Account
    }

    private func makeFixture(_ context: ModelContext) throws -> Fixture {
        let group = SplitGroup(name: "Viaje", currencyCode: "USD")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        context.insert(me)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        context.insert(ana)
        let bank = Account(name: "Banco", currencyCode: "USD", colorHex: "#222222",
                           iconName: "building.columns", type: "bank")
        context.insert(bank)
        let cash = Account(name: "Efectivo", currencyCode: "USD", colorHex: "#111111",
                           iconName: "banknote", type: "cash")
        context.insert(cash)
        try context.save()
        return Fixture(group: group, me: me, ana: ana, bank: bank, cash: cash)
    }

    private func withEnvironment(_ context: ModelContext, _ body: () throws -> Void) throws {
        let dir = context.container.configurations.first?.url.deletingLastPathComponent()
        GroupTransactionBridge.shared.setContext(context)
        DraftService.shared.setContext(context)
        let previousPrivateSession = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        let previousIntentDefaults = GroupsPendingBridgeIntent.defaults
        GroupsPendingBridgeIntent.defaults = makeIsolatedDefaults()
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            context.rollback()
            DraftService.shared.setContext(nil)
            GroupTransactionBridge.shared._testClearContext()
            SessionState.shared.hasPrivateSession = previousPrivateSession
            GroupsPendingBridgeIntent.defaults = previousIntentDefaults
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            if let dir { discardTestStoreDirectory(dir) }
        }
        try body()
    }

    private func freshContext() throws -> ModelContext {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("L22Aprobar-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return try makeContext(dir)
    }

    // MARK: - Card: el gasto de grupo con dos borradores de cuenta

    /// El borrador «¿de qué cuenta salió?» de un gasto que pagué yo, como lo deja el puente en cada dispositivo
    /// (`createDraftCaseA`). Los dos que llegan al juntarse por el espejo son de puente, ninguno opt-in.
    private func insertAccountDraft(_ context: ModelContext, _ expense: SplitExpense, group: SplitGroup,
                                    account: Account) throws -> InboxDraft {
        let draft = InboxDraft(
            note: expense.expenseDescription, amount: -expense.amount, date: expense.date, account: account,
            sourceType: .groupExpense, confidenceAmount: 1.0, confidenceDate: 1.0, confidenceMerchant: 1.0,
            needsUserInput: GroupDraftFinalizationLogic.caseADraftNeedsUserInput(needsSubcategory: false),
            splitExpenseID: expense.id.uuidString, splitGroupZoneID: expense.groupZoneID,
            originGroupName: group.name, optInPersonalOnly: false)
        context.insert(draft)
        try context.save()
        return draft
    }

    @Test("dos borradores de cuenta del mismo gasto: el segundo no crea otra pata en tus cuentas")
    func expense_twoDevicesDrafts_secondApprovalDoesNotCountTwice() throws {
        let context = try freshContext()
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let expense = SplitExpense(groupZoneID: f.group.cloudKitZoneID, amount: 90, currencyCode: "USD",
                                       expenseDescription: "Cena", paidByMemberID: f.me.id.uuidString)
            context.insert(expense)
            context.insert(SplitShare(expenseID: expense.id, memberID: f.me.id.uuidString, amount: 30,
                                      groupZoneID: f.group.cloudKitZoneID))
            context.insert(SplitShare(expenseID: expense.id, memberID: f.ana.id.uuidString, amount: 60,
                                      groupZoneID: f.group.cloudKitZoneID))
            try context.save()
            // El del dispositivo que vació y el del que recibió la señal.
            let fromOrigin = try insertAccountDraft(context, expense, group: f.group, account: f.bank)
            let fromReceiver = try insertAccountDraft(context, expense, group: f.group, account: f.cash)

            _ = try DraftService.shared.approveDraft(fromOrigin, currencyConverter: CurrencyConverter())
            do {
                _ = try DraftService.shared.approveDraft(fromReceiver, currencyConverter: CurrencyConverter())
                Issue.record("aprobar el segundo borrador no lanzó: el gasto queda contado dos veces")
            } catch DraftServiceError.groupExpenseAlreadyRegistered {
            } catch {
                Issue.record("error inesperado: \(error)")
            }

            let idStr = expense.id.uuidString
            let real = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.splitExpenseID == idStr }))
                .filter { $0.account.map { !$0.isSystemAccount } ?? false }
            #expect(real.count == 1, "el gasto de grupo sale dos veces en tus cuentas")
            #expect(real.first?.account?.persistentModelID == f.bank.persistentModelID)
        }
    }

    // MARK: - Card: la liquidación que los dos reponen

    @Test("dos borradores pendientes de la misma liquidación: aprobar el segundo no registra otro pago")
    func settlement_twoDevicesDrafts_secondApprovalDoesNotCountTwice() throws {
        let context = try freshContext()
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let received = SplitSettlement(groupZoneID: f.group.cloudKitZoneID, fromMemberID: f.ana.id.uuidString,
                                           toMemberID: f.me.id.uuidString, amount: 25, currencyCode: "USD")
            received.isConfirmed = true
            context.insert(received)
            try context.save()
            try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: [received.id])

            let idStr = received.id.uuidString
            let bridged = try context.fetch(FetchDescriptor<InboxDraft>(
                predicate: #Predicate { $0.splitSettlementID == idStr })).filter { $0.status == .pending }
            let fromReceiver = try #require(bridged.first, "el puente no dejó el borrador de la liquidación")
            // El que repuso el otro dispositivo tras las 72 h, igual, llegado por el espejo.
            let fromOrigin = InboxDraft(
                note: fromReceiver.note, amount: fromReceiver.amount, date: fromReceiver.date,
                subcategory: fromReceiver.subcategory, sourceType: .groupSettlement,
                needsUserInput: fromReceiver.needsUserInput, splitGroupZoneID: fromReceiver.splitGroupZoneID,
                splitSettlementID: fromReceiver.splitSettlementID, originGroupName: fromReceiver.originGroupName)
            context.insert(fromOrigin)
            try context.save()

            fromReceiver.account = f.bank
            _ = try DraftService.shared.approveDraft(fromReceiver, currencyConverter: CurrencyConverter())
            fromOrigin.account = f.bank
            do {
                _ = try DraftService.shared.approveDraft(fromOrigin, currencyConverter: CurrencyConverter())
                Issue.record("aprobar el segundo borrador no lanzó: el banco cuenta el pago dos veces")
            } catch DraftServiceError.groupSettlementAlreadyRegistered {
            } catch {
                Issue.record("error inesperado: \(error)")
            }

            let bankRows = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.account?.persistentModelID == f.bank.persistentModelID
            }
            #expect(bankRows.map(\.amount) == [25], "el pago de grupo sale dos veces en el banco")
        }
    }
}
