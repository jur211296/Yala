//
//  RenderScrollCableadoTests.swift
//  YalaTests
//
//  Lote 5 de eficiencia (26-nov-2026): el scroll del Panel y de Registros pide menos pasadas fuera de pantalla. Medido en
//  el iPhone 14 con 16 k movimientos (pasada D, Hitches). Tres piezas lo sostienen, y las tres son cableado que ningún
//  cálculo ve:
//
//  1. La fila de lista (`ListRowCardModifier`) dibuja su fondo y su sombra con la forma, sin recortar el contenido ni
//     ponerle una sombra de vista (esa se calculaba fuera de pantalla una vez por fila y por fotograma).
//  2. Las píldoras de acción rápida del Panel llevaban la sombra en el relleno de la cápsula; desde la variante B
//     (2-dic-2026) ya no existen.
//  3. Los dos botones flotantes de cristal iban en un solo `GlassEffectContainer` (la pieza que más pesó). Desde la
//     variante B flota un solo «+» sólido (`BotonMas`), sin cristal y con la sombra en el relleno del círculo.
//

import Foundation
import Testing

@testable import Yala

@Suite("Render del scroll · cableado (source-scan)")
struct RenderScrollCableadoTests {

    private static func repoFile(_ path: String, file: StaticString = #filePath) throws -> String {
        let root = URL(fileURLWithPath: "\(file)")
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    /// Sin comentarios y con los espacios colapsados.
    private static func codeOnly(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }

    /// El cuerpo entre la primera llave después de `start` y su pareja.
    private static func block(from start: String.Index, in code: String) -> String {
        guard let open = code[start...].firstIndex(of: "{") else { return "" }
        var depth = 0
        var index = open
        while index < code.endIndex {
            if code[index] == "{" { depth += 1 }
            if code[index] == "}" { depth -= 1; if depth == 0 { return String(code[open...index]) } }
            index = code.index(after: index)
        }
        return ""
    }

    private static func body(of declaration: String, in path: String) throws -> String {
        let code = codeOnly(try repoFile(path))
        let start = try #require(code.range(of: declaration), "no está «\(declaration)» en \(path)")
        return block(from: start.upperBound, in: code)
    }

    // MARK: - 1. Fila de lista

    @Test func filaDeLista_noRecortaNiPoneSombraDeVista() throws {
        let modifier = try Self.body(of: "struct ListRowCardModifier: ViewModifier", in: "Yala/App/Theme/ViewModifiers.swift")
        let start = try #require(modifier.range(of: "func body(content: Content) -> some View"))
        let body = Self.block(from: start.upperBound, in: modifier)
        #expect(!body.isEmpty)
        #expect(!body.contains(".clipShape("), "recortar la fila vuelve a pedir una pasada fuera de pantalla por fila")
        #expect(!body.contains(".shadow(color:"), "la sombra de vista se calcula fuera de pantalla en cada fotograma")
    }

    @Test func filaDeLista_dibujaFondoYSombraConLaForma() throws {
        let modifier = try Self.body(of: "struct ListRowCardModifier: ViewModifier", in: "Yala/App/Theme/ViewModifiers.swift")
        // La misma forma, el color de la tarjeta (sin el contorno de `.thCard`, que el recorte ya se comía) y la sombra de
        // siempre (`DS.ListRow`), ahora como estilo del relleno.
        #expect(modifier.contains(".background { RoundedRectangle(cornerRadius: radius, style: .continuous) .fill(theme.card.shadow(.drop("))
        #expect(modifier.contains("color: .black.opacity(theme.shadowOpacity)"))
        #expect(modifier.contains("radius: DS.ListRow.shadowRadius"))
        #expect(modifier.contains("y: DS.ListRow.shadowY"))
        #expect(modifier.contains(".padding(.vertical, DS.ListRow.paddingV)"))
        #expect(modifier.contains(".padding(.horizontal, DS.ListRow.paddingH)"))
    }

    // MARK: - 2. Píldoras de acción rápida

    /// La variante B (encargo «Fluidez del panel y del scroll», 2-dic-2026) quitó la fila de píldoras del Panel: sus
    /// acciones van en el «+» flotante. Si vuelve una fila así, su sombra va en el relleno de la cápsula, no en el botón.
    @Test func pildoras_yaNoEstanEnElPanel() throws {
        #expect(throws: (any Error).self) {
            try Self.repoFile("Yala/App/Views/Panel/Components/PanelQuickActionsRow.swift")
        }
        let panel = Self.codeOnly(try Self.repoFile("Yala/App/Views/Panel/PanelView.swift"))
        #expect(!panel.contains("PanelQuickActionsRow("))
    }

    // MARK: - 3. El «+» flotante

    @Test func botonFlotante_esUnCirculoSolidoSinCristal() throws {
        let boton = try Self.body(of: "private var boton: some View", in: "Yala/App/Views/Shared/BotonMas.swift")
        #expect(!boton.isEmpty)
        #expect(!boton.contains("glassEffect"), "el cristal sobre el scroll vuelve a pedir pasadas fuera de pantalla")
        #expect(boton.contains(".background(Circle().fill(theme.accent.shadow(.drop("), "la sombra va en el relleno")
        #expect(!boton.contains(".shadow(color:"), "una sombra de vista se calcula fuera de pantalla en cada fotograma")
    }

    @Test func botonFlotante_yaNoHayDosCirculosQueFundir() throws {
        let fab = Self.codeOnly(try Self.repoFile("Yala/App/Views/Shared/FABStackView.swift"))
        #expect(!fab.contains("GlassEffectContainer"))
        #expect(fab.contains("BotonMas("))
    }
}
