//
//  AvisosDelBancoActivacionUITests.swift
//  YalaUITests
//
//  «Avisos del banco», encargo del 23-nov-2026. Entrar a mirar el BCP ya no lo pone en «Activos»: lo pone «Ya lo
//  configuré»; y uno activo se quita con «Quitar de Activos». Con el arreglo fuera, la primera vuelta a la lista ya
//  enseña el BCP en «Activos» y el caso cae. Desde 2.4 (Integraciones, parte 2) se recorre por la guía nueva: elegir y
//  salir no activa; «Listo, a probar» activa; «Quitar de Activos» sigue en la pantalla de la app.
//

import XCTest

final class AvisosDelBancoActivacionUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_enterDoesNotActivate_confirmActivates_removeDeactivates() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        // Integraciones 2.4 (parte 2): se elige la app en el primer paso de la guía; «Listo, a probar» hace lo que antes
        // hacía «Ya lo configuré»; quitarla sigue en la pantalla de la app («Cuenta para BCP»).
        app.openIntegracion("avisos")

        // 1. Entrar a mirar (elegir el BCP y salir) no lo activa.
        openGuide(app)
        let bcp = app.buttons["integracion_guia_choice_bcp"]
        XCTAssertTrue(bcp.waitForExistence(timeout: 10), "La guía no ofrece el BCP.")
        bcp.tap()
        app.buttons["integracion_guia_exit"].tap()
        XCTAssertTrue(app.buttons["integracion_start"].waitForExistence(timeout: 10), "«Salir» no volvió al detalle.")
        XCTAssertFalse(app.descendants(matching: .any)["integracion_app_toggle_bcp"].firstMatch.exists,
                       "Entrar a mirar el BCP lo activó.")

        // 2. Llegar a «Listo, a probar» lo activa.
        openGuide(app)
        XCTAssertTrue(bcp.waitForExistence(timeout: 10))
        bcp.tap()
        let escuchando = app.staticTexts["integracion_guia_listening"]
        for _ in 0..<9 where !escuchando.exists {
            app.buttons["integracion_guia_next"].tap()
            _ = escuchando.waitForExistence(timeout: 1)
        }
        XCTAssertTrue(escuchando.exists, "No se llegó a «Esperando tu primer gasto».")
        app.buttons["integracion_guia_later"].tap()
        let activa = app.descendants(matching: .any)["integracion_app_toggle_bcp"].firstMatch
        XCTAssertTrue(activa.waitForExistence(timeout: 10), "Tras «Listo, a probar» el BCP no está entre tus apps.")

        // 3. «Quitar de Activos» lo quita.
        let cuenta = app.buttons["integracion_app_account_bcp"]
        scrollTo(cuenta, in: app)
        cuenta.tap()
        let remove = app.buttons["bank_notice_deactivate"]
        scrollTo(remove, in: app)
        remove.tap()
        let quitar = app.alerts.buttons["Quitar"].firstMatch
        XCTAssertTrue(quitar.waitForExistence(timeout: 5), "No salió la confirmación de «Quitar de Activos».")
        quitar.tap()
        if app.buttons["bank_notice_deactivate"].waitForExistence(timeout: 2) { goBack(app) }
        XCTAssertTrue(activa.waitForNonExistence(timeout: 10), "Quitado, el BCP sigue entre tus apps.")
        app.terminate()
    }

    // MARK: - Ayudantes

    /// «Empezar» (o «Seguir donde quedaste») del detalle de Avisos de apps abre la guía nueva.
    private func openGuide(_ app: XCUIApplication) {
        let candidates = ["integracion_start", "integracion_steps_again"].map { app.buttons[$0] }
        let start = candidates.first { $0.waitForExistence(timeout: 3) } ?? candidates[0]
        scrollTo(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_avisos"].firstMatch.waitForExistence(timeout: 10),
                      "No se abrió la guía de Avisos de apps.")
    }

    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var scrolls = 0
        while !(element.exists && element.isHittable) && scrolls < 12 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "No apareció \(element.identifier).")
    }

    /// Atrás con el gesto del borde: la pantalla del banco usa el «‹» del sistema dentro de la hoja de Ajustes.
    private func goBack(_ app: XCUIApplication) {
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
    }
}
