//
//  PropinaYPorcentajeTests.swift
//  YalaTests
//
//  La propina que viene de la IA (dicha en el texto o en la voz) entra en el total y en «A cada uno» y se edita y se
//  borra como una añadida a mano; una propina o servicio se añade en % del subtotal o en monto fijo (encargo del
//  29-nov-2026). Y el reparto de la revisión se calcula una vez por cambio, no una por fila.
//

import Foundation
import Testing
@testable import Yala

@MainActor
@Suite("Dividir una boleta · propinas de la IA, % o monto", .serialized)
struct PropinaYPorcentajeTests {

    /// La boleta de la maqueta (237,00 de consumo) con Yo, Carla, Martín y Rocío, y la propina del 10 % que lee la IA con
    /// los `people` que se le pasen.
    private func boleta(tipPeople: [String]) -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        for name in ["Carla", "Martín", "Rocío"] { model.addPerson(named: name) }
        model.apply(ReceiptSplitResponse(
            merchant: "Cevichería El Muelle",
            currency: "PEN",
            printedTotal: 260.70,
            lines: [
                .init(description: "Ceviche clásico", amount: 42, kind: "item", people: ["@me"]),
                .init(description: "Lomo saltado", amount: 48, kind: "item", people: ["Martín"]),
                .init(description: "Ají de gallina", amount: 36, kind: "item", people: ["Carla"]),
                .init(description: "Arroz con mariscos", amount: 45, kind: "item", people: ["Rocío"]),
                .init(description: "Chicha morada 1 L", amount: 24, kind: "item", people: []),
                .init(description: "Gaseosa 500 ml ×2", amount: 14, kind: "item", people: ["Carla", "Martín"]),
                .init(description: "Leche de tigre para compartir", amount: 28, kind: "item", people: ["Rocío", "@me"]),
                .init(description: "Propina 10 %", amount: 23.70, kind: "tip", people: tipPeople),
            ]
        ))
        return model
    }

    private func tip(_ model: DividirBoletaModel) throws -> ReceiptSplitLine {
        try #require(model.lines.first { $0.kind == .tip })
    }

    private func id(_ model: DividirBoletaModel, _ name: String) -> String {
        model.people.first { $0.name == name }?.id ?? ""
    }

    // MARK: - La propina dicha

    @Test("Propina dicha en el texto: entra en el total y en «A cada uno», y editarla recalcula")
    func propinaDichaSumaYSeEdita() throws {
        let model = boleta(tipPeople: ["@all"])
        let line = try tip(model)
        #expect(line.isIncluded)
        #expect(line.extraShare == .proportional)
        #expect(model.calculation.totalCents == 26070)
        #expect(model.calculation.shares.values.reduce(0, +) == 26070)
        #expect(model.calculation.canContinue)

        // Editarla como una añadida a mano: pasa a 15 % y el total y el reparto siguen al céntimo.
        var draft = DividirBoletaLogic.extraDraft(for: line)
        draft.isPercent = true
        draft.value = 15
        model.saveExtra(draft)
        let edited = try tip(model)
        #expect(edited.id == line.id)
        #expect(edited.amount == 35.55)
        #expect(edited.percent == 15)
        #expect(model.calculation.totalCents == 27255)
        #expect(model.calculation.shares.values.reduce(0, +) == 27255)

        // Y en monto fijo, con otro nombre.
        draft = DividirBoletaLogic.extraDraft(for: edited)
        draft.isPercent = false
        draft.value = 30
        draft.name = "Propina del mozo"
        model.saveExtra(draft)
        #expect(try tip(model).description == "Propina del mozo")
        #expect(model.calculation.totalCents == 26700)
        #expect(model.calculation.shares.values.reduce(0, +) == 26700)
    }

    @Test("La propina dicha se borra y el total vuelve a lo consumido")
    func propinaDichaSeBorra() throws {
        let model = boleta(tipPeople: ["@all"])
        model.delete([try tip(model).id])
        #expect(model.lines.allSatisfy { !$0.kind.isExtra })
        #expect(model.calculation.totalCents == 23700)
        #expect(model.calculation.shares.values.reduce(0, +) == 23700)
    }

    @Test("Propina dicha para unos nombres: la pagan solo ellos")
    func propinaDichaParaUnos() throws {
        let model = boleta(tipPeople: ["Carla"])
        let line = try tip(model)
        #expect(line.extraShare == .people)
        #expect(line.assignees == [id(model, "Carla")])
        // Carla: ají 36 + media gaseosa 7 + su cuarto de chicha 6 + la propina entera 23,70.
        #expect(model.calculation.shares[id(model, "Carla")] == 7270)
    }

    @Test("La propina impresa que nadie mencionó sigue sin incluir (regla del 5-nov), pero se puede editar")
    func propinaImpresaSinMencion() throws {
        let model = boleta(tipPeople: [])
        let line = try tip(model)
        #expect(!line.isIncluded)
        #expect(model.calculation.totalCents == 23700)
        var draft = DividirBoletaLogic.extraDraft(for: line)
        draft.share = .equal
        model.saveExtra(draft)
        #expect(model.calculation.totalCents == 26070)
    }

    @Test("Grupos no cambia: sin `includesSaidExtras`, el extra dicho sigue sin incluir")
    func gruposSigueIgual() {
        let response = ReceiptSplitResponse(merchant: nil, currency: nil, printedTotal: nil, lines: [
            .init(description: "Pizza", amount: 40, kind: "item", people: []),
            .init(description: "Propina", amount: 4, kind: "tip", people: ["@all"]),
        ])
        let draft = ReceiptSplitDraftLogic.draft(from: response, members: [])
        #expect(draft.lines[1].extraShare == .excluded)
        #expect(draft.lines[1].assignees.isEmpty)
    }

    @Test("El prompt pide «@all» o los nombres en un extra que la frase menciona")
    func promptPideLosExtrasDichos() {
        let prompt = ReceiptSplitService.shared.systemPrompt(
            currency: VisionCurrencyContext(mainCurrency: "PEN", accountCurrencies: ["PEN"]))
        #expect(prompt.contains("people is [\"@all\"] when the sentence asks to add or share that charge"))
        #expect(prompt.contains("not only food"))
        #expect(!prompt.contains("always have people empty"))
    }

    // MARK: - % o monto

    @Test("10 % del subtotal y S/ 5 fijos: los dos se reparten y el % sigue al consumo")
    func porcentajeYMonto() throws {
        let model = boleta(tipPeople: [])
        model.delete([try tip(model).id])
        model.saveExtra(DividirBoletaLogic.newExtraDraft(name: "Propina 10 %"))
        model.saveExtra(DividirBoletaExtraDraft(
            lineID: nil, kind: .service, name: "Servicio", isPercent: false, value: 5, share: .equal))
        #expect(model.lines.filter(\.kind.isExtra).map(\.amount) == [23.70, 5])
        #expect(model.calculation.totalCents == 26570)
        #expect(model.calculation.shares.values.reduce(0, +) == 26570)
        // El servicio a partes iguales: 1,25 a cada uno de los cuatro.
        let sinServicio = DividirBoletaLogic.shareCents(
            model.lines.filter { $0.kind != .service }, people: model.people, mode: model.mode)
        for person in model.people {
            #expect((model.calculation.shares[person.id] ?? 0) - (sinServicio[person.id] ?? 0) == 125)
        }

        // Se borra la chicha (24): la propina pasa al 10 % de 213, y el servicio fijo no cambia.
        let chicha = try #require(model.lines.first { $0.description.hasPrefix("Chicha") })
        model.delete([chicha.id])
        #expect(model.lines.filter(\.kind.isExtra).map(\.amount) == [21.30, 5])
        #expect(model.calculation.totalCents == 23930)
    }

    @Test("Lo escrito en la hoja: % hasta 100, coma decimal, y el cambio de unidad conserva lo que vale")
    func valoresDeLaHoja() {
        #expect(DividirBoletaLogic.parseValue("12,5", isPercent: true) == 12.5)
        #expect(DividirBoletaLogic.parseValue("150", isPercent: true) == nil)
        #expect(DividirBoletaLogic.parseValue("150", isPercent: false) == 150)
        #expect(DividirBoletaLogic.parseValue("0", isPercent: false) == nil)
        #expect(DividirBoletaLogic.parseValue("abc", isPercent: false) == nil)
        #expect(DividirBoletaLogic.converted(10, toPercent: false, consumptionCents: 23700) == 23.70)
        #expect(DividirBoletaLogic.converted(23.70, toPercent: true, consumptionCents: 23700) == 10)
        #expect(DividirBoletaLogic.valueText(10, isPercent: true) == "10")
        #expect(DividirBoletaLogic.valueText(12.5, isPercent: true) == "12.5")
        #expect(DividirBoletaLogic.valueText(23.7, isPercent: false) == "23.70")
    }

    // MARK: - Scroll

    @Test("La revisión calcula el reparto una vez por cambio, no una por lectura")
    func repartoEnCache() throws {
        let model = boleta(tipPeople: ["@all"])
        _ = DividirBoletaRenderProbe.snapshotAndReset()
        for _ in 0..<10 {
            _ = model.calculation
            _ = model.summary
            _ = model.shareCents
            _ = model.canContinueFromReview
        }
        #expect(DividirBoletaRenderProbe.snapshotAndReset().hasSuffix("shares=1"))
        model.setEveryone(for: model.lines[0].id)
        _ = model.calculation
        _ = model.calculation
        #expect(DividirBoletaRenderProbe.snapshotAndReset().hasSuffix("shares=1"))
    }
}
