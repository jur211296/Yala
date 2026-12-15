//
//  LiquidacionRepetidaTrasVaciarTests.swift
//  YalaTests
//
//  Cards YAL-3 y YAL-6: tras «Vaciar datos», una liquidación de grupo puede quedar puenteada dos veces.
//  - YAL-6 (ticket `wipe-division-takeover-can-cross-a-late-origin-before-the-mirror`, opción A): el receptor repone a las
//    72 h a la vez que el origen, y los dos crean su pata virtual. Nadie la re-puentea y «Grupos» cuenta el pago dos veces.
//  - YAL-3 (ticket `dormant-convergence-request-from-a-groups-only-wipe`, opción B): tras vaciar en solo-grupos y
//    restaurar, la convergencia re-puentea antes de que baje lo restaurado: pata virtual repetida y un borrador de
//    «¿a qué cuenta llegó?» para un pago que ya estaba registrado; aprobarlo lo contaba dos veces.
//
//  Con el bug dentro: la limpieza de cada sincronización no miraba las liquidaciones (`settlementLeftovers` no existía) y
//  aprobar el borrador con una pata real ya enlazada creaba otra transacción.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - La decisión pura

@Suite("YAL-3 · YAL-6 · lo que sobra de una liquidación: la decisión pura")
struct LiquidacionRepetidaLogicTests {

    private typealias Logic = GroupBridgeLeftoverLogic
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func leg(_ settlement: String = "S", system: Bool = true, account: String? = "grupos-usd",
                     amount: Double = 40, at offset: TimeInterval, tiebreak: String = "a") -> Logic.SettlementLeg {
        .init(settlementID: settlement, accountKey: account, accountIsSystem: system, amount: amount,
              currencyCode: "USD", createdAt: t0.addingTimeInterval(offset), tiebreak: tiebreak)
    }

    private func draft(_ settlement: String? = "S", _ status: DraftStatus = .pending, optIn: Bool = false,
                       notice: Bool = false, at offset: TimeInterval, tiebreak: String = "a") -> Logic.SettlementDraft {
        .init(settlementID: settlement, status: status, isOptIn: optIn, isAmountChangeNotice: notice,
              createdAt: t0.addingTimeInterval(offset), tiebreak: tiebreak)
    }

    @Test("dos patas virtuales de la misma liquidación: sobra la vieja, y el orden de llegada no cambia cuál")
    func twoVirtualLegs_keepTheNewest() {
        let legs = [leg(at: 0), leg(at: 10)]
        #expect(Logic.settlementPlan(legs: legs, drafts: [], onlyCreatedSince: nil).legIndices == [0])
        #expect(Logic.settlementPlan(legs: Array(legs.reversed()), drafts: [], onlyCreatedSince: nil).legIndices == [1])
        // Empate: el menor desempate, en los dos dispositivos.
        let tie = [leg(at: 0, tiebreak: "b"), leg(at: 0, tiebreak: "a")]
        #expect(Logic.settlementPlan(legs: tie, drafts: [], onlyCreatedSince: nil).legIndices == [0])
    }

