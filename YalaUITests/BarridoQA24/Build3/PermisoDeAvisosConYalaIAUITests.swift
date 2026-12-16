//
//  PermisoDeAvisosConYalaIAUITests.swift
//  YalaUITests
//
//  Barrido de 2.4 antes de la build 3 (card YAL-467): la hoja «¿Te aviso cuando importe?» que sale antes del diálogo de
//  iOS (pieza 4 de la mascota, YAL-450), vista en el primer presupuesto. Las dos salidas siguen el flujo: «Ahora no» y
//  «Activar avisos». La regla la fija `MascotaAvisosTests`; aquí se comprueba que la hoja se monta y que el paso
//  siguiente llega después de cerrarla. Con `-uitest-mascota-permiso` no se pregunta a iOS.
//

import XCTest

final class PermisoDeAvisosConYalaIAUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func adjuntar(_ nombre: String) {
        let foto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func tocar(_ app: XCUIApplication, _ id: String) {
        let destino = elemento(app, id)
        XCTAssertTrue(destino.waitForExistence(timeout: 10), "No apareció «\(id)».")
        _ = app.waitForSettledLayout(of: destino)
        destino.tap()
    }

    /// Primer presupuesto hasta «¿Te aviso?», con «al llegar al 100 %» elegido: sale la hoja de Yala IA.
    private func abrirLaHoja() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "cuenta-con-movimientos", extraArguments: [
            "-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-mascota-permiso",
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        for id in ["setup_deck_current", "first_budget_start", "first_budget_scope_all", "first_budget_period_monthly",
                   "first_budget_limit"] { tocar(app, id) }
        elemento(app, "first_budget_limit").typeText("600")
        for id in ["first_budget_limit_send", "first_budget_name_yes", "first_budget_alert_100"] { tocar(app, id) }
        XCTAssertTrue(elemento(app, "mascota_permiso_titulo").waitForExistence(timeout: 10),
                      "Al pedir un aviso con iOS sin preguntar no sale la hoja de Yala IA.")
        return app
    }

    private func sigueEnLaPreguntaDelPanel(_ app: XCUIApplication) {
        XCTAssertTrue(elemento(app, "mascota_permiso_titulo").waitForNonExistence(timeout: 5), "La hoja no se cerró.")
        let siguiente = elemento(app, "first_budget_panel_yes")
        XCTAssertTrue(siguiente.waitForExistence(timeout: 10), "Al cerrar la hoja, el flujo no sigue.")
        XCTAssertTrue(siguiente.waitForHittable(timeout: 5), "La pregunta siguiente queda tapada.")
    }

    func test_ahoraNo_cierraYSigue() {
        let app = abrirLaHoja()
        adjuntar("permiso-1-hoja")
        tocar(app, "mascota_permiso_ahora_no")
        sigueEnLaPreguntaDelPanel(app)
        adjuntar("permiso-2-ahora-no-sigue")
    }

    func test_activarAvisos_cierraYSigue() {
        let app = abrirLaHoja()
        tocar(app, "mascota_permiso_activar")
        sigueEnLaPreguntaDelPanel(app)
    }
}
