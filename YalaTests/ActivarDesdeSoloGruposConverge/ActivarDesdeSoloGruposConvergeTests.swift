//
//  ActivarDesdeSoloGruposConvergeTests.swift
//  YalaTests
//
//  Barrido de la 2.3 antes de la build 15 (1-dic-2026, iPhone 14, staging): «Activar Yala completo» desde solo Grupos
//  dejaba lo traído de la etapa solo-grupos con su forma de solo-grupos (el par virtual en la cuenta «Grupos»). El primer
//  re-puente de ese gasto en modo completo —cerrar sesión y volver a entrar, otro teléfono, o que alguien lo edite— lo
//  retiraba y dejaba el borrador de «¿de qué cuenta salió?»: la pizza de S/ 48 salió de las finanzas y apareció en la
//  Bandeja. Ahora la activación converge al terminar, como ya hacía la de restaurar, y lo que se ve no cambia después.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Activar desde solo Grupos · el plan converge al terminar (lógica)")
struct ActivarDesdeSoloGruposConvergePlanTests {

    private typealias Logic = FullModeActivationFlowLogic

    @Test("nube y privado nuevos re-puentean después de completar la activación, y lo dejan como intención durable")
    func freshPlans_convergeAfterCompleting() throws {
        for source in [Logic.OnboardingSource.freshCloud, .freshPrivate] {
            let plan = Logic.commitPlan(for: source)
            let complete = try #require(plan.firstIndex(of: .completeActivation))
            let converge = try #require(plan.firstIndex(of: .convergeGroupsBridge), "\(source): no converge")
            #expect(complete < converge, "\(source): re-puentear en solo-grupos borra lo que no es virtual")
            #expect(Logic.needsDurableConvergence(plan), "\(source): un kill antes del paso lo perdería")
        }
    }
}

@Suite("Activar desde solo Grupos · lo traído no cambia de forma tras activar (bridge real)", .serialized, .privateSessionMarksIsolated,
       .wipeAppGroupMirrorIsolated)
@MainActor
struct ActivarDesdeSoloGruposConvergeBehaviourTests {

    // MARK: - Infra (la de GroupsBridgeRestoreConvergenceBehaviourTests: tres stores en disco, `.none`)

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ActivarSoloGrupos-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "ASG-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "ASG-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "ASG-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    /// Lo que el Panel y la Bandeja enseñan de un gasto: las filas personales (importe y si son de la cuenta de sistema)
    /// y los borradores pendientes.
    private struct Shape: Equatable {
        let rows: [String]
        let pendingDrafts: Int
    }

    private func shape(_ context: ModelContext, expenseID: UUID) throws -> Shape {
        let idStr = expenseID.uuidString
        let rows = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.splitExpenseID == idStr }))
            .map { "\($0.amount)|\($0.account?.isSystemAccount == true ? "sistema" : "real")" }
            .sorted()
        let drafts = try context.fetch(FetchDescriptor<InboxDraft>(
            predicate: #Predicate { $0.splitExpenseID == idStr }))
            .filter { $0.status == .pending }
        return Shape(rows: rows, pendingDrafts: drafts.count)
    }

    /// El entorno del bridge con sus singletons restaurados al salir (molde de la suite de la convergencia).
    private func withEnvironment(_ context: ModelContext, _ body: (UserDefaults) throws -> Void) rethrows {
        let standard = UserDefaults.standard
        let domain = Bundle.main.bundleIdentifier ?? "com.yala.app"
        let standardSnapshot = standard.persistentDomain(forName: domain) ?? [:]
        defer { standard.setPersistentDomain(standardSnapshot, forName: domain) }
        GroupTransactionBridge.shared.setContext(context)
        let previousPrivateSession = SessionState.shared.hasPrivateSession
        let previousIntentDefaults = GroupsPendingBridgeIntent.defaults
        GroupsPendingBridgeIntent.defaults = makeIsolatedDefaults()
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            SessionState.shared.hasPrivateSession = previousPrivateSession
            GroupsPendingBridgeIntent.defaults = previousIntentDefaults
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
            GroupTransactionBridge.shared._testClearContext()
        }
        try body(makeIsolatedDefaults())
    }

    /// El caso del barrido: en solo Grupos, «Pizza» de S/ 48 que pagué yo y es toda mía.
    private func makePizzaInGroupsOnly(_ context: ModelContext) throws -> SplitExpense {
        let group = SplitGroup(name: "Cena QA", currencyCode: "PEN")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Jurgen QA", isCurrentUser: true)
        context.insert(me)
        let expense = SplitExpense(groupZoneID: group.cloudKitZoneID, amount: 48, currencyCode: "PEN",
                                   expenseDescription: "Pizza", paidByMemberID: me.id.uuidString)
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: me.id.uuidString, amount: 48,
                                  groupZoneID: group.cloudKitZoneID))
        try context.save()
        SessionState.shared.hasPrivateSession = false
        try GroupTransactionBridge.shared.bridgeExpense(expense, in: group, shouldSave: false)
        try context.save()
        return expense
    }

    @Test("sin converger, el primer re-puente tras activar cambia la forma de lo traído (control del escenario)")
    func withoutConvergence_theNextReBridgeChangesTheShape() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        try withEnvironment(context) { _ in
            let expense = try makePizzaInGroupsOnly(context)
            SessionState.shared.hasPrivateSession = true  // la activación completa, sin converger
            let afterActivation = try shape(context, expenseID: expense.id)
            #expect(afterActivation.rows.contains("-48.0|sistema"), "el fixture no reproduce la forma de solo-grupos")

            // Volver a entrar, otro teléfono o una edición de otro miembro: el gasto se re-puentea en modo completo.
            try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [expense.id])
            let later = try shape(context, expenseID: expense.id)
            #expect(later != afterActivation, "si esto ya no cambia, el bug del barrido no se reproduce: revisa el porqué")
            #expect(later.pendingDrafts == 1, "la pizza acaba en la Bandeja pidiendo la cuenta")
        }
    }

    @Test("con la convergencia de la activación, lo que se ve tras activar es lo mismo que tras volver a entrar")
    func withConvergence_theShapeStaysTheSameAfterAReBridge() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        try withEnvironment(context) { defaults in
            let expense = try makePizzaInGroupsOnly(context)
            SessionState.shared.hasPrivateSession = true
            GroupsBridgeRestoreConvergenceStore.markPending(defaults)
            #expect(GroupsBridgeRestoreConvergence.convergeIfPending(context: context, defaults: defaults))
            let afterActivation = try shape(context, expenseID: expense.id)
            #expect(!afterActivation.rows.contains("-48.0|sistema"), "queda el par de solo-grupos tras activar")

            try GroupTransactionBridge.shared.bridgeRemoteExpenses(ids: [expense.id])
            #expect(try shape(context, expenseID: expense.id) == afterActivation,
                    "volver a entrar cambia lo que la persona ya veía tras activar")
            #expect(!GroupsBridgeRestoreConvergenceStore.isPending(defaults))
        }
    }
}
