//
//  DividirBoletaHojaLineaTests.swift
//  YalaTests
//
//  La hoja de la línea de «Dividir una boleta» (selector B y reparto B de Jürgen, 21-dic-2026, tras la cena de 13): el
//  reparto flexible por línea (porciones, % y monto) al céntimo, lo que pasa al quitar a alguien a mitad, que una línea
//  sin reparto flexible dé lo mismo que antes (también en «Dividir con IA» de Grupos), que el detalle de la imagen siga
//  sumando la parte de cada persona, la franja de «Falta asignar» y la cápsula con 0, 1, 12 y 13 personas.
//

import Foundation
import Testing

@testable import Yala

@Suite("Dividir una boleta · hoja de la línea")
@MainActor
struct DividirBoletaHojaLineaTests {

    // MARK: - Fixture

    /// La cena de 13 de Jürgen (20-dic-2026), con nombres de la mesa.
    private static let names = ["Caro", "Raqs", "Gaby", "Diego", "Lucho", "Ana", "Beto", "Coco", "Dani", "Eli", "Fede",
                                "Guille"]

    private func people13() -> [DividirBoletaPerson] {
        [DividirBoletaPerson(id: "me", name: "Jür", isMe: true)] + Self.names.map { DividirBoletaPerson(id: $0, name: $0) }
    }

    private func ids(_ people: [DividirBoletaPerson]) -> [String] { people.map(\.id) }

    private func item(_ name: String, _ amount: Double, _ who: Set<String> = [], split: ReceiptLineSplit? = nil)
        -> ReceiptSplitLine {
        ReceiptSplitLine(description: name, amount: amount, kind: .item, assignees: who, split: split)
    }

    private func shares(_ lines: [ReceiptSplitLine], _ people: [DividirBoletaPerson]) -> [String: Int] {
        DividirBoletaLogic.shareCents(lines, people: people, mode: .byLines)
    }

    // MARK: - Cálculo

    @Test("60-30-10 sobre S/ 220: 132, 66 y 22, y suma el total")
    func percent_60_30_10() {
        let people = people13()
        let split = ReceiptLineSplit(mode: .percent, values: ["Caro": 6_000, "Raqs": 3_000, "Gaby": 1_000])
        let lines = [item("Chicha milagrosa", 220, ["Caro", "Raqs", "Gaby"], split: split)]
        let result = shares(lines, people)
        #expect(result["Caro"] == 13_200)
        #expect(result["Raqs"] == 6_600)
        #expect(result["Gaby"] == 2_200)
        #expect(result.values.reduce(0, +) == 22_000)
        #expect(result["Lucho"] == nil, "Quien no está marcado no recibe nada de la línea.")
    }

    @Test("porciones ×2 y ×1: Raqs paga dos de cinco")
    func portions() {
        let people = people13()
        let split = ReceiptLineSplit(mode: .portions, values: ["Caro": 1, "Raqs": 2, "Gaby": 1, "Diego": 1])
        let lines = [item("Chicha milagrosa", 220, ["Caro", "Raqs", "Gaby", "Diego"], split: split)]
        let result = shares(lines, people)
        #expect(result["Raqs"] == 8_800)
        #expect(result["Caro"] == 4_400)
        #expect(result.values.reduce(0, +) == 22_000)
    }

    @Test("los céntimos que sobran van de a uno: 10.00 en tres tercios da 3.34, 3.33, 3.33")
    func leftoverCents() {
        let people = people13()
        let split = ReceiptLineSplit(mode: .percent, values: ["Caro": 3_333, "Raqs": 3_333, "Gaby": 3_334])
        let lines = [item("Postre", 10, ["Caro", "Raqs", "Gaby"], split: split)]
        let result = shares(lines, people)
        #expect(result.values.reduce(0, +) == 1_000)
        #expect(result["Gaby"] == 334)
        #expect(Set([result["Caro"], result["Raqs"]]) == [333])
        // Porciones iguales reparten igual que «Iguales», con el céntimo que rota a lo largo de la boleta.
        let equalWeights = ReceiptLineSplit(mode: .portions, values: ["Caro": 1, "Raqs": 1, "Gaby": 1])
        let flexible = (0..<4).map { item("Línea \($0)", 10, ["Caro", "Raqs", "Gaby"], split: equalWeights) }
        let plain = (0..<4).map { item("Línea \($0)", 10, ["Caro", "Raqs", "Gaby"]) }
        #expect(shares(flexible, people) == shares(plain, people))
    }

