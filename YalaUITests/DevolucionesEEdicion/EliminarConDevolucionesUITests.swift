//
//  EliminarConDevolucionesUITests.swift
//  YalaUITests
//
//  Eliminar un gasto con devoluciones pregunta qué pasa con ellas (YAL-928): solo el gasto o también las devoluciones, y
//  «Deshacer» lo devuelve. Semilla `-uitest-seed-budget-refund -uitest-refund-linked`. Scheme Yala Dev.
//

import XCTest

final class EliminarConDevolucionesUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app.launchForUITest(seed: "minimal", extraArguments: [
            "-uitest-seed-budget-refund", "-uitest-refund-linked", "-uitest-undo-notice-seconds", "30"
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_registros"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No apareció el chip Registros.")
        let barra = app.scrollViews.containing(.button, identifier: "detail_chip_insights").firstMatch
        if barra.exists { barra.swipeLeft() }
        chip.tap()
        XCTAssertTrue(fila("Cena con amigos").waitForExistence(timeout: 15), "No está la cena en Registros.")
    }

    private func fila(_ texto: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'record_row' AND label BEGINSWITH %@", texto)).firstMatch
    }

    private func capturar(_ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    /// Abre la fila y toca «Eliminar» en su detalle.
    private func pedirEliminar(_ texto: String) {
        fila(texto).tap()
        let eliminar = app.buttons["transaction_detail_delete"].firstMatch
        XCTAssertTrue(eliminar.waitForExistence(timeout: 10), "El detalle no deja eliminar.")
        if !eliminar.isHittable { app.swipeUp() }
        eliminar.tap()
    }

    func test_eliminarTodo_seLlevaLasDevoluciones_yDeshacerLasTrae() {
        pedirEliminar("Cena con amigos")
        let todo = app.alerts.buttons["record_delete_with_refunds"].firstMatch
        XCTAssertTrue(todo.waitForExistence(timeout: 5), "No preguntó por las devoluciones.")
        XCTAssertTrue(app.alerts.buttons["record_delete_only_expense"].exists)
        XCTAssertTrue(app.alerts.staticTexts.containing(NSPredicate(format: "label CONTAINS '3'")).firstMatch.exists)
        capturar("pregunta-gasto")
        todo.tap()

        let deshacer = app.buttons["record_deleted_undo"].firstMatch
        XCTAssertTrue(deshacer.waitForExistence(timeout: 5), "No ofreció deshacer.")
        deshacer.tap()
        XCTAssertTrue(fila("Cena con amigos").waitForExistence(timeout: 10), "Deshacer no devolvió el gasto.")
        XCTAssertTrue(fila("Cena con amigos").label.contains("15"), fila("Cena con amigos").label)
    }

    func test_eliminarSoloElGasto_dejaLasDevolucionesComoIngreso() {
        pedirEliminar("Cena con amigos")
        let solo = app.alerts.buttons["record_delete_only_expense"].firstMatch
        XCTAssertTrue(solo.waitForExistence(timeout: 5), "No preguntó por las devoluciones.")
        solo.tap()
        XCTAssertTrue(fila("Cena con amigos").waitForNonExistence(timeout: 10), "El gasto sigue en la lista.")
        let ana = fila("Ana Torres")
        XCTAssertTrue(ana.waitForExistence(timeout: 10), "La devolución se fue con el gasto.")
        XCTAssertFalse(ana.label.contains("Cena con amigos"), "Sigue unida a un gasto eliminado: \(ana.label)")
        capturar("solo-el-gasto")
    }

    func test_eliminarUnaDevolucion_noPreguntaPorOtras_yRecalcula() {
        pedirEliminar("Marta Quispe")
        let eliminar = app.alerts.buttons["new_transaction_delete_confirm"].firstMatch
        XCTAssertTrue(eliminar.waitForExistence(timeout: 5), "No preguntó antes de eliminar.")
        XCTAssertFalse(app.alerts.buttons["record_delete_with_refunds"].exists)
        eliminar.tap()
        let conCuarenta = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label BEGINSWITH 'Cena con amigos' AND label CONTAINS '40'")).firstMatch
        XCTAssertTrue(conCuarenta.waitForExistence(timeout: 10), "«Mi parte» no volvió a 40: \(fila("Cena con amigos").label)")
    }
}
