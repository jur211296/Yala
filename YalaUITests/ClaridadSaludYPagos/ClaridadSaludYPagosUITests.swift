//
//  ClaridadSaludYPagosUITests.swift
//  YalaUITests
//
//  Encargo «Claridad en Salud financiera y pagos» (6-dic-2026): la hoja de Salud financiera explica por qué la parte de
//  presupuestos aún no cuenta, y lo que se enciende en «Configurar Panel» con Primeros pasos a medias sale enseguida.
//

import XCTest

final class ClaridadSaludYPagosUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Presupuestos creados este mes con la nota mirando un período anterior: la frase dice por qué y desde cuándo, y la
    /// cápsula ya no dice «Sin datos».
    func test_hoja_presupuestosQueAunNoCuentan_lleganConSuMotivo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", extraArguments: ["-uitest-salud-estado", "nuevo"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let card = app.buttons["panel_health_compact"]
        XCTAssertTrue(card.waitForExistence(timeout: 30), "La nota de salud no sale en el Panel.")
        card.tap()

        let frase = app.descendants(matching: .any)["health_budgets_not_yet"].firstMatch
        XCTAssertTrue(frase.waitForExistence(timeout: 15), "Falta la frase de por qué aún no cuenta.")
        let capsula = app.descendants(matching: .any)["health_capsule_presupuestos"].firstMatch
        XCTAssertTrue(capsula.waitForExistence(timeout: 5))
        XCTAssertFalse(capsula.label.contains("Sin datos"), "La cápsula sigue diciendo «Sin datos»: \(capsula.label)")
    }

    /// Con el mazo en el paso 3, Tendencias está oculta por el Panel progresivo. Encenderla en «Configurar Panel» la
    /// enseña al cerrar, sin terminar Primeros pasos.
    func test_configurarPanel_conElMazoAMedias_loEncendidoSaleYa() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "cuenta-con-movimientos", extraArguments: [
            "-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-setup-deck-at", "3"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")

        let seccion = app.descendants(matching: .any)["panel_section_tendencias"].firstMatch
        XCTAssertFalse(seccion.waitForExistence(timeout: 3), "Con el mazo a medias Tendencias no debería verse aún.")

        let config = app.buttons["panel_sections_config"].firstMatch
        XCTAssertTrue(config.waitForExistence(timeout: 20))
        config.tap()
        let toggle = app.switches["panel_section_toggle_tendencias"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0", "El interruptor debe decir lo que el Panel enseña: apagado.")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        app.buttons["toolbar_save_button"].firstMatch.tap()

        XCTAssertTrue(seccion.waitForExistence(timeout: 10), "Tendencias no salió tras encenderla.")
    }
}
