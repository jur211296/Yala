//
//  Novedades23CincoTarjetasTests.swift
//  YalaTests
//
//  Decisión de Jürgen del 4-dic-2026: la hoja de Novedades de 2.3.x queda con cinco tarjetas, en este orden y sin la
//  del iPhone Duo. La quinta, «Y mucho más», junta la nota de salud, los gastos hormiga y el ojo del Panel.
//

import Foundation
import Testing

@testable import Yala

@Suite("Novedades 2.3 · cinco tarjetas en su orden")
struct Novedades23CincoTarjetasTests {

    @Test("Las claves son las cinco pedidas, en su orden")
    func claves_sonLasCincoEnSuOrden() {
        #expect(L10n.Novedades23.claves == ["cards", "groups", "planning", "records", "more"])
    }

    @Test("La hoja pinta las cinco tarjetas en el orden de las claves")
    func hoja_sigueElOrdenDeLasClaves() throws {
        let features = try #require(WhatsNewConfig.features(for: "2.3.1"))
        #expect(features.map(\.title) == L10n.Novedades23.claves.map(L10n.Novedades23.titulo))
        #expect(features.map(\.description) == L10n.Novedades23.claves.map(L10n.Novedades23.descripcion))
        #expect(features.last?.icon == "sparkles")
    }

    @Test("Las cuatro tarjetas que salen ya no están en ningún idioma", arguments: Novedades23Tests.locales)
    func tarjetasRetiradas_noQuedanEnLosStrings(_ locale: String) throws {
        let strings = try Novedades23Tests.keys("Novedades23", locale)
        for clave in ["duo", "health", "ant", "hide"] {
            #expect(strings["novedades23.\(clave).title"] == nil, "\(locale): sigue «\(clave)»")
        }
        #expect(strings["novedades23.more.title"]?.isEmpty == false, "\(locale): falta «Y mucho más»")
    }

    @Test("«Y mucho más» en es-419 dice el texto pedido")
    func masTarjeta_esLaPedida() throws {
        let strings = try Novedades23Tests.keys("Novedades23", "es-419")
        #expect(strings["novedades23.more.title"] == "Y mucho más")
        #expect(strings["novedades23.more.description"] == "Tu nota de salud mira cuánto te queda de lo que entra, "
                + "ves cuánto suman tus gastos hormiga y puedes ocultar tus montos con el ojo del Panel. Además, cientos "
                + "de mejoras para que Yala vaya más rápido y sin trabas.")
    }
}
