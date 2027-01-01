//
//  MiParteGastoUITests.swift
//  YalaUITests
//
//  «Mi parte» de un gasto con devoluciones (YAL-927): 100 pagados y 85 devueltos dejan 15; quitar una de 25 deja 40.
//  Semilla `-uitest-seed-budget-refund -uitest-refund-linked`. Scheme Yala Dev.
//

import XCTest

final class MiParteGastoUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app.launchForUITest(seed: "minimal", extraArguments: ["-uitest-seed-budget-refund", "-uitest-refund-linked"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
    }

    private func elemento(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func fila(_ texto: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'record_row' AND label BEGINSWITH %@", texto)).firstMatch
    }

    /// Registros, desde Estadísticas: el último chip puede quedar fuera de la vista.
    private func abrirRegistros() {
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_registros"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No apareció el chip Registros.")
        let barra = app.scrollViews.containing(.button, identifier: "detail_chip_insights").firstMatch
        if barra.exists { barra.swipeLeft() }
        chip.tap()
    }

    private func capturar(_ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    func test_elGastoDiceMiParte_yQuitarUnaDevolucionRecalcula() {
        abrirRegistros()
        let cena = fila("Cena con amigos")
        XCTAssertTrue(cena.waitForExistence(timeout: 15), "No está la cena en Registros.")
        XCTAssertTrue(cena.label.contains("15"), "La fila no dice «Mi parte»: \(cena.label)")
        XCTAssertTrue(fila("Ana Torres").label.contains("Cena con amigos"), "La devolución no dice de qué gasto es.")
        capturar("fila")

        cena.tap()
        let miParte = elemento("expense_my_share")
        XCTAssertTrue(miParte.waitForExistence(timeout: 10), "El detalle no enseña «Mi parte».")
        XCTAssertTrue(miParte.label.contains("15"), miParte.label)
        XCTAssertTrue(elemento("expense_my_share_total").label.contains("100"))
        let devuelto = app.buttons["expense_refunds"].firstMatch
        XCTAssertTrue(devuelto.label.contains("85"), devuelto.label)
        capturar("detalle-gasto")

        devuelto.tap()
        let filas = app.buttons.matching(identifier: "expense_refund_row")
        XCTAssertTrue(filas.firstMatch.waitForExistence(timeout: 10), "No se abrió la lista.")
        XCTAssertEqual(filas.count, 3)
        capturar("lista")

        filas.matching(NSPredicate(format: "label CONTAINS %@", "Marta Quispe")).firstMatch.tap()
        let quitar = app.buttons["refund_unlink"].firstMatch
        XCTAssertTrue(quitar.waitForExistence(timeout: 10), "El detalle de la devolución no deja quitarla.")
        capturar("detalle-devolucion")
        quitar.tap()
        let confirmar = app.alerts.buttons.element(boundBy: 1)
        XCTAssertTrue(confirmar.waitForExistence(timeout: 5), "No preguntó antes de quitar.")
        capturar("pregunta")
        confirmar.tap()

        XCTAssertTrue(quitar.waitForNonExistence(timeout: 10), "No volvió a la lista.")
        XCTAssertTrue(elemento("expense_refunds_total").label.contains("60"), elemento("expense_refunds_total").label)
        XCTAssertEqual(filas.count, 2)
        app.buttons["expense_refunds_close"].firstMatch.tap()
        XCTAssertTrue(filas.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(miParte.label.contains("40"), "«Mi parte» no se recalculó: \(miParte.label)")
    }

    func test_desdeLaDevolucion_abreSuGasto_yUnGastoSueltoNoCambia() {
        abrirRegistros()
        let ana = fila("Ana Torres")
        XCTAssertTrue(ana.waitForExistence(timeout: 15), "No está la devolución en Registros.")
        ana.tap()
        let delGasto = app.buttons["refund_expense"].firstMatch
        XCTAssertTrue(delGasto.waitForExistence(timeout: 10), "La devolución no dice de qué gasto es.")
        delGasto.tap()
        XCTAssertTrue(elemento("expense_my_share").waitForExistence(timeout: 10), "No abrió el gasto.")

        // Quitar desde aquí la misma devolución del principio vuelve a la lista; no cierra lo abierto encima.
        app.buttons["expense_refunds"].firstMatch.tap()
        let filas = app.buttons.matching(identifier: "expense_refund_row")
        XCTAssertTrue(filas.firstMatch.waitForExistence(timeout: 10), "No se abrió la lista.")
        filas.matching(NSPredicate(format: "label CONTAINS %@", "Ana Torres")).firstMatch.tap()
        let quitar = app.buttons["refund_unlink"].firstMatch
        XCTAssertTrue(quitar.waitForExistence(timeout: 10))
        quitar.tap()
        let confirmar = app.alerts.buttons.element(boundBy: 1)
        XCTAssertTrue(confirmar.waitForExistence(timeout: 5), "No preguntó antes de quitar.")
        confirmar.tap()
        XCTAssertTrue(quitar.waitForNonExistence(timeout: 10), "No volvió a la lista.")
        XCTAssertEqual(filas.count, 2, "Quitar la devolución cerró también la lista de su gasto.")
        app.buttons["expense_refunds_close"].firstMatch.tap()
        XCTAssertTrue(filas.firstMatch.waitForNonExistence(timeout: 5))
        XCTAssertTrue(elemento("expense_my_share").label.contains("45"), elemento("expense_my_share").label)

        app.buttons["transaction_detail_close"].firstMatch.tap()
        XCTAssertTrue(elemento("expense_my_share").waitForNonExistence(timeout: 5))
        XCTAssertFalse(elemento("refund_expense").exists, "Una devolución quitada sigue diciendo de qué gasto es.")
        app.buttons["transaction_detail_close"].firstMatch.tap()

        let suelto = fila("Otros gastos")
        XCTAssertTrue(suelto.waitForExistence(timeout: 10))
        suelto.tap()
        XCTAssertTrue(elemento("transaction_detail_type").waitForExistence(timeout: 10))
        XCTAssertFalse(elemento("expense_my_share").exists, "Un gasto sin devoluciones enseña «Mi parte».")
    }
}
