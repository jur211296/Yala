//
//  NombreConArticuloTests.swift
//  YalaTests
//
//  QA guiado de la 2.3 build 13 (30-nov-2026): con «Nero» en la boleta, el dictado transcribió «Negro» y el plato quedó
//  sin asignar. Medido contra staging el mismo día (foto de ejemplo con «Ceviche Mixto», 9 lecturas): el modelo nunca
//  devuelve `people` vacío; devuelve lo dicho tal cual, y con artículo si la frase lo lleva («Ceviche para el negro» →
//  `["el negro"]`). El emparejador probaba la primera palabra («el») y no casaba. Ahora, si el nombre empieza por un
//  artículo, se prueba sin él.
//
//  Golden: las tres respuestas de staging, copiadas tal cual (solo la línea del ceviche y una de control).
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Dividir una boleta · «Negro» por «Nero», con artículo (QA guiado 2.3)", .serialized)
struct NombreConArticuloTests {

    private func members(_ names: [String]) -> [ReceiptPeopleMatcher.Member] {
        [ReceiptPeopleMatcher.Member(id: "me", name: "Yo", isCurrentUser: true)]
            + names.map { ReceiptPeopleMatcher.Member(id: $0, name: $0, isCurrentUser: false) }
    }

    /// Lo que devolvió staging (`receipt.photo`, gpt-6-luna) para cada frase, con la línea del ceviche y la del lomo.
    private func staging(_ ceviche: String) throws -> ReceiptSplitResponse {
        try ReceiptSplitService.decode("""
        {"merchant": "Restaurante El Buen Gusto", "currency": "PEN", "printedTotal": 228.92, "lines": [
          {"description": "Ceviche Mixto", "amount": 48.0, "kind": "item", "people": [\(ceviche)]},
          {"description": "2 Lomo Saltado", "amount": 84.0, "kind": "item", "people": []}
        ]}
        """)
    }

    private func cevicheOwner(_ response: ReceiptSplitResponse) throws -> Set<String> {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        for name in ["Nero", "Ximena"] { model.addPerson(named: name) }
        model.apply(response)
        let line = try #require(model.lines.first { $0.description == "Ceviche Mixto" })
        #expect(!line.needsReview, "El ceviche quedó marcado para revisar")
        #expect(model.unmatchedNames.isEmpty, "Quedaron nombres sin casar: \(model.unmatchedNames)")
        let nero = try #require(model.people.first { $0.name == "Nero" })
        return Set(line.assignees.map { $0 == nero.id ? "Nero" : $0 })
    }

    @Test("«Negro pagó el ceviche» → [\"Negro\"] → Nero")
    func negroConMayuscula() throws {
        #expect(try cevicheOwner(staging(#""Negro""#)) == ["Nero"])
    }

    @Test("«negro pagó el ceviche» → [\"negro\"] → Nero")
    func negroEnMinuscula() throws {
        #expect(try cevicheOwner(staging(#""negro""#)) == ["Nero"])
    }

    @Test("«Ceviche para el negro» → [\"el negro\"] → Nero (el caso que no casaba)")
    func elNegro() throws {
        #expect(try cevicheOwner(staging(#""el negro""#)) == ["Nero"])
    }

    @Test("Artículos de los idiomas de la app, delante de un nombre exacto o parecido")
    func articulos() {
        let list = members(["Nero", "Carla", "Martín"])
        for said in ["el Nero", "la Carla", "El negro", "o Martín", "the Nero", "der Martin", "il Nero", "la karla"] {
            #expect(ReceiptPeopleMatcher.match(said, in: list) != nil, "«\(said)» no casó")
        }
        #expect(ReceiptPeopleMatcher.match("la Carla", in: list) == "Carla")
        #expect(ReceiptPeopleMatcher.match("El negro", in: list) == "Nero")
    }

    @Test("Un nombre que de verdad empieza por esas letras no se recorta: «Elena», «Lalo», «Olga»")
    func nombresQueEmpiezanParecido() {
        let list = members(["Elena", "Lalo", "Olga"])
        #expect(ReceiptPeopleMatcher.match("Elena", in: list) == "Elena")
        #expect(ReceiptPeopleMatcher.match("Lalo", in: list) == "Lalo")
        #expect(ReceiptPeopleMatcher.match("Olga", in: list) == "Olga")
    }

    @Test("Una persona que se llama como un artículo con apellido sigue casando por nombre completo")
    func nombreCompletoGana() {
        let list = members(["La Rosa", "Rosa"])
        #expect(ReceiptPeopleMatcher.match("La Rosa", in: list) == "La Rosa")
    }

    @Test("Solo el artículo no es nadie")
    func soloArticulo() {
        #expect(ReceiptPeopleMatcher.match("el", in: members(["Elena", "Nero"])) == nil)
    }
}
