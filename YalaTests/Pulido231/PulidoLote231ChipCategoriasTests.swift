//
//  PulidoLote231ChipCategoriasTests.swift
//  YalaTests
//
//  Lote de pulido 2.3.1 (7-dic-2026), punto 2: el chip «Elegir categorías» del formulario de presupuesto nombra la
//  CATEGORÍA de lo elegido, no la primera subcategoría. Con una categoría (entera o a medias), su nombre; con varias, la
//  primera por el orden de la lista de categorías y «+N» con las demás.
//

import Foundation
import Testing

@testable import Yala

struct PulidoLote231ChipCategoriasTests {

    private typealias Chip = BudgetWhatCountsChipText

    private func categoria(_ nombre: String, orden: Int, subs: [String]) -> (Yala.Category, [Subcategory]) {
        let cat = Yala.Category(name: nombre, colorHex: "#888888", isIncome: false, sortOrder: orden)
        let subcategorias = subs.enumerated().map { indice, sub in
            Subcategory(name: sub, sortOrder: indice, category: cat)
        }
        return (cat, subcategorias)
    }

    @Test func sinNadaElegido_noHayTexto() {
        #expect(Chip.text(for: []) == nil)
    }

    @Test func unaCategoriaEntera_nombraLaCategoria() {
        let (_, subs) = categoria("Cuidado personal y belleza", orden: 4, subs: ["Peluquería", "Cosméticos", "Spa"])
        #expect(Chip.text(for: subs) == "Cuidado personal y belleza")
    }

    @Test func variasSubcategoriasDeUnaSola_nombraLaCategoriaSinMas() {
        let (_, subs) = categoria("Transporte", orden: 2, subs: ["Combustible", "Taxi", "Peajes"])
        #expect(Chip.text(for: Array(subs.prefix(2))) == "Transporte")
        #expect(Chip.text(for: [subs[2]]) == "Transporte")
    }

    @Test func variasCategorias_laPrimeraPorOrdenYMasN() {
        let (_, comida) = categoria("Comida", orden: 1, subs: ["Supermercado", "Restaurantes"])
        let (_, transporte) = categoria("Transporte", orden: 2, subs: ["Combustible", "Taxi"])
        let (_, belleza) = categoria("Cuidado personal y belleza", orden: 4, subs: ["Peluquería"])
        // El orden en que llegan no cuenta: manda el de la lista de categorías.
        #expect(Chip.text(for: belleza + [transporte[1]] + comida) == "Comida +2")
        #expect(Chip.text(for: [transporte[0], belleza[0]]) == "Transporte +1")
    }

    @Test func mismoOrden_desempataPorNombre() {
        let (_, b) = categoria("Banco", orden: 0, subs: ["Comisiones"])
        let (_, a) = categoria("Ahorro", orden: 0, subs: ["Metas"])
        #expect(Chip.text(for: b + a) == "Ahorro +1")
    }

    @Test func subcategoriaSinCategoria_cuentaPorSuNombre() {
        let suelta = Subcategory(name: "Suelta", sortOrder: 0, category: nil)
        #expect(Chip.text(for: [suelta]) == "Suelta")
    }

    /// El «+N» va aparte para que el chip acorte el nombre y no la cuenta (con el texto grande se perdía).
    @Test func partes_separanElNombreDeLaCuenta() throws {
        let (_, comida) = categoria("Alimentación", orden: 1, subs: ["Supermercado"])
        let (_, transporte) = categoria("Transporte", orden: 2, subs: ["Taxi"])
        let dos = try #require(Chip.parts(for: comida + transporte))
        #expect(dos.nombre == "Alimentación")
        #expect(dos.mas == "+1")
        let una = try #require(Chip.parts(for: comida))
        #expect(una.mas == nil)
        #expect(Chip.parts(for: []) == nil)
    }

    /// El chip ya no lee el texto de la fila «Subcategorías» de Filtros, que sigue nombrando subcategorías.
    @Test func cableado_elChipUsaElTextoPorCategoria() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let vista = try String(contentsOf: raiz.appendingPathComponent("Yala/App/Views/Planning/BudgetEditorView.swift"),
                               encoding: .utf8)
        let plano = vista.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(plano.contains("selectedSubcategories.isEmpty ? L10n.UXL9.chooseCategories : whatCountsChipParts.nombre"))
        #expect(plano.contains("count: selectedSubcategories.isEmpty ? nil : whatCountsChipParts.mas"))
        #expect(plano.contains("status: selectedCategoriesText"), "La fila de Filtros sigue con las subcategorías.")
    }
}
