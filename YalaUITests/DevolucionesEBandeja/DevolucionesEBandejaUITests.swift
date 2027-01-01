//
//  DevolucionesEBandejaUITests.swift
//  YalaUITests
//
//  Marcar un ingreso de la Bandeja como devolución de un gasto (YAL-926): elegirlo desde Categoría, dejarlo para después,
//  reabrirlo con su gasto y guardarlo. Semilla `-uitest-seed-budget-refund`, que trae «Cena con amigos». Scheme Yala Dev.
//

import XCTest

final class DevolucionesEBandejaUITests: XCTestCase {
    private let app = XCUIApplication()

    func test_eligeElGasto_loConservaAlReabrir_yLoGuarda() {
        continueAfterFailure = false
        app.launchForUITest(seed: "minimal", extraArguments: ["-uitest-seed-budget-refund"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let bandeja = app.buttons["panel_inbox_button"]
        XCTAssertTrue(bandeja.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja.")
        bandeja.tap()
        let fila = app.buttons["inbox_draft_row_Almuerzo equipo"]
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "No apareció el borrador.")
        fila.tap()

        // Un gasto no ofrece la devolución; un ingreso, sí.
        let chip = app.buttons["draft_editor_subcategory_chip"]
        let boton = app.buttons["subcategory_selector_refund"]
        let opcion = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "subcategory_selector_row_"))
            .firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No se abrió el editor.")
        chip.tap()
        XCTAssertTrue(opcion.waitForExistence(timeout: 10), "No se abrió Categoría.")
        XCTAssertFalse(boton.exists, "Un gasto no puede ser devolución.")
        opcion.tap()

        app.buttons["draft_editor_type_menu"].tap()
        let ingreso = app.buttons["draft_editor_type_income"]
        XCTAssertTrue(ingreso.waitForExistence(timeout: 5), "No se abrió el menú del tipo.")
        ingreso.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        XCTAssertTrue(boton.waitForExistence(timeout: 10), "Categoría no ofrece la devolución en un ingreso.")
        boton.tap()
        let cena = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Cena con amigos")).firstMatch
        XCTAssertTrue(cena.waitForExistence(timeout: 10), "El buscador no encontró la cena.")
        cena.tap()
        let previa = app.staticTexts["refund_card_preview"]
        XCTAssertTrue(previa.waitForExistence(timeout: 10), "No volvió con el gasto elegido.")
        XCTAssertTrue(previa.label.contains("100.00") && previa.label.contains("57.50"), previa.label)

        app.buttons["Dejar para después"].firstMatch.tap()
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El ingreso no siguió pendiente.")
        fila.tap()
        XCTAssertTrue(previa.waitForExistence(timeout: 10), "Al reabrir se perdió el gasto elegido.")

        app.buttons["inbox_approve_button"].tap()
        let aceptar = app.buttons["inbox_success_accept"]
        XCTAssertTrue(aceptar.waitForExistence(timeout: 10), "No se guardó.")
        XCTAssertTrue(
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Cena con amigos"))
                .firstMatch.exists, "La pantalla de éxito no nombra el gasto.")
        aceptar.tap()
        XCTAssertTrue(fila.waitForNonExistence(timeout: 10), "El ingreso guardado sigue pendiente.")
    }
}
