//
//  Integraciones24UITests.swift
//  YalaUITests
//
//  Integraciones 2.4 (parte 1): Preferencias › Integraciones › detalle, «Empezar» abre la guía de hoy, pausar y
//  reanudar una app de Avisos y Apple Pay, y apagar una IA pide confirmación. Los datos los siembra
//  `IntegracionesSemillaUITest` en un almacén aparte (`-uitest-integraciones`), sin tocar el App Group real.
//

import XCTest

final class Integraciones24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-integraciones"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func chip(_ app: XCUIApplication, _ kind: String) -> XCUIElement {
        app.descendants(matching: .any)["integraciones_chip_\(kind)"].firstMatch
    }

    private func waitLabel(_ element: XCUIElement, contains text: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        return XCTWaiter().wait(for: [expectation(for: predicate, evaluatedWith: element)], timeout: timeout) == .completed
    }

    private func back(_ app: XCUIApplication) {
        let button = app.buttons.matching(NSPredicate(format: "label IN %@", ["Atrás", "Back"])).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Falta «Atrás».")
        button.tap()
    }

    func test_preferencias_integraciones_listaConChipsSinInterruptores() {
        let app = launch()
        app.openIntegraciones()
        for kind in ["avisos", "applePay", "correos", "siri", "claude", "chatgpt", "grok"] {
            XCTAssertTrue(app.buttons["integraciones_row_\(kind)"].exists, "Falta la fila \(kind).")
        }
        XCTAssertEqual(app.switches.count, 0, "La lista de Integraciones no lleva interruptores.")
        XCTAssertTrue(waitLabel(chip(app, "avisos"), contains: "Sin conectar"))
        XCTAssertTrue(waitLabel(chip(app, "siri"), contains: "Listo"))
        XCTAssertTrue(waitLabel(chip(app, "correos"), contains: "Necesita tu cuenta"),
                      "Sin cuenta de Yala, Correos lo dice.")
        XCTAssertTrue(waitLabel(chip(app, "claude"), contains: "Necesita tu cuenta"))
        XCTAssertTrue(app.descendants(matching: .any)["integraciones_lock"].firstMatch.exists, "Falta el candado.")
    }

    func test_ayuda_explicaCadaIntegracion() {
        let app = launch()
        app.openIntegraciones()
        app.buttons["integraciones_help"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["integraciones_help_avisos"].firstMatch.waitForExistence(timeout: 5))
        for id in ["applePay", "correos", "siri", "ia"] {
            let section = app.descendants(matching: .any)["integraciones_help_\(id)"].firstMatch
            var swipes = 0
            while !section.exists && swipes < 4 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(section.exists, "La hoja «?» no explica \(id).")
        }
        app.buttons["integraciones_help_done"].tap()
    }

    func test_sinConectar_empezarAbreLaGuiaDeHoy() {
        let app = launch()
        app.openIntegracion("avisos")
        XCTAssertTrue(app.buttons["integracion_start"].waitForExistence(timeout: 5), "Sin conectar, falta «Empezar».")
        app.buttons["integracion_start"].tap()
        // Integraciones 2.4 (parte 2): «Empezar» abre la guía nueva de un paso por pantalla (antes, la pantalla vieja).
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_avisos"].firstMatch.waitForExistence(timeout: 10),
                      "«Empezar» no abrió la guía de Avisos de apps.")
    }

    func test_sinCuenta_correosDicePorQue() {
        let app = launch()
        app.openIntegracion("correos")
        XCTAssertTrue(app.descendants(matching: .any)["integracion_needs_account"].firstMatch.waitForExistence(timeout: 5),
                      "Sin cuenta, el detalle de Correos tiene que decir por qué.")
        XCTAssertFalse(app.buttons["integracion_start"].exists, "Sin cuenta no hay «Empezar».")
    }

    func test_avisos_pausarYReanudarUnaApp() {
        let app = launch(["-uitest-integraciones-avisos", "yape,bcp"])
        app.openIntegraciones()
        XCTAssertTrue(waitLabel(chip(app, "avisos"), contains: "2 apps"))
        app.buttons["integraciones_row_avisos"].tap()
        let yape = app.switches["integracion_app_toggle_yape"]
        XCTAssertTrue(yape.waitForExistence(timeout: 5), "Falta el interruptor de Yape dentro del detalle.")
        XCTAssertEqual(yape.value as? String, "1")
        yape.switches.firstMatch.tap()
        XCTAssertTrue(waitLabel(yape, contains: "En pausa"), "Pausada, la fila de Yape lo dice.")
        XCTAssertEqual(yape.value as? String, "0")
        XCTAssertEqual(app.switches["integracion_app_toggle_bcp"].value as? String, "1", "Cada app se pausa sola.")
        yape.switches.firstMatch.tap()
        XCTAssertEqual(yape.value as? String, "1")
        back(app)
        XCTAssertTrue(waitLabel(chip(app, "avisos"), contains: "2 apps"))
    }

    func test_avisos_todasEnPausa_elChipDiceEnPausa() {
        let app = launch(["-uitest-integraciones-avisos", "yape"])
        app.openIntegracion("avisos")
        let yape = app.switches["integracion_app_toggle_yape"]
        XCTAssertTrue(yape.waitForExistence(timeout: 5))
        yape.switches.firstMatch.tap()
        back(app)
        XCTAssertTrue(waitLabel(chip(app, "avisos"), contains: "En pausa"))
    }

    func test_applePay_pausarYReanudar() {
        let app = launch(["-uitest-integraciones-applepay", "YES"])
        app.openIntegraciones()
        XCTAssertTrue(waitLabel(chip(app, "applePay"), contains: "Conectado"))
        app.buttons["integraciones_row_applePay"].tap()
        let toggle = app.switches["integracion_applepay_toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Falta el interruptor de Apple Pay dentro del detalle.")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        back(app)
        XCTAssertTrue(waitLabel(chip(app, "applePay"), contains: "En pausa"))
        app.buttons["integraciones_row_applePay"].tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1")
    }

    func test_ia_apagarPideConfirmacion_yCancelarLaDejaConectada() {
        let app = launch(["-uitest-conecta-tu-ia-demo"])
        app.openIntegraciones()
        XCTAssertTrue(waitLabel(chip(app, "claude"), contains: "Conectado", timeout: 10))
        app.buttons["integraciones_row_claude"].tap()
        let toggle = app.switches["integracion_ia_toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Conectada, la IA lleva su interruptor dentro.")
        toggle.switches.firstMatch.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Apagar una IA tiene que pedir confirmación.")
        alert.buttons["Cancelar"].firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "1", "Al cancelar sigue conectada.")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Desconectar"].firstMatch.tap()
        back(app)
        XCTAssertTrue(waitLabel(chip(app, "claude"), contains: "Sin conectar", timeout: 10),
                      "Desconectada desde Yala, no pide «Vuelve a conectar».")
    }
}
