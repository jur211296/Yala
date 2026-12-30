//
//  CategoriesCrudUITests.swift
//  YalaUITests
//
//  Cobertura XCUITest del área `categories-subcategories-crud` (escenarios 3.x):
//  navegación Perfil → Categorías y creación de categoría con subcategoría
//  (flujo de 3 niveles: lista → CategoryDetail → SubcategoryDetail). El guardado
//  de una categoría nueva EXIGE ≥1 subcategoría (saveCategory). Seed `minimal`.
//  Convenciones: ver CLAUDE.md (sin sleeps, page-objects, scheme Yala Dev).
//

import XCTest

final class CategoriesCrudUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Navegación Perfil → Categorías: el tap en `profile_categories` empuja
    /// CategoriesSettingsListView.
    func test_opensCategoriesListFromProfile() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.openProfile()
        app.openSettingsSection("profile_categories")

        XCTAssertTrue(
            app.buttons["categories_add_button"].waitForExistence(timeout: 5),
            "No se montó CategoriesSettingsListView tras tocar profile_categories."
        )
    }

    /// CRUD — crear categoría + subcategoría y verificar que aparece en la lista.
    func test_createCategoryWithSubcategory() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.openProfile()
        app.openSettingsSection("profile_categories")

        let addButton = app.buttons["categories_add_button"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "No apareció categories_add_button.")
        addButton.tap()

        // CategoryDetailView (categoría nueva) — nombre.
        let catNameField = app.textFields["category_name_field"]
        XCTAssertTrue(catNameField.waitForExistence(timeout: 5), "No se montó CategoryDetailView (category_name_field).")
        catNameField.tap()
        let categoryName = "QA Categoria"
        catNameField.typeText(categoryName)

        // Añadir subcategoría (requerida para guardar) → SubcategoryDetailView.
        let addSub = app.buttons["category_add_subcategory"]
        XCTAssertTrue(addSub.waitForExistence(timeout: 5), "No apareció category_add_subcategory.")
        addSub.tap()

        let subNameField = app.textFields["subcategory_name_field"]
        XCTAssertTrue(subNameField.waitForExistence(timeout: 5), "No se montó SubcategoryDetailView (subcategory_name_field).")
        subNameField.tap()
        subNameField.typeText("QA Sub")

        // Guardar subcategoría (vuelve a CategoryDetailView).
        let saveSub = app.buttons["toolbar_save_button"]
        XCTAssertTrue(saveSub.waitForExistence(timeout: 5), "No apareció save de subcategoría.")
        saveSub.tap()

        // De vuelta en CategoryDetailView, guardar la categoría (vuelve a la lista).
        let saveCat = app.buttons["toolbar_save_button"]
        XCTAssertTrue(saveCat.waitForExistence(timeout: 5), "No apareció save de categoría.")
        saveCat.tap()

        XCTAssertTrue(
            app.buttons["categories_row_\(categoryName)"].waitForExistence(timeout: 5),
            "La categoría creada no apareció en la lista."
        )
    }

    /// En Editar, el «−» de una categoría sin registros pregunta antes de borrarla con todas sus
    /// subcategorías; hasta el lote 7 de la auditoría UX 2.2 (B2) la borraba al primer toque.
    func test_minusOnACategory_asksBeforeDeleting() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.openProfile()
        app.openSettingsSection("profile_categories")

        // Una categoría propia y vacía: la de `test_createCategoryWithSubcategory`, creada aquí.
        let addButton = app.buttons["categories_add_button"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "No apareció categories_add_button.")
        addButton.tap()
        let catNameField = app.textFields["category_name_field"]
        XCTAssertTrue(catNameField.waitForExistence(timeout: 5), "No se montó CategoryDetailView.")
        catNameField.tap()
        let categoryName = "QA Borrable"
        catNameField.typeText(categoryName)
        app.buttons["category_add_subcategory"].tap()
        let subNameField = app.textFields["subcategory_name_field"]
        XCTAssertTrue(subNameField.waitForExistence(timeout: 5), "No se montó SubcategoryDetailView.")
        subNameField.tap()
        subNameField.typeText("QA Sub")
        app.buttons["toolbar_save_button"].tap()
        let saveCat = app.buttons["toolbar_save_button"]
        XCTAssertTrue(saveCat.waitForExistence(timeout: 5), "No apareció save de categoría.")
        saveCat.tap()

        let row = app.buttons["categories_row_\(categoryName)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "La categoría creada no apareció en la lista.")

        let edit = app.buttons["categories_edit_button"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "No apareció el botón Editar de Categorías.")
        edit.tap()

        let minus = app.buttons["categories_delete_\(categoryName)"]
        XCTAssertTrue(minus.waitForHittable(timeout: 5), "No apareció el «−» de la categoría.")
        minus.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "El «−» borró la categoría sin preguntar.")
        // En Editar las filas no abren el detalle: la categoría se reconoce por su «−».
        XCTAssertTrue(minus.exists, "La categoría desapareció antes de confirmar.")
        // Por etiqueta y no por posición: esta alerta apila sus botones (ver AccountsCrudUITests).
        alert.buttons["Cancelar"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5), "Cancelar no cerró la alerta.")
        XCTAssertTrue(minus.exists, "Cancelar borró la categoría.")

        minus.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5), "El segundo «−» no preguntó.")
        app.alerts.firstMatch.buttons["Eliminar categoría"].tap()
        XCTAssertTrue(minus.waitForNonExistence(timeout: 5), "Confirmar no borró la categoría.")
        edit.tap()
        XCTAssertFalse(row.waitForExistence(timeout: 2), "La categoría borrada sigue en la lista.")
    }

    /// En Editar, arrastrar una categoría la cambia de lugar (YAL-848).
    func test_draggingACategory_keepsItsPlace() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.openProfile()
        app.openSettingsSection("profile_categories")
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'categories_row_'"))
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5), "No hay dos categorías que ordenar.")
        let first = rows.element(boundBy: 0).identifier
        let second = rows.element(boundBy: 1).identifier

        app.buttons["categories_edit_button"].tap()
        func minus(_ row: String) -> XCUIElement {
            app.buttons[row.replacingOccurrences(of: "categories_row_", with: "categories_delete_")]
        }
        func cell(_ row: String) -> XCUIElement { app.cells.containing(.button, identifier: minus(row).identifier).firstMatch }
        XCTAssertTrue(cell(second).waitForExistence(timeout: 5), "Editar no enseñó la lista para ordenar.")
        // El asa está al borde derecho de la fila.
        let handle = CGVector(dx: 0.95, dy: 0.5)
        cell(second).coordinate(withNormalizedOffset: handle).press(
            forDuration: 0.6, thenDragTo: cell(first).coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.1)))
        app.buttons["categories_edit_button"].tap()
        XCTAssertTrue(rows.element(boundBy: 0).waitForExistence(timeout: 5), "No volvió la lista.")
        XCTAssertEqual(rows.element(boundBy: 0).identifier, second, "Arrastrar no cambió el orden.")
        XCTAssertEqual(rows.element(boundBy: 1).identifier, first)
    }
}
