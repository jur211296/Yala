//
//  GeometriaPorCuadroCableadoTests.swift
//  YalaTests
//
//  Tirones 2.3.1 · 4 (desplazar a 60 cps), leído del código. Los lectores del Duo que viven DENTRO del scroll de una
//  página —el pliegue (`readsVerticalFold`), el recorte de la barra vertical (`staysOutOfVerticalBar`) y el fundido de
//  los carruseles (`fadesTowardVerticalBar`)— leían su marco en `.global`, y eso se reevalúa en cada cuadro del
//  desplazamiento aunque en el iPhone no haya pliegue ni barra. Ahora miden solo cuando hay algo que medir, en un fondo
//  condicional (sin cambiar la identidad del contenido al plegar). Si alguien vuelve a colgar la medida del contenido
//  sin condición, este caso cae.
//

import Foundation
import Testing

@Suite("Tirones 2.3.1 · la geometría del Duo no se mide en cada cuadro · cableado (source-scan)")
struct GeometriaPorCuadroCableadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func code(_ path: String) throws -> String {
        let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n")
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") || trimmed.hasPrefix("///") { return "" }
                if let range = trimmed.range(of: " //") { return String(trimmed[..<range.lowerBound]) }
                return trimmed
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// El cuerpo del tipo que empieza con `signature`, hasta su llave de cierre.
    private static func body(of signature: String, in code: String) -> String? {
        guard let start = code.range(of: signature) else { return nil }
        var depth = 0
        var opened = false
        var result = ""
        for char in code[start.lowerBound...] {
            result.append(char)
            if char == "{" { depth += 1; opened = true }
            if char == "}" { depth -= 1; if opened && depth == 0 { break } }
        }
        return result
    }

    /// Cada lectura de `.global` del tipo va dentro de `.background { if <guarda> { … } }`.
    private static func expectGuarded(_ type: String, guarda: String, in path: String) throws {
        let source = try code(path)
        let cuerpo = try #require(body(of: type, in: source), "no encuentro \(type) en \(path)")
        let lecturas = cuerpo.components(separatedBy: "frame(in: .global)").count - 1
        #expect(lecturas >= 1, "\(type) ya no lee `.global`: revisa este caso")
        let guardadas = cuerpo.components(separatedBy: ".background { if \(guarda) { Color.clear .onGeometryChange")
            .count - 1
        #expect(guardadas == lecturas,
                "\(type): \(lecturas) lecturas de `.global` y \(guardadas) dentro de `.background { if \(guarda) { … } }`")
    }

    @Test("El lector del pliegue solo mide con un pliegue en la ventana")
    func lectorDelPliegue() throws {
        try Self.expectGuarded("private struct VerticalFoldReader", guarda: "windowFold != nil",
                               in: "Yala/App/Views/Shared/PairedColumnsLayout.swift")
    }

    @Test("El recorte de la barra vertical solo mide la página con barra vertical")
    func recorteDeLaBarra() throws {
        try Self.expectGuarded("private struct StaysOutOfVerticalBar271", guarda: "verticalEdge != nil",
                               in: "Yala/App/Views/Shared/ToolbarVerticalBar.swift")
    }

    @Test("El fundido de los carruseles solo mide el carrusel con barra vertical")
    func fundidoDeCarruseles() throws {
        try Self.expectGuarded("private struct FadesTowardVerticalBar271", guarda: "pageEdge != nil",
                               in: "Yala/App/Views/Shared/ToolbarVerticalBar.swift")
    }
}
