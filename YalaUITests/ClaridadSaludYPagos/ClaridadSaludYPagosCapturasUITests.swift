//
//  ClaridadSaludYPagosCapturasUITests.swift
//  YalaUITests
//
//  Capturas de antes y después del encargo «Claridad en Salud financiera y pagos» (6-dic-2026): la hoja de Salud
//  financiera con presupuestos que aún no cuentan, el widget de Pagos planificados con el Panel en «Mes pasado» y
//  «Configurar Panel» con Primeros pasos a medias. No fija nada. Se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`
//  y `TEST_RUNNER_CAPTURA_PREFIJO=antes|despues`; sin la carpeta, se salta.
//

import XCTest

final class ClaridadSaludYPagosCapturasUITests: XCTestCase {

    private var folder: String?
    private var prefijo = "despues"

    override func setUpWithError() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        folder = env["CAPTURA_DIR"]
        prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    func test_1_hojaConPresupuestosQueAunNoCuentan() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", extraArguments: ["-uitest-salud-estado", "nuevo"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let card = app.buttons["panel_health_compact"]
        XCTAssertTrue(card.waitForExistence(timeout: 30), "La nota de salud no sale en el Panel.")
        card.tap()
        _ = app.descendants(matching: .any)["health_section_presupuestos"].waitForExistence(timeout: 15)
        pause(1)
        shot(app, "\(prefijo)-1-salud")
        let scroll = app.scrollViews.element(boundBy: app.scrollViews.count - 1)
        scroll.swipeUp(velocity: .slow)
        pause(0.8)
        shot(app, "\(prefijo)-1-salud-2")
    }

    func test_3_widgetDePagosConMesPasado() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: ["-defaultPeriod", "lastMonth"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let widget = app.descendants(matching: .any)["panel_scheduled_card"].firstMatch
        for _ in 0..<12 where !(widget.exists && widget.isHittable) {
            app.swipeUp(velocity: .slow)
        }
        pause(1)
        shot(app, "\(prefijo)-3-widget")
    }

    func test_4_configurarPanelConPrimerosPasosAMedias() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "cuenta-con-movimientos", extraArguments: [
            "-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-setup-deck-at", "3"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let config = app.buttons["panel_sections_config"].firstMatch
        XCTAssertTrue(config.waitForExistence(timeout: 20))
        config.tap()
        let toggle = app.switches["panel_section_toggle_tendencias"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        pause(0.8)
        shot(app, "\(prefijo)-4-configurar")
        if (toggle.value as? String) == "0" {
            toggle.switches.firstMatch.tap()
        } else {
            // Antes del arreglo el interruptor ya sale encendido: se apaga y se vuelve a encender.
            toggle.switches.firstMatch.tap()
            pause(0.5)
            toggle.switches.firstMatch.tap()
        }
        pause(0.8)
        app.buttons["toolbar_save_button"].firstMatch.tap()
        pause(1.2)
        shot(app, "\(prefijo)-4-panel")
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }
}
