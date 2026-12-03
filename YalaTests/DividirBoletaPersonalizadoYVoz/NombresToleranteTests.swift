//
//  NombresToleranteTests.swift
//  YalaTests
//
//  Los nombres de la frase se reconocen aunque vengan mal escritos o mal transcritos (encargo del 29-nov-2026: «Nero» en
//  la lista y «Negro» en lo dictado no se asociaban), sin juntar nombres que son de personas distintas.
//

import Foundation
import Testing
@testable import Yala

@Suite("Dividir una boleta · nombres tolerantes")
struct NombresToleranteTests {

    private func members(_ names: [String]) -> [ReceiptPeopleMatcher.Member] {
        [ReceiptPeopleMatcher.Member(id: "me", name: "Yo", isCurrentUser: true)]
            + names.map { ReceiptPeopleMatcher.Member(id: $0, name: $0, isCurrentUser: false) }
    }

    private func match(_ said: String, _ names: [String]) -> String? {
        ReceiptPeopleMatcher.match(said, in: members(names))
    }

    @Test("«Negro» por «Nero»: una letra de más en lo transcrito")
    func transcripcionConUnaLetraDeMas() {
        #expect(match("Negro", ["Nero", "Carla"]) == "Nero")
        let resolution = ReceiptPeopleMatcher.resolve(["Negro"], members: members(["Nero", "Carla"]))
        #expect(resolution.memberIDs == ["Nero"])
        #expect(resolution.unmatched.isEmpty)
    }

    @Test("Tildes, mayúsculas y lo que suena igual")
    func tildesYSonidos() {
        #expect(match("jose", ["José"]) == "José")
        #expect(match("MARTIN", ["Martín"]) == "Martín")
        #expect(match("Yesica", ["Jéssica"]) == "Jéssica")
        #expect(match("Elena", ["Helena"]) == "Helena")
        #expect(match("Karla", ["Carla"]) == "Carla")
        #expect(match("Bictor", ["Víctor"]) == "Víctor")
    }

    @Test("Apodos y diminutivos comunes")
    func apodosYDiminutivos() {
        #expect(match("Pepe", ["José", "Carla"]) == "José")
        #expect(match("Nacho", ["Ignacio"]) == "Ignacio")
        #expect(match("Anita", ["Ana", "Beto"]) == "Ana")
        #expect(match("Carlitos", ["Carlos"]) == "Carlos")
        #expect(match("Juanito", ["Juan"]) == "Juan")
        #expect(match("Rosita", ["Rosa"]) == "Rosa")
        #expect(match("Carmencita", ["Carmen"]) == "Carmen")
        // Al revés: el apodo está en la lista y la frase dice el nombre.
        #expect(match("Francisco", ["Pancho"]) == "Pancho")
    }

    @Test("Nombres distintos de verdad no se juntan")
    func nombresDistintos() {
        #expect(match("Mario", ["María"]) == nil)
        #expect(match("María", ["Mario"]) == nil)
        #expect(match("Luis", ["Luisa"]) == nil)
        #expect(match("Juana", ["Juan"]) == nil)
        #expect(match("Daniel", ["Daniela"]) == nil)
        #expect(match("Danielito", ["Daniela"]) == nil)
        #expect(match("Carla", ["Carlos"]) == nil)
        #expect(match("Ana", ["Eva"]) == nil)
        #expect(match("Ana", ["Ena"]) == nil)
        #expect(match("Pedro", ["Pablo"]) == nil)
    }

    @Test("Con dos candidatas no elige ninguna, y lo exacto gana a lo parecido")
    func ambiguedadYExacto() {
        #expect(match("Beto", ["Alberto", "Roberto"]) == nil)
        #expect(match("Dani", ["Daniel", "Daniela"]) == nil)
        #expect(match("Negro", ["Nero", "Negro"]) == "Negro")
        #expect(match("Nero", ["Nero", "Negro"]) == "Nero")
    }

    @Test("«Yo» y «todos» siguen como siempre")
    func tokensDeSiempre() {
        let resolution = ReceiptPeopleMatcher.resolve(["@me", "Negro"], members: members(["Nero"]))
        #expect(resolution.memberIDs == ["me", "Nero"])
        let todos = ReceiptPeopleMatcher.resolve(["@all"], members: members(["Nero"]))
        #expect(todos.memberIDs.isEmpty)
        #expect(todos.saysEveryone)
        // Un nombre en la misma línea gana a «todos» (lote L08, 2.3.1).
        #expect(ReceiptPeopleMatcher.resolve(["@all", "Negro"], members: members(["Nero"])).memberIDs == ["Nero"])
    }

    @Test("Dictar «Nero pagó el ceviche y la chicha entre todos» arma el reparto, también si se oyó «Negro»")
    func dictadoDeNeroONegro() {
        let people = [
            DividirBoletaPerson(id: "me", name: "Yo", isMe: true),
            DividirBoletaPerson(id: "nero", name: "Nero"),
            DividirBoletaPerson(id: "carla", name: "Carla"),
        ]
        for heard in ["Nero", "Negro"] {
            let response = ReceiptSplitResponse(
                merchant: nil, currency: "PEN", printedTotal: nil,
                lines: [
                    .init(description: "Ceviche", amount: 42, kind: "item", people: [heard]),
                    .init(description: "Ají de gallina", amount: 36, kind: "item", people: ["Carla"]),
                    .init(description: "Lomo saltado", amount: 48, kind: "item", people: ["@me"]),
                    .init(description: "Chicha", amount: 24, kind: "item", people: ["@all"]),
                ]
            )
            let draft = ReceiptSplitDraftLogic.draft(
                from: response, members: DividirBoletaLogic.matcherMembers(people), includesSaidExtras: true)
            #expect(draft.unmatchedNames.isEmpty, "\(heard)")
            #expect(draft.lines[0].assignees == ["nero"], "\(heard)")
            #expect(draft.lines[3].assignees.isEmpty, "\(heard)")
            let shares = DividirBoletaLogic.shareCents(draft.lines, people: people, mode: .byLines)
            // Ceviche 42 para Nero y la chicha (24) entre los tres: 42 + 8.
            #expect(shares["nero"] == 5000, "\(heard)")
            #expect(shares["carla"] == 4400, "\(heard)")
        }
    }
}
