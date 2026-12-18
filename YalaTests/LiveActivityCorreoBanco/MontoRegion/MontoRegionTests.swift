//
//  MontoRegionTests.swift
//  YalaTests
//
//  YAL-600: el monto de la tarjeta del correo del banco con los separadores de la región del iPhone, como Apple Pay. La app
//  manda la región en la plantilla y el servidor formatea con ella (`gateway/src/mail/liveactivityCorreo/contrato.ts`).
//  Los casos de paridad son los mismos que `gateway/test/liveactivity-correo.test.ts` («el monto según la región»): si
//  cambia uno, cambia el otro.
//

import Foundation
import Testing
@testable import Yala

@MainActor
struct MontoRegionTests {

    private typealias L = LiveActivities24Logica

    // MARK: - Paridad con el servidor

    /// es_ES no agrupa los miles con cuatro cifras (CLDR, dos cifras mínimas): «1255», en la app y en el servidor.
    @Test(arguments: [
        (1_254.90, "EUR", "EUR", "es_ES", "1255"),
        (12_480.00, "EUR", "EUR", "es_ES", "12.480"),
        (954.50, "EUR", "EUR", "de_DE", "954,50"),
        (1_254.90, "EUR", "EUR", "de_DE", "1.255"),
        (1_254.90, "USD", "EUR", "de_DE", "USD 1.255"),
        (1_254.90, "PEN", "PEN", "es_PE", "1,255"),
        (1_254.90, "EUR", "EUR", "en_US", "1,255"),
    ])
    func elMontoCorto_esElMismoQueArmaElServidor(valor: Double, moneda: String, principal: String, locale: String,
                                                  esperado: String) {
        #expect(L.montoCompacto(valor, moneda: moneda, principal: principal, locale: Locale(identifier: locale)) == esperado)
    }

    // MARK: - La plantilla lleva la región

    @Test func laPlantilla_llevaLaRegionDeLosNumeros() throws {
        let cuerpo = LiveActivities24Correo.cuerpoDeInicio(
            token: "aa11", sandbox: true, mascota: true, moneda: "EUR", resolution: try idiomaCorreoBanco("es"),
            localeNumeros: "de_DE")
        let plantilla = try #require(cuerpo["plantilla"] as? [String: Any])
        #expect(plantilla["localeNumeros"] as? String == "de_DE")
        #expect(plantilla["monedaPrincipal"] as? String == "EUR")
    }

    @Test func porDefecto_laRegionEsLaDelIPhone() throws {
        let cuerpo = LiveActivities24Correo.cuerpoDeInicio(
            token: "aa11", sandbox: true, mascota: true, moneda: "EUR", resolution: try idiomaCorreoBanco("es"))
        let plantilla = try #require(cuerpo["plantilla"] as? [String: Any])
        #expect(plantilla["localeNumeros"] as? String == Locale.current.identifier)
    }

    /// Cambiar la región en Ajustes vuelve a registrar: si no, el servidor seguiría con los separadores de antes.
    @Test func cambiarLaRegion_cambiaLaFirma() throws {
        func firma(_ locale: String) throws -> String {
            try #require(LiveActivities24Correo.firma(LiveActivities24Correo.cuerpoDeInicio(
                token: "aa11", sandbox: true, mascota: true, moneda: "EUR", resolution: try idiomaCorreoBanco("es"),
                localeNumeros: locale)))
        }
        #expect(try firma("de_DE") == (try firma("de_DE")))
        #expect(try firma("de_DE") != (try firma("es_ES")))
    }
}
