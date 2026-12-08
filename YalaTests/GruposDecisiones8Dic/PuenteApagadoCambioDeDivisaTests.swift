//
//  PuenteApagadoCambioDeDivisaTests.swift
//  YalaTests
//
//  Decisión de Jürgen del 8-dic (punto 2, opción B; ticket `bridge-virtual-only-currency-mismatch-is-silent`). Con el
//  puente apagado, un gasto de grupo con registro real en tu cuenta que cambia de divisa:
//  - CONSERVA el registro real tal cual (es tuyo, y el puente apagado no borra nada tuyo);
//  - NO crea la pata virtual en la divisa nueva (compensaría un registro que ya no cuadra);
//  - deja en la Bandeja el aviso «cambió de divisa» (`.currencyChanged`), el mismo que el puente encendido.
//  Antes, el cambio pasaba en silencio: el registro real se quedaba en la divisa vieja y la pata «te deben» nacía en la
//  nueva, sin que nada lo contara.
//
//  Harness on-disk de `GroupBridgeCaseBPreserveTests` (tres stores, sin autosave), en fichero propio.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Grupos 8-dic · puente apagado y gasto que cambia de divisa", .serialized, .privateSessionMarksIsolated)
@MainActor
struct PuenteApagadoCambioDeDivisaTests {

    // MARK: - Infra

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PuenteApagadoDivisa-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "PADV-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "PADV-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "PADV-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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
        let cash: Account
    }

    private func makeFixture(_ context: ModelContext) throws -> Fixture {
        let group = SplitGroup(name: "Viaje", currencyCode: "USD")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        context.insert(me)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        context.insert(ana)
        let cash = Account(name: "Efectivo", currencyCode: "USD", colorHex: "#111111", iconName: "banknote", type: "cash")
        context.insert(cash)
        try context.save()
        return Fixture(group: group, me: me, ana: ana, cash: cash)
    }

    /// Puente apagado con preferencias aisladas; todo se restaura al salir (singletons compartidos).
    private func withBridgeOff(_ context: ModelContext, _ body: () throws -> Void) rethrows {
        GroupTransactionBridge.shared.setContext(context)
        let previousPrivateSession = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        let prefs = AppPreferences(defaults: makeIsolatedDefaults())
        prefs.bridgeGroupExpensesToPersonalAccounts = false
        BridgeModeResolver.shared.setAppPreferences(prefs)
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            SessionState.shared.hasPrivateSession = previousPrivateSession
            BridgeModeResolver.shared._testReset()
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            GroupTransactionBridge.shared._testClearContext()
        }
        try body()
    }

    /// Un gasto de 90 USD del que mi parte es 30; lo pagó `payer`.
    private func makeExpense(_ context: ModelContext, _ f: Fixture, payer: SplitMember) throws -> SplitExpense {
        let expense = SplitExpense(
            groupZoneID: f.group.cloudKitZoneID, amount: 90, currencyCode: "USD",
            expenseDescription: "Taxi", paidByMemberID: payer.id.uuidString)
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: f.me.id.uuidString,
                                  amount: 30, groupZoneID: f.group.cloudKitZoneID))
        context.insert(SplitShare(expenseID: expense.id, memberID: f.ana.id.uuidString,
                                  amount: 60, groupZoneID: f.group.cloudKitZoneID))
        try context.save()
        return expense
    }

    /// El registro real de 90 USD en «Efectivo» que la persona apuntó (un opt-in aprobado).
    @discardableResult
    private func addRealRecord(_ context: ModelContext, _ f: Fixture, _ expense: SplitExpense) throws -> TransactionItem {
        let real = TransactionItem(date: expense.date, amount: -90, currencyCode: "USD", note: "Taxi", account: f.cash)
        real.splitExpenseID = expense.id.uuidString
        real.splitGroupZoneID = expense.groupZoneID
        context.insert(real)
        try context.save()
        return real
    }

    private func bridge(_ context: ModelContext, _ expense: SplitExpense, _ f: Fixture) throws {
        try GroupTransactionBridge.shared.bridgeExpense(
            expense, in: f.group, accountForCurrentUser: nil, shouldSave: false)
        try context.save()
    }

    private func txs(_ context: ModelContext, _ expense: SplitExpense) throws -> [TransactionItem] {
        let id = expense.id.uuidString
        return try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == id }))
    }

    private func currencyNotices(_ context: ModelContext, _ expense: SplitExpense) throws -> [InboxDraft] {
        let id = expense.id.uuidString
        let reason = DraftOriginReason.currencyChanged.rawValue
        return try context.fetch(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.splitExpenseID == id }))
            .filter { $0.status == .pending && $0.originReasonKey == reason }
    }

    /// Lo que el cambio de divisa tiene que dejar, en los dos casos.
    private func expectKeptAndNoticed(
        _ context: ModelContext, _ expense: SplitExpense, real: TransactionItem
    ) throws {
        let all = try txs(context, expense)
        let kept = try #require(all.first { $0.account?.isSystemAccount == false }, "el registro real desapareció")
        #expect(kept.persistentModelID == real.persistentModelID, "es otro registro, no el de la persona")
        #expect(kept.amount == -90 && kept.currencyCode == "USD", "el registro real cambió solo")
        #expect(!all.contains { $0.account?.isSystemAccount == true },
                "nació una pata virtual que compensa un registro que ya no cuadra")
        let notices = try currencyNotices(context, expense)
        #expect(notices.count == 1, "el cambio de divisa pasó sin aviso en la Bandeja")
        #expect(notices.first?.amount == -90)
    }

    // MARK: - Pruebas

    @Test("pagó Ana: se conserva el registro real, no nace la pata en EUR y la Bandeja avisa una sola vez")
    func caseB_currencyChange_keepsRealAndNotices() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withBridgeOff(context) {
            let expense = try makeExpense(context, f, payer: f.ana)
            let real = try addRealRecord(context, f, expense)
            try bridge(context, expense, f)
            // Control del escenario: con la misma divisa, el puente apagado compensa con la pata «te deben».
            #expect(try txs(context, expense).contains { $0.account?.isSystemAccount == true && $0.amount == 60 },
                    "el escenario no recorre la rama que compensa el registro real")
            #expect(try currencyNotices(context, expense).isEmpty)

            expense.currencyCode = "EUR"
            try context.save()
            try bridge(context, expense, f)
            try expectKeptAndNoticed(context, expense, real: real)

            // Otra pasada no apila avisos.
            try bridge(context, expense, f)
            try expectKeptAndNoticed(context, expense, real: real)
        }
    }

    @Test("pagué yo: se conserva el registro real, no nace la pata en EUR y la Bandeja avisa")
    func caseA_currencyChange_keepsRealAndNotices() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withBridgeOff(context) {
            let expense = try makeExpense(context, f, payer: f.me)
            let real = try addRealRecord(context, f, expense)
            try bridge(context, expense, f)
            #expect(try txs(context, expense).contains { $0.account?.isSystemAccount == true && $0.amount == 60 },
                    "el escenario no recorre la rama que compensa el registro real")

            expense.currencyCode = "EUR"
            try context.save()
            try bridge(context, expense, f)
            try expectKeptAndNoticed(context, expense, real: real)
        }
    }
}
