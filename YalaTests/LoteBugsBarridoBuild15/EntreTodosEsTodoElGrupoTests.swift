//
//  EntreTodosEsTodoElGrupoTests.swift
//  YalaTests
//
//  Card «Grupos «Desde un recibo»: con una sola persona nombrada, «el resto entre todos» se le carga entero a ella»,
//  opción C de Jürgen (1-dic-2026): en Grupos, «entre todos» DICHO en la frase o ELEGIDO en la revisión es todo el
//  grupo, no solo los comensales nombrados en otra línea. Una línea sin asignar y sin decir «entre todos» sigue la regla
//  de los comensales de hoy (el grupo puede tener miembros que no estuvieron en la mesa).
//
//  El ejemplo de la card: grupo de 3, «el lomo para Ana y el agua entre todos» → el agua entre las tres, el lomo a Ana.
//  Antes, Ana pagaba todo y las otras dos quedaban en cero.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote barrido build 15 · Grupos: «entre todos» dicho es todo el grupo")
struct EntreTodosEsTodoElGrupoTests {

    private let me = UUID().uuidString
    private let ana = UUID().uuidString
    private let beto = UUID().uuidString
    private var group: [String] { [me, ana, beto] }

    private var members: [ReceiptPeopleMatcher.Member] {
        [.init(id: me, name: "Jürgen", isCurrentUser: true),
         .init(id: ana, name: "Ana", isCurrentUser: false),
         .init(id: beto, name: "Beto", isCurrentUser: false)]
    }

    private func cents(_ lines: [ReceiptSplitLine]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: ReceiptSplitLogic.shares(lines, memberIDs: group)
            .map { ($0.memberID, Int(($0.amount * 100).rounded())) })
    }

    /// Lo que devuelve la IA para «el lomo para Ana y el agua entre todos».
    private func draft(agua: [String]) -> [ReceiptSplitLine] {
        let response = ReceiptSplitResponse(merchant: nil, currency: "PEN", printedTotal: nil, lines: [
            .init(description: "Lomo", amount: 30, kind: "item", people: ["Ana"]),
            .init(description: "Agua", amount: 9, kind: "item", people: agua),
        ])
        return ReceiptSplitDraftLogic.draft(from: response, members: members).lines
    }

    @Test("La frase: «el lomo para Ana y el agua entre todos» reparte el agua entre las tres")
    func fraseEntreTodos() {
        let lines = draft(agua: ["@all"])
        #expect(lines.last?.saysEveryone == true)
        #expect(cents(lines) == [ana: 3000 + 300, me: 300, beto: 300])
    }

    @Test("Una línea sin asignar y sin decir «entre todos» sigue con los que comen")
    func sinDecirloSigueConLosComensales() {
        let lines = draft(agua: [])
        #expect(lines.last?.saysEveryone == false)
        #expect(cents(lines) == [ana: 3900])
    }

    @Test("Elegido en la revisión: la marca hace la línea de todo el grupo")
    func elegidoEnLaRevision() {
        var lines = draft(agua: [])
        lines[1].saysEveryone = true
        #expect(cents(lines) == [ana: 3300, me: 300, beto: 300])
    }

    @Test("Con asignados, la marca no cuenta: paga quien está asignado")
    func conAsignadosNoCuenta() {
        var lines = draft(agua: ["@all"])
        lines[1].assignees = [beto]
        #expect(cents(lines) == [ana: 3000, beto: 900])
    }

    @Test("Con alguien en «entre todos», la propina a partes iguales llega a todo el grupo")
    func propinaConEntreTodos() {
        let lines = draft(agua: ["@all"])
            + [ReceiptSplitLine(description: "Propina", amount: 3, kind: .tip, extraShare: .equal)]
        #expect(cents(lines) == [ana: 3300 + 100, me: 300 + 100, beto: 300 + 100])
    }

    @Test("Un nombre gana a «todos» en la misma línea, sin marca; «todos» solo sigue marcando (lote L08, 2.3.1)")
    func nombreGanaATodos() {
        let resolution = ReceiptPeopleMatcher.resolve(["Ana", "@all"], members: members)
        #expect(resolution.memberIDs == [ana])
        #expect(!resolution.saysEveryone)
        #expect(ReceiptPeopleMatcher.resolve(["@all"], members: members).saysEveryone)
        #expect(!ReceiptPeopleMatcher.resolve(["Ana"], members: members).saysEveryone)
    }

    @Test("Dividir una boleta no cambia: allí «Entre todos» ya son todas las personas")
    func dividirUnaBoletaNoCambia() {
        let lines = draft(agua: [])
        let parts = Dictionary(uniqueKeysWithValues: ReceiptSplitLogic.shares(lines, memberIDs: group, everyone: .allPeople)
            .map { ($0.memberID, Int(($0.amount * 100).rounded())) })
        #expect(parts == [ana: 3300, me: 300, beto: 300])
    }

    @Test("El «Entre todos» del menú de la revisión pone la marca")
    func cableadoDelMenu() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let view = try String(
            contentsOf: root.appendingPathComponent("Yala/App/Views/Groups/GroupReceiptSplitView.swift"), encoding: .utf8)
        #expect(view.contains("model.update(line.id) { $0.assignees = []; $0.needsReview = false; $0.saysEveryone = true }"))
        #expect(!view.contains("model.setAssignees([], for: line.id)"), "el «Entre todos» del menú volvió a no marcar nada")
    }
}
