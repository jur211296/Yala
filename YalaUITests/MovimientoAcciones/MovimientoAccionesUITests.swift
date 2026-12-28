//
//  MovimientoAccionesUITests.swift
//  YalaUITests
//
//  Los tres momentos de la segunda pieza de animaciones (YAL-29, opción C) con el movimiento ENCENDIDO
//  (`-uitest-movimiento`): las demás pruebas corren sin él, así que solo aquí se ve si la animación estorba. No miden cómo
//  se ve (eso se miró en vídeo), sino que nada se rompe: la fila no se queda escondida, el presupuesto se abre y vuelve con
//  el botón y con el gesto, y las opciones del «+» se pueden tocar.
//

import XCTest

final class MovimientoAccionesUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func lanzar(_ deeplink: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "formulario", deeplink: deeplink,
                            extraArguments: ["-uitest-movimiento", "-uitest-seed-budget-states"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente: la app no terminó de arrancar.")
        return app
    }

    // MARK: - Guardar un gasto y tocar el «+»

    /// Con la fila a la vista, el gasto vuela y su fila aparece; con el Panel arriba del todo, final discreto. En los dos
    /// casos el Panel queda libre para tocarlo.
    func test_guardar_laFilaAparece_yElPanelSigueVivo() {
        let app = lanzar()
        let fila = app.buttons.matching(identifier: "panel_latest_record_row").firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "El Panel no enseña Últimos registros.")

        guardar("11", en: app) // Panel arriba del todo.
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 5), "Tras el final discreto, el «+» no responde.")

        for _ in 0..<6 where !entera(fila, en: app) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(entera(fila, en: app), "No se llegó a Últimos registros.")
        guardar("73", en: app)
        let nueva = app.buttons.matching(NSPredicate(format: "identifier == %@ AND label CONTAINS %@",
                                                     "panel_latest_record_row", "73.00")).firstMatch
        XCTAssertTrue(nueva.waitForExistence(timeout: 5), "La fila del gasto no aparece tras el vuelo.")
        XCTAssertTrue(nueva.waitForHittable(timeout: 3), "La fila del gasto se quedó tapada.")
        nueva.tap()
        XCTAssertTrue(nueva.waitForHittable(timeout: 1) == false, "Tocar la fila no abrió el registro.")
    }

    private func entera(_ fila: XCUIElement, en app: XCUIApplication) -> Bool {
        fila.frame.minY > 160 && fila.frame.maxY < app.frame.height * 0.6
    }

    private func guardar(_ importe: String, en app: XCUIApplication) {
        XCTAssertTrue(app.openNewRecordFromFAB())
        let campo = app.textFields["new_transaction_amount"]
        XCTAssertTrue(campo.waitForExistence(timeout: 5), "No se abrió el formulario.")
        campo.tap()
        campo.typeText(importe)
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        if !app.buttons["new_transaction_account_chip"].isSelected {
            app.chooseFirstSelectorRow(chip: "new_transaction_account_chip", rowPrefix: "account_selector_row_")
        }
        app.buttons["new_transaction_save"].tap()
        app.dismissTransactionSuccess()
    }

    // MARK: - Abrir un presupuesto

    func test_presupuesto_seAbre_yVuelve_conElBotonYConElGesto() {
        let app = lanzar("budgets")
        let fila = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "budget_row_")).firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No hay presupuestos en la lista.")
        for _ in 0..<4 where fila.frame.maxY > app.frame.height * 0.8 { app.swipeUp(velocity: .slow) }
        let graficas = app.buttons["budget_detail_charts_button"]

        fila.tap()
        XCTAssertTrue(graficas.waitForHittable(timeout: 5), "El presupuesto no se abrió.")
        XCTAssertTrue(app.tabEntry(.planning).exists, "La barra de pestañas se fue al abrir el presupuesto.")

        // Lo que el detalle empuja sigue empujando, y vuelve.
        graficas.tap()
        XCTAssertTrue(graficas.waitForNonExistence(timeout: 5), "Las gráficas no se abrieron.")
        volver(app)
        XCTAssertTrue(graficas.waitForHittable(timeout: 5), "De las gráficas no se vuelve al presupuesto.")
        volver(app)
        XCTAssertTrue(fila.waitForHittable(timeout: 5), "El botón de volver no devuelve la lista.")

        // Segunda vez, y vuelta con el dedo desde el borde.
        fila.tap()
        XCTAssertTrue(graficas.waitForHittable(timeout: 5), "El presupuesto no se abrió la segunda vez.")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)))
        XCTAssertTrue(graficas.waitForHittable(timeout: 3), "Tirar hacia abajo cerró el presupuesto.")
        let borde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.004, dy: 0.5))
        borde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)))
        XCTAssertTrue(fila.waitForHittable(timeout: 5), "El gesto desde el borde no devuelve la lista.")
        fila.tap()
        XCTAssertTrue(graficas.waitForHittable(timeout: 5), "Tras volver con el gesto, el presupuesto no se abre.")
    }

    private func volver(_ app: XCUIApplication) {
        app.navigationBars.buttons.matching(NSPredicate(format: "label == %@ OR identifier == %@", "Atrás", "BackButton"))
            .firstMatch.tap()
    }
}
