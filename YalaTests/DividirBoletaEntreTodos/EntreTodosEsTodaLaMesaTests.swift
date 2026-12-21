//
//  EntreTodosEsTodaLaMesaTests.swift
//  YalaTests
//
//  Barrido de la 2.3 en el iPhone 14 antes de la build 15 (1-dic-2026): en «Dividir una boleta», con Yo, Nero y Ana en
//  «¿Entre quiénes?», el ceviche a Nero y las otras cuatro líneas «Entre todos», «A cada uno» daba Nero S/ 175 y Yo y Ana
//  S/ 0. «Entre todos» se repartía entre los NOMBRADOS en alguna línea (la regla de Grupos, `ReceiptSplitLogic.diners`),
//  y con uno solo nombrado, «entre todos» era esa persona. Aquí «Entre todos» son las personas de «¿Entre quiénes?».
//
//  La boleta es la de Punto Azul del barrido (S/ 175: el ceviche de 59 y el arroz de 56 se ven en las capturas); las
//  otras tres líneas suman 60 y aquí son 24, 21 y 15, divisibles entre tres para que el único céntimo que sobra sea el del
//  arroz. Lo esperado: Yo 38.67, Nero 97.67 y Ana 38.66 (116 entre tres son 38,666…; el céntimo que sobra va a quien
//  menos céntimos de más lleva —desde el lote L08 de 2.3.1—, y la suma es exactamente 175).
//
//  Grupos «Desde un recibo» va por otra regla: allí los miembros son todo el grupo y no hay «¿Entre quiénes?». Una línea
//  sin asignar y sin decir «entre todos» sigue con los que comen; dicho o elegido, es todo el grupo (opción C de Jürgen,
//  1-dic-2026, `LoteBugsBarridoBuild15/EntreTodosEsTodoElGrupoTests`). Lo fija el último caso.
//

import Foundation
import Testing

@testable import Yala

@Suite("Dividir una boleta · «Entre todos» es toda la mesa")
@MainActor
struct EntreTodosEsTodaLaMesaTests {

    // MARK: - Fixture

    /// La boleta del barrido: el ceviche a quien diga `ceviche` y el resto como diga `resto` (`[]` o `["@all"]`).
    private static func puntoAzul(
        ceviche: [String] = ["Nero"],
        resto: [String] = [],
        arroz: [String]? = nil,
        propina: (people: [String], split: String)? = nil
    ) -> ReceiptSplitResponse {
        var lines: [ReceiptSplitResponse.Line] = [
            .init(description: "1 Ceviche Pescado Pulpo", amount: 59, kind: "item", people: ceviche),
            .init(description: "1 Arroz Punto Azul", amount: 56, kind: "item", people: arroz ?? resto),
            .init(description: "1 Chicha morada", amount: 24, kind: "item", people: resto),
            .init(description: "1 Pisco sour", amount: 21, kind: "item", people: resto),
            .init(description: "1 Agua", amount: 15, kind: "item", people: resto),
        ]
        if let propina {
            lines.append(.init(description: "Propina 10%", amount: 17.50, kind: "tip", people: propina.people,
                               chargeSplit: propina.split))
        }
        return ReceiptSplitResponse(merchant: "Punto Azul", currency: "PEN", printedTotal: 175, lines: lines)
    }

