//
//  HallazgosLoteAGuardadosGruposTests.swift
//  YalaTests
//
//  Lote A de hallazgos de 2.3.1 (2026-12-03): guardados de Grupos que pierden o ensucian datos. Un caso que falla sin
//  su arreglo por cada uno, más sus controles:
//
//  1. Editar un gasto cuyo guardado falla dejaba en el contexto los repartos nuevos insertados, los viejos borrados y
//     el importe cambiado: el siguiente guardado de cualquier otra cosa los escribía, con la persona viendo «no se pudo
//     guardar».
//  2. Borrar un gasto o un pago des-puenteaba ANTES de borrar, y el des-puente guarda el contexto entero: si el guardado
//     final fallaba, el movimiento personal ya se había ido y el gasto o el pago quedaban «borrados pendientes» hasta el
//     siguiente guardado ajeno.
//  3. h-ccbb43d7c5: con dos saldos iniciales viejos de la misma pareja, la pregunta de «Reemplazar» al añadir nombraba
//     solo el más antiguo, y al confirmar se fundían los dos.
//  4. h-7e12bb881c: en un grupo del servidor, quitarse a uno mismo mandaba `remove_member` antes de la guarda local.
//
//  Harness ON-DISK con los 3 stores (molde de `GruposGuardadoFallidoTests`): servicios singleton ⇒ `.serialized`, y
//  todo se suelta en `defer`. Lo que se afirma se lee de DISCO, con un contexto nuevo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote A 2.3.1: un guardado de Grupos que falla no deja nada a medias", .serialized, .privateSessionCellPinned)
@MainActor
struct HallazgosLoteAGuardadosGruposTests {

