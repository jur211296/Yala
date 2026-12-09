//
//  VaciarDatosYNovedades5DicTests.swift
//  YalaTests
//
//  Lote de pruebas y pulido del 5-dic.
//  - Punto 5: «Vaciar datos» no borraba el día en que se cerró el aviso de IA de la Bandeja
//    (`bandejaIAAviso.dismissedAt`): tras vaciar, el aviso seguía escondido hasta 30 días. Ahora se va en los dos
//    borrados (el que conserva los ajustes y el que los resetea).
//  - Punto 6: 2.3.1 enseña las Novedades de 2.3 a quien llega de 2.2, y no a quien ya las vio en 2.3. Es lo decidido
//    (el 16-oct: se compara major.minor; el #1331 dejó «Novedades al actualizar a 2.3.x»). Aquí queda fijado.
//

import Foundation
import Testing

@testable import Yala

@Suite("Pruebas y pulido 5-dic · Vaciar datos borra el cierre del aviso de IA")
@MainActor
struct VaciarDatosBorraElCierreDelAvisoDeIATests {

    private static func aislado() throws -> UserDefaults {
        try #require(testDefaults(suiteName: "VaciarDatosAvisoIA.\(UUID().uuidString)"))
    }

    private static func conElAvisoCerrado() throws -> UserDefaults {
        let defaults = try aislado()
        BandejaIAAvisoLogic.recordDismissal(in: defaults, now: Date(timeIntervalSince1970: 1_780_000_000))
        // Control: el cierre quedó apuntado y esconde el aviso.
        #expect(BandejaIAAvisoLogic.dismissedAt(in: defaults) != nil)
        return defaults
    }

    @Test func elBorradoQueConservaLosAjustes_olvidaElCierre() throws {
        let defaults = try Self.conElAvisoCerrado()

        DataWipeService.removeRowDerivedKeys(from: defaults)

        #expect(BandejaIAAvisoLogic.dismissedAt(in: defaults) == nil, "El cierre del aviso sobrevivió a «Vaciar datos».")
        #expect(defaults.object(forKey: BandejaIAAvisoLogic.dismissedAtKey) == nil)
    }

    @Test func elBorradoQueReseteaLosAjustes_tambien() throws {
        let defaults = try Self.conElAvisoCerrado()

        DataWipeService.removeUserPreferenceKeys(from: defaults)

        #expect(defaults.object(forKey: BandejaIAAvisoLogic.dismissedAtKey) == nil)
    }

    @Test func trasVaciar_elAvisoVuelveAOfrecerse() throws {
        let defaults = try Self.conElAvisoCerrado()
        let now = Date(timeIntervalSince1970: 1_780_000_000 + 60)
        // Control: un minuto después del cierre, sin vaciar, no sale.
        #expect(!BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false,
                                          dismissedAt: BandejaIAAvisoLogic.dismissedAt(in: defaults), now: now))

        DataWipeService.removeRowDerivedKeys(from: defaults)

        #expect(BandejaIAAvisoLogic.shows(layerOn: true, hasCurrentConsent: false,
                                         dismissedAt: BandejaIAAvisoLogic.dismissedAt(in: defaults), now: now))
    }
}

@Suite("Pruebas y pulido 5-dic · Novedades de 2.3 en 2.3.1, una sola vez")
struct Novedades231UnaSolaVezTests {

    private func presents(current: String, lastSeen: String) -> Bool {
        WhatsNewLaunchLogic.shouldPresent(currentVersion: current, lastSeenVersion: lastSeen,
                                          hasFeatures: WhatsNewConfig.features(for: current) != nil)
    }

    @Test func quienLasVioEn23_noLasVuelveAVerEn231() {
        #expect(!presents(current: "2.3.1", lastSeen: "2.3"))
        #expect(!presents(current: "2.3.1", lastSeen: "2.3.0"))
    }

    @Test func quienLlegaDe22_lasVeEn231() {
        #expect(presents(current: "2.3.1", lastSeen: "2.2.4"))
        #expect(presents(current: "2.3.1", lastSeen: "2.2"))
    }

    @Test func las231SonLasDe23() throws {
        let de231 = try #require(WhatsNewConfig.features(for: "2.3.1"))
        let de23 = try #require(WhatsNewConfig.features(for: "2.3"))
        #expect(de231.map(\.title) == de23.map(\.title))
    }
}
