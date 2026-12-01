//
//  PropinaPartesIgualesTests.swift
//  YalaTests
//
//  QA guiado de la 2.3 build 13 (30-nov-2026): Jürgen dictó «la propina a partes iguales» y quedó «según lo que consumió
//  cada uno». La línea de la IA trae ahora `chargeSplit` ("equal", "proportional" o null) y la app lo mapea a
//  `ReceiptExtraShare`. Sin el campo (el gateway de producción de hoy no lo manda) sigue la proporción de siempre.
//
//  Golden: las respuestas decodificadas son JSON como el que devuelve la fila `receipt.photo` con el esquema nuevo.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Dividir una boleta · propina a partes iguales (QA guiado 2.3)", .serialized)
struct PropinaPartesIgualesTests {

    /// La boleta de ejemplo de la app (Ceviche Mixto 48, Lomo Saltado ×2 84, Cerveza ×3 42, Chicha 20) con una propina
    /// de 22,89 y lo que diga `tipJSON` de ella.
    private func response(tipPeople: String, chargeSplit: String?) throws -> ReceiptSplitResponse {
        let split = chargeSplit.map { #", "chargeSplit": "\#($0)""# } ?? ""
        let json = """
        {"merchant": "Restaurante El Buen Gusto", "currency": "PEN", "printedTotal": 228.92, "lines": [
          {"description": "Ceviche Mixto", "amount": 48.0, "kind": "item", "people": ["Nero"], "chargeSplit": null},
          {"description": "2 Lomo Saltado", "amount": 84.0, "kind": "item", "people": ["@me", "Carla"], "chargeSplit": null},
          {"description": "3 Cerveza Artesanal", "amount": 42.0, "kind": "item", "people": ["Carla"], "chargeSplit": null},
          {"description": "Jarra Chicha Morada", "amount": 20.0, "kind": "item", "people": ["@all"], "chargeSplit": null},
          {"description": "Propina Sugerida (10%)", "amount": 22.89, "kind": "tip", "people": \(tipPeople)\(split)}
        ]}
        """
        return try ReceiptSplitService.decode(json)
    }

    private func boleta(_ response: ReceiptSplitResponse) -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        for name in ["Nero", "Carla"] { model.addPerson(named: name) }
        model.apply(response)
        return model
    }

    private func tip(_ model: DividirBoletaModel) throws -> ReceiptSplitLine {
        try #require(model.lines.first { $0.kind == .tip })
    }

    @Test("«a partes iguales» con «todos» → a partes iguales")
    func partesIgualesConTodos() throws {
        let model = boleta(try response(tipPeople: #"["@all"]"#, chargeSplit: "equal"))
        #expect(try tip(model).extraShare == .equal)
    }

    @Test("«a partes iguales» sin nombres también entra, a partes iguales")
    func partesIgualesSinNombres() throws {
        let model = boleta(try response(tipPeople: "[]", chargeSplit: "equal"))
        #expect(try tip(model).extraShare == .equal)
    }

    @Test("«según lo que consumió cada uno» → en proporción")
    func proporcionalDicho() throws {
        let model = boleta(try response(tipPeople: #"["@all"]"#, chargeSplit: "proportional"))
        #expect(try tip(model).extraShare == .proportional)
    }

    @Test("Sin mencionarlo, la propina dicha sigue en proporción")
    func sinMencionSigueProporcion() throws {
        let model = boleta(try response(tipPeople: #"["@all"]"#, chargeSplit: nil))
        #expect(try tip(model).extraShare == .proportional)
    }

    @Test("Con el gateway de hoy (sin el campo en el JSON) se lee igual que antes")
    func gatewayDeHoySinCampo() throws {
        let json = """
        {"merchant": null, "currency": "PEN", "printedTotal": null, "lines": [
          {"description": "Ceviche", "amount": 48.0, "kind": "item", "people": []},
          {"description": "Propina", "amount": 4.8, "kind": "tip", "people": ["@all"]}
        ]}
        """
        let decoded = try ReceiptSplitService.decode(json)
        #expect(decoded.lines.allSatisfy { $0.chargeSplit == nil })
        #expect(try tip(boleta(decoded)).extraShare == .proportional)
    }

    @Test("«solo Nero y Carla, a partes iguales» → solo para ellos (que ya es a partes iguales entre ellos)")
    func partesIgualesConNombres() throws {
        let model = boleta(try response(tipPeople: #"["Nero", "Carla"]"#, chargeSplit: "equal"))
        let line = try tip(model)
        #expect(line.extraShare == .people)
        #expect(line.assignees.count == 2)
    }

    @Test("Un valor desconocido no inventa reparto: proporción")
    func valorDesconocido() throws {
        let model = boleta(try response(tipPeople: #"["@all"]"#, chargeSplit: "whatever"))
        #expect(try tip(model).extraShare == .proportional)
    }

    @Test("La propina a partes iguales cambia lo que paga cada uno: 22,89 / 3, no según el consumo")
    func cambiaLoQuePagaCadaUno() throws {
        let iguales = boleta(try response(tipPeople: #"["@all"]"#, chargeSplit: "equal"))
        let proporcion = boleta(try response(tipPeople: #"["@all"]"#, chargeSplit: nil))
        let igualesCents = DividirBoletaLogic.shareCents(iguales.lines, people: iguales.people, mode: .byLines)
        let proporcionCents = DividirBoletaLogic.shareCents(proporcion.lines, people: proporcion.people, mode: .byLines)
        let total = Int((Double(48 + 84 + 42 + 20) * 100).rounded()) + 2289
        #expect(igualesCents.values.reduce(0, +) == total)
        #expect(proporcionCents.values.reduce(0, +) == total)
        // Lo de cada uno sin la propina; la propina igual le suma 7,63 a cada uno (el céntimo que sobra, a uno).
        let sinPropina = iguales.lines.map { line -> ReceiptSplitLine in
            var copy = line
            if copy.kind == .tip { copy.extraShare = .excluded }
            return copy
        }
        let consumo = DividirBoletaLogic.shareCents(sinPropina, people: iguales.people, mode: .byLines)
        for person in iguales.people {
            let tipPart = (igualesCents[person.id] ?? 0) - (consumo[person.id] ?? 0)
            #expect((762...764).contains(tipPart), "\(person.name): la propina igual le suma \(tipPart) céntimos")
        }
        #expect(igualesCents != proporcionCents)
    }

    @Test("Un consumo no toma chargeSplit aunque venga")
    func consumoIgnoraElCampo() throws {
        let json = """
        {"merchant": null, "currency": "PEN", "printedTotal": null, "lines": [
          {"description": "Ceviche", "amount": 48.0, "kind": "item", "people": ["Nero"], "chargeSplit": "equal"}
        ]}
        """
        let model = boleta(try ReceiptSplitService.decode(json))
        let line = try #require(model.lines.first)
        #expect(line.kind == .item)
        #expect(line.assignees.count == 1)
    }
}
