//
//  DescuentoATodaLaCuentaTests.swift
//  YalaTests
//
//  Un descuento a toda la cuenta de «Dividir una boleta» (YAL-908, Jürgen, 30-dic-2026): en % o en monto, repartido según lo
//  que consumió cada uno, sin nadie en negativo y con los céntimos cuadrados.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Dividir una boleta · descuento a toda la cuenta")
struct DescuentoATodaLaCuentaTests {

    /// Yo 50,00 · Ana 30,00 · Luis 20,00.
    private func boleta(_ amounts: [Double] = [50, 30, 20], printedTotal: Double? = nil,
                        extra: [ReceiptSplitResponse.Line] = []) -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        model.addPerson(named: "Ana")
        model.addPerson(named: "Luis")
        let people = ["@me", "Ana", "Luis"]
        model.apply(ReceiptSplitResponse(
            merchant: nil, currency: "PEN", printedTotal: printedTotal,
            lines: zip(people, amounts).map { .init(description: "Plato", amount: $1, kind: "item", people: [$0]) } + extra))
        return model
    }

    private func descuento(_ value: Double, percent: Bool) -> DividirBoletaExtraDraft {
        var draft = DividirBoletaLogic.newExtraDraft(kind: .discount, name: "Descuento")
        draft.isPercent = percent
        draft.value = value
        return draft
    }

    private func partes(_ model: DividirBoletaModel) -> [Int] {
        model.people.map { model.calculation.shares[$0.id] ?? 0 }
    }

    @Test("Nace como descuento del 10 %, según lo que consumió cada uno")
    func nace() {
        let draft = DividirBoletaLogic.newExtraDraft(kind: .discount, name: "Descuento 10 %")
        #expect(draft.kind == .discount)
        #expect(draft.isPercent && draft.value == 10)
        #expect(draft.share == .proportional)
        #expect(DividirBoletaLogic.newExtraDraft(name: "Propina").kind == .tip)
        #expect(DividirBoletaExtraEditorTarget.newDiscount.newKind == .discount)
        #expect(DividirBoletaExtraEditorTarget.new.newKind == .tip)
    }

    @Test("En %: 20 % de 100,00 quita 10, 6 y 4")
    func enPorcentaje() {
        let model = boleta()
        model.saveExtra(descuento(20, percent: true))
        #expect(model.calculation.totalCents == 8000)
        #expect(partes(model) == [4000, 2400, 1600])
        #expect(model.calculation.canContinue)
    }

    @Test("En monto: S/ 15 fijos, en proporción")
    func enMonto() {
        let model = boleta()
        model.saveExtra(descuento(15, percent: false))
        #expect(model.calculation.totalCents == 8500)
        #expect(partes(model) == [4250, 2550, 1700])
    }

    @Test("Los céntimos cuadran aunque el descuento no se divida exacto", arguments: [0.01, 0.10, 1, 3.33, 10, 33.33, 99.99])
    func centimos(valor: Double) {
        for amounts in [[33.33, 33.33, 33.34], [10.01, 0.02, 90], [7.77, 13.13, 41.09]] {
            let model = boleta(amounts)
            let consumo = ReceiptSplitLogic.consumptionCents(model.lines)
            guard ReceiptSplitLogic.cents(valor) < consumo else { continue }
            model.saveExtra(descuento(valor, percent: false))
            #expect(model.calculation.totalCents == consumo - ReceiptSplitLogic.cents(valor))
            #expect(partes(model).reduce(0, +) == model.calculation.totalCents)
            #expect(partes(model).allSatisfy { $0 >= 0 })
        }
    }

    @Test("Un descuento mayor que lo consumido no reparte nada: se bloquea, sin nadie en negativo")
    func mayorQueElConsumo() {
        let model = boleta()
        model.saveExtra(descuento(120, percent: false))
        #expect(model.calculation.shares.isEmpty)
        #expect(!model.calculation.canContinue)
        #expect(DividirBoletaLogic.parseValue("120", isPercent: true) == nil, "más del 100 % no se puede guardar")
    }

    @Test("Borrar un plato rehace el descuento en %, y borrar el descuento devuelve el total")
    func sigueALoConsumido() throws {
        let model = boleta()
        model.saveExtra(descuento(10, percent: true))
        model.delete([try #require(model.lines.first { $0.amount == 50 }).id])
        #expect(try #require(model.lines.first { $0.kind == .discount }).amount == 5)
        #expect(model.calculation.totalCents == 4500)
        model.delete([try #require(model.lines.first { $0.kind == .discount }).id])
        #expect(model.calculation.totalCents == 5000)
    }

    @Test("Convive con la propina: los dos sobre lo consumido")
    func conPropina() {
        let model = boleta()
        model.saveExtra(descuento(20, percent: true))
        model.saveExtra(DividirBoletaLogic.newExtraDraft(name: "Propina"))
        #expect(model.calculation.totalCents == 9000)
        #expect(partes(model) == [4500, 2700, 1800])
    }

    @Test("Un descuento añadido a mano o dicho en la frase no avisa que el total impreso no cuadra")
    func noAvisa() {
        let aMano = boleta(printedTotal: 100)
        aMano.saveExtra(descuento(20, percent: true))
        #expect(aMano.readLinesTotal == 100)

        let dicho = boleta(printedTotal: 100, extra: [
            .init(description: "Descuento 20 %", amount: 20, kind: "discount", people: ["@all"], assigned: ["@all"]),
        ])
        #expect(dicho.calculation.totalCents == 8000)
        #expect(dicho.readLinesTotal == 100)

        // Uno impreso cuenta, y un plato mal leído sigue avisando.
        let impreso = boleta(printedTotal: 80, extra: [
            .init(description: "Promo", amount: 20, kind: "discount", people: []),
        ])
        #expect(impreso.readLinesTotal == 80)
        #expect(boleta([50, 30, 25], printedTotal: 100).readLinesTotal == 105)
    }

    @Test("El nombre automático y los textos, en los 16 idiomas")
    func textos() throws {
        #expect(DividirBoletaExtraSheet.defaultName(kind: .discount, percent: 20).contains("20"))
        #expect(DividirBoletaExtraSheet.defaultName(kind: .discount, percent: nil) == L10n.ReceiptSplit.kindLabel(.discount))
        let langs = ["es", "es-419", "es-AR", "es-ES", "en", "en-GB", "de", "fr", "it", "ja", "nl", "pl", "pt", "pt-BR", "pt-PT", "zh-Hans"]
        for lang in langs {
            let path = try #require(Bundle.main.path(forResource: "DividirBoleta", ofType: "strings", inDirectory: nil,
                                                     forLocalization: lang), "falta \(lang)")
            let strings = try #require(NSDictionary(contentsOfFile: path) as? [String: String])
            for key in ["discount.add", "discount.percentName", "discount.tooBig", "review.extrasSection"] {
                #expect(strings["dividirBoleta.\(key)"]?.isEmpty == false, "\(lang): falta \(key)")
            }
            #expect(strings["dividirBoleta.discount.percentName"]?.contains("%d %%") == true, "\(lang)")
        }
    }
}