    @Test("importes distintos, una sola pata o la pata real: no se toca nada")
    func whatIsNeverTouched() {
        #expect(Logic.settlementPlan(legs: [leg(amount: 40, at: 0), leg(amount: 45, at: 10)], drafts: [],
                                     onlyCreatedSince: nil).isEmpty, "no se adivina cuál es la vieja")
        #expect(Logic.settlementPlan(legs: [leg(at: 0)], drafts: [], onlyCreatedSince: nil).isEmpty)
        let realTwice = [leg(system: false, account: "banco", amount: -40, at: 0),
                         leg(system: false, account: "banco", amount: -40, at: 10)]
        #expect(Logic.settlementPlan(legs: realTwice, drafts: [], onlyCreatedSince: nil).isEmpty,
                "una pata real es dinero de la persona: aquí no se decide nada sobre ella")
        #expect(Logic.settlementPlan(legs: [leg(account: nil, at: 0), leg(account: nil, at: 10)], drafts: [],
                                     onlyCreatedSince: nil).isEmpty, "una pata sin cuenta no participa")
    }

    @Test("un pendiente de una liquidación ya registrada sobra: con marca de aprobación o con pata real")
    func pendingOfARegisteredSettlement_isLeftover() {
        let approved = [draft("S", .approved, at: 0), draft(at: 5)]
        #expect(Logic.settlementPlan(legs: [], drafts: approved, onlyCreatedSince: nil).draftIndices == [1])
        let rejected = [draft("S", .rejected, at: 0), draft(at: 5)]
        #expect(Logic.settlementPlan(legs: [], drafts: rejected, onlyCreatedSince: nil).draftIndices == [1])
        let withRealLeg = Logic.settlementPlan(legs: [leg(system: false, account: "banco", amount: -40, at: 0)],
                                               drafts: [draft(at: 5)], onlyCreatedSince: nil)
        #expect(withRealLeg.draftIndices == [0], "el borrador del re-puente vuelve a preguntar por un pago ya registrado")
    }

    @Test("dos pendientes de la misma liquidación: sobra el viejo; el opt-in y el aviso de importe no se tocan")
    func twoPendings_andWhatIsSpared() {
        #expect(Logic.settlementPlan(legs: [], drafts: [draft(at: 0), draft(at: 10)],
                                     onlyCreatedSince: nil).draftIndices == [0])
        #expect(Logic.settlementPlan(legs: [], drafts: [draft("S", .approved, at: 0), draft(optIn: true, at: 5),
                                                        draft(notice: true, at: 6)],
                                     onlyCreatedSince: nil).isEmpty)
        #expect(Logic.settlementPlan(legs: [], drafts: [draft(nil, at: 0), draft(nil, at: 5)],
                                     onlyCreatedSince: nil).isEmpty)
    }

    @Test("solo lo nuevo: cuenta el superviviente, así que la pata restaurada vieja se concilia con la que acaba de nacer")
    func onlyNew_measuredByTheSurvivor() {
        let since = t0.addingTimeInterval(5)
        // YAL-3: la restaurada (de la vida anterior) y la del re-puente tras el arreglo.
        #expect(Logic.settlementPlan(legs: [leg(at: -86_400), leg(at: 10)], drafts: [],
                                     onlyCreatedSince: since).legIndices == [0])
        // Repetidas antes del arreglo: se quedan para quien las mire.
        #expect(Logic.settlementPlan(legs: [leg(at: 0), leg(at: 1)], drafts: [], onlyCreatedSince: since).isEmpty)
    }
}

@Suite("YAL-3 · el re-puente de liquidaciones de un restaurar espera a ver el import")
struct LiquidacionEsperaAlImportLogicTests {

    private typealias Logic = GroupsBridgeRestoreConvergenceLogic
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("espera solo un restaurar sin el import visto, y como mucho 24 h")
    func waitsOnlyARestoreWithoutTheImport() {
        #expect(Logic.settlementLegsWaitForRestoreImport(isFromRestore: true, importSeen: false,
                                                         waitingSince: t0, now: t0.addingTimeInterval(60)))
        #expect(!Logic.settlementLegsWaitForRestoreImport(isFromRestore: true, importSeen: true,
                                                          waitingSince: t0, now: t0.addingTimeInterval(60)))
        #expect(!Logic.settlementLegsWaitForRestoreImport(isFromRestore: false, importSeen: false,
                                                          waitingSince: t0, now: t0.addingTimeInterval(60)),
                "«Vaciar datos» ya con sesión privada no restaura nada: no hay qué esperar")
        #expect(!Logic.settlementLegsWaitForRestoreImport(isFromRestore: true, importSeen: false,
                                                          waitingSince: t0, now: t0.addingTimeInterval(24 * 3600)),
                "un iCloud sin nada que bajar no da nunca la prueba: a las 24 h se re-puentea igual")
        #expect(!Logic.settlementLegsWaitForRestoreImport(isFromRestore: true, importSeen: false,
                                                          waitingSince: t0, now: t0.addingTimeInterval(-60)),
                "un reloj que vuelve atrás no alarga la espera")
    }
}

