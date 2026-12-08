//
//  FlujoCajaFilasApiladasTests.swift
//  YalaTests
//
//  Card fwhm (8-dic-2026): en el iPhone SE con letra XXXL (el mayor tamaño que no es de accesibilidad), el plan de
//  Flujo de caja cortaba los importes de cuatro cifras de sus líneas («S/ 3,….62»). Desde XXXL la línea se apila, como
//  ya hacía con los tamaños de accesibilidad; hasta XXL, la fila de siempre. Las capturas del antes y el después las
//  saca `ArreglosChicos24UITests.test_flujoDeCaja_conLetraXXXL_capturasDelPlan` (XCUITest lee la etiqueta entera
//  aunque el texto salga cortado, así que el criterio se fija aquí).
//

import SwiftUI
import Testing

@testable import Yala

@Suite("Flujo de caja · las líneas del plan se apilan desde XXXL")
struct FlujoCajaFilasApiladasTests {

    @Test("hasta XXL, la fila de siempre")
    func hastaXXL_filaDeSiempre() {
        for size in [DynamicTypeSize.xSmall, .small, .medium, .large, .xLarge, .xxLarge] {
            #expect(!CashFlowSetupRowLayout.stacksLine(size), "\(size) no debería apilar.")
        }
    }

    @Test("XXXL y los de accesibilidad apilan")
    func desdeXXXL_apila() {
        for size in [DynamicTypeSize.xxxLarge, .accessibility1, .accessibility3, .accessibility5] {
            #expect(CashFlowSetupRowLayout.stacksLine(size), "\(size) debería apilar.")
        }
    }

    @Test("la línea del plan decide con esa regla, no con «es de accesibilidad»")
    func cableado() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift")
        let codigo = try String(contentsOf: url, encoding: .utf8)
        let inicio = try #require(codigo.range(of: "private func suggestedLineRow("))
        let fin = try #require(codigo.range(of: "private func lineCheckButton(", range: inicio.upperBound..<codigo.endIndex))
        let cuerpo = String(codigo[inicio.upperBound..<fin.lowerBound])
        #expect(cuerpo.contains("CashFlowSetupRowLayout.stacksLine(dynamicTypeSize)"))
        #expect(!cuerpo.contains("dynamicTypeSize.isAccessibilitySize"))
    }
}
