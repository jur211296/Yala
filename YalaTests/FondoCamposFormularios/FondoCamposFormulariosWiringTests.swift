//
//  FondoCamposFormulariosWiringTests.swift
//  YalaTests
//
//  Opción A de Jürgen (12-dic-2026, card YAL-404): los campos de un `Form` pintan la tarjeta de Yala, no el gris de
//  fila de iOS (#2C2C2E en una hoja oscura). La pieza es `YalaFormSection` / `.yalaFondoFila()`
//  (`DesignSystem/FondoFilaFormulario.swift`). Este scan lee TODO `Form` de `Yala/App/Views` y exige que sus secciones
//  sean la pieza, para que un editor nuevo no vuelva al gris. Leído del código.
//

import Foundation
import Testing

@Suite("Fondo de los campos · todo Form con campos usa la tarjeta de Yala · cableado (source-scan)")
struct FondoCamposFormulariosWiringTests {

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// Los `Form` que quedan fuera de la opción A, con su motivo.
    static let exclusiones: [String: String] = [
        "Yala/App/Views/Panel/PanelSectionPreferencesSheet.swift":
            "Configuración del Panel: sin campos de datos y fuera de la opción A",
        "Yala/App/Views/Panel/PanelSectionsConfigView.swift":
            "«Configurar panel»: sin campos de datos, molde de las hojas sin gris",
    ]

    /// El código sin comentarios, para que documentar la regla no la ponga en rojo.
    private static func code(_ url: URL) throws -> String {
        let text = try String(contentsOf: url, encoding: .utf8)
        return text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") { return "" }
                if let range = trimmed.range(of: " //") { return String(trimmed[..<range.lowerBound]) }
                return trimmed
            }
            .joined(separator: "\n")
    }

    private static func matches(_ pattern: String, in source: String) -> Int {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return -1 }
        return regex.numberOfMatches(in: source, range: NSRange(source.startIndex..., in: source))
    }

    /// Un `Form {` de SwiftUI (no `requiresApprovalForm`, `enum AccountForm`…).
    static let formPattern = #"(^|[^A-Za-z0-9_.])Form \{"#
    /// Una `Section` del sistema escrita a pelo.
    static let bareSectionPattern = #"(^|[^A-Za-z0-9_.])Section\s*(\{|\()"#

    /// Rutas relativas de los ficheros de `Yala/App/Views` con un `Form`.
    static func ficherosConForm() throws -> [String] {
        let views = root.appendingPathComponent("Yala/App/Views")
        guard let walker = FileManager.default.enumerator(at: views, includingPropertiesForKeys: nil) else { return [] }
        var found: [String] = []
        for case let url as URL in walker where url.pathExtension == "swift" {
            let source = try code(url)
            if matches(formPattern, in: source) > 0 {
                found.append(url.path.replacingOccurrences(of: root.path + "/", with: ""))
            }
        }
        return found.sorted()
    }

    @Test("El scan ve los editores de la 2.4 (control: si no los encuentra, no mide nada)")
    func elScanVeLosEditores() throws {
        let found = Set(try Self.ficherosConForm())
        let esperados = [
            "Yala/App/Views/Planning/Cuotas24/CompraEnCuotasEditorView.swift",
            "Yala/App/Views/Planning/Metas24/MetaEditorView.swift",
            "Yala/App/Views/Planning/Metas24/MetaHojas.swift",
            "Yala/App/Views/Planning/VentasEnCuotas24/VentaCuotasEditorView.swift",
            "Yala/App/Views/Planning/VentasEnCuotas24/VentaCobroSheet.swift",
            "Yala/App/Views/Compartido/PrestamosHojas.swift",
            "Yala/App/Views/Accounts/Conciliador/ConciliadorEditarFilaSheet.swift",
            "Yala/App/Views/Planning/Cuotas24/SaldoInicialEnCuotas/SaldoInicialEnCuotasView.swift",
        ]
        for path in esperados {
            #expect(found.contains(path), "El scan no encuentra el Form de \(path)")
        }
        for path in Self.exclusiones.keys {
            #expect(found.contains(path), "Exclusión muerta: \(path) ya no tiene Form; quítala de la lista")
        }
    }

    @Test("Todo Form con campos usa la pieza y ninguna Section a pelo")
    func todoFormUsaLaTarjeta() throws {
        let files = try Self.ficherosConForm().filter { Self.exclusiones[$0] == nil }
        #expect(!files.isEmpty)
        for path in files {
            let source = try Self.code(Self.root.appendingPathComponent(path))
            #expect(source.contains("YalaFormSection"),
                    "\(path) tiene un Form sin la tarjeta de Yala: usa YalaFormSection en sus secciones")
            #expect(Self.matches(Self.bareSectionPattern, in: source) == 0,
                    "\(path) tiene una Section a pelo: sus filas salen con el gris de iOS en Oscuro y Liquid Glass")
        }
    }

    @Test("La pieza pinta la tarjeta del tema en cada fila, sin material ni color nuevo")
    func laPiezaPintaLaTarjeta() throws {
        let source = try Self.code(Self.root.appendingPathComponent("Yala/App/DesignSystem/FondoFilaFormulario.swift"))
        #expect(source.contains(".listRowBackground(theme.card)"))
        #expect(source.contains("content.yalaFondoFila()"), "YalaFormSection no aplica el fondo a sus filas")
        #expect(!source.contains("Material"))
    }
}
