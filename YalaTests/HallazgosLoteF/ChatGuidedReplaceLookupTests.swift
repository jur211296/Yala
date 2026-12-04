//
//  ChatGuidedReplaceLookupTests.swift
//  YalaTests
//
//  Hallazgo h-ade830b1a8 (lote F de 2.3.1): en la deuda de antes de Yala IA, una consulta fallida de «qué reemplazaría»
//  se leía como «nada que reemplazar», y la confirmación no avisaba. Ahora la consulta distingue los tres casos
//  (`ChatGuidedReplaceLookup`), la tarjeta enseña el texto del formulario cuando falla, y el guardado vuelve a mirar y
//  no sigue si falla, como `GroupOpeningBalanceFormView.askBeforeReplacing`.
//
//  Almacén en disco con los tres stores (molde de `ChatGuidedGroupStoreTests`). Los servicios de Grupos son singletons ⇒
//  `.serialized` y el contexto se suelta en el `defer`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote F · Yala IA: «no se pudo mirar» no es «nada que reemplazar»", .serialized, .privateSessionMarksIsolated)
@MainActor
struct ChatGuidedReplaceLookupTests {

    // MARK: - Infra

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChatGuidedReplaceLookup-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "CGRL-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none
        )
        let groupsCfg = ModelConfiguration(
            "CGRL-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none
        )
        let syncMetaCfg = ModelConfiguration(
            "CGRL-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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
        let ana: SplitMember
        let luis: SplitMember
    }

    private func makeFixture(_ context: ModelContext, iAmAdmin: Bool = true, frozen: Bool = false) throws -> Fixture {
        let group = SplitGroup(name: "Viaje", currencyCode: "PEN", isOwner: iAmAdmin)
        if frozen {
            // Congelado: se movió a la nube de Yala y este teléfono aún no volvió a entrar (`GroupFreezeLogic.isFrozen`).
            group.movedToBackendAt = Date(timeIntervalSince1970: 1_790_000_000)
            group.isBackendGroup = false
        }
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", role: iAmAdmin ? "admin" : "member",
                             isGroupOwner: iAmAdmin, isCurrentUser: true)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana", role: iAmAdmin ? "member" : "admin",
                              isGroupOwner: !iAmAdmin)
        let luis = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Luis")
        [me, ana, luis].forEach(context.insert)
        try context.save()
        return Fixture(group: group, ana: ana, luis: luis)
    }

    private func withServices(_ context: ModelContext, _ body: () throws -> Void) rethrows {
        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        // Sin finanzas personales: lo que se prueba es la consulta y el guardado, no el puente.
        SessionState.shared.hasPrivateSession = false
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            GroupExpenseService.shared._testResetContext()
            GroupService.shared._testResetContext()
            GroupTransactionBridge.shared._testClearContext()
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        }
        try body()
    }

    /// «Luis le debe S/ 120 a Ana».
    private func answers(_ f: Fixture, amount: Double = 120) -> ChatGuidedAnswers {
        var answers = ChatGuidedAnswers()
        answers.groupZoneID = f.group.cloudKitZoneID
        answers.debtorMemberID = f.luis.id.uuidString
        answers.creditorMemberID = f.ana.id.uuidString
        answers.amount = amount
        answers.currencyCode = "PEN"
        answers.wantsAdvanced = false
        return answers
    }

    private func confirmed(_ answers: ChatGuidedAnswers) throws -> ChatGuidedFlowState {
        let state = ChatGuidedEngine.start(.groupOpeningBalance, answers: answers)
        try #require(state.step == .confirm, "El guiado debía estar en la confirmación, está en \(state.step).")
        return state
    }

    private func isNothing(_ lookup: ChatGuidedReplaceLookup) -> Bool {
        if case .nothing = lookup { return true }
        return false
    }

    private func failedMessage(_ lookup: ChatGuidedReplaceLookup) -> String? {
        if case .failed(let message) = lookup { return message }
        return nil
    }

    private func replaced(_ lookup: ChatGuidedReplaceLookup) -> [SplitExpense]? {
        if case .replaces(let balances) = lookup { return balances }
        return nil
    }

    // MARK: - La consulta

    @Test("Sin deudas de antes entre esos dos: nada")
    func noExisting_isNothing() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        withServices(context) {
            #expect(isNothing(ChatGuidedCreator.openingBalanceReplaceLookup(answers(f), context: context)))
        }
    }

    @Test("Con una ya guardada entre esos dos: la que reemplazaría")
    func existing_isReplaces() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withServices(context) {
            _ = try ChatGuidedCreator.create(try confirmed(answers(f)), data: ChatGuidedData(mainCurrency: "PEN"),
                                             context: context, budgetAlertsEnabled: false)
            let lookup = ChatGuidedCreator.openingBalanceReplaceLookup(answers(f, amount: 80), context: context)
            #expect(replaced(lookup)?.map(\.amount) == [120])
        }
    }

    @Test("Respuestas a medias: nada que mirar todavía, no un error")
    func incompleteAnswers_isNothing() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        withServices(context) {
            var partial = answers(f)
            partial.creditorMemberID = nil
            #expect(isNothing(ChatGuidedCreator.openingBalanceReplaceLookup(partial, context: context)))
        }
    }

    @Test("Sin permiso para mirar: falla con el texto del formulario, no «nada»")
    func notAdmin_isFailedWithTheFormCopy() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context, iAmAdmin: false)
        withServices(context) {
            let lookup = ChatGuidedCreator.openingBalanceReplaceLookup(answers(f), context: context)
            #expect(failedMessage(lookup) == OpeningBalanceErrorCopyLogic.message(for: GroupExpenseServiceError.notAdmin))
            #expect(ChatGuidedCreator.openingBalancesToReplace(answers(f), context: context).isEmpty,
                    "La lista sigue vacía: la diferencia la lleva el resultado, no la lista.")
        }
    }

    @Test("Grupo congelado: falla, no «nada»")
    func frozenGroup_isFailed() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context, frozen: true)
        withServices(context) {
            #expect(failedMessage(ChatGuidedCreator.openingBalanceReplaceLookup(answers(f), context: context)) != nil)
        }
    }

    @Test("Un grupo que ya no se encuentra: falla, no «nada»")
    func missingGroup_isFailed() throws {
        let dir = try freshDir()
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        withServices(context) {
            var lost = answers(f)
            lost.groupZoneID = "zona-que-no-existe"
            #expect(failedMessage(ChatGuidedCreator.openingBalanceReplaceLookup(lost, context: context)) != nil)
        }
    }

    // MARK: - El cableado

    private static var appRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala")
    }

    private static func body(of function: String, in source: String) -> String? {
        guard let start = source.range(of: function) else { return nil }
        var depth = 0
        var opened = false
        var index = start.upperBound
        while index < source.endIndex {
            let char = source[index]
            if char == "{" { depth += 1; opened = true }
            if char == "}" { depth -= 1; if opened && depth == 0 { return String(source[start.lowerBound...index]) } }
            index = source.index(after: index)
        }
        return nil
    }

    @Test("El guardado mira antes de escribir y no sigue si la consulta falla")
    func createOpeningBalance_checksBeforeSaving() throws {
        let source = try String(
            contentsOf: Self.appRoot.appendingPathComponent("Services/Chat/Guiados/ChatGuidedGroupCreator.swift"),
            encoding: .utf8)
        let body = try #require(Self.body(of: "static func createOpeningBalance(", in: source))
        let lookup = try #require(body.range(of: "case .failed(let message) = openingBalanceReplaceLookup("))
        let save = try #require(body.range(of: "setOpeningBalance("))
        #expect(lookup.lowerBound < save.lowerBound, "La consulta tiene que ir antes de guardar.")
        #expect(body.contains("throw ChatGuidedCreationError.message(message)"))
    }

    @Test("La tarjeta de confirmación enseña el fallo en vez de callarlo")
    func confirmationCard_showsTheFailure() throws {
        let source = try String(
            contentsOf: Self.appRoot.appendingPathComponent("App/Views/Chat/Guiados/ChatGuidedGroupFlowCard.swift"),
            encoding: .utf8)
        #expect(source.contains("ChatGuidedCreator.openingBalanceReplaceLookup(answers, context: modelContext)"))
        #expect(source.contains("case .failed(let message):"))
        #expect(source.contains("chat_guided_debt_replace_unreadable"))
        #expect(!source.contains("ChatGuidedCreator.openingBalancesToReplace("),
                "La lista sola no distingue «no se pudo mirar» de «nada».")
    }
}
