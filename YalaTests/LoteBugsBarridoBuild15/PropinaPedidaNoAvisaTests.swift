//
//  PropinaPedidaNoAvisaTests.swift
//  YalaTests
//
//  Barrido de la 2.3 en el iPhone 14 (1-dic-2026), card «Dividir una boleta: la propina que pides tú dispara «el recibo
//  dice S/ 175 y las líneas suman S/ 192.50»». La boleta de Punto Azul no traía propina impresa (S/ 175); la frase pedía
//  «suma 10 por ciento de propina» y la IA añadió «Propina 10%» (S/ 17.50). El aviso comparaba el total impreso con TODAS
//  las líneas y trataba la propina pedida como un error de lectura.
//
//  Ahora, si quitar alguna propina o servicio deja la suma igual al total impreso, no hay aviso
//  (`ReceiptSplitLogic.readTotal(_:against:)`). Un consumo mal leído sigue avisando. Lo mismo en Grupos «Desde un
//  recibo», que avisaba también con el atajo de propina.
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote barrido build 15 · la propina que pides no dispara el aviso del total")
@MainActor
struct PropinaPedidaNoAvisaTests {

    // MARK: - Fixture

    /// La boleta de Punto Azul (S/ 175 impresos). `ceviche` cambia el importe leído del ceviche (59 en la boleta).
    private static func puntoAzul(
        ceviche: Double = 59,
        propina: (people: [String], split: String?)? = nil,
        servicioImpreso: Double? = nil,
        printed: Double = 175
    ) -> ReceiptSplitResponse {
        var lines: [ReceiptSplitResponse.Line] = [
            .init(description: "1 Ceviche Pescado Pulpo", amount: ceviche, kind: "item", people: ["Nero"]),
            .init(description: "1 Arroz Punto Azul", amount: 56, kind: "item", people: []),
            .init(description: "1 Chicha morada", amount: 24, kind: "item", people: []),
            .init(description: "1 Pisco sour", amount: 21, kind: "item", people: []),
            .init(description: "1 Agua", amount: 15, kind: "item", people: []),
        ]
        if let servicioImpreso {
            lines.append(.init(description: "Servicio", amount: servicioImpreso, kind: "service", people: []))
        }
        if let propina {
            lines.append(.init(description: "Propina 10%", amount: 17.50, kind: "tip", people: propina.people,
                               chargeSplit: propina.split))
        }
        return ReceiptSplitResponse(merchant: "Punto Azul", currency: "PEN", printedTotal: printed, lines: lines)
    }

    private func boleta(_ response: ReceiptSplitResponse) -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        model.addPerson(named: "Nero")
        model.addPerson(named: "Ana")
        model.apply(response)
        return model
    }

    /// Lo mismo que decide la revisión: hay aviso si lo que se compara no es el total impreso.
    private func avisa(_ model: DividirBoletaModel) -> Bool {
        guard let printed = model.printedTotal else { return false }
        return abs(model.readLinesTotal - printed) >= 0.01
    }

    // MARK: - Dividir una boleta

    @Test("La propina que pidió la frase no dispara el aviso (el caso del barrido)")
    func propinaDeLaFraseNoAvisa() {
        let model = boleta(Self.puntoAzul(propina: (["@all"], nil)))
        #expect(model.lines.contains { $0.kind == .tip && $0.isIncluded }, "la propina pedida entra en el reparto")
        #expect(!avisa(model), "lo comparado fue \(model.readLinesTotal), no 175")
    }

    @Test("La propina pedida «a partes iguales» tampoco")
    func propinaPartesIgualesNoAvisa() {
        #expect(!avisa(boleta(Self.puntoAzul(propina: (["@all"], "equal")))))
    }

    @Test("Un consumo mal leído sigue avisando, con propina pedida o sin ella")
    func errorDeLecturaSigueAvisando() {
        // El ceviche leído a 95 en vez de 59: 36 de más, y ninguna propina lo compensa.
        #expect(avisa(boleta(Self.puntoAzul(ceviche: 95))))
        #expect(avisa(boleta(Self.puntoAzul(ceviche: 95, propina: (["@all"], nil)))))
    }

    @Test("Con servicio impreso en el total y propina pedida encima, tampoco avisa")
    func servicioImpresoYPropinaPedida() {
        // Impresos: 175 de consumo + 17,50 de servicio = 192,50. La frase pide además la propina.
        let model = boleta(Self.puntoAzul(propina: (["@all"], nil), servicioImpreso: 17.50, printed: 192.50))
        #expect(!avisa(model))
    }

    @Test("La propina añadida a mano sigue sin contar, como antes")
    func propinaAManoNoAvisa() {
        let model = boleta(Self.puntoAzul())
        model.saveExtra(DividirBoletaExtraDraft(kind: .tip, name: "Propina", isPercent: true, value: 10, share: .proportional))
        #expect(!avisa(model))
    }

    // MARK: - La lógica (Grupos usa la misma)

    @Test("Grupos: el atajo de propina del 10 % no dispara el aviso")
    func atajoDeGrupos() {
        let items = [
            ReceiptSplitLine(description: "Lomo", amount: 100, kind: .item),
            ReceiptSplitLine(description: "Agua", amount: 20, kind: .item),
        ]
        let tip = ReceiptSplitLogic.surcharge(kind: .tip, percent: 10, description: "Propina 10 %", share: .equal, lines: items)
        let lines = items + [tip]
        #expect(ReceiptSplitLogic.readTotal(lines) == 132)
        #expect(ReceiptSplitLogic.readTotal(lines, against: 120) == 120)
    }

    @Test("Sin total impreso, o cuadrando ya, la suma de todas")
    func sinTotalOCuadrando() {
        let lines = [
            ReceiptSplitLine(description: "Lomo", amount: 100, kind: .item),
            ReceiptSplitLine(description: "Propina", amount: 10, kind: .tip, extraShare: .equal),
        ]
        #expect(ReceiptSplitLogic.readTotal(lines, against: nil) == 110)
        #expect(ReceiptSplitLogic.readTotal(lines, against: 110) == 110)
    }

    @Test("Un impuesto o un descuento no se prueban quitar: no son cargos que la persona pida")
    func impuestoYDescuentoNoSeQuitan() {
        let lines = [
            ReceiptSplitLine(description: "Lomo", amount: 100, kind: .item),
            ReceiptSplitLine(description: "IGV", amount: 18, kind: .tax),
        ]
        #expect(ReceiptSplitLogic.readTotal(lines, against: 100) == 118)
    }

    @Test("Con más de cuatro propinas o servicios no se prueba ninguna combinación")
    func techoDeCombinaciones() {
        let charges = (0..<5).map { ReceiptSplitLine(description: "Propina \($0)", amount: 1, kind: .tip) }
        let lines = [ReceiptSplitLine(description: "Lomo", amount: 100, kind: .item)] + charges
        #expect(ReceiptSplitLogic.readTotal(lines, against: 100) == 105)
    }

    // MARK: - Cableado

    @Test("Las dos revisiones comparan con `readTotal(_:against:)`")
    func cableado() throws {
        let grupos = try Self.source("Yala/App/Views/Groups/GroupReceiptSplitView.swift")
        #expect(grupos.contains("ReceiptSplitLogic.readTotal(model.lines, against: printedTotal)"))
        let boleta = try Self.source("Yala/App/Views/DividirBoleta/DividirBoletaModel.swift")
        #expect(boleta.contains("ReceiptSplitLogic.readTotal(lines.filter { !addedLineIDs.contains($0.id) }, against: printedTotal)"))
    }

    private static func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }
}
