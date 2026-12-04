//
//  EnlacesLegalesPorIdiomaTests.swift
//  YalaTests
//
//  Pulido 2.3 (30-nov-2026), punto 5: cada idioma de la app abre una página de privacidad y términos que EXISTE. La web
//  solo tiene español (raíz), inglés, alemán, francés, italiano y portugués (medido con curl ese día: 200 directo, sin
//  redirección; ja/zh/nl/pl dan 404). Un idioma sin página cae al inglés.
//

import Foundation
import Testing
@testable import Yala

@Suite("Pulido 2.3 · privacidad y términos por idioma")
@MainActor
struct EnlacesLegalesPorIdiomaTests {

    /// Los prefijos que la web publica (`Web/`), medidos con curl el 30-nov-2026.
    private static let prefijosQueExisten: Set<String> = ["", "en/", "de/", "fr/", "it/", "pt/"]

    @Test(arguments: [
        ("es", ""), ("es-419", ""), ("es-AR", ""), ("es-ES", ""),
        ("en", "en/"), ("en-GB", "en/"),
        ("de", "de/"), ("fr", "fr/"), ("it", "it/"),
        ("pt", "pt/"), ("pt-BR", "pt/"), ("pt-PT", "pt/"),
        ("ja", "en/"), ("zh-Hans", "en/"), ("nl", "en/"), ("pl", "en/"),
    ])
    func cadaIdiomaDeLaApp_abreSuPagina(idioma: String, esperado: String) {
        #expect(AppConstants.webLocalePath(forLocalization: idioma) == esperado)
    }

    @Test func todosLosIdiomasDelBundle_caenEnUnaPaginaQueExiste() {
        let idiomas = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(!idiomas.isEmpty)
        for idioma in idiomas {
            let prefijo = AppConstants.webLocalePath(forLocalization: idioma)
            #expect(Self.prefijosQueExisten.contains(prefijo), "\(idioma) → \(prefijo)")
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
