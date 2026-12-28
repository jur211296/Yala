//
//  SaldoInicialReconsultaTests.swift
//  YalaTests
//
//  Lote del Panel (YAL-791), punto 4: entre «Reemplazará…» y «Reemplazar» puede llegar otro saldo inicial de la misma
//  pareja desde otro teléfono. El formulario de Grupos vuelve a mirar al confirmar, con la regla de Yala IA. Aquí, la
//  consulta de verdad contra un almacén con ese saldo recién llegado, al añadir y al editar, y el cableado del formulario.
//
//  Almacén en disco con los tres stores (molde de `ChatGuidedReplaceLookupTests`).
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@Suite("Lote del Panel · El saldo inicial vuelve a mirar al confirmar", .serialized, .privateSessionMarksIsolated)
@MainActor
struct SaldoInicialReconsultaTests {

    private struct Fixture {
        let context: ModelContext
        let group: SplitGroup
        let ana: SplitMember
        let luis: SplitMember
        let eva: SplitMember
    }

    private func conGrupo(_ body: (Fixture) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SaldoInicialReconsulta-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let configs = [
            ModelConfiguration("SIR-Personal", schema: SwiftDataConfiguration.personalSchema,
                               url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none),
            ModelConfiguration("SIR-Groups", schema: SwiftDataConfiguration.groupsSchema,
                               url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none),
            ModelConfiguration("SIR-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                               url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none),
        ]
        let container = try ModelContainer(for: SwiftDataConfiguration.schema, configurations: configs)
        let context = ModelContext(container)
        context.autosaveEnabled = false

        let group = SplitGroup(name: "Viaje", currencyCode: "PEN", isOwner: true)
        context.insert(group)
        let yo = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", role: "admin", isGroupOwner: true,
                             isCurrentUser: true)
        let ana = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Ana")
        let luis = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Luis")
        let eva = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Eva")
        [yo, ana, luis, eva].forEach(context.insert)
        try context.save()

        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        SessionState.shared.hasPrivateSession = false
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            GroupExpenseService.shared._testResetContext()
            GroupService.shared._testResetContext()
            GroupTransactionBridge.shared._testClearContext()
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        }
        try body(Fixture(context: context, group: group, ana: ana, luis: luis, eva: eva))
    }

    private func anotar(_ f: Fixture, debe: SplitMember, a: SplitMember, _ monto: Double) throws {
        try GroupExpenseService.shared.setOpeningBalance(
            in: f.group, debtorMemberID: debe.id.uuidString, creditorMemberID: a.id.uuidString, amount: monto,
            currencyCode: "PEN", date: .now)
    }

    private func alAnadir(_ f: Fixture) throws -> [SplitExpense] {
        try GroupExpenseService.shared.openingBalancesThatAddingWouldReplace(
            in: f.group, debtorMemberID: f.luis.id.uuidString, creditorMemberID: f.ana.id.uuidString, currencyCode: "PEN")
    }

    @Test("Llega un saldo de la pareja que no estaba en la pregunta: se pregunta otra vez")
    func alAnadir_llegaOtro() throws {
        try conGrupo { f in
            let ensenado = Set(try alAnadir(f).map(\.id))
            #expect(ensenado.isEmpty)
            try anotar(f, debe: f.luis, a: f.ana, 120)
            let ahora = try alAnadir(f)
            #expect(ahora.count == 1)
            #expect(ChatGuidedReplaceGate.decide(shown: ensenado, current: .replaces(ahora)) == .confirmAgain)
            // Con lo nuevo ya en la pregunta, el segundo «Reemplazar» guarda.
            #expect(ChatGuidedReplaceGate.decide(shown: Set(ahora.map(\.id)), current: .replaces(ahora)) == .save)
        }
    }

    @Test("Al editar hacia una pareja que acaba de recibir un saldo: se pregunta otra vez")
    func alEditar_llegaOtro() throws {
        try conGrupo { f in
            try anotar(f, debe: f.luis, a: f.eva, 50)
            let editado = try #require(try GroupExpenseService.shared.openingBalancesThatAddingWouldReplace(
                in: f.group, debtorMemberID: f.luis.id.uuidString, creditorMemberID: f.eva.id.uuidString,
                currencyCode: "PEN").first)
            @MainActor func otros() throws -> [SplitExpense] {
                try GroupExpenseService.shared.openingBalancesThatEditingWouldReplace(
                    editado, in: f.group, debtorMemberID: f.luis.id.uuidString, creditorMemberID: f.ana.id.uuidString,
                    currencyCode: "PEN")
            }
            #expect(try otros().isEmpty)
            try anotar(f, debe: f.luis, a: f.ana, 120)
            let ahora = try otros()
            #expect(ahora.map(\.amount) == [120])
            #expect(ChatGuidedReplaceGate.decide(shown: [], current: .replaces(ahora)) == .confirmAgain)
        }
    }

    @Test("El formulario mira antes de guardar, enseña lo nuevo y con la consulta fallida no guarda")
    func cableado() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/Views/Groups/GroupOpeningBalanceFormView.swift"),
            encoding: .utf8).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(codigo.contains("if afterConfirmation, !confirmedReplacementsStillHold() { return } do {"))
        #expect(codigo.contains("ChatGuidedReplaceGate.decide(shown: replaceShown, current: current)"))
        #expect(codigo.contains("afterAlertCloses { presentReplaceConfirmation(showing: found) } } return false"))
        #expect(codigo.contains("errorMessage = message afterAlertCloses { showError = true } return false"))
        #expect(codigo.contains("replaceShown = Set(existing.map(\\.id)) showReplaceConfirmation = true"))
    }
}
