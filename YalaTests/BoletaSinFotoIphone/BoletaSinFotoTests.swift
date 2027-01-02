//
//  BoletaSinFotoTests.swift
//  YalaTests
//
//  Dividir una boleta sin foto (YAL-942, opción A de Jürgen, 30-dic-2026): dictada entera o escrita línea por línea. Los
//  tres caminos acaban en la misma lista, que se agrega, se corrige, se borra y cambia de moneda, y el total cuadra.
//

import Foundation
import Testing
import UIKit
@testable import Yala

@MainActor
@Suite("Dividir una boleta · sin foto: dictar o escribir")
struct BoletaSinFotoTests {

    private func boleta(_ names: [String] = ["Ana", "Beto"]) -> DividirBoletaModel {
        let model = DividirBoletaModel(meName: "Yo", currencyCode: "PEN")
        for name in names { model.addPerson(named: name) }
        return model
    }

    /// Una boleta escrita, ya en la lista.
    private func escrita(_ items: [(String, String)] = [], names: [String] = ["Ana", "Beto"]) -> DividirBoletaModel {
        let model = boleta(names)
        model.startWritten()
        model.split()
        for (name, price) in items { agregar(name, price, a: model) }
        return model
    }

    private func agregar(_ name: String, _ price: String, a model: DividirBoletaModel) {
        model.beginNewLine()
        model.lineDraft.name = name
        model.lineDraft.priceText = price
        model.commitLineDraft()
    }

    private func id(_ model: DividirBoletaModel, _ name: String) throws -> String {
        try #require(model.people.first { $0.name == name }?.id)
    }

    private let respuesta = ReceiptSplitResponse(merchant: nil, currency: nil, printedTotal: nil, lines: [
        .init(description: "Pizza", amount: 40, kind: "item", people: ["Ana"], assigned: ["Ana"]),
        .init(description: "Chicha", amount: 10, kind: "item", people: ["@all"], assigned: ["@all"]),
    ])

    // MARK: - Dictar

    @Test("Lo dictado espera en «¿Entre quiénes?» y, leído, es una línea por producto con su nombre, monto y persona")
    func dictadoEnLineas() throws {
        let model = boleta()
        model.useDictated("  Pizza 40 Ana y chicha 10 entre todos \n")
        #expect(model.step == .who)
        #expect(model.origin == .dictated)
        #expect(model.note == "Pizza 40 Ana y chicha 10 entre todos")
        #expect(model.lines.isEmpty)
        model.apply(respuesta)
        #expect(model.step == .review)
        #expect(model.lines.map(\.description) == ["Pizza", "Chicha"])
        #expect(model.lines.map(\.amount) == [40, 10])
        #expect(model.lines[0].assignees == [try id(model, "Ana")])
        #expect(model.calculation.totalCents == 5000)
    }

    @Test("Un dictado vacío no abre nada, y uno borrado a mano no se puede repartir")
    func dictadoVacio() {
        let model = boleta()
        model.useDictated("   ")
        #expect(model.step == .source)
        model.useDictated("Pizza 40")
        #expect(model.canSplit)
        model.note = " "
        #expect(!model.canSplit)
    }

    @Test("Los nombres viajan con lo dictado aunque se reparta por igual; con la boleta escrita, nada")
    func nombresConElDictado() {
        let model = boleta()
        model.useDictated("Pizza 40 Ana")
        model.mode = .equal
        #expect(model.hasPhraseToRead)
        model.startWritten()
        #expect(!model.hasPhraseToRead)
    }

    @Test("Si lo dictado no se pudo leer, «a mano» abre la lista vacía con las mismas personas")
    func dictadoQueNoSeLee() {
        let model = boleta()
        model.useDictated("bla")
        model.writeInstead()
        #expect(model.step == .review)
        #expect(model.origin == .written)
        #expect(model.lines.isEmpty)
        #expect(model.people.count == 3)
    }

    // MARK: - Escribir

    @Test("Escribir abre la lista vacía, sin nada que repartir, y el total es la suma de sus líneas")
    func escribir() {
        let model = escrita()
        #expect(model.step == .review)
        #expect(model.lines.isEmpty)
        #expect(!model.canContinueFromReview)
        agregar("Pizza", "40,50", a: model)
        agregar("  Agua   con gas ", "9.49", a: model)
        #expect(model.lines.map(\.description) == ["Pizza", "Agua con gas"])
        #expect(model.calculation.totalCents == 4999)
        #expect(model.canContinueFromReview)
    }

    @Test("Los céntimos cuadran: lo de cada uno suma el total, al céntimo", arguments: DividirBoletaMode.allCases)
    func centimos(mode: DividirBoletaMode) {
        let model = escrita([("Pizza", "10"), ("Agua", "0.01"), ("Postre", "7.77")])
        model.mode = mode
        #expect(model.shareCents.values.reduce(0, +) == 1778)
        #expect(model.calculation.totalCents == 1778)
    }

    @Test("Sin un monto válido la línea no entra", arguments: ["", "0", "abc", "-5", "0.001"])
    func montoNoValido(text: String) {
        let model = escrita()
        agregar("Pizza", text, a: model)
        #expect(model.lines.isEmpty)
        #expect(!model.canCommitLineDraft)
    }

    @Test("Sin nombre, la línea se llama «Producto»")
    func sinNombre() {
        let model = escrita([("  ", "5")])
        #expect(model.lines.map(\.description) == [L10n.DividirBoleta.lineProduct])
    }

