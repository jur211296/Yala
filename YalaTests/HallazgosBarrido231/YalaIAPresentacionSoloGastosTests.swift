//
//  YalaIAPresentacionSoloGastosTests.swift
//  YalaTests
//
//  H1 del barrido de 2.3.1 (card `tablero-yala-ia-con-solo-gastos-la-presentacion-b8ca`). Con «Solo gastos», el estilo
//  «Equilibrado» de la presentación de Yala IA ofrecía «Mira tanto los gastos como los ingresos por igual» y enseñaba
//  «Tus ingresos cubren los gastos del mes». Ahora, con el modo, descripción y vista previa salen de
//  `YalaIASoloGastos.strings` y no nombran ingresos en ningún idioma. Sin el modo, los textos de siempre.
//

import Foundation
import Testing
@testable import Yala

@Suite("Yala IA con «Solo gastos»: la presentación no habla de ingresos")
struct YalaIAPresentacionSoloGastosTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static let keys = [
        "yalaIASoloGastos.focusBalancedDescription",
        "yalaIASoloGastos.focusBalancedQuote",
    ]

    /// Cómo se dice «ingreso» (y su familia) en cada idioma de la app. Lo que la persona con el modo no ve.
    private static let incomeWords: [String: [String]] = [
        "es": ["ingreso", "sueldo", "salario"], "en": ["income", "salary", "earn"],
        "de": ["einnahme", "einkommen", "gehalt"], "fr": ["revenu", "salaire"],
        "it": ["entrat", "stipendio", "reddit"], "ja": ["収入", "給料"], "nl": ["inkomst", "salaris"],
        "pl": ["przych", "dochod", "pensj"], "pt": ["receita", "salário", "rendimento"], "zh": ["收入", "工资"],
    ]

    private static var lprojs: [URL] {
        get throws {
            let resources = root.appendingPathComponent("Yala/Resources")
            return try FileManager.default.contentsOfDirectory(at: resources, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "lproj" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
    }

    private static func table(in lproj: URL) throws -> [String: String] {
        let url = lproj.appendingPathComponent("YalaIASoloGastos.strings")
        let data = try Data(contentsOf: url)
        return try #require(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String],
            "\(lproj.lastPathComponent): la tabla no se lee")
    }

    @Test func losDieciseisIdiomasTienenLasDosClaves() throws {
        let all = try Self.lprojs
        #expect(all.count == 16)
        for lproj in all {
            let table = try Self.table(in: lproj)
            #expect(Set(table.keys) == Set(Self.keys), "\(lproj.lastPathComponent): claves distintas")
            for key in Self.keys {
                #expect(!(table[key] ?? "").trimmingCharacters(in: .whitespaces).isEmpty, "\(lproj.lastPathComponent) \(key)")
            }
        }
    }

    @Test func ningunIdiomaNombraIngresos() throws {
        for lproj in try Self.lprojs {
            let code = lproj.deletingPathExtension().lastPathComponent
            let base = String(code.prefix(2))
            let words = try #require(Self.incomeWords[base], "falta la lista de \(code)")
            for (key, value) in try Self.table(in: lproj) {
                let lower = value.lowercased()
                for word in words {
                    #expect(!lower.contains(word), "\(code) \(key) nombra «\(word)»: \(value)")
                }
            }
        }
    }

    /// Control del test anterior: los textos de siempre SÍ nombran ingresos, así que la lista de palabras los caza.
    @Test func control_losTextosDeSiempreSiNombranIngresos() throws {
        for lproj in try Self.lprojs {
            let code = lproj.deletingPathExtension().lastPathComponent
            let words = try #require(Self.incomeWords[String(code.prefix(2))])
            let source = try String(contentsOf: lproj.appendingPathComponent("Localizable.strings"), encoding: .utf8)
            let line = try #require(
                source.split(separator: "\n").first { $0.hasPrefix("\"yalaAI.onboarding.step4.focusBalancedQuote\"") })
            #expect(words.contains { line.lowercased().contains($0) }, "\(code): el control no caza «\(line)»")
        }
    }

    @Test func elLectorEncuentraLosTextos() {
        #expect(YalaIASoloGastosTexto.focusBalancedDescription != "yalaIASoloGastos.focusBalancedDescription")
        #expect(YalaIASoloGastosTexto.focusBalancedQuote != "yalaIASoloGastos.focusBalancedQuote")
    }

    // MARK: - Cableado

    private static var form: String {
        get throws {
            let source = try String(
                contentsOf: root.appendingPathComponent("Yala/App/Views/Chat/YalaAIPersonalizeForm.swift"), encoding: .utf8)
            return source.split(separator: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.hasPrefix("//") }
                .joined(separator: " ")
        }
    }

    /// Con el modo, «Equilibrado» toma los textos sin ingresos en la vista previa y en la descripción; sin él, los de
    /// siempre. Si vuelve el texto de ingresos con el modo encendido, esto se pone rojo.
    @Test func conElModo_equilibradoUsaLosTextosSinIngresos() throws {
        let form = try Self.form
        #expect(form.contains(
            "case .balanced: return appPreferences.expensesOnlyMode ? YalaIASoloGastosTexto.focusBalancedQuote "
            + ": L10n.YalaAI.Onboarding.step4FocusBalancedQuote"))
        #expect(form.contains(
            "case .balanced: return appPreferences.expensesOnlyMode ? YalaIASoloGastosTexto.focusBalancedDescription "
            + ": L10n.YalaAI.Onboarding.step4FocusBalancedDescription"))
        #expect(!form.contains("case .balanced: return L10n.YalaAI.Onboarding.step4FocusBalanced"))
    }
}
