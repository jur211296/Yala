//
//  NombreDeRejillaSinPartirTests.swift
//  YalaTests
//
//  Pulido de la build 14: «Supermerca-dos y tiendas» en la hoja «Categoría» de Nuevo registro, a tamaño normal en el
//  iPhone 14. La celda de la rejilla (4 columnas) no tiene ancho para «Supermercados» en `caption2` e iOS la partía con
//  guion (medido en la captura del barrido: la celda mide ~77 pt y la palabra, lo mismo). La pieza nueva lo pasa a dos
//  líneas por palabras y encoge la que no cabe. Que la pieza elige bien se ve en las capturas de antes y después; aquí se
//  fija el corte y el cableado.
//

import Foundation
import Testing

@testable import Yala

@Suite("Pulido 2 · la rejilla de categorías no parte palabras")
struct NombreDeRejillaSinPartirTests {

    @Test("«Supermercados y tiendas» va en dos líneas por palabras")
    func supermercados() {
        #expect(NombreDeRejillaSinPartirLogica.lineas(de: "Supermercados y tiendas") == ["Supermercados", "y tiendas"])
    }

    @Test("el corte deja las dos líneas lo más parejas posible", arguments: [
        ("Cuidado personal y belleza", ["Cuidado personal", "y belleza"]),
        ("Salud y atención médica", ["Salud y", "atención médica"]),
        ("Telefonía y comunicaciones", ["Telefonía y", "comunicaciones"]),
        ("Taxis y apps", ["Taxis", "y apps"]),
    ])
    func cortesParejos(texto: String, esperado: [String]) {
        #expect(NombreDeRejillaSinPartirLogica.lineas(de: texto) == esperado)
    }

    @Test("una sola palabra va en una línea, y nada se pierde")
    func unaPalabra() {
        #expect(NombreDeRejillaSinPartirLogica.lineas(de: "Restaurantes") == ["Restaurantes"])
        #expect(NombreDeRejillaSinPartirLogica.lineas(de: "") == [""])
        for texto in ["Supermercados y tiendas", "Cuidado personal y belleza", "Telefonía y comunicaciones"] {
            #expect(NombreDeRejillaSinPartirLogica.lineas(de: texto).joined(separator: " ") == texto)
        }
    }

    @Test("la rejilla de la hoja de categoría usa la pieza")
    func cableado() throws {
        let hoja = try FuenteDelLote.codigo("Yala/App/Views/Transactions/SubcategorySelectorSheet.swift")
        let celda = try FuenteDelLote.cuerpo(de: "struct SubcategoryGridItem: View {", en: hoja)
        #expect(celda.contains("NombreDeRejillaSinPartir(texto: subcategory.name"))
        #expect(!celda.contains("Text(subcategory.name)"))
        let pieza = try FuenteDelLote.codigo("Yala/App/Views/Transactions/Components/NombreDeRejillaSinPartir.swift")
        #expect(pieza.contains("ViewThatFits(in: .horizontal)"))
        #expect(pieza.contains("TextoSinPartirPalabrasLogica.palabraMasLarga(de: texto)"))
        #expect(pieza.contains(".fixedSize()"))
    }
}
