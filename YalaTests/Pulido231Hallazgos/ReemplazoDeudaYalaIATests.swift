//
//  ReemplazoDeudaYalaIATests.swift
//  YalaTests
//
//  Pulido 2.3.1, punto 4: «Anotar deuda» de Yala IA nunca reemplaza lo que el aviso no enseñó.
//

import Foundation
import Testing

@testable import Yala

@MainActor
struct ReemplazoDeudaYalaIATests {

    private func debt(_ amount: Double) -> SplitExpense {
        SplitExpense(groupZoneID: "zona", amount: amount, currencyCode: "PEN", isOpeningBalance: true)
    }

    @Test func sinNadaQueReemplazar_guarda() {
        #expect(ChatGuidedReplaceGate.decide(shown: [], current: .nothing) == .save)
        #expect(ChatGuidedReplaceGate.decide(shown: nil, current: .nothing) == .save)
    }

    @Test func loQueSeReemplazaEstabaEnElAviso_guarda() {
        let a = debt(50)
        let shown = ChatGuidedReplaceGate.shownIDs(.replaces([a]))
        #expect(ChatGuidedReplaceGate.decide(shown: shown, current: .replaces([a])) == .save)
    }

    /// La carrera del barrido: el aviso enseñaba A y al tocar ya existe A y B. Sin el arreglo se guardaba fundiendo B.
    @Test func llegaOtraDeudaEntreElAvisoYElToque_pideConfirmarOtraVez() {
        let a = debt(50)
        let b = debt(20)
        let shown = ChatGuidedReplaceGate.shownIDs(.replaces([a]))
        #expect(ChatGuidedReplaceGate.decide(shown: shown, current: .replaces([a, b])) == .confirmAgain)
    }

    @Test func elAvisoNoEnsenabaNada_yAhoraHayAlgo_pideConfirmar() {
        let a = debt(50)
        #expect(ChatGuidedReplaceGate.decide(shown: [], current: .replaces([a])) == .confirmAgain)
        #expect(ChatGuidedReplaceGate.decide(shown: nil, current: .replaces([a])) == .confirmAgain)
    }

    /// Tras enseñar el aviso nuevo, el segundo toque sí guarda.
    @Test func trasEnsenarElAvisoNuevo_elSegundoToqueGuarda() {
        let a = debt(50)
        let b = debt(20)
        let current = ChatGuidedReplaceLookup.replaces([a, b])
        #expect(ChatGuidedReplaceGate.decide(shown: ChatGuidedReplaceGate.shownIDs(current), current: current) == .save)
    }

    @Test func laConsultaFalla_noGuarda() {
        let a = debt(50)
        #expect(ChatGuidedReplaceGate.decide(shown: ChatGuidedReplaceGate.shownIDs(.replaces([a])),
                                            current: .failed("No se pudo")) == .fail("No se pudo"))
    }

    @Test func idsDelAviso() {
        let a = debt(50)
        #expect(ChatGuidedReplaceGate.shownIDs(.nothing) == [])
        #expect(ChatGuidedReplaceGate.shownIDs(.replaces([a])) == [a.id])
        #expect(ChatGuidedReplaceGate.shownIDs(.failed("x")) == nil)
        #expect(ChatGuidedReplaceGate.shownIDs(nil) == nil)
    }

    /// El cableado: la tarjeta pinta lo guardado (no una consulta suelta en el body) y vuelve a mirar al guardar.
    @Test func laTarjeta_vuelveAMirarAntesDeGuardar() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent(
            "Yala/App/Views/Chat/Guiados/ChatGuidedGroupFlowCard.swift"), encoding: .utf8)
        #expect(source.contains("switch replaceShown ?? .nothing {"))
        #expect(source.components(separatedBy: "ChatGuidedCreator.openingBalanceReplaceLookup(answers, context: modelContext)")
            .count - 1 == 2, "una en el refresco del aviso y otra justo antes de guardar")
        let create = try #require(source.range(of: "private func create()"))
        let save = try #require(source.range(of: "errorText = viewModel.createGuided(messageID: messageID, data: data)"))
        let gate = try #require(source.range(of: "ChatGuidedReplaceGate.decide("))
        #expect(create.lowerBound < gate.lowerBound && gate.lowerBound < save.lowerBound)
    }
}
