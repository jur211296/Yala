//
//  FavoritoMarcadoTrasTecladoUITests.swift
//  YalaUITests
//
//  Pulido 2.3.1, punto 1 (opción A de Jürgen): la fila de favoritos se pliega con el teclado y, al cerrarlo, vuelve con el
//  favorito elegido marcado: la misma marca y, si era una bolita, estirada con su nombre. Cambiar de tipo la quita.
//  Cinco favoritos con un nombre largo (`-uitest-seed-extra-favorites 4` sobre `formulario`) salen como bolitas.
//

import XCTest

final class FavoritoMarcadoTrasTecladoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func openForm() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "formulario", extraArguments: ["-uitest-seed-extra-favorites", "4"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openNewRecordFromFAB()
        XCTAssertTrue(app.textFields["new_transaction_amount"].waitForExistence(timeout: 5), "No se abrió el formulario.")
        XCTAssertTrue(app.buttons["new_transaction_favorites_see_all"].waitForExistence(timeout: 5),
                      "No salió la fila de favoritos.")
        XCTAssertTrue(app.waitForSettledLayout(of: app.buttons["new_transaction_favorites_see_all"]))
        return app
    }

    private func closeKeyboard(_ app: XCUIApplication) {
        let question = app.staticTexts["new_transaction_amount_question"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Falta la pregunta del monto.")
        _ = app.waitForSettledLayout(of: question)
        question.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
    }

    /// Con el teclado puesto la fila no está; al cerrarlo, «Taxi» sigue elegido y estirado con su nombre.
    func test_chosenFavorite_staysMarked_afterTheKeyboardCloses() {
        let app = openForm()
        let taxi = app.buttons["new_transaction_favorite_chip_Taxi"]
        XCTAssertTrue(taxi.waitForExistence(timeout: 5), "Falta el favorito «Taxi».")
        XCTAssertLessThan(taxi.frame.width, 50, "Con cinco favoritos «Taxi» tenía que ser una bolita.")
        // Elegir un favorito selecciona el monto: sale el teclado y la fila se pliega en el mismo toque.
        taxi.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Elegir «Taxi» no abrió el teclado del monto.")
        XCTAssertTrue(app.buttons["new_transaction_favorites_see_all"].waitForNonExistence(timeout: 5),
                      "Con el teclado la fila tenía que plegarse (eso no cambia).")

        closeKeyboard(app)
        XCTAssertTrue(taxi.waitForExistence(timeout: 5), "La fila no volvió al cerrar el teclado.")
        _ = app.waitForSettledLayout(of: taxi)
        XCTAssertTrue(taxi.waitForSelected(timeout: 5), "Al volver, «Taxi» perdió la marca.")
        XCTAssertGreaterThan(taxi.frame.width, 50, "Al volver, «Taxi» tenía que seguir estirado con su nombre.")
    }

    /// Cambiar de tipo de registro quita la marca, también con la fila plegada.
    func test_changingType_clearsTheMark() throws {
        let app = openForm()
        let taxi = app.buttons["new_transaction_favorite_chip_Taxi"]
        XCTAssertTrue(taxi.waitForExistence(timeout: 5))
        taxi.tap()
        if app.keyboards.firstMatch.waitForExistence(timeout: 5) { closeKeyboard(app) }
        XCTAssertTrue(taxi.waitForExistence(timeout: 5))
        XCTAssertTrue(taxi.waitForSelected(timeout: 5), "Elegir «Taxi» no lo dejó marcado.")

        let title = app.buttons["new_transaction_type_menu"]
        guard title.waitForExistence(timeout: 3) else {
            throw XCTSkip("Sin menú de tipo en este montaje: el cambio de tipo lo cubre el cableado.")
        }
        title.tap()
        let income = app.buttons["new_transaction_type_income"]
        XCTAssertTrue(income.waitForExistence(timeout: 5))
        income.tap()
        let expense = app.buttons["new_transaction_type_expense"]
        title.tap()
        XCTAssertTrue(expense.waitForExistence(timeout: 5))
        expense.tap()
        XCTAssertTrue(taxi.waitForExistence(timeout: 5))
        _ = app.waitForSettledLayout(of: taxi)
        XCTAssertFalse(taxi.isSelected, "Tras cambiar de tipo, «Taxi» seguía marcado.")
    }
}

private extension XCUIElement {
    func waitForSelected(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "isSelected == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
