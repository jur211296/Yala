//
//  GastosEjemploIAIdiomaTests.swift
//  YalaTests
//
//  Los dos gastos de ejemplo que la IA deja en la Bandeja de la semilla («Almuerzo equipo», «Taxi aeropuerto») salían en
//  español con la app en cualquier idioma: se vio al grabar la vista previa 2.3 en inglés. Ahora leen el texto del idioma
//  de la app. En español no cambian, porque las pruebas de interfaz corren fijas en español y buscan la fila por ese texto.
//

import Foundation
import Testing
@testable import Yala

@Suite(.serialized, .appLanguageStateIsolated)
struct GastosEjemploIAIdiomaTests {

    /// Todos los idiomas con `Localizable.strings` propio.
    static let languages = ["de", "en", "en-GB", "es", "es-419", "es-AR", "es-ES", "fr", "it", "ja", "nl", "pl",
                            "pt", "pt-BR", "pt-PT", "zh-Hans"]
    static let spanish = ["es", "es-419", "es-AR", "es-ES"]

    private func text(_ key: String, _ language: String) throws -> String {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"), "Falta \(language).lproj")
        let bundle = try #require(Bundle(path: path))
        let value = NSLocalizedString(key, bundle: bundle, value: "__MISSING__", comment: "")
        #expect(value != "__MISSING__", "Falta \(key) en \(language)")
        return value
    }

    @Test("Cada idioma tiene sus dos gastos de ejemplo, y fuera del español no son los del español",
          arguments: languages)
    func cadaIdiomaTieneLosSuyos(_ language: String) throws {
        let lunch = try text("devseed.drafts.teamLunch", language)
        let taxi = try text("devseed.drafts.airportTaxi", language)
        if Self.spanish.contains(language) {
            // Las pruebas de interfaz buscan `inbox_draft_row_Almuerzo equipo`: en español no puede cambiar.
            #expect(lunch == "Almuerzo equipo")
            #expect(taxi == "Taxi aeropuerto")
        } else {
            #expect(lunch != "Almuerzo equipo", "\(language) enseña el almuerzo en español")
            #expect(taxi != "Taxi aeropuerto", "\(language) enseña el taxi en español")
        }
    }

    @Test("La semilla lee el idioma de la app: en inglés apunta «Team lunch» y «Airport taxi»")
    func laSemillaSigueElIdiomaDeLaApp() {
        LanguageManager.overrideLanguage = "en"
        #expect(DevSeedDrafts.draftNoteA == "Team lunch")
        #expect(DevSeedDrafts.draftNoteB == "Airport taxi")

        LanguageManager.overrideLanguage = "es"
        #expect(DevSeedDrafts.draftNoteA == "Almuerzo equipo")
        #expect(DevSeedDrafts.draftNoteB == "Taxi aeropuerto")
    }

    @Test("pt-PT dice «equipa», no el «equipe» de Brasil")
    func ptPTUsaSuPropioTexto() {
        LanguageManager.overrideLanguage = "pt-PT"
        #expect(DevSeedDrafts.draftNoteA == "Almoço de equipa")
        #expect(DevSeedDrafts.draftNoteB == "Táxi para o aeroporto")
    }
}