// MARK: - Contra un store real

@Suite("YAL-3 · YAL-6 · la liquidación repetida contra un store real", .serialized, .privateSessionMarksIsolated)
@MainActor
struct LiquidacionRepetidaBehaviourTests {

    private func freshContext() throws -> ModelContext {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LiquidacionRepetida-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let personal = ModelConfiguration(
            "LR-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "LR-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "LR-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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
        try context.save()
        return Fixture(group: group, me: me, ana: ana, bank: bank)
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

    private func confirmedSettlement(_ context: ModelContext, _ f: Fixture, fromMe: Bool) throws -> SplitSettlement {
        let settlement = SplitSettlement(
            groupZoneID: f.group.cloudKitZoneID,
            fromMemberID: fromMe ? f.me.id.uuidString : f.ana.id.uuidString,
            toMemberID: fromMe ? f.ana.id.uuidString : f.me.id.uuidString, amount: 40, currencyCode: "USD")
        settlement.isConfirmed = true
        context.insert(settlement)
        try context.save()
        return settlement
    }

    private func legs(_ context: ModelContext, _ settlement: SplitSettlement) throws -> [TransactionItem] {
        let id = settlement.id.uuidString
        return try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitSettlementID == id }))
    }

    private func pendingDrafts(_ context: ModelContext, _ settlement: SplitSettlement) throws -> [InboxDraft] {
        let id = settlement.id.uuidString
        return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.splitSettlementID == id }))
            .filter { $0.status == .pending }
    }

    /// El borrador de «¿de qué cuenta salió?» de un pago que hice yo (Caso C), como lo deja el puente con el modo puente
    /// encendido. Si el puente del host de test no lo dejó (depende de la preferencia global), se crea igual que él.
    private func caseCPendingDraft(_ context: ModelContext, _ settlement: SplitSettlement) throws -> InboxDraft {
        if let bridged = try pendingDrafts(context, settlement).first { return bridged }
        let draft = InboxDraft(
            note: "", amount: -settlement.amount, date: settlement.date, account: nil, subcategory: nil,
            sourceType: .groupSettlement, confidenceAmount: 1.0, confidenceDate: 1.0, confidenceMerchant: 1.0,
            confidenceSubcategory: 1.0, needsUserInput: [DraftInputRequirement.account], splitExpenseID: nil,
            splitGroupZoneID: settlement.groupZoneID, splitSettlementID: settlement.id.uuidString,
            targetTransactionID: nil)
        context.insert(draft)
        try context.save()
        return draft
    }

    /// YAL-6: la pata virtual del otro dispositivo, llegada por el espejo. El puente nunca crea dos, así que se copia la
    /// que dejó aquí con otra fecha de creación (la del otro, que repuso después).
    private func copyOfVirtualLeg(_ context: ModelContext, _ settlement: SplitSettlement,
                                  bornAt: Date) throws -> TransactionItem {
        let mine = try #require(try legs(context, settlement).first { $0.account?.isSystemAccount == true })
        let theirs = TransactionItem(date: mine.date, amount: mine.amount, currencyCode: mine.currencyCode,
                                     note: mine.note, category: mine.category, subcategory: mine.subcategory,
                                     account: mine.account)
        theirs.splitSettlementID = mine.splitSettlementID
        theirs.splitGroupZoneID = mine.splitGroupZoneID
        theirs.createdAt = bornAt
        context.insert(theirs)
        try context.save()
        return theirs
    }

    @Test("YAL-6: dos dispositivos reponen la misma liquidación; tras sincronizar queda una sola pata virtual")
    func twoDevicesReBridge_oneVirtualLegAfterSync() throws {
        let context = try freshContext()
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let since = Date.now.addingTimeInterval(-3600)
            let settlement = try confirmedSettlement(context, f, fromMe: false)
            try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: [settlement.id])
            let theirs = try copyOfVirtualLeg(context, settlement, bornAt: Date.now.addingTimeInterval(60))
            // Control del escenario: con el bug, «Grupos» cuenta el cobro dos veces.
            #expect(try legs(context, settlement).filter { $0.account?.isSystemAccount == true }.count == 2)

            let fixed = try GroupBridgeRaceCleaner.autoRemoveLeftovers(
                in: context, isQuiet: true, since: since, settlementsSince: since)

            let virtual = try legs(context, settlement).filter { $0.account?.isSystemAccount == true }
            #expect(virtual.count == 1, "la cuenta «Grupos» sigue contando el pago dos veces")
            #expect(virtual.first?.persistentModelID == theirs.persistentModelID, "se queda la más nueva")
            #expect(fixed == 1)
        }
    }

    @Test("YAL-3: un pendiente del re-puente cuya pata real ya bajó se retira, y aprobarlo antes no registra otro pago")
    func reBridgedPendingWithARealLeg_isRetiredAndCannotBeApproved() throws {
        let context = try freshContext()
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let since = Date.now.addingTimeInterval(-3600)
            // Pagué yo (Caso C) sin cuenta: el puente deja la pata virtual y el borrador de «¿de qué cuenta salió?».
            let settlement = try confirmedSettlement(context, f, fromMe: true)
            try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: [settlement.id])
            let pending = try caseCPendingDraft(context, settlement)
            // Baja lo restaurado: el pago que la vida anterior registró con su cuenta, enlazado a la liquidación.
            let restoredPayment = TransactionItem(date: settlement.date, amount: -40, currencyCode: "USD",
                                                  account: f.bank)
            restoredPayment.splitSettlementID = settlement.id.uuidString
            restoredPayment.createdAt = Date.now.addingTimeInterval(-86_400 * 30)
            context.insert(restoredPayment)
            try context.save()

            // Aprobarlo ahora contaría el pago dos veces.
            pending.account = f.bank
            do {
                _ = try DraftService.shared.approveDraft(pending, currencyConverter: CurrencyConverter())
                Issue.record("aprobar el borrador con el pago ya registrado no lanzó: el banco lo cuenta dos veces")
            } catch DraftServiceError.groupSettlementAlreadyRegistered {
            } catch {
                Issue.record("error inesperado: \(error)")
            }
            context.rollback()
            let bankRows = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.account?.persistentModelID == f.bank.persistentModelID
            }
            #expect(bankRows.count == 1, "el pago de grupo sale dos veces en el banco")

            // Y la limpieza tras sincronizar retira el borrador que pregunta por un pago ya registrado.
            try GroupBridgeRaceCleaner.autoRemoveLeftovers(in: context, isQuiet: true, since: since,
                                                           settlementsSince: since)
            #expect(try pendingDrafts(context, settlement).isEmpty,
                    "la Bandeja sigue preguntando por un pago que ya está en el banco")
            #expect(try legs(context, settlement).contains { $0.persistentModelID == restoredPayment.persistentModelID },
                    "la pata real no se toca")
        }
    }

    @Test("control: un pendiente sin pago registrado se puede aprobar, una vez")
    func pendingWithoutARegisteredPayment_canBeApproved() throws {
        let context = try freshContext()
        let f = try makeFixture(context)
        try withEnvironment(context) {
            let settlement = try confirmedSettlement(context, f, fromMe: true)
            try GroupTransactionBridge.shared.bridgeRemoteSettlements(ids: [settlement.id])
            let pending = try caseCPendingDraft(context, settlement)
            pending.account = f.bank
            _ = try DraftService.shared.approveDraft(pending, currencyConverter: CurrencyConverter())
            let bankRows = try context.fetch(FetchDescriptor<TransactionItem>()).filter {
                $0.account?.persistentModelID == f.bank.persistentModelID
            }
            #expect(bankRows.map(\.amount) == [-40])
        }
    }
}
