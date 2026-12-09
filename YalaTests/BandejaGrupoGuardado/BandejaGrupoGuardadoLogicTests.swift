//
//  BandejaGrupoGuardadoLogicTests.swift
//  YalaTests
//
//  «Dejar para después» guarda el grupo del borrador (decisión A de Jürgen del 4-dic-2026). La regla pura y el cableado
//  del editor: lo guarda, vuelve con él, un borrador viejo sale personal y un grupo que ya no se puede elegir se suelta.
//

import Foundation
import Testing

@testable import Yala

@Suite("Bandeja · el grupo de «Dejar para después» se guarda")
struct BandejaGrupoGuardadoLogicTests {

    private let grupo = UUID(uuidString: "3C4D5E6F-7777-4888-9999-AAAABBBBCCCC")!
    private let otro = UUID(uuidString: "11112222-3333-4444-8555-666677778888")!

    @Test func guarda_elUUIDEnMinusculas_ySinGrupoNada() {
        #expect(BandejaGrupoGuardadoLogic.storedValue(for: grupo) == "3c4d5e6f-7777-4888-9999-aaaabbbbcccc")
        #expect(BandejaGrupoGuardadoLogic.storedValue(for: nil) == nil)
    }

    @Test func vuelve_conElGrupoGuardado() {
        let stored = BandejaGrupoGuardadoLogic.storedValue(for: grupo)
        #expect(BandejaGrupoGuardadoLogic.restoredGroupID(from: stored) == grupo)
        #expect(BandejaGrupoGuardadoLogic.restoredGroupID(from: grupo.uuidString) == grupo, "también en mayúsculas")
    }

    @Test func borradorViejo_sinElCampo_salePersonal() {
        #expect(BandejaGrupoGuardadoLogic.restoredGroupID(from: nil) == nil)
        #expect(BandejaGrupoGuardadoLogic.restoredGroupID(from: "") == nil)
        #expect(BandejaGrupoGuardadoLogic.restoredGroupID(from: "no-es-un-uuid") == nil, "ilegible: personal, sin romper")
    }

    @Test func grupoElegible_sigue() {
        #expect(BandejaGrupoGuardadoLogic.reconciled(grupo, isExpense: true, eligibleGroupIDs: [grupo, otro]) == grupo)
    }

    @Test func grupoQueYaNoSePuedeElegir_vuelveVacio() {
        #expect(BandejaGrupoGuardadoLogic.reconciled(grupo, isExpense: true, eligibleGroupIDs: [otro]) == nil,
                "saliste del grupo o se archivó")
        #expect(BandejaGrupoGuardadoLogic.reconciled(grupo, isExpense: true, eligibleGroupIDs: []) == nil)
        #expect(BandejaGrupoGuardadoLogic.reconciled(grupo, isExpense: false, eligibleGroupIDs: [grupo]) == nil,
                "un ingreso no se comparte")
        #expect(BandejaGrupoGuardadoLogic.reconciled(nil, isExpense: true, eligibleGroupIDs: [grupo]) == nil)
    }

    @Test func conGrupoGuardado_noSeApruebaDeslizando() {
        #expect(BandejaGrupoGuardadoLogic.blocksQuickApproval(storedGroupID: grupo.uuidString.lowercased()))
        #expect(!BandejaGrupoGuardadoLogic.blocksQuickApproval(storedGroupID: nil))
        #expect(!BandejaGrupoGuardadoLogic.blocksQuickApproval(storedGroupID: "basura"))
    }

    @MainActor @Test func modelo_elGrupoGuardadoPideElEditor() {
        let draft = InboxDraft(note: "Cena", amount: -30, sourceType: .manual)
        #expect(!draft.requiresApprovalForm, "control: sin grupo se aprueba deslizando como siempre")
        draft.chosenGroupID = BandejaGrupoGuardadoLogic.storedValue(for: grupo)
        #expect(draft.requiresApprovalForm, "con grupo guardado, deslizar lo registraría como personal")
        draft.chosenGroupID = nil
        #expect(!draft.requiresApprovalForm)
    }

    // MARK: - Cableado del editor (source-scan)

    private static func sheetSource() throws -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Views/Inbox/InboxDraftEditSheet.swift")
        return try String(contentsOf: url, encoding: .utf8)
    }

    private static func body(of function: String, in source: String) throws -> String {
        let start = try #require(source.range(of: "private func \(function)("))
        let rest = source[start.upperBound...]
        let end = rest.range(of: "\n    private ") ?? rest.range(of: "\n    // MARK:")
        return String(rest[..<(end?.lowerBound ?? rest.endIndex)])
    }

    @Test func editor_dejarParaDespues_guardaElGrupo() throws {
        let save = try Self.body(of: "saveDraft", in: Self.sheetSource())
        #expect(save.contains("draft.chosenGroupID = BandejaGrupoGuardadoLogic.storedValue(for: chosenGroupID)"))
    }

    @Test func editor_alAbrir_vuelveConElGrupo() throws {
        let prefill = try Self.body(of: "prefillFromDraft", in: Self.sheetSource())
        #expect(prefill.contains("chosenGroupID = BandejaGrupoGuardadoLogic.restoredGroupID(from: draft.chosenGroupID)"))
        #expect(prefill.contains("initialChosenGroupID = chosenGroupID"))
    }

    @Test func editor_resueltosLosElegibles_reconcilia() throws {
        let source = try Self.sheetSource()
        let reconcile = try Self.body(of: "reconcileRestoredGroup", in: source)
        #expect(reconcile.contains("BandejaGrupoGuardadoLogic.reconciled("))
        // Las dos salidas del `.task` que resuelve los elegibles reconcilian: con grupos y sin candidato.
        let calls = source.split(separator: "\n").filter {
            $0.contains("reconcileRestoredGroup()") && !$0.contains("func ")
        }
        #expect(calls.count == 2)
    }

    @Test func editor_aprobarComoPersonal_quitaElGrupo() throws {
        let approve = try Self.body(of: "createTransactionAndApprove", in: Self.sheetSource())
        let clear = try #require(approve.range(of: "draft.chosenGroupID = nil"))
        let mark = try #require(approve.range(of: "draft.status = .approved"))
        #expect(clear.lowerBound < mark.lowerBound)
    }

    @Test func editor_reabrirConElMismoGrupo_noEsUnCambio() throws {
        let unsaved = try Self.body(of: "hasUnsavedChanges", in: Self.sheetSource())
        #expect(unsaved.contains("if chosenGroupID != initialChosenGroupID { return true }"))
        #expect(!unsaved.contains("if chosenGroup != nil { return true }"),
                "con el grupo guardado, cerrar sin tocar nada preguntaría «¿Descartar cambios?»")
    }
}
