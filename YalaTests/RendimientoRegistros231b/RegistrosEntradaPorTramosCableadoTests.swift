//
//  RegistrosEntradaPorTramosCableadoTests.swift
//  YalaTests
//
//  Tirones de 2.3.1 · 6 (5-dic-2026): el cableado de la entrada a Registros, leído del código. Registros ata el contexto
//  en el `onAppear` sin leer nada y carga por tramos dentro de la tarea de la aparición, antes de la pasada; si alguien
//  devuelve la lectura de una vez al `onAppear` o a la recarga, uno de estos casos cae.
//

import Foundation
import Testing

/// El cableado, leído del código.
@Suite("Tirones 2.3.1 · 6 · Registros entrada por tramos · cableado (source-scan)")
struct RegistrosEntradaPorTramosCableadoTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// El código sin comentarios, en una línea.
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

    @Test("Registros ata el contexto al aparecer y carga por tramos en la tarea, nunca de una vez")
    func entrada_porTramos() throws {
        let code = try Self.code("Yala/App/Views/Records/RecordsStandaloneView.swift")
        #expect(code.contains(".onAppear { appearAfterSetContext(isNewContext: dataViewModel.bindContext(modelContext)) }"))
        #expect(!code.contains("dataViewModel.setContext("), "volvió la lectura de una vez al onAppear")
        #expect(!code.contains("dataViewModel.loadData("), "volvió la recarga de una vez")
        let aparecer = try #require(Self.body(of: "private func appearAfterSetContext(isNewContext: Bool)", in: code))
        #expect(aparecer.contains("if isNewContext { calculateOnAppear(reload: true) }"))
        let aparicion = try #require(Self.body(of: "private func calculateOnAppear(reload: Bool = false)", in: code))
        let recarga = try #require(aparicion.range(of: "guard await reloadIfPending() else { return }"))
        let pasada = try #require(aparicion.range(of: "guard await performCalculationInSteps() else { return }"))
        #expect(recarga.lowerBound < pasada.lowerBound, "la pasada corre antes de cargar")
        let pendiente = try #require(Self.body(of: "private func reloadIfPending() async -> Bool", in: code))
        #expect(pendiente.contains("guard await dataViewModel.loadDataInSlices() else { return false } pendingReload = false"),
                "cortada, la recarga tiene que seguir pendiente")
    }
}
