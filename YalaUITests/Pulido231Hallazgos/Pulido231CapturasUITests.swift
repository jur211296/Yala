//
//  Pulido231CapturasUITests.swift
//  YalaUITests
//
//  Capturas del antes y el después del pulido 2.3.1 (2026-12-04): el favorito elegido al cerrar el teclado (punto 1) y
//  cerrar Nuevo registro sin cambios tras crear una cuenta desde su hoja (punto 3). No fija nada: guarda una captura por
//  paso. Se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`; sin esa variable, se salta.
//

import XCTest

final class Pulido231CapturasUITests: XCTestCase {

    private var folder: String?

    override func setUpWithError() throws {
        continueAfterFailure = true
        folder = ProcessInfo.processInfo.environment["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        XCUIDevice.shared.orientation = .portrait
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func closeKeyboard(_ app: XCUIApplication) {
        let question = app.staticTexts["new_transaction_amount_question"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        _ = app.waitForSettledLayout(of: question)
        question.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
    }

    /// Punto 1: se elige «Taxi» (bolita), sale el teclado y, al cerrarlo, la fila vuelve.
    func test_punto1_favoritoAlCerrarElTeclado() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "formulario", extraArguments: ["-uitest-seed-extra-favorites", "4"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.openNewRecordFromFAB()
        let taxi = app.buttons["new_transaction_favorite_chip_Taxi"]
        XCTAssertTrue(taxi.waitForExistence(timeout: 10))
        _ = app.waitForSettledLayout(of: taxi)
        taxi.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        closeKeyboard(app)
        XCTAssertTrue(taxi.waitForExistence(timeout: 5))
        _ = app.waitForSettledLayout(of: taxi)
        shot(app, "punto1-favorito-al-cerrar-el-teclado")
    }

    /// Punto 3: sin cuentas, se crea la primera desde la hoja «Cuenta» y se cierra el registro sin haber escrito nada.
    func test_punto3_cerrarTrasCrearCuenta() {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, deeplinkURL: "yaladev://new-transaction")
        XCTAssertTrue(app.waitForUITestReady())
        let chip = app.buttons["new_transaction_account_chip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        if app.keyboards.firstMatch.exists { closeKeyboard(app) }
        XCTAssertTrue(app.waitForSettledLayout(of: chip))
        chip.tap()
        let create = app.descendants(matching: .any)["account_selector_create_first"].firstMatch
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()
        let name = app.textFields["account_name_field"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Efectivo QA")
        let balance = app.textFields["account_balance_field"]
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        XCTAssertTrue(app.waitForSettledLayout(of: balance))
        balance.tap()
        balance.typeText("100")
        let save = app.buttons["toolbar_save_button"].firstMatch
        XCTAssertTrue(app.waitForSettledLayout(of: save))
        save.tap()
        if !name.waitForNonExistence(timeout: 3), save.exists { save.tap() }
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "El formulario de cuenta no se cerró al guardar.")
        let notNow = app.buttons["account_line_offer_skip"]
        if notNow.waitForExistence(timeout: 5) { notNow.tap() }
        XCTAssertTrue(chip.waitForExistence(timeout: 8))
        if app.keyboards.firstMatch.exists { closeKeyboard(app) }
        let close = app.buttons["new_transaction_close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        _ = app.buttons["new_transaction_discard_confirm"].waitForExistence(timeout: 3)
        shot(app, "punto3-cerrar-tras-crear-cuenta")
    }
}
