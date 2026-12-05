//
//  ControlesDelContenidoSinVidrioTests.swift
//  YalaTests
//
//  Tirones 2.3.1 · 4, opción B de Jürgen (5-dic-2026): los controles que viven DENTRO del contenido que se desplaza
//  llevan relleno sólido (`contentControlFill`), no vidrio. Un vidrio que se mueve con el scroll se recalcula en cada
//  cuadro (medido en el iPhone 14: ~890 actualizaciones de SwiftUI por cuadro al desplazar el Panel; ~126 sin esos
//  vidrios). Las piezas son compartidas por el Panel, Estadísticas, Registros, Presupuestos, Grupos y Compartido, así
//  que si una vuelve al vidrio vuelven los dos estilos y el coste. Leído del código.
//

import Foundation
import Testing

@Suite("Tirones 2.3.1 · los controles del contenido llevan relleno sólido · cableado (source-scan)")
struct ControlesDelContenidoSinVidrioTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El código sin comentarios, para que documentar la regla no la ponga en rojo.
    private static func code(_ path: String) throws -> String {
        let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n")
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") { return "" }
                if let range = trimmed.range(of: " //") { return String(trimmed[..<range.lowerBound]) }
                return trimmed
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static let piezas = [
        "Yala/App/Views/Shared/WidgetHelpCircleLabel.swift",
        "Yala/App/Views/Filters/PeriodSelectorLabel.swift",
        "Yala/App/Views/Filters/FilterChipView.swift",
        "Yala/App/Views/Shared/CollapsibleSectionHeader.swift",
        "Yala/App/Views/Panel/Components/PanelSection.swift",
        "Yala/App/Views/Panel/Components/TodayHintGlassPill.swift",
        "Yala/App/Views/Panel/PanelAccountChipsRow.swift",
        "Yala/App/Views/Panel/AccountsCarouselView.swift",
        "Yala/App/Views/Panel/FinancialScoreView.swift",
        "Yala/App/Views/Records/Components/RecordsQuickFilterBar.swift",
        "Yala/App/Views/Statistics/Components/StatisticsPeriodControl.swift",
    ]

    @Test("Ninguna pieza del contenido usa vidrio, y todas usan el relleno común", arguments: piezas)
    func sinVidrio(_ path: String) throws {
        let source = try Self.code(path)
        #expect(!source.contains(".glassEffect("), "\(path) vuelve a usar vidrio dentro del contenido que se desplaza")
        #expect(source.contains("contentControlFill"),
                "\(path) no usa el relleno común: dos estilos de control en la misma app")
    }

    @Test("La superficie común no es vidrio ni material, ni gris: la del tema, o un poco más clara en oscuro")
    func superficieSinVidrio() throws {
        let source = try Self.code("Yala/App/DesignSystem/ContentControlFill.swift")
        #expect(!source.contains("glassEffect"))
        #expect(!source.contains("Material"))
        #expect(source.contains("theme.card"), "en claro, la superficie es la de las tarjetas (blanco), no un gris")
        #expect(!source.contains("Color.primary.opacity"), "el gris translúcido de la primera versión no vuelve")
    }
}