    private func boleta(_ response: ReceiptSplitResponse) -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        model.addPerson(named: "Nero")
        model.addPerson(named: "Ana")
        model.apply(response)
        return model
    }

    private func id(_ model: DividirBoletaModel, _ name: String) -> String {
        model.people.first { $0.name == name }?.id ?? ""
    }

    /// Lo que le toca a cada uno en la revisión («A cada uno»), por nombre.
    private func aCadaUno(_ model: DividirBoletaModel) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: model.people.map { ($0.name, model.shareCents[$0.id] ?? 0) })
    }

    // MARK: - El caso del barrido

    @Test("El ceviche a Nero y el resto «Entre todos»: Yo 38.67, Nero 97.67, Ana 38.66 en la revisión")
    func casoDelBarrido_revision() {
        let model = boleta(Self.puntoAzul())
        #expect(model.lines.filter { $0.kind == .item && $0.assignees.isEmpty }.count == 4,
                "Control: las cuatro líneas llegan «Entre todos».")
        #expect(aCadaUno(model) == ["Yo": 3867, "Nero": 9767, "Ana": 3866])
        #expect(model.calculation.totalCents == 17500)
    }

    @Test("Dicho «el resto entre todos» (@all) da lo mismo")
    func casoDelBarrido_restoDicho() {
        let model = boleta(Self.puntoAzul(resto: ["@all"]))
        #expect(aCadaUno(model) == ["Yo": 3867, "Nero": 9767, "Ana": 3866])
    }

    @Test("El resultado: pagué yo y me deben Nero 97.67 y Ana 38.66")
    func casoDelBarrido_resultado() throws {
        let model = boleta(Self.puntoAzul())
        let summary = try #require(model.summary)
        #expect(summary.payerIsMe)
        #expect(summary.myShareCents == 3867)
        #expect(summary.owedToPayerCents == 9767 + 3866)
        #expect(summary.debts == [
            .init(personID: id(model, "Nero"), cents: 9767),
            .init(personID: id(model, "Ana"), cents: 3866),
        ])
    }

    @Test("La imagen «Con detalle»: Ana lleva su tercio de cada línea y las líneas dicen «Entre 3»")
    func casoDelBarrido_imagen() throws {
        let model = boleta(Self.puntoAzul())
        let content = try #require(DividirBoletaImageBuilder.make(
            kind: .detailed, merchant: "Punto Azul", dateText: "1 dic.", lines: model.lines, people: model.people,
            mode: model.mode, payerID: model.payerID, texts: Self.texts,
            money: { String(format: "S/ %.2f", Double($0) / 100) }))
        let ana = try #require(content.rows.first { $0.name == "Ana" })
        #expect(ana.amount == "S/ 38.66")
        let anaCard = try #require(content.cards.first { $0.name == "Ana" })
        #expect(anaCard.amount == "S/ 38.66")
        #expect(anaCard.items.count == 4, "Ana come de las cuatro líneas «Entre todos». \(anaCard.items)")
        #expect(content.rows.first { $0.name == "Nero" }?.amount == "S/ 97.67")
        // La parte de quien pagó va en su tarjeta, la primera.
        let payer = try #require(content.cards.first)
        #expect(payer.isPayer && payer.name == "Jürgen" && payer.amount == "S/ 38.67")
        // Las cuatro líneas «Entre todos» son de toda la mesa: entre las tres personas.
        #expect(content.detailLines.filter { $0.note.hasPrefix("Entre 3") }.count == 4)
        #expect(content.detailLines.first { $0.name == "Ceviche Pescado Pulpo" }?.note == "Nero")
    }

    @Test("El desglose suma, por persona, exactamente su parte")
    func casoDelBarrido_desgloseCuadra() {
        let model = boleta(Self.puntoAzul())
        let breakdown = DividirBoletaLogic.breakdown(model.lines, people: model.people, mode: model.mode)
        #expect(breakdown[id(model, "Ana")]?.count == 4, "Control: Ana tiene su parte de las cuatro líneas.")
        for person in model.people {
            #expect((breakdown[person.id] ?? []).reduce(0) { $0 + $1.cents } == model.shareCents[person.id] ?? 0,
                    "\(person.name)")
        }
    }

    // MARK: - «Entre todos» elegido a mano

    @Test("Elegir «Entre todos» a mano en cada línea da el mismo reparto que el barrido")
    func entreTodosAMano() {
        // Todo a Nero (la IA lo leyó así) y después, línea por línea, «Entre todos» menos el ceviche.
        let model = boleta(Self.puntoAzul(resto: ["Nero"]))
        #expect(aCadaUno(model) == ["Yo": 0, "Nero": 17500, "Ana": 0], "Control: sin tocar nada, todo es de Nero.")
        for line in model.lines where line.kind == .item && !line.description.contains("Ceviche") {
            model.setEveryone(for: line.id)
        }
        #expect(aCadaUno(model) == ["Yo": 3867, "Nero": 9767, "Ana": 3866])
    }

    // MARK: - Más casos

    @Test("Dos personas nombradas: lo «Entre todos» sigue siendo de las tres")
    func dosNombradas() {
        // Ceviche a Nero, arroz a Yo, el resto (60) entre los tres: 20 cada uno.
        let model = boleta(Self.puntoAzul(arroz: ["@me"]))
        #expect(aCadaUno(model) == ["Yo": 5600 + 2000, "Nero": 5900 + 2000, "Ana": 2000])
    }

    @Test("Una sola nombrada y una línea añadida: la nueva, sin nadie, va entre los tres")
    func unaNombradaYUnaLineaNueva() {
        let model = boleta(Self.puntoAzul())
        model.lines.append(ReceiptSplitLine(description: "Postre", amount: 30, kind: .item))
        #expect(aCadaUno(model) == ["Yo": 3867 + 1000, "Nero": 9767 + 1000, "Ana": 3866 + 1000])
    }

    @Test("Nadie nombrado: todo entre los tres, como siempre")
    func nadieNombrado() {
        let model = boleta(Self.puntoAzul(ceviche: []))
        // Por línea: 59 → 1967/1967/1966; en 56 los dos céntimos van a quien menos lleva (Ana y luego Yo, lote L08 de
        // 2.3.1) → 1867/1866/1867; el resto exacto. Nadie paga más de 1 céntimo que otro.
        #expect(aCadaUno(model) == ["Yo": 1967 + 1867 + 2000, "Nero": 1967 + 1866 + 2000, "Ana": 1966 + 1867 + 2000])
    }

    // MARK: - Propina

    @Test("La propina «a partes iguales» se reparte entre las tres personas de la mesa")
    func propinaPartesIguales() {
        let model = boleta(Self.puntoAzul(resto: ["@all"], propina: (["@all"], "equal")))
        #expect(model.lines.first { $0.kind == .tip }?.extraShare == .equal, "Control: llega a partes iguales.")
        // 17,50 entre tres: el céntimo que sobra va a Ana, que es quien menos céntimos de más llevaba (lote L08, 2.3.1).
        #expect(aCadaUno(model) == ["Yo": 3867 + 583, "Nero": 9767 + 583, "Ana": 3866 + 584])
        #expect(model.calculation.totalCents == 19250)
    }

    @Test("La propina a partes iguales llega también a quien no tiene ninguna línea suya")
    func propinaPartesIgualesSinLineas() {
        // Ceviche a Nero y todo lo demás a Yo: Ana no consumió nada, pero está en la mesa.
        let model = boleta(Self.puntoAzul(resto: ["@me"], propina: (["@all"], "equal")))
        #expect(aCadaUno(model) == ["Yo": 11600 + 584, "Nero": 5900 + 583, "Ana": 583])
    }

    @Test("La propina en proporción sigue a lo consumido: a quien no consumió no le toca nada")
    func propinaProporcional() {
        let model = boleta(Self.puntoAzul(resto: ["@me"], propina: (["@all"], "proportional")))
        // 17,50 en proporción a 116 y 59: 1160 y 590.
        #expect(aCadaUno(model) == ["Yo": 11600 + 1160, "Nero": 5900 + 590, "Ana": 0])
    }

    // MARK: - Grupos: sin decir «entre todos», los que comen; dicho, todo el grupo

    @Test("Grupos «Desde un recibo»: una línea sin asignar y sin decir «entre todos» sigue con los que comen")
    func gruposSigueConLosComensales() {
        let me = UUID().uuidString, ana = UUID().uuidString, beto = UUID().uuidString
        var lines = [
            ReceiptSplitLine(description: "Lomo", amount: 20, kind: .item, assignees: [ana]),
            ReceiptSplitLine(description: "Agua", amount: 10, kind: .item),
            ReceiptSplitLine(description: "Propina", amount: 3, kind: .tip, extraShare: .equal),
        ]
        let parts = { Dictionary(uniqueKeysWithValues: ReceiptSplitLogic.shares(lines, memberIDs: [me, ana, beto])
            .map { ($0.memberID, Int(($0.amount * 100).rounded())) }) }
        #expect(parts() == [ana: 3300])
        // Dicho o elegido «entre todos» (opción C de Jürgen, 1-dic-2026): el agua y la propina, entre las tres.
        lines[1].saysEveryone = true
        #expect(parts() == [ana: 2000 + 333 + 100, me: 334 + 100, beto: 333 + 100])
    }

    // MARK: - Textos de la imagen

    private static let texts = DividirBoletaImageBuilder.Texts(
        owedToOther: "A %@ le deben",
        oneOwesOther: "%1$@ le debe a %2$@",
        paidByTotal: "Pagó %1$@ · total %2$@",
        meName: "Jürgen",
        detailTitle: "Detalle de la boleta",
        payerBadge: "pagó · su parte",
        partOf: "%1$@ de %2$@",
        whole: "entero",
        fixedAmountOf: "monto fijo de %@",
        percent: "%@ %%",
        sharedAmong: "Entre %d",
        each: "%@ c/u",
        extraEqual: "por igual entre %d",
        extraProportional: "en proporción a lo consumido",
        footerTitle: "Yala",
        footerSubtitle: "yala-app.pe",
        joinNames: { $0.joined(separator: " y ") }
    )
}