    // MARK: - Infra

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HallazgosLoteA-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Issue.record("HallazgosLoteAGuardadosGruposTests: no se pudo crear \(dir.path): \(error)")
        }
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "HLA-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none
        )
        let groupsCfg = ModelConfiguration(
            "HLA-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none
        )
        let syncMetaCfg = ModelConfiguration(
            "HLA-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg
        )
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private struct Fixture {
        let group: SplitGroup
        let me: SplitMember
        let ana: SplitMember
    }

    /// Grupo vivo (no congelado) del que soy dueño, con Ana.
    private func makeFixture(_ context: ModelContext) throws -> Fixture {
        let group = SplitGroup(name: "Viaje", currencyCode: "PEN", isOwner: true)
        context.insert(group)
        let me = SplitMember(
            groupZoneID: group.cloudKitZoneID, displayName: "Yo", role: "admin",
            isGroupOwner: true, isCurrentUser: true
        )
        context.insert(me)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        context.insert(ana)
        try context.save()
        return Fixture(group: group, me: me, ana: ana)
    }

    private func withServices(_ context: ModelContext, _ body: () throws -> Void) rethrows {
        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        // La sesión privada la enciende y la deja como estaba `.privateSessionCellPinned`.
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            GroupExpenseService._testFailNextExpenseUpdateSave = false
            GroupExpenseService._testFailNextExpenseDeletionSave = false
            GroupExpenseService._testFailNextSettlementDeletionSave = false
            GroupExpenseService.shared._testResetContext()
            GroupService.shared._testResetContext()
            GroupTransactionBridge.shared._testClearContext()
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        }
        try body()
    }

    private let fixedDate = Date(timeIntervalSince1970: 1_793_000_000)

    /// Ana pagó una cena de 90 a medias conmigo: el puente me deja mi parte en el Panel.
    @discardableResult
    private func addDinner(_ f: Fixture) throws -> SplitExpense {
        try GroupExpenseService.shared.createExpense(
            in: f.group, amount: 90, currencyCode: "PEN", description: "Cena", note: nil, date: fixedDate,
            paidByMemberID: f.ana.id.uuidString, splitType: "equal", subcategoryName: nil,
            shares: [(f.me.id.uuidString, 45), (f.ana.id.uuidString, 45)]
        )
    }

    /// Lo que el puente dejó para un gasto: movimientos y borradores con su `splitExpenseID`.
    private func bridgedCount(expenseID: String, in context: ModelContext) throws -> Int {
        try context.fetchCount(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitExpenseID == expenseID }))
            + context.fetchCount(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.splitExpenseID == expenseID }))
    }

    private func bridgedCount(settlementID: String, in context: ModelContext) throws -> Int {
        try context.fetchCount(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.splitSettlementID == settlementID }))
            + context.fetchCount(FetchDescriptor<InboxDraft>(predicate: #Predicate { $0.splitSettlementID == settlementID }))
    }

    /// Un guardado ajeno posterior (renombrar el grupo): lo que haya quedado sucio en el contexto se escribiría aquí.
    private func unrelatedSave(_ f: Fixture, _ context: ModelContext) throws {
        f.group.name = "Viaje a Cusco"
        try context.save()
    }

    // MARK: - 1. Editar un gasto cuyo guardado falla

    @Test("Editar un gasto cuyo guardado falla no deja el importe ni los repartos nuevos para el siguiente guardado")
    func expenseEditFailedSave_leavesTheExpenseAsItWas() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        var expenseID = UUID()
        try withServices(context) {
            let expense = try addDinner(f)
            expenseID = expense.id
            GroupExpenseService._testFailNextExpenseUpdateSave = true
            #expect(throws: GroupExpenseServiceError.self) {
                try GroupExpenseService.shared.updateExpense(
                    expense, in: f.group, amount: 120, currencyCode: "PEN", description: "Cena y postre", note: nil,
                    date: fixedDate, paidByMemberID: f.ana.id.uuidString, splitType: "equal", subcategoryName: nil,
                    shares: [(f.me.id.uuidString, 60), (f.ana.id.uuidString, 60)]
                )
            }
        }
        try unrelatedSave(f, context)

        let fresh = ModelContext(context.container)
        let stored = try #require(try fresh.fetch(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID })).first)
        #expect(stored.amount == 90)
        #expect(stored.expenseDescription == "Cena")
        let shares = try fresh.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.expenseID == expenseID }))
        #expect(shares.count == 2)
        #expect(shares.allSatisfy { $0.amount == 45 })
        #expect(try fresh.fetch(FetchDescriptor<SplitGroup>()).first?.name == "Viaje a Cusco", "Control: el guardado ajeno sí llegó.")
    }

    @Test("Control: editar un gasto que se guarda bien sigue escribiendo el importe y los repartos nuevos")
    func expenseEdit_savesTheNewValues() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        var expenseID = UUID()
        try withServices(context) {
            let expense = try addDinner(f)
            expenseID = expense.id
            try GroupExpenseService.shared.updateExpense(
                expense, in: f.group, amount: 120, currencyCode: "PEN", description: "Cena y postre", note: nil,
                date: fixedDate, paidByMemberID: f.ana.id.uuidString, splitType: "equal", subcategoryName: nil,
                shares: [(f.me.id.uuidString, 60), (f.ana.id.uuidString, 60)]
            )
        }

        let fresh = ModelContext(context.container)
        let stored = try #require(try fresh.fetch(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID })).first)
        #expect(stored.amount == 120)
        let shares = try fresh.fetch(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.expenseID == expenseID }))
        #expect(shares.count == 2)
        #expect(shares.allSatisfy { $0.amount == 60 })
    }

    // MARK: - 2. Borrar un gasto o un pago cuyo guardado falla

    @Test("Borrar un gasto cuyo guardado falla deja el gasto, sus repartos y tu parte en el Panel")
    func expenseDeletionFailedSave_keepsEverything() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        var expenseID = UUID()
        var bridgedBefore = 0
        try withServices(context) {
            let expense = try addDinner(f)
            expenseID = expense.id
            bridgedBefore = try bridgedCount(expenseID: expense.id.uuidString, in: ModelContext(context.container))
            GroupExpenseService._testFailNextExpenseDeletionSave = true
            #expect(throws: GroupExpenseServiceError.self) {
                try GroupExpenseService.shared.deleteExpense(expense, in: f.group)
            }
        }
        try unrelatedSave(f, context)

        let fresh = ModelContext(context.container)
        #expect(bridgedBefore > 0, "Control del escenario: el puente dejó tu parte en el Panel.")
        #expect(try fresh.fetchCount(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID })) == 1)
        #expect(try fresh.fetchCount(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.expenseID == expenseID })) == 2)
        #expect(try bridgedCount(expenseID: expenseID.uuidString, in: fresh) == bridgedBefore)
    }

    @Test("Control: borrar un gasto que se guarda bien se lleva el gasto, sus repartos y tu parte en el Panel")
    func expenseDeletion_removesEverything() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        var expenseID = UUID()
        try withServices(context) {
            let expense = try addDinner(f)
            expenseID = expense.id
            try GroupExpenseService.shared.deleteExpense(expense, in: f.group)
        }

        let fresh = ModelContext(context.container)
        #expect(try fresh.fetchCount(FetchDescriptor<SplitExpense>(predicate: #Predicate { $0.id == expenseID })) == 0)
        #expect(try fresh.fetchCount(FetchDescriptor<SplitShare>(predicate: #Predicate { $0.expenseID == expenseID })) == 0)
        #expect(try bridgedCount(expenseID: expenseID.uuidString, in: fresh) == 0)
    }

    /// Le pagué 40 a Ana y quedó confirmado: el puente lo deja en el Panel (o en la Bandeja, sin cuenta).
    private func payAna(_ f: Fixture) throws -> SplitSettlement {
        try GroupExpenseService.shared.createSettlement(
            in: f.group, fromMemberID: f.me.id.uuidString, toMemberID: f.ana.id.uuidString, amount: 40,
            currencyCode: "PEN", note: nil, date: fixedDate, confirmed: true
        )
    }

    @Test("Borrar un pago cuyo guardado falla deja el pago y su movimiento")
    func settlementDeletionFailedSave_keepsEverything() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        var settlementID = UUID()
        var bridgedBefore = 0
        try withServices(context) {
            let settlement = try payAna(f)
            settlementID = settlement.id
            bridgedBefore = try bridgedCount(settlementID: settlement.id.uuidString, in: ModelContext(context.container))
            GroupExpenseService._testFailNextSettlementDeletionSave = true
            #expect(throws: GroupExpenseServiceError.self) {
                try GroupExpenseService.shared.deleteSettlement(settlement, in: f.group)
            }
        }
        try unrelatedSave(f, context)

        let fresh = ModelContext(context.container)
        #expect(bridgedBefore > 0, "Control del escenario: el puente dejó el pago en tus cuentas o en la Bandeja.")
        #expect(try fresh.fetchCount(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == settlementID })) == 1)
        #expect(try bridgedCount(settlementID: settlementID.uuidString, in: fresh) == bridgedBefore)
    }

    @Test("Control: borrar un pago que se guarda bien se lleva el pago y su movimiento")
    func settlementDeletion_removesEverything() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        var settlementID = UUID()
        try withServices(context) {
            let settlement = try payAna(f)
            settlementID = settlement.id
            try GroupExpenseService.shared.deleteSettlement(settlement, in: f.group)
        }

        let fresh = ModelContext(context.container)
        #expect(try fresh.fetchCount(FetchDescriptor<SplitSettlement>(predicate: #Predicate { $0.id == settlementID })) == 0)
        #expect(try bridgedCount(settlementID: settlementID.uuidString, in: fresh) == 0)
    }

    // MARK: - 3. La pregunta de «Reemplazar» con dos saldos viejos de la misma pareja

    @Test("Con dos saldos viejos de Ana conmigo, añadir otro pregunta por los dos, y al guardar queda uno")
    func addingOverTwoLegacyBalances_namesBoth_andLeavesOne() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        try withServices(context) {
            // Dos saldos de antes de la regla «uno por pareja»: Ana me debe 50 y 30 en soles.
            for amount in [50.0, 30.0] {
                try GroupExpenseService.shared.createExpense(
                    in: f.group, amount: amount, currencyCode: "PEN", description: "Saldo inicial", note: nil,
                    date: fixedDate, paidByMemberID: f.me.id.uuidString, splitType: "exact", subcategoryName: nil,
                    shares: [(f.ana.id.uuidString, amount)], isOpeningBalance: true
                )
            }
            let asked = try GroupExpenseService.shared.openingBalancesThatAddingWouldReplace(
                in: f.group, debtorMemberID: f.ana.id.uuidString, creditorMemberID: f.me.id.uuidString,
                currencyCode: "PEN"
            )
            #expect(Set(asked.map(\.amount)) == [50, 30])

            try GroupExpenseService.shared.setOpeningBalance(
                in: f.group, debtorMemberID: f.ana.id.uuidString, creditorMemberID: f.me.id.uuidString,
                amount: 80, currencyCode: "PEN", date: fixedDate
            )
        }

        let fresh = ModelContext(context.container)
        let zoneID = f.group.cloudKitZoneID
        let left = try fresh.fetch(FetchDescriptor<SplitExpense>(
            predicate: #Predicate { $0.groupZoneID == zoneID && $0.isOpeningBalance == true }))
        #expect(left.map(\.amount) == [80], "La pregunta nombró lo que el guardado reemplaza: quedan \(left.map(\.amount)).")
    }

    @Test("Control: sin saldo de esa pareja, añadir no pregunta")
    func addingWithoutAPreviousBalance_asksNothing() throws {
        let dir = freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)

        try withServices(context) {
            let asked = try GroupExpenseService.shared.openingBalancesThatAddingWouldReplace(
                in: f.group, debtorMemberID: f.ana.id.uuidString, creditorMemberID: f.me.id.uuidString,
                currencyCode: "PEN"
            )
            #expect(asked.isEmpty)
        }
    }

    @Test("El formulario pregunta con la consulta que devuelve TODOS los que se reemplazan")
    func formAsksWithTheConsultationThatReturnsAll() throws {
        let form = try String(contentsOfFile: sourcePath("Yala/App/Views/Groups/GroupOpeningBalanceFormView.swift"), encoding: .utf8)
        #expect(form.contains("openingBalancesThatAddingWouldReplace("))
        #expect(!form.contains("openingBalanceThatAddingWouldReplace("))
    }

    private func sourcePath(_ relative: String) -> String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(relative).path
    }
}
