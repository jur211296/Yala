//
//  BandejaPanelEsperaCableadoTests.swift
//  YalaTests
//
//  Tirones 2.3.1 · 7, traba 2. Con la Bandeja abierta sobre el Panel, cada aprobación guarda y sube `dataVersion`, y el
//  Panel de debajo —que contaba como visible— se recalculaba entero cada vez. Ahora la hoja lo marca oculto al aparecer
//  (`setPageShown(false)`, y `PaginaOcultaEspera` apunta el trabajo) y al cerrarse lo devuelve visible solo si su pestaña
//  sigue delante, con la recarga si algo cambió (`reloadOnAppearIfStale`), no incondicional.
//
//  Leído del código (source-scan): el Panel y su hoja no se pueden montar en un test unitario.
//

import Foundation
import Testing

@Suite("Tirones 2.3.1 · 7 · el Panel espera bajo la Bandeja · cableado (source-scan)")
struct BandejaPanelEsperaCableadoTests {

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

    /// Desde `start` hasta cerrar la llave de lo que abre ahí.
    private static func block(from start: String, in code: String) -> String? {
        guard let range = code.range(of: start) else { return nil }
        var depth = 0
        var opened = false
        var result = ""
        for char in code[range.lowerBound...] {
            result.append(char)
            if char == "{" { depth += 1; opened = true }
            if char == "}" { depth -= 1; if opened && depth == 0 { break } }
        }
        return result
    }

    @Test("Al cerrar la Bandeja: visible solo con su pestaña delante, y recarga solo si cambió algo")
    func alCerrar() throws {
        let code = try Self.code("Yala/App/Views/Panel/PanelSheetsModifier.swift")
        let onDismiss = try #require(Self.block(from: ".sheet(isPresented: $sheets.showInbox, onDismiss: {", in: code))
        #expect(onDismiss.contains("viewModel.setPageShown(isRootPageShown)"))
        #expect(onDismiss.contains("if isRootPageShown { viewModel.reloadOnAppearIfStale() }"))
        #expect(!onDismiss.contains("reloadAndRecalculate()"), "la recarga incondicional recalculaba aunque nada cambiara")
        #expect(code.contains("@Environment(\\.isRootPageShown) private var isRootPageShown"))
    }

    @Test("Al aparecer la Bandeja, el Panel pasa a oculto")
    func alAparecer() throws {
        let code = try Self.code("Yala/App/Views/Panel/PanelSheetsModifier.swift")
        let hoja = try #require(code.range(of: "InboxView(onNavigateToRecords:"))
        let onAppear = try #require(Self.block(from: ".onAppear {", in: String(code[hoja.lowerBound...])))
        #expect(onAppear.contains("viewModel.setPageShown(false)"))
        #expect(onAppear.contains("RouterEntryGate.shared.inboxSheetDidAppear()"), "control: es el onAppear de la Bandeja")
    }

    @Test("Oculto, el Panel apunta en vez de calcular (la puerta que hace útil marcarlo)")
    func puertaDelPanel() throws {
        let code = try Self.code("Yala/App/ViewModels/PanelViewModel.swift")
        #expect(code.contains("PaginaOcultaEspera.decidir(paginaVisible: isPageShown"))
        #expect(code.contains("func setPageShown(_ shown: Bool) { isPageShown = shown }"))
    }
}
