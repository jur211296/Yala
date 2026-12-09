//
//  HojaCuentaSinCuentasUITests.swift
//  YalaUITests
//
//  Lote L07 · primer uso sin tropiezos (2-dic-2026). Sin ninguna cuenta, la hoja «Cuenta» de Nuevo registro ofrece
//  «Crea tu primera cuenta», abre el formulario encima y vuelve con la cuenta puesta, sin perder lo escrito. Antes solo
//  decía «Aún no tienes cuentas» y la salida era descartar el registro. Sin textos localizados: todo por identificador.
//

import XCTest

final class HojaCuentaSinCuentasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func test_sinCuentas_laHojaCreaLaPrimeraYVuelveConElla() {
        let app = XCUIApplication()
        // Sin semilla: ninguna cuenta, como un usuario recién llegado.
        app.launchForUITest(seed: nil, deeplinkURL: "yaladev://new-transaction")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap no completó.")

        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        amount.tap()
        amount.typeText("25")
        // Fuera el teclado con un toque en la pregunta del monto (no es un control), antes de tocar la cuenta.
        let question = element(app, "new_transaction_amount_question")
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        question.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")

        let chip = app.buttons["new_transaction_account_chip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        XCTAssertTrue(app.waitForSettledLayout(of: chip))
        chip.tap()

        let create = element(app, "account_selector_create_first")
        XCTAssertTrue(create.waitForExistence(timeout: 5), "Sin cuentas, la hoja debía ofrecer «Crea tu primera cuenta».")
        let offered = XCTAttachment(screenshot: app.screenshot())
        offered.name = "hoja-cuenta-sin-cuentas"
        offered.lifetime = .keepAlways
        add(offered)
        create.tap()

        let name = app.textFields["account_name_field"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "No se abrió el formulario de cuenta.")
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
        if notNow.waitForExistence(timeout: 5) {
            XCTAssertTrue(notNow.waitForHittable(timeout: 5))
            notNow.tap()
        }

        // De vuelta en el registro: la cuenta nueva puesta y el monto escrito intacto.
        XCTAssertTrue(chip.waitForExistence(timeout: 8))
        expectation(for: NSPredicate(format: "label CONTAINS %@", "Efectivo QA"), evaluatedWith: chip)
        waitForExpectations(timeout: 8)
        XCTAssertTrue((amount.value as? String ?? "").contains("25"), "Se perdió el monto escrito: \(String(describing: amount.value))")
        let back = XCTAttachment(screenshot: app.screenshot())
        back.name = "registro-con-la-cuenta-nueva"
        back.lifetime = .keepAlways
        add(back)
    }
}
