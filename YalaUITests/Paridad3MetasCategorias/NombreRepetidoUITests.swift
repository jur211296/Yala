//
//  NombreRepetidoUITests.swift
//  YalaUITests
//
//  Una categoría con el nombre de otra no se guarda, y la pantalla dice por qué (YAL-871, CTA-58).
//

import XCTest

final class NombreRepetidoUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test_categoryWithARepeatedName_saysWhyAndCannotBeSaved() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_categories")

        let prefix = "categories_row_"
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No hay ninguna categoría en la lista.")
        let existing = String(row.identifier.dropFirst(prefix.count))

        app.buttons["categories_add_button"].tap()
        let nameField = app.textFields["category_name_field"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "No se montó CategoryDetailView.")
        nameField.tap()
        nameField.typeText(existing)

        let note = app.staticTexts["category_name_taken"]
        XCTAssertTrue(note.waitForExistence(timeout: 3), "No avisa de que «\(existing)» ya existe.")
        let save = app.buttons["toolbar_save_button"]
        XCTAssertFalse(save.isEnabled, "Guardar sigue activo con el nombre repetido.")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "nombre-repetido"
        shot.lifetime = .keepAlways
        add(shot)

        nameField.typeText(" 2")
        XCTAssertTrue(note.waitForNonExistence(timeout: 3), "El aviso sigue con un nombre libre.")
        XCTAssertTrue(save.isEnabled, "Guardar sigue apagado con un nombre libre.")
    }
}
