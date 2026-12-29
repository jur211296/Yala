//
//  TituloDeReportesConLetraGrandeTests.swift
//  YalaTests / LoteHallazgos28Dic
//
//  Card YAL-816: «Reportes financieros» salía «Reportes fi…» con el texto de accesibilidad. Aquí se prueba cuándo deja la
//  barra de navegación y a qué tamaño; que se lea entero se comprobó en capturas (parte del PR).
//

import SwiftUI
import Testing

@testable import Yala

@MainActor
@Suite("Reportes · el título se lee entero con letra grande")
struct TituloDeReportesConLetraGrandeTests {

    private static let anchoSE: CGFloat = 375
    private static let titulo = "Reportes financieros"
    /// Los títulos de los idiomas con nombres largos, tal como están en sus catálogos.
    private static let largos = [
        "Reportes financieros", "Finanzberichte", "Relatórios financeiros", "Financiële rapporten", "Rapports financiers",
    ]

    @Test("Con los tamaños de siempre lo pinta la barra, como antes", arguments: [DynamicTypeSize.small, .large])
    func aTamanoNormal_noCambiaNada(_ texto: DynamicTypeSize) {
        // El portugués no: a tamaño normal ya le faltaba medio punto en un iPhone SE.
        for titulo in Self.largos where titulo != "Relatórios financeiros" {
            #expect(ReportTitleLogic.fontSize(title: titulo, pageWidth: Self.anchoSE, typeSize: texto) == nil, "\(titulo)")
        }
        #expect(ReportTitleLogic.fontSize(title: "Relatórios financeiros", pageWidth: 393, typeSize: texto) == nil)
    }

    @Test("Con texto de accesibilidad en un iPhone SE pasa al contenido, a su tamaño entero")
    func conLetraGrande_pasaAlContenido() throws {
        let tamano = try #require(
            ReportTitleLogic.fontSize(title: Self.titulo, pageWidth: Self.anchoSE, typeSize: .accessibility5))
        let normal = UIFont.preferredFont(
            forTextStyle: .largeTitle,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)).pointSize
        #expect(tamano == normal, "cabe en dos líneas sin encoger")
    }

    /// Una palabra más ancha que la pantalla se partiría por la mitad.
    @Test("Ninguna palabra queda más ancha que la pantalla", arguments: DynamicTypeSize.allCases)
    func ningunaPalabraSeParte(_ texto: DynamicTypeSize) {
        for titulo in Self.largos {
            guard let tamano = ReportTitleLogic.fontSize(title: titulo, pageWidth: Self.anchoSE, typeSize: texto) else { continue }
            for palabra in titulo.split(separator: " ") {
                #expect(ReportTitleLogic.width(of: String(palabra), size: tamano) <= Self.anchoSE - 32, "\(palabra) · \(texto)")
            }
        }
    }

    @Test("En una pantalla ancha cabe y sigue en la barra; sin medir aún, también")
    func siCabe_sigueEnLaBarra() {
        #expect(ReportTitleLogic.fontSize(title: Self.titulo, pageWidth: 1_032, typeSize: .accessibility5) == nil)
        #expect(ReportTitleLogic.fontSize(title: Self.titulo, pageWidth: 0, typeSize: .accessibility5) == nil)
    }

    /// El rebote del encabezado venía de una pieza que cambia de sitio con el título de la barra. El propio va dentro del
    /// scroll, y con él la barra no tiene título grande que plegar.
    @Test func elTituloPropio_vaDentroDelScroll_yLaBarraNoSePliega() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let vista = try String(
            contentsOf: raiz.appendingPathComponent("Yala/App/Views/Reports/FinancialReportView.swift"), encoding: .utf8)
        #expect(vista.contains(".navigationBarTitleDisplayMode(isOwn ? .inline : .large)"))
        let cabecera = try #require(vista.range(of: "struct ReportChipsHeaderStack"))
        #expect(vista[cabecera.upperBound...].contains("ReportOwnTitleView(title: ownTitle)"))
        #expect(!vista.contains(".safeAreaInset(edge: .top)"))
    }
}
