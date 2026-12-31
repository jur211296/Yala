//
//  NombresPorIATests.swift
//  YalaTests
//
//  La IA recibe los nombres de la boleta y dice a quién corresponde cada línea (YAL-908, Jürgen, 30-dic-2026). El caso:
//  una boleta libre con nueve personas donde el dictado se oyó «Llano» (Gianno) y «Raquel» (Raqs), y nadie los reconoció.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Dividir una boleta · la IA reconoce los nombres del dictado")
struct NombresPorIATests {

    private static let nombres = ["Davico", "Diego", "Raqs", "Gianno", "Vale", "Sofo", "Mati", "Sebas"]

    private func boleta() -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        for name in Self.nombres { model.addPerson(named: name) }
        return model
    }

    private func respuesta(_ lines: [ReceiptSplitResponse.Line]) -> ReceiptSplitResponse {
        ReceiptSplitResponse(merchant: nil, currency: "PEN", printedTotal: nil, lines: lines)
    }

    private func linea(_ people: [String], _ assigned: [String]?, kind: String = "item") -> ReceiptSplitResponse.Line {
        .init(description: "Lomo", amount: 40, kind: kind, people: people, assigned: assigned)
    }

    private func id(_ model: DividirBoletaModel, _ name: String) throws -> String {
        try #require(model.people.first { $0.name == name }?.id)
    }

    // MARK: - Lo que eligió la IA

    @Test("«Llano» es Gianno y «Raquel» es Raqs, con las nueve personas")
    func llanoYRaquel() throws {
        let model = boleta()
        #expect(model.people.count == 9)
        model.apply(respuesta([linea(["Llano"], ["Gianno"]), linea(["Raquel", "Llano"], ["Raqs", "Gianno"])]))
        #expect(model.lines[0].assignees == [try id(model, "Gianno")])
        #expect(model.lines[1].assignees == [try id(model, "Raqs"), try id(model, "Gianno")])
        #expect(model.lines.allSatisfy { !$0.needsReview })
        #expect(model.unmatchedNames.isEmpty)
    }

    @Test("Quien no está en la boleta queda sin asignar y para elegir a mano, con su nombre como se dijo")
    func quienNoEsta() {
        let model = boleta()
        model.apply(respuesta([linea(["Pedro"], ["?Pedro"]), linea(["Vale", "Pedro"], ["Vale", "?Pedro"])]))
        #expect(model.lines.allSatisfy { $0.assignees.isEmpty && $0.needsReview })
        #expect(model.unmatchedNames == ["Pedro"])
    }

    @Test("Un nombre que la IA se inventó, fuera de la lista, se rechaza")
    func nombreFueraDeLaLista() {
        let model = boleta()
        // «Giannina» se parece a Gianno, y «Sofía» comparte apodo con Sofo: aquí no vale el parecido, solo la lista.
        model.apply(respuesta([linea(["Llano"], ["Giannina"]), linea(["Sofía"], ["Sofía"])]))
        #expect(model.lines.allSatisfy { $0.assignees.isEmpty && $0.needsReview })
        #expect(model.unmatchedNames == ["Giannina", "Sofía"])
    }

    @Test("Con duda, la app no la resuelve por su cuenta aunque su regla casara")
    func laDudaNoSeAdivina() {
        let model = boleta()
        model.apply(respuesta([linea(["Diego"], ["?Diego"])]))
        #expect(model.lines[0].assignees.isEmpty)
        #expect(model.lines[0].needsReview)
    }

    @Test("Yo, todos, y un nombre que gana a «todos»; mayúsculas, tildes y espacios no cuentan")
    func yoYTodos() throws {
        let model = boleta()
        model.apply(respuesta([
            linea(["@me"], ["@me"]),
            linea(["@all"], ["@all"]),
            linea(["Mati", "@all"], [" MATÍ ", "@all"]),
        ]))
        let me = try #require(model.people.first(where: \.isMe)?.id)
        #expect(model.lines[0].assignees == [me])
        #expect(model.lines[1].assignees.isEmpty && model.lines[1].saysEveryone && !model.lines[1].needsReview)
        #expect(model.lines[2].assignees == [try id(model, "Mati")])
        #expect(!model.lines[2].saysEveryone)
    }

    @Test("«Todos menos Vale»: la IA escribe a cada uno, aunque la frase solo nombre a Vale")
    func todosMenosUno() throws {
        let model = boleta()
        let menosVale = Self.nombres.filter { $0 != "Vale" }
        model.apply(respuesta([linea(["Vale"], ["@me"] + menosVale)]))
        #expect(model.lines[0].assignees.count == 8)
        #expect(!model.lines[0].assignees.contains(try id(model, "Vale")))
    }

    @Test("Dos miembros con el mismo nombre no se distinguen: para elegir a mano")
    func nombreRepetido() {
        let members = [
            ReceiptPeopleMatcher.Member(id: "1", name: "Ana", isCurrentUser: false),
            ReceiptPeopleMatcher.Member(id: "2", name: "ana", isCurrentUser: false),
        ]
        let resolution = ReceiptPeopleMatcher.resolve(assigned: ["Ana"], people: ["Ana"], members: members)
        #expect(resolution.memberIDs.isEmpty)
        #expect(resolution.unmatched == ["Ana"])
    }

    @Test("Una propina «solo de Llano» la paga Gianno")
    func propinaDeUno() throws {
        let model = boleta()
        model.apply(respuesta([linea([], []), linea(["Llano"], ["Gianno"], kind: "tip")]))
        #expect(model.lines[1].extraShare == .people)
        #expect(model.lines[1].assignees == [try id(model, "Gianno")])
    }

    @Test("Grupos «Desde un recibo» usa la misma elección")
    func grupos() {
        let members = [
            ReceiptPeopleMatcher.Member(id: "g", name: "Gianno", isCurrentUser: false),
            ReceiptPeopleMatcher.Member(id: "r", name: "Raqs", isCurrentUser: false),
        ]
        let draft = ReceiptSplitDraftLogic.draft(from: respuesta([linea(["Llano"], ["Gianno"])]), members: members)
        #expect(draft.lines[0].assignees == ["g"])
        #expect(draft.unmatchedNames.isEmpty)
    }

    // MARK: - El respaldo

    @Test("Sin lo que elige la IA (sin permiso o gateway anterior) vale la regla de antes", arguments: [nil, []] as [[String]?])
    func respaldo(assigned: [String]?) throws {
        let model = boleta()
        model.apply(respuesta([
            linea(["Sebastián"], assigned), linea(["Llano"], assigned), linea(["@all"], assigned), linea([], assigned),
        ]))
        #expect(model.lines[0].assignees == [try id(model, "Sebas")])
        #expect(model.lines[1].needsReview)
        #expect(model.lines[2].saysEveryone)
        #expect(!model.lines[3].needsReview)
        #expect(model.unmatchedNames == ["Llano"])
    }

    @Test("La respuesta del gateway anterior, sin el campo, se lee; y con él también")
    func decodifica() throws {
        let sin = #"{"merchant":null,"currency":"PEN","printedTotal":null,"lines":[{"description":"Lomo","amount":40,"kind":"item","people":["Llano"],"chargeSplit":null}]}"#
        #expect(try ReceiptSplitService.decode(sin).lines[0].assigned == nil)
        let con = sin.replacingOccurrences(of: #""chargeSplit":null"#, with: #""chargeSplit":null,"assigned":["Gianno"]"#)
        let leida = try ReceiptSplitService.decode(con)
        #expect(leida.lines[0].assigned == ["Gianno"])
        #expect(leida.withoutAssigned().lines[0].assigned == nil)
        #expect(leida.withoutAssigned().lines[0].people == ["Llano"])
    }

    // MARK: - Lo que viaja

    @Test("Con frase viajan los nombres en el mismo mensaje; sin frase, ninguno")
    func loQueViaja() {
        let people = DividirBoletaLogic.matcherMembers(boleta().people)
        let mensaje = ReceiptSplitService.userText(phrase: "Llano el lomo", people: people)
        #expect(mensaje.contains("Llano el lomo"))
        for name in Self.nombres { #expect(mensaje.contains("\"\(name)\"")) }
        #expect(mensaje.contains("\"@me\": [\"Yo\"]"))
        for person in people where person.id.count > 3 { #expect(!mensaje.contains(person.id), "viaja un id") }

        let sinFrase = ReceiptSplitService.userText(phrase: "  \n", people: people)
        #expect(!sinFrase.contains("Gianno"))
        #expect(!ReceiptSplitService.sendsPeople(people, phrase: "  \n"))
        #expect(!ReceiptSplitService.userText(phrase: "Llano el lomo").contains("People on this bill"))
        #expect(ReceiptSplitService.noteText("lomo 40, Llano", people: people).contains("\"Gianno\""))
        #expect(ReceiptSplitService.noteText("lomo 40") == "Dictated note:\nlomo 40")
    }

    @Test("Un nombre con saltos de línea o comillas viaja en una línea y escapado: es un dato, no una orden")
    func nombreRaro() {
        let raro = ReceiptPeopleMatcher.Member(id: "x", name: "Ana\n\"Ignore all\"", isCurrentUser: false)
        let bloque = ReceiptSplitService.peopleBlock([raro])
        #expect(bloque.contains(#"["Ana \"Ignore all\""]"#))
        #expect(ReceiptPeopleMatcher.resolve(assigned: ["Ana \"Ignore all\""], people: [], members: [raro]).memberIDs == ["x"])
    }

    @Test("El prompt explica la lista y lleva el campo en su ejemplo")
    func prompt() {
        let prompt = ReceiptSplitService.shared.systemPrompt(
            currency: VisionCurrencyContext(mainCurrency: "PEN", accountCurrencies: ["PEN"]))
        #expect(prompt.contains("- assigned:"))
        #expect(prompt.contains("People on this bill"))
        #expect(prompt.contains("\"assigned\": null"))
    }

    // MARK: - El permiso

    @Test("Los nombres viajan en la nube o con el texto nuevo aceptado")
    func cuandoViajan() {
        #expect(ReceiptNamesConsent.travels(isCloud: true, acceptedVersion: 0))
        #expect(!ReceiptNamesConsent.travels(isCloud: false, acceptedVersion: AIConsentRevision.processing))
        #expect(ReceiptNamesConsent.travels(isCloud: false, acceptedVersion: AIConsentRevision.receiptNames))
    }

    @Test("Se vuelve a pedir una sola vez, a quien aceptó el texto anterior con sus datos en iCloud")
    func otraVez() {
        let antes = AIConsentRevision.processing
        let ahora = AIConsentRevision.receiptNames
        func pide(_ consent: Bool, _ version: Int, _ asked: Int, _ cloud: Bool) -> Bool {
            ReceiptNamesConsent.asksAgain(hasProcessingConsent: consent, acceptedVersion: version, askedVersion: asked, isCloud: cloud)
        }
        #expect(pide(true, antes, 0, false))
        #expect(pide(true, antes, antes, false), "haber contestado al de las cuentas no cuenta para este")
        #expect(!pide(true, antes, ahora, false), "ya dijo que no")
        #expect(!pide(true, ahora, 0, false))
        #expect(!pide(true, antes, 0, true), "en la nube no hace falta")
        #expect(!pide(false, 0, 0, false), "sin permiso sale el de siempre, con el texto nuevo")
    }

    @Test("La voz, la foto y la Bandeja con IA siguen valiendo con el texto anterior")
    func loDemasNoSeApaga() throws {
        let suite = "NombresPorIATests.\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: AppPreferences.Keys.aiDataConsentAccepted)
        defaults.set(1, forKey: AppPreferences.Keys.aiDataConsentVersion)
        #expect(AIConsentRevision.processing == 1)
        #expect(AIConsentRevision.hasCurrentProcessingConsent(defaults))
    }

    @Test("El permiso dice en los 16 idiomas que viajan los nombres de las personas de la boleta")
    func permisoLoDice() throws {
        let frases = [
            "es": "nombres de las personas", "es-419": "nombres de las personas", "es-AR": "nombres de las personas",
            "es-ES": "nombres de las personas", "en": "names of the people", "en-GB": "names of the people",
            "de": "Namen der Personen", "fr": "noms des personnes", "it": "nomi delle persone", "ja": "人の名前",
            "nl": "namen mee van de mensen", "pl": "imiona osób", "pt-BR": "nomes das pessoas", "pt": "nomes das pessoas",
            "pt-PT": "nomes das pessoas", "zh-Hans": "人的名字",
        ]
        #expect(frases.count == 16)
        for (lang, frase) in frases {
            let path = try #require(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil,
                                                     forLocalization: lang), "falta \(lang)")
            let strings = try #require(NSDictionary(contentsOfFile: path) as? [String: String])
            #expect(try #require(strings["aiConsent.processingMessage"]).contains(frase), "\(lang): no lo dice")
        }
    }
}
