//
//  PanelCreateCategoriesUITests.swift
//  YalaUITests
//
//  Card omw5 (2026-10-27): tras un onboarding de cero, el Panel enseñaba «Nuevo registro», Voz y Foto apagados y sin
//  explicación. Había cuenta y ninguna categoría, porque la semilla salía por su centinela de una vida anterior.
//
//  Seed `sin-categorias`: cuentas, cero categorías y el centinela de la semilla puesto. Con el bug dentro, el «+» sale
//  apagado y no hay botón «Crear categorías»; con él fuera, el botón dice qué falta, crea las categorías aunque el
//  centinela esté puesto, y el registro llega hasta «Guardar» habilitado. Desde la variante B (2-dic-2026) la fila bajo
//  el hero ya no existe: lo que falta lo dice el flotante (`fab_create_categories` en lugar del «+»).
//

import XCTest

final class PanelCreateCategoriesUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// S12h (2026-10-27): quien tiene grupos tiene las subcategorías de sistema del puente, visibles. El selector no las
    /// ofrece, y el Panel las contaba: «Nuevo registro» salía como si hubiera categorías y sin «Crear categorías».
    func test_onlyGroupSystemCategories_stillOffersCreateCategories() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "sin-categorias-con-grupos")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        let createCategories = app.buttons["fab_create_categories"]
        let found = createCategories.waitForHittable(timeout: 15)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "panel-sin-categorias-con-grupos"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(found, "Con las categorías de sistema de Grupos y ninguna propia, el Panel no ofreció «Crear categorías».")
        XCTAssertFalse(app.buttons["fab_new_transaction"].exists, "El «+» de registrar salió sin nada que elegir.")

        createCategories.tap()
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 10),
                      "«Crear categorías» no creó las recomendadas: el «+» no volvió.")
    }

    func test_accountWithoutCategories_explainsAndCreatesThem_thenRecordingWorks() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "sin-categorias")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        // Lo que falta, dicho: el botón de categorías en el sitio del «+», y el «+» no está.
        let createCategories = app.buttons["fab_create_categories"]
        XCTAssertTrue(
            createCategories.waitForHittable(timeout: 15),
            "Con cuenta y sin categorías, el Panel no ofreció «Crear categorías»."
        )
        XCTAssertFalse(app.buttons["fab_new_transaction"].exists, "El «+» siguió junto al botón de categorías.")
        XCTAssertFalse(app.buttons["fab_create_first_account"].exists, "Pidió una cuenta que ya existe.")

        createCategories.tap()

        // El «+» vuelve en cuanto hay categorías: el centinela puesto no anuló la petición.
        let newRecord = app.buttons["fab_new_transaction"]
        XCTAssertTrue(newRecord.waitForHittable(timeout: 10), "«Crear categorías» no creó nada: el «+» no volvió.")
        XCTAssertTrue(newRecord.isEnabled, "El «+» sigue deshabilitado tras crear las categorías.")
        XCTAssertFalse(createCategories.exists, "El botón de categorías siguió en pantalla con categorías ya creadas.")

        // Hasta el último gesto: un registro con cuenta y categoría deja «Guardar» habilitado.
        app.openNewRecordFromFAB()
        let amountField = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amountField.waitForExistence(timeout: 5), "No apareció new_transaction_amount.")
        amountField.tap()
        amountField.typeText("12")

        app.chooseFirstSelectorRow(chip: "new_transaction_account_chip", rowPrefix: "account_selector_row_")
        XCTAssertTrue(
            app.buttons["new_transaction_subcategory_chip"].waitForExistence(timeout: 5),
            "No volvió al formulario tras elegir cuenta."
        )
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")

        let saveButton = app.buttons["new_transaction_save"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5), "No apareció new_transaction_save.")
        XCTAssertTrue(saveButton.isEnabled, "Guardar deshabilitado: no hubo categoría que elegir.")

        // Sale sin guardar.
        app.closeNewTransactionDiscarding()
        XCTAssertTrue(amountField.waitForNonExistence(timeout: 10), "El formulario no se cerró.")
    }
}
