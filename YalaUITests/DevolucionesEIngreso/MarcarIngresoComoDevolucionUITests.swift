//
//  MarcarIngresoComoDevolucionUITests.swift
//  YalaUITests
//
//  Marcar un ingreso como devolución de un gasto desde Categoría (YAL-925): crear uno de 85 por una cena de 100, y
//  convertir uno ya guardado. Semilla `-uitest-seed-budget-refund`, que trae «Cena con amigos». Scheme Yala Dev.
//

import XCTest

final class MarcarIngresoComoDevolucionUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app.launchForUITest(seed: "minimal", extraArguments: ["-uitest-seed-budget-refund"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openNewRecordFromFAB()
        let monto = app.textFields["new_transaction_amount"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10), "No se abrió el formulario.")
        monto.tap()
        monto.typeText("85")
        app.chooseFirstSelectorRow(chip: "new_transaction_account_chip", rowPrefix: "account_selector_row_")
    }

    private var chip: XCUIElement { app.buttons["new_transaction_subcategory_chip"] }
    private var boton: XCUIElement { app.buttons["subcategory_selector_refund"] }

    private func elegirLaCena(filtrando: Bool = false) {
        app.openSelectorFirstRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        XCTAssertTrue(boton.waitForExistence(timeout: 5), "Categoría no ofrece la devolución en un ingreso.")
        XCTAssertTrue(boton.isHittable, "El botón no está a la vista a media altura.")
        boton.tap()
        XCTAssertTrue(app.buttons["elegir_gasto_cerrar"].waitForExistence(timeout: 10), "No se abrió el buscador.")
        if filtrando {
            let campo = app.searchFields.firstMatch
            campo.tap()
            campo.typeText("amigos")
        }
        let cena = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Cena con amigos")).firstMatch
        XCTAssertTrue(cena.waitForExistence(timeout: 10), "El buscador no encontró la cena.")
        cena.tap()
        XCTAssertTrue(app.buttons["refund_card_change"].waitForExistence(timeout: 10), "No volvió con el gasto elegido.")
    }

    func test_crear_eligeElGastoYLoGuarda() {
        // En un gasto no se ofrece.
        let fila = app.openSelectorFirstRow(
            chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        XCTAssertFalse(boton.exists, "Un gasto no puede ser devolución.")
        fila.tap()

        app.chooseNewTransactionType("income")
        elegirLaCena(filtrando: true)
        XCTAssertTrue(chip.label.contains("Cena con amigos"))
        // Los 85 que trae la semilla no están unidos a la cena: tu parte sale de 100.
        let previa = app.staticTexts["refund_card_preview"]
        XCTAssertTrue(previa.label.contains("100.00") && previa.label.contains("15.00"), previa.label)

        app.buttons["new_transaction_save"].firstMatch.tap()
        let categoria = app.descendants(matching: .any)["transaction_success_category"].firstMatch
        XCTAssertTrue(categoria.waitForExistence(timeout: 10), "No se guardó.")
        let detalle = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Cena con amigos")).firstMatch
        XCTAssertTrue(detalle.exists, "La pantalla de éxito no nombra el gasto.")
    }

    func test_editar_convierteUnIngresoGuardado_yLaXLoQuita() {
        app.chooseNewTransactionType("income")
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        app.buttons["new_transaction_save"].firstMatch.tap()
        let editar = app.buttons["transaction_success_edit"]
        XCTAssertTrue(editar.waitForExistence(timeout: 10), "No se guardó el ingreso.")
        editar.tap()
        let antes = chip.waitForExistence(timeout: 5) ? chip.label : ""

        elegirLaCena()
        app.buttons["refund_card_remove"].tap()
        XCTAssertTrue(app.buttons["refund_card_change"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(chip.label, antes, "Quitar el gasto no devolvió la categoría que tenía.")

        elegirLaCena()
        app.buttons["new_transaction_save"].firstMatch.tap()
        // Guardar una edición cierra el formulario, sin pantalla de éxito; lo guardado lo fija `DevolucionesEIngresoTests`.
        XCTAssertTrue(chip.waitForNonExistence(timeout: 10), "No se guardó la edición.")
    }
}
