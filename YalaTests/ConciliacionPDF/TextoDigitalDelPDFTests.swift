//
//  TextoDigitalDelPDFTests.swift
//  YalaTests
//
//  Qué páginas de un estado de cuenta se mandan como texto y cuáles como imagen (YAL-707), y que el texto conserva lo que
//  la imagen dice con la posición: qué importe es de qué fila y si está en la columna de cargos o en la de abonos.
//

import Foundation
import Testing
import UIKit

@testable import Yala

@MainActor
struct TextoDigitalDelPDFTests {

    private func textos(_ paginas: [EstadoDeCuentaInventado.Pagina]) -> [String?] {
        PDFPageImport.digitalTexts(of: EstadoDeCuentaInventado.pdf(paginas), password: nil, count: paginas.count)
    }

    @Test("Una página densa de 64 filas sale entera, cada importe en su fila y debajo de su columna",
          arguments: [EstadoDeCuentaInventado.Pagina.tabla(filas: 64), .tablaPorColumnas(filas: 64)])
    func paginaDensa(pagina: EstadoDeCuentaInventado.Pagina) throws {
        let texto = try #require(textos([pagina]).first ?? nil)
        let lineas = texto.split(separator: "\n").map(String.init)
        #expect(lineas.count == 65, "\(lineas.prefix(3))")
        func columna(_ palabra: String, en linea: String) throws -> Int {
            linea.distance(from: linea.startIndex, to: try #require(linea.range(of: palabra)).lowerBound)
        }
        let cargo = try columna("CARGO", en: lineas[0])
        let abono = try columna("ABONO", en: lineas[0])
        #expect(abono - cargo > 10)
        for fila in 0..<64 {
            let linea = try #require(lineas.first { $0.contains("COMERCIO INVENTADO \(fila) ") })
            let sitio = try columna(" \(EstadoDeCuentaInventado.importe(fila)) ", en: linea) + 1
            #expect(abs(sitio - (EstadoDeCuentaInventado.esAbono(fila) ? abono : cargo)) <= 2, "fila \(fila)")
        }
    }

    @Test func escaneadaYPortada_vanPorImagen() {
        let leidos = textos([.tabla(filas: 20), .escaneada(filas: 20), .portada])
        #expect(leidos.map { $0 != nil } == [true, false, false])
    }

    @Test func conContraseña_soloDaTextoConLaBuena() {
        let pdf = EstadoDeCuentaInventado.pdf([.tabla(filas: 10)], conClave: true)
        #expect(PDFPageImport.digitalTexts(of: pdf, password: nil, count: 1).isEmpty)
        #expect(PDFPageImport.digitalTexts(of: pdf, password: "otra", count: 1).isEmpty)
        #expect(PDFPageImport.digitalTexts(of: pdf, password: EstadoDeCuentaInventado.clave, count: 1).first.map { $0 != nil } == true)
    }

    @Test("Qué texto sirve", arguments: [
        ("05/11 TIENDA 120.40\n06/11 CAFE 9.50\n07/11 TAXI 1,234.56", true),
        ("05/11 TIENDA 1.234,56\n06/11 CAFE 9,50\n07/11 TAXI 12.500", true),
        // Dos filas no bastan: puede ser el resumen de una portada.
        ("05/11 TIENDA 120.40\n06/11 CAFE 9.50", false),
        // Importes sueltos, sin su descripción: no se sabe de qué son.
        ("TIENDA 1.00\nCAFE 2.00\nTAXI 3.00\n4.00\n5.00\n6.00\n7.00", false),
        ("Emitido 05.11.2025\nVence 06.12.2025\nCorte 07.12.2025", false),
        ("", false),
    ])
    func criterio(texto: String, sirve: Bool) {
        #expect(PDFPageImport.isUsableStatementText(texto) == sirve)
    }
}