    @Test("0 %: quien queda en cero no paga nada de la línea, y la suma cuadra")
    func zeroPercent() {
        let people = people13()
        let split = ReceiptLineSplit(mode: .percent, values: ["Caro": 10_000, "Raqs": 0])
        let lines = [item("Pisco", 50, ["Caro", "Raqs"], split: split)]
        let result = shares(lines, people)
        #expect(result["Caro"] == 5_000)
        #expect(result["Raqs"] == nil)
        #expect(DividirBoletaLogic.breakdown(lines, people: people, mode: .byLines)["Raqs"] == nil,
                "El detalle no le pone una línea de S/ 0.00.")
    }

    @Test("monto: cada uno lo que puso, al céntimo")
    func amounts() {
        let people = people13()
        let split = ReceiptLineSplit(mode: .amount, values: ["Caro": 5_000, "Raqs": 17_000])
        let result = shares([item("Chicha", 220, ["Caro", "Raqs"], split: split)], people)
        #expect(result["Caro"] == 5_000)
        #expect(result["Raqs"] == 17_000)
    }

    @Test("quitar a alguien a mitad: su parte se reparte entre los demás y el total sigue cuadrando")
    func removingAPersonMidway() {
        let model = DividirBoletaModel(meName: "Jür", currencyCode: "PEN")
        model.addPerson(named: "Ana")
        model.addPerson(named: "Beto")
        model.addPerson(named: "Lucho")
        let ana = model.people[1].id, beto = model.people[2].id, lucho = model.people[3].id
        model.lines = [
            item("Pollo", 220, [ana, beto, lucho],
                 split: ReceiptLineSplit(mode: .percent, values: [ana: 6_000, beto: 3_000, lucho: 1_000])),
            item("Chicha", 90, [beto, lucho],
                 split: ReceiptLineSplit(mode: .amount, values: [beto: 6_000, lucho: 3_000])),
            item("Postre", 30, [lucho], split: ReceiptLineSplit(mode: .portions, values: [lucho: 2])),
        ]
        model.removePerson(lucho)
        let total = model.calculation.shares.values.reduce(0, +)
        #expect(total == 34_000, "Quitar a Lucho no puede descuadrar la boleta.")
        // El % de Lucho pasa a Ana y Beto en proporción: 66.67 % y 33.33 % de 220.
        let pollo = model.lines[0]
        #expect(pollo.split?.values == [ana: 6_667, beto: 3_333])
        // El monto de Lucho también: Beto paga la chicha entera.
        #expect(model.lines[1].split?.values == [beto: 9_000])
        // El postre se queda sin nadie: vuelve a «entre todos», sin reparto flexible.
        #expect(model.lines[2].assignees.isEmpty)
        #expect(model.lines[2].split == nil)
        let cents = model.calculation.shares
        #expect(cents[ana] == 14_667 + 1_000)
        #expect(cents[beto] == 7_333 + 9_000 + 1_000)
    }

    @Test("sin reparto flexible, el cálculo es el de antes (Dividir una boleta)")
    func withoutSplit_sameAsBefore() {
        // La boleta de la maqueta 1A que fija `DividirBoletaRepartoTests`: los mismos montos que antes del cambio.
        let people = [DividirBoletaPerson(id: "me", name: "Yo", isMe: true), DividirBoletaPerson(id: "c", name: "Carla"),
                      DividirBoletaPerson(id: "m", name: "Martín"), DividirBoletaPerson(id: "r", name: "Rocío")]
        let lines = [
            item("Ceviche clásico", 42, ["me"]), item("Lomo saltado", 48, ["m"]), item("Ají de gallina", 36, ["c"]),
            item("Arroz con mariscos", 45, ["r"]), item("Chicha morada 1 L", 24),
            item("Gaseosa 500 ml ×2", 14, ["c", "m"]), item("Leche de tigre para compartir", 28, ["r", "me"]),
        ]
        #expect(shares(lines, people) == ["me": 6_200, "c": 4_900, "m": 6_100, "r": 6_500])
        // 10.00 entre tres, cuatro veces: el céntimo rota y nadie paga más de uno de más.
        let thirds = (0..<4).map { item("Línea \($0)", 10, []) }
        let three = Array(people.prefix(3))
        #expect(shares(thirds, three) == ["me": 1_334, "c": 1_333, "m": 1_333])
    }

    @Test("sin reparto flexible, «Dividir con IA» de Grupos da lo mismo que antes")
    func groups_sameAsBefore() {
        // Grupos: lo no asignado va a los que comen (`ReceiptEveryone.diners`), no a todo el grupo.
        let members = ["a", "b", "c", "d"]
        let lines = [
            ReceiptSplitLine(description: "Lomo", amount: 40, kind: .item, assignees: ["a"]),
            ReceiptSplitLine(description: "Agua", amount: 10, kind: .item),
            ReceiptSplitLine(description: "Postre", amount: 10, kind: .item, assignees: ["a", "b", "c"]),
            ReceiptSplitLine(description: "Propina", amount: 6, kind: .tip, extraShare: .proportional),
        ]
        let parts = ReceiptSplitLogic.shares(lines, memberIDs: members)
        #expect(parts.map(\.memberID) == ["a", "b", "c"])
        #expect(parts.map { Int(($0.amount * 100).rounded()) } == [5_134, 734, 732])
        #expect(parts.reduce(0) { $0 + Int(($1.amount * 100).rounded()) } == 6_600)
        // Y nadie en Grupos arma un reparto flexible: la línea nace sin él.
        #expect(lines.allSatisfy { $0.split == nil })
    }

    @Test("el detalle de la imagen suma exactamente la parte de cada persona, con líneas flexibles")
    func breakdownMatchesShares() {
        let people = people13()
        let everyone = Set(ids(people))
        let lines = [
            item("Opción ilimitada de pollo", 1_188, everyone.subtracting(["Lucho"])),
            item("Chicha milagrosa", 220, ["Caro", "Raqs", "Gaby"],
                 split: ReceiptLineSplit(mode: .percent, values: ["Caro": 6_000, "Raqs": 3_000, "Gaby": 1_000])),
            item("Refill", 33.33, ["Raqs", "Diego", "Ana"],
                 split: ReceiptLineSplit(mode: .portions, values: ["Raqs": 2, "Diego": 1, "Ana": 1])),
            item("Pisco", 75.5, ["Beto", "Coco"], split: ReceiptLineSplit(mode: .amount, values: ["Beto": 5_050, "Coco": 2_500])),
            item("Agua", 19.9),
            ReceiptSplitLine(description: "Propina", amount: 158.6, kind: .tip, extraShare: .equal),
        ]
        let result = shares(lines, people)
        let breakdown = DividirBoletaLogic.breakdown(lines, people: people, mode: .byLines)
        for person in people {
            let detailed = (breakdown[person.id] ?? []).reduce(0) { $0 + $1.cents }
            #expect(detailed == (result[person.id] ?? 0), "El detalle de \(person.name) no suma su parte.")
        }
        #expect(result.values.reduce(0, +) == ReceiptSplitLogic.totalCents(lines))
    }

    @Test("«Por igual» ignora el reparto flexible: todo entre todos")
    func equalModeIgnoresSplit() {
        let people = people13()
        let split = ReceiptLineSplit(mode: .percent, values: ["Caro": 10_000])
        let lines = [item("Chicha", 130, ["Caro"], split: split)]
        let result = DividirBoletaLogic.shareCents(lines, people: people, mode: .equal)
        #expect(result.values.allSatisfy { $0 == 1_000 })
    }

    // MARK: - La hoja

    private func draft(_ mode: DividirBoletaLineMode, marked: Set<String>) -> DividirBoletaLineDraft {
        var draft = DividirBoletaLineDraft.empty
        draft.mode = mode
        draft.marked = marked
        return draft
    }

    @Test("%: la franja dice cuánto falta, cuánto sobra y cuándo cuadra; Listo solo al cuadrar")
    func percentBalance() {
        var d = draft(.percent, marked: ["Caro", "Raqs", "Gaby"])
        d.percentTexts = ["Caro": "60", "Raqs": "30"]
        #expect(DividirBoletaLogic.balance(d, lineCents: 22_000) == .missing(1_000))
        #expect(!DividirBoletaLogic.canConfirm(d, lineCents: 22_000))
        #expect(DividirBoletaLogic.cents(ofPercentUnits: 1_000, lineCents: 22_000) == 2_200)
        d.percentTexts["Gaby"] = "15,5"
        #expect(DividirBoletaLogic.balance(d, lineCents: 22_000) == .over(550))
        d.percentTexts["Gaby"] = "10"
        #expect(DividirBoletaLogic.balance(d, lineCents: 22_000) == .fits)
        #expect(DividirBoletaLogic.canConfirm(d, lineCents: 22_000))
    }

    @Test("monto que no cuadra: Falta asignar S/ 22.00 y Listo apagado")
    func amountThatDoesNotFit() {
        var d = draft(.amount, marked: ["Caro", "Raqs"])
        d.amountTexts = ["Caro": "100", "Raqs": "98.00"]
        #expect(DividirBoletaLogic.balance(d, lineCents: 22_000) == .missing(2_200))
        #expect(!DividirBoletaLogic.canConfirm(d, lineCents: 22_000))
        d.amountTexts["Raqs"] = "120.5"
        #expect(DividirBoletaLogic.balance(d, lineCents: 22_000) == .over(50))
        // Lo que se escribió de alguien que ya no está marcado no cuenta.
        d.amountTexts["Raqs"] = "120"
        d.amountTexts["Gaby"] = "999"
        #expect(DividirBoletaLogic.balance(d, lineCents: 22_000) == .fits)
    }

    @Test("«Repartir lo que falta entre los vacíos» completa a los que quedaron sin poner")
    func fillEmpty() {
        let order = ["Caro", "Raqs", "Gaby", "Diego"]
        var d = draft(.percent, marked: Set(order))
        d.percentTexts = ["Caro": "50"]
        #expect(DividirBoletaLogic.canFillEmpty(d, lineCents: 22_000, order: order))
        let filled = DividirBoletaLogic.fillingEmpty(d, lineCents: 22_000, order: order)
        #expect(filled.percentTexts == ["Caro": "50", "Raqs": "16.67", "Gaby": "16.67", "Diego": "16.66"])
        #expect(DividirBoletaLogic.balance(filled, lineCents: 22_000) == .fits)
        #expect(!DividirBoletaLogic.canFillEmpty(filled, lineCents: 22_000, order: order))

        var amounts = draft(.amount, marked: ["Caro", "Raqs", "Gaby"])
        amounts.amountTexts = ["Caro": "100", "Raqs": "0"]
        let filledAmounts = DividirBoletaLogic.fillingEmpty(amounts, lineCents: 22_000, order: order)
        #expect(filledAmounts.amountTexts == ["Caro": "100", "Raqs": "60.00", "Gaby": "60.00"])
    }

    @Test("Listo guarda la línea: marcados, reparto y nada más; Iguales y «entre todos» no guardan reparto")
    func applyingTheDraft() {
        let people = people13()
        let line = item("Chicha", 220, ["Caro"])
        var d = DividirBoletaLogic.lineDraft(for: line, people: people)
        #expect(d.marked == ["Caro"])
        #expect(d.mode == .equal)
        d.marked = ["Caro", "Raqs", "Gaby"]
        d.mode = .percent
        d.percentTexts = ["Caro": "60", "Raqs": "30", "Gaby": "10", "Lucho": "50"]
        let saved = DividirBoletaLogic.applying(d, to: [line], order: ids(people))[0]
        #expect(saved.assignees == ["Caro", "Raqs", "Gaby"])
        #expect(saved.split == ReceiptLineSplit(mode: .percent, values: ["Caro": 6_000, "Raqs": 3_000, "Gaby": 1_000]))
        // Volver a abrirla enseña lo guardado.
        let reopened = DividirBoletaLogic.lineDraft(for: saved, people: people)
        #expect(reopened.mode == .percent)
        #expect(reopened.percentTexts == ["Caro": "60", "Raqs": "30", "Gaby": "10"])

        d.mode = .equal
        #expect(DividirBoletaLogic.applying(d, to: [line], order: ids(people))[0].split == nil)
        d.marked = []
        d.mode = .percent
        let everyone = DividirBoletaLogic.applying(d, to: [line], order: ids(people))[0]
        #expect(everyone.assignees.isEmpty && everyone.split == nil, "Sin nadie marcado, la línea va entre todos.")
        #expect(DividirBoletaLogic.canConfirm(d, lineCents: 22_000))
    }

    @Test("lo que le toca a cada uno mientras marcas es lo que le tocará al confirmar")
    func previewMatchesTheResult() {
        let people = people13()
        let line = item("Opción ilimitada de pollo", 1_188, [])
        let other = item("Agua", 10, [])
        var d = DividirBoletaLogic.lineDraft(for: line, people: people)
        d.marked = Set(ids(people)).subtracting(["Lucho"])
        let preview = DividirBoletaLogic.linePreview(d, lines: [other, line], people: people)
        let applied = DividirBoletaLogic.applying(d, to: [other, line], order: ids(people))
        let detail = DividirBoletaLogic.breakdown(applied, people: people, mode: .byLines)
        for person in people {
            let part = detail[person.id]?.first { $0.lineID == line.id }?.cents
            #expect(preview[person.id] == part)
        }
        #expect(preview["Lucho"] == nil)
        #expect(preview.values.reduce(0, +) == 118_800)
    }

    // MARK: - Cápsula

    @Test("cápsula con 0, 1, 12 y 13 personas")
    func chip() {
        let people = people13()
        let all = Set(ids(people))
        #expect(DividirBoletaLogic.chip(for: item("Pollo", 10, []), people: people) == .everyone)
        #expect(DividirBoletaLogic.chip(for: item("Pollo", 10, ["Caro"]), people: people)
                == .people(count: 1, of: 13, mode: .equal))
        #expect(DividirBoletaLogic.chip(for: item("Pollo", 10, all.subtracting(["Lucho"])), people: people)
                == .people(count: 12, of: 13, mode: .equal))
        #expect(DividirBoletaLogic.chip(for: item("Pollo", 10, all), people: people)
                == .people(count: 13, of: 13, mode: .equal))
        let pct = ReceiptLineSplit(mode: .percent, values: ["Caro": 10_000])
        #expect(DividirBoletaLogic.chip(for: item("Pollo", 10, ["Caro"], split: pct), people: people)
                == .people(count: 1, of: 13, mode: .percent))
        // Un id que ya no es de la boleta no cuenta.
        #expect(DividirBoletaLogic.chip(for: item("Pollo", 10, ["fantasma"]), people: people) == .everyone)
    }

    @Test("los textos nuevos están en los 16 idiomas y la cápsula dice «12 de 13 · Iguales»")
    func texts() throws {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/Resources")
        let languages = try FileManager.default.contentsOfDirectory(atPath: resources.path).filter { $0.hasSuffix(".lproj") }
        let keys = ["line.chipCount", "line.modeLabel", "line.modeEqual", "line.modePortions", "line.modePercent",
                    "line.modeAmount", "line.subtitle", "line.all", "line.none", "line.invert", "line.notPaying",
                    "line.missing", "line.over", "line.fits", "line.fillEmpty", "line.everyoneHint",
                    "line.portionsSummary", "line.noPortions", "line.morePortions", "line.lessPortions",
                    "line.percentOf", "line.amountOf", "line.chipHint"]
        var checked = 0
        for language in languages {
            let url = resources.appendingPathComponent("\(language)/DividirBoleta.strings")
            guard let table = NSDictionary(contentsOf: url) as? [String: String] else { continue }
            checked += 1
            for key in keys {
                #expect(table["dividirBoleta.\(key)"]?.isEmpty == false, "Falta dividirBoleta.\(key) en \(language)")
            }
        }
        #expect(checked == 16)
        let es = try #require(NSDictionary(contentsOf: resources.appendingPathComponent("es.lproj/DividirBoleta.strings"))
            as? [String: String])
        let format = try #require(es["dividirBoleta.line.chipCount"])
        #expect(String(format: format, 12, 13, "Iguales") == "12 de 13 · Iguales")
    }
}
