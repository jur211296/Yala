//
//  PresupuestosEnElPanelAsistenteUITests.swift
//  YalaUITests / LoteAjustes231
//
//  Lote de ajustes 2.3.1 (7-dic-2026): crear un presupuesto desde «Presupuestos en el Panel» (la antigua Ajustes ›
//  Presupuestos, que se abre desde «Configurar Panel») abre el asistente por pasos, el mismo de Planificación, y no el
//  formulario largo. Editar uno que ya existe sigue abriendo el formulario.
//

import XCTest

final class PresupuestosEnElPanelAsistenteUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_crear_abreElAsistente() {
        let app = abrirPresupuestosEnElPanel()

        let agregar = app.buttons["budgets_favorites_add"]
        XCTAssertTrue(agregar.waitForExistence(timeout: 10), "No aparece el «+» de «Presupuestos en el Panel».")
        agregar.tap()

        let pregunta = app.staticTexts["asistente_question"]
        XCTAssertTrue(pregunta.waitForExistence(timeout: 10), "Crear no abrió el asistente.")
        XCTAssertEqual(pregunta.label, "¿Qué gastos cuenta?", "El asistente no empieza por la primera pregunta.")
        XCTAssertFalse(app.descendants(matching: .any)["budget_editor_period_picker"].exists,
                       "Crear abrió el formulario largo.")
        adjuntar(app, "despues-crear-asistente")

        // «Usar formulario» sigue a mano, como en Planificación.
        XCTAssertTrue(app.buttons["asistente_use_form"].waitForExistence(timeout: 5),
                      "El asistente de Ajustes no ofrece «Usar formulario».")
    }

    func test_editar_sigueAbriendoElFormulario() {
        let app = abrirPresupuestosEnElPanel()

        let fila = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "budgets_favorites_row_"))
            .firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "La semilla no dejó ningún presupuesto en la lista.")
        fila.tap()

        XCTAssertTrue(app.descendants(matching: .any)["budget_editor_period_picker"].waitForExistence(timeout: 10),
                      "Editar ya no abre el formulario.")
        XCTAssertFalse(app.staticTexts["asistente_question"].exists, "Editar abrió el asistente.")
        adjuntar(app, "despues-editar-formulario")
    }

    // MARK: - Ayudantes

    private func abrirPresupuestosEnElPanel() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let config = app.buttons["panel_sections_config"].firstMatch
        XCTAssertTrue(config.waitForExistence(timeout: 15), "No aparece «Configurar Panel».")
        config.tap()

        // La fila está al final de «Configurar Panel» y la lista no la monta hasta llegar: arrastres cortos, como
        // `GruposAjustesLote23ChicoUITests`.
        let fila = app.buttons["panel_sections_config_budgets_on_panel"].firstMatch
        var intentos = 0
        while !(fila.exists && fila.isHittable) && intentos < 12 {
            let inicio = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            inicio.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            intentos += 1
        }
        XCTAssertTrue(fila.exists && fila.isHittable, "No se llegó a «Presupuestos en el Panel».")
        fila.tap()
        XCTAssertTrue(app.navigationBars["Presupuestos en el Panel"].waitForExistence(timeout: 10),
                      "La fila no abrió «Presupuestos en el Panel».")
        return app
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }
}
