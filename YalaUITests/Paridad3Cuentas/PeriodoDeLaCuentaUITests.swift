//
//  PeriodoDeLaCuentaUITests.swift
//  YalaUITests
//
//  El período de la hoja de una cuenta (CTA-39, YAL-869): abre en el del Panel, se cambia ahí y el Panel sigue en el suyo. Seed
//  `tarjeta-corte`, con el Panel en «Últimos 30 días».
//

import XCTest

final class PeriodoDeLaCuentaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func pildora(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["account_detail_period"].firstMatch
    }

    func test_laHojaCambiaDePeriodo_yElPanelSigueEnElSuyo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "tarjeta-corte", extraArguments: ["-defaultPeriod", "last30Days"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 5) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let delPanel = app.buttons["period_menu"].firstMatch.label
        primera.tap()

        XCTAssertTrue(pildora(app).waitForExistence(timeout: 8), "La hoja no trae el selector de período.")
        XCTAssertEqual(pildora(app).label, delPanel, "La hoja abre en el período del Panel.")
        captura(app, "despues-iphone-cuenta-periodo")

        pildora(app).tap()
        // El menú, por su sitio en la lista: «Este año» va tras el mes pasado (`DetailPeriod.allCases`).
        let esteAnio = app.buttons.matching(NSPredicate(format: "label IN %@", ["Este año", "This year", "This Year"])).firstMatch
        XCTAssertTrue(esteAnio.waitForExistence(timeout: 5), "El menú no abrió.")
        esteAnio.tap()
        let cambio = expectation(for: NSPredicate(format: "label != %@", delPanel), evaluatedWith: pildora(app))
        wait(for: [cambio], timeout: 5)
        captura(app, "despues-iphone-cuenta-este-anio")

        app.buttons["account_detail_close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["period_menu"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["period_menu"].firstMatch.label, delPanel, "Cambiar la hoja no mueve el Panel.")
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }
}
