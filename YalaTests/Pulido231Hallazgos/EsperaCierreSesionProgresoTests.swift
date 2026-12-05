//
//  EsperaCierreSesionProgresoTests.swift
//  YalaTests
//
//  Pulido 2.3.1, punto 2: el aviso «Un momento más» dice qué pasa, que no se pierde nada y cuántos cambios faltan.
//  No acorta la espera: el cierre sigue esperando a que todo suba.
//

import Foundation
import Testing

@testable import Yala

struct EsperaCierreSesionProgresoTests {

    @Test func unaCifraContada_seEnsena() {
        #expect(CloudSignOutFlowLogic.transientProgressCount(1) == 1)
        #expect(CloudSignOutFlowLogic.transientProgressCount(342) == 342)
    }

    @Test func ceroONoContado_noSeEnsena() {
        #expect(CloudSignOutFlowLogic.transientProgressCount(0) == nil)
        #expect(CloudSignOutFlowLogic.transientProgressCount(Int.max) == nil)
        #expect(CloudSignOutFlowLogic.transientProgressCount(-1) == nil)
    }

    /// El texto ya no promete «unos segundos» (la espera medida en el barrido fue de ~2,5 min) y dice que no se pierde nada.
    @Test func elTexto_noPrometeSegundos_enNingunIdioma() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let locales = ["es-419", "es", "es-ES", "es-AR", "en", "en-GB", "pt-BR", "pt", "pt-PT",
                       "de", "fr", "it", "ja", "nl", "pl", "zh-Hans"]
        for locale in locales {
            let url = root.appendingPathComponent("Yala/Resources/\(locale).lproj/Localizable.strings")
            let table = try #require(NSDictionary(contentsOf: url) as? [String: String], "\(locale)")
            let message = try #require(table["settings.signOutPendingMessage"], "\(locale) sin el texto")
            let progress = try #require(table["settings.signOutPendingProgress"], "\(locale) sin la cifra")
            #expect(progress.contains("%d"), "\(locale): la cifra no lleva %d")
            for promise in ["unos segundos", "few seconds", "alguns segundos", "ein paar Sekunden", "quelques secondes",
                            "qualche secondo", "数秒"] {
                #expect(!message.contains(promise), "\(locale) promete segundos: \(message)")
            }
        }
    }

    /// El aviso de Ajustes lee la cifra de la fase del cierre, no un texto fijo.
    @Test func ajustes_pintaLaCifraDeLaFase() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent("Yala/App/Views/Profile/ProfileView.swift"),
                                encoding: .utf8)
        #expect(source.contains("Text(signOutPendingMessage)"))
        #expect(source.contains("guard case .blocked(let pending, .transient) = signOutCoordinator.phase"))
        #expect(source.contains("CloudSignOutFlowLogic.transientProgressCount(pending)"))
        #expect(!source.contains("Text(L10n.Settings.signOutPendingMessage)"))
    }
}
