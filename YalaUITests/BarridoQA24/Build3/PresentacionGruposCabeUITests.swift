//
//  PresentacionGruposCabeUITests.swift
//  YalaUITests
//
//  Barrido de 2.4 antes de la build 3 (card YAL-467), hallazgo arreglado: en la presentación de Grupos, Yala IA recortaba
//  el título en el iPhone SE. Ahora se esconde cuando no cabe. Aquí, con el texto de accesibilidad grande, que en el
//  iPhone 17 Pro tampoco deja sitio; con el de fábrica, sigue saliendo.
//

import XCTest

final class PresentacionGruposCabeUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func abrir(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(deeplink: "groups", groupsEducativo: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(app.buttons["groups_onboarding_close"].waitForExistence(timeout: 15))
        return app
    }

    private func mascota(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["groups_onboarding_mascota"].firstMatch
    }

    func test_conTextoDeFabrica_saleYalaIA() {
        XCTAssertTrue(mascota(abrir([])).waitForExistence(timeout: 5))
    }

    func test_siNoCabe_seEscondeYalaIA() {
        let app = abrir(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        XCTAssertFalse(mascota(app).waitForExistence(timeout: 3), "Sin sitio, Yala IA le quita espacio al título.")
        let foto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        foto.name = "presentacion-texto-grande"
        foto.lifetime = .keepAlways
        add(foto)
    }
}
