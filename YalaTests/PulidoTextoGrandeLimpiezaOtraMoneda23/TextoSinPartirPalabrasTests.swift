//
//  TextoSinPartirPalabrasTests.swift
//  YalaTests
//
//  Pulido 2.3 (30-nov-2026), punto 1: la pieza que evita el guion en los títulos con texto grande y dónde se usa.
//

import Foundation
import Testing
@testable import Yala

@Suite("Pulido 2.3 · títulos sin guion")
struct TextoSinPartirPalabrasTests {

    @Test func palabraMasLarga() {
        #expect(TextoSinPartirPalabrasLogica.palabraMasLarga(de: "Pagos planificados") == "planificados")
        #expect(TextoSinPartirPalabrasLogica.palabraMasLarga(de: "Presupuestos") == "Presupuestos")
        #expect(TextoSinPartirPalabrasLogica.palabraMasLarga(de: "¿Cómo va tu dinero?") == "dinero?")
        #expect(TextoSinPartirPalabrasLogica.palabraMasLarga(de: "") == "")
    }

    @Test func palabras_separaPorEspacios() {
        #expect(TextoSinPartirPalabrasLogica.palabras(de: "Tu  mes\nen pocas") == ["Tu", "mes", "en", "pocas"])
    }

    /// Cableado: los cuatro títulos del encargo pasan por la pieza (con un `Text` a secas vuelve el guion).
    @Test(arguments: [
        ("Yala/App/Views/Panel/Components/PanelSmallWidgetHeader.swift", "TextoSinPartirPalabras(texto: title"),
        ("Yala/App/Views/Panel/Components/PanelSection.swift", "TextoSinPartirPalabras(texto: title"),
        ("Yala/App/Views/Shared/ContextualGuideBanner.swift", "TextoSinPartirPalabras(texto: title"),
        ("Yala/App/Views/Statistics/ResumenOpcionB/ResumenOpcionBViews.swift", "TextoSinPartirPalabras(texto: destination.title"),
    ])
    func losTitulosUsanLaPieza(fichero: String, llamada: String) throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let fuente = try String(contentsOf: raiz.appendingPathComponent(fichero), encoding: .utf8)
        #expect(fuente.contains(llamada), "\(fichero)")
    }
}
