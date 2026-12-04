//
//  EnlacesLegalesPorIdiomaTests.swift
//  YalaTests
//
//  Pulido 2.3 (30-nov-2026), punto 5: cada idioma de la app abre una página de privacidad y términos que EXISTE. Desde
//  el lote Legal y privacidad de 2.3.1 (3-dic-2026), nl, pl, ja y zh-Hans abren la suya, y pt-PT la de Portugal: las
//  publicó 1.0 el 1-dic (medido con curl el 3-dic: 200; `/zh/` sigue en 404). Un idioma sin página cae al inglés.
//

import Foundation
import Testing
@testable import Yala

@Suite("Pulido 2.3 · privacidad y términos por idioma")
@MainActor
struct EnlacesLegalesPorIdiomaTests {

    /// Las páginas de la web de este mismo árbol (`Web/src/pages`), para que el prefijo no apunte a una que no existe.
    private static let paginas = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Web/src/pages")

    @Test(arguments: [
        ("es", ""), ("es-419", ""), ("es-AR", ""), ("es-ES", ""),
        ("en", "en/"), ("en-GB", "en/"),
        ("de", "de/"), ("fr", "fr/"), ("it", "it/"),
        ("pt", "pt/"), ("pt-BR", "pt/"), ("pt-PT", "pt-pt/"),
        ("ja", "ja/"), ("zh-Hans", "zh-Hans/"), ("nl", "nl/"), ("pl", "pl/"),
    ])
    func cadaIdiomaDeLaApp_abreSuPagina(idioma: String, esperado: String) {
        #expect(AppConstants.webLocalePath(forLocalization: idioma) == esperado)
    }

    @Test func elChino_vaAZhHans_yUnIdiomaSinPagina_alIngles() {
        #expect(AppConstants.webLocalePath(forLocalization: "zh") == "zh-Hans/")
        #expect(AppConstants.webLocalePath(forLocalization: "zh-Hans-CN") == "zh-Hans/")
        #expect(AppConstants.webLocalePath(forLocalization: "ko") == "en/")
    }

    @Test func todosLosIdiomasDelBundle_caenEnUnaPaginaQueExiste() throws {
        let idiomas = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(idiomas.count >= 16)
        for idioma in idiomas {
            let prefijo = AppConstants.webLocalePath(forLocalization: idioma)
            for pagina in ["privacy", "terms"] {
                let fichero = Self.paginas.appendingPathComponent("\(prefijo)\(pagina).astro")
                #expect(FileManager.default.fileExists(atPath: fichero.path), "\(idioma) → /\(prefijo)\(pagina) no existe en la web")
            }
        }
    }

    @Test func ningunIdiomaDeLaApp_caeAlInglesSiNoEsIngles() {
        for idioma in Bundle.main.localizations where idioma != "Base" && !idioma.hasPrefix("en") {
            #expect(AppConstants.webLocalePath(forLocalization: idioma) != "en/", "\(idioma) cae al inglés")
        }
    }

    @Test func sinIdioma_esLaRaiz() {
        #expect(AppConstants.webLocalePath(forLocalization: nil) == "")
    }

    @Test func lasURL_sinBarraFinal() {
        // Medido el 30-nov-2026: /privacy y /terms responden 200 sin redirección; la barra no se añade.
        #expect(!AppConstants.privacyURL.absoluteString.hasSuffix("/"))
        #expect(!AppConstants.termsURL.absoluteString.hasSuffix("/"))
    }
}