    @Test("Cerrar la hoja sin guardar no agrega nada")
    func cancelar() {
        let model = escrita([("Pizza", "40")])
        model.beginNewLine()
        model.lineDraft.priceText = "99"
        #expect(model.lines.count == 1)
        model.beginLineDraft(model.lines[0].id)
        #expect(model.newLine == nil)
        #expect(model.calculation.totalCents == 4000)
    }

    @Test("Volver y elegir Escribir otra vez conserva lo escrito; elegir otro camino empieza de cero")
    func volver() {
        let model = escrita([("Pizza", "40")])
        model.chooseAnotherPhoto()
        #expect(model.step == .source)
        model.startWritten()
        #expect(model.lines.count == 1)
        model.chooseAnotherPhoto()
        model.useDictated("Agua 5")
        #expect(model.lines.isEmpty)
        #expect(model.readPhase == .idle)
    }

    // MARK: - Corregir y borrar

    @Test("Corregir cambia el nombre y el monto, conserva a quién le toca y rehace la propina en %")
    func corregir() throws {
        let model = boleta()
        model.choosePhoto(UIImage())
        model.apply(respuesta)
        model.saveExtra(DividirBoletaLogic.newExtraDraft(name: "Propina 10 %"))
        #expect(model.calculation.totalCents == 5500)
        model.beginLineDraft(model.lines[0].id)
        #expect(model.lineDraft.name == "Pizza")
        #expect(model.lineDraft.priceText == "40.00")
        model.lineDraft.name = "Pizza grande"
        model.lineDraft.priceText = "50"
        model.commitLineDraft()
        #expect(model.lines[0].description == "Pizza grande")
        #expect(model.lines[0].assignees == [try id(model, "Ana")])
        #expect(model.calculation.totalCents == 6600)
    }

    @Test("Con un reparto por montos, cambiar el monto pide que vuelva a cuadrar")
    func corregirConMontos() throws {
        let model = escrita([("Pizza", "40")])
        let ana = try id(model, "Ana"), beto = try id(model, "Beto")
        model.beginLineDraft(model.lines[0].id)
        model.lineDraft.marked = [ana, beto]
        model.lineDraft.mode = .amount
        model.lineDraft.amountTexts = [ana: "30", beto: "10"]
        model.commitLineDraft()
        #expect(model.shareCents == [ana: 3000, beto: 1000])

        model.beginLineDraft(model.lines[0].id)
        model.lineDraft.priceText = "80"
        #expect(!model.canCommitLineDraft)
        model.lineDraft.amountTexts[beto] = "50"
        #expect(model.canCommitLineDraft)

        // Por igual no enseña a las personas: el reparto por montos se ajusta solo, en proporción.
        model.beginLineDraft(model.lines[0].id)
        model.mode = .equal
        model.lineDraft.priceText = "80"
        model.commitLineDraft()
        model.mode = .byLines
        #expect(model.shareCents == [ana: 6000, beto: 2000])
    }

    @Test("Borrar una línea la quita del total")
    func borrar() {
        let model = escrita([("Pizza", "40"), ("Agua", "5")])
        model.delete([model.lines[0].id])
        #expect(model.lines.map(\.description) == ["Agua"])
        #expect(model.calculation.totalCents == 500)
    }

    @Test("Agregar lo que la foto no leyó apaga el aviso de que el total impreso no cuadra")
    func completarLaFoto() {
        let model = boleta()
        model.choosePhoto(UIImage())
        model.apply(ReceiptSplitResponse(merchant: nil, currency: "PEN", printedTotal: 45, lines: respuesta.lines.prefix(1) + []))
        #expect(model.readLinesTotal == 40)
        agregar("Agua", "5", a: model)
        #expect(model.readLinesTotal == 45)
    }

    // MARK: - Moneda

    @Test("La moneda elegida manda sobre la leída, no convierte los montos y se olvida con otra boleta")
    func moneda() {
        let model = escrita([("Pizza", "40")])
        #expect(model.effectiveCurrency == "PEN")
        model.chooseCurrency("USD")
        #expect(model.effectiveCurrency == "USD")
        #expect(model.calculation.totalCents == 4000)
        model.chooseCurrency("XXX")
        #expect(model.effectiveCurrency == "USD")
        model.useDictated("Agua 5 euros")
        #expect(model.effectiveCurrency == "PEN")
        model.apply(ReceiptSplitResponse(merchant: nil, currency: "EUR", printedTotal: nil, lines: respuesta.lines))
        #expect(model.effectiveCurrency == "EUR")
        model.chooseCurrency("USD")
        #expect(model.effectiveCurrency == "USD")
    }

    // MARK: - Los tres caminos

    @Test("Foto, dictado y escritura llegan a las mismas líneas y al mismo reparto")
    func mismosTres() throws {
        let foto = boleta()
        foto.choosePhoto(UIImage())
        foto.apply(respuesta)
        let dictada = boleta()
        dictada.useDictated("Pizza 40 Ana, chicha 10 entre todos")
        dictada.apply(respuesta)
        let aMano = escrita([("Pizza", "40"), ("Chicha", "10")])
        aMano.toggle(try id(aMano, "Ana"), in: aMano.lines[0].id)

        func resumen(_ model: DividirBoletaModel) -> [String] {
            let lines = model.lines.map { line in
                let who = model.people.filter { line.assignees.contains($0.id) }.map(\.name)
                return "\(line.description) \(line.amount) \(line.kind) \(who)"
            }
            return lines + model.people.map { "\($0.name) \(model.shareCents[$0.id] ?? 0)" }
        }
        #expect(resumen(foto) == resumen(dictada))
        #expect(resumen(foto) == resumen(aMano))
        #expect([foto, dictada, aMano].allSatisfy { $0.step == .review })
    }
}
