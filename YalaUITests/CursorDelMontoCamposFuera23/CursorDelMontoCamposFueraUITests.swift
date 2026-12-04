//
//  CursorDelMontoCamposFueraUITests.swift
//  YalaUITests / CursorDelMontoCamposFuera23
//
//  Ticket `2026-11-29-cursor-del-monto-campos-fuera-del-lote` (encargo del 30-nov-2026): diez campos de monto que
//  quedaron fuera del primer lote reformateaban con la coma de miles sin recolocar el cursor. Aquí se teclea dígito a
//  dígito, como un dedo, en el saldo del asistente de cuenta y en el del formulario de cuenta. Los diez campos los fija
//  además el escaneo de `CursorDelMontoEnLosDemasCamposTests`, y la pieza común su prueba unitaria.
//
//  Scheme Yala Dev. Corre sola: `-only-testing:YalaUITests/CursorDelMontoCamposFueraUITests`.
//

import XCTest

final class CursorDelMontoCamposFueraUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURE_DIR"] else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        do {
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            print("CursorDelMontoCamposFueraUITests: captura no guardada: \(error)")
        }
    }

    private func text(_ field: XCUIElement) -> String { (field.value as? String) ?? "" }

    /// Un dígito por llamada, como un dedo: así cada reformateo pasa antes del siguiente.
    private func typeDigits(_ digits: String, into field: XCUIElement) {
        for digit in digits { field.typeText(String(digit)) }
    }

    /// Teclea 1049500, borra dos, sigue y pone decimales: el monto sale siempre como se tecleó.
    private func checkThousands(_ field: XCUIElement, app: XCUIApplication, name: String) {
        typeDigits("1049500", into: field)
        capture(app, "\(name)-1049500")
        XCTAssertEqual(text(field), "1,049,500", "\(name): el monto no salió como se tecleó.")
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertEqual(text(field), "10,495", "\(name): borrar desde el final no quitó los últimos dígitos.")
        typeDigits("77", into: field)
        XCTAssertEqual(text(field), "1,049,577", "\(name): tras borrar, el dígito no cayó al final.")
        typeDigits(".25", into: field)
        XCTAssertEqual(text(field), "1,049,577.25", "\(name): los decimales no cayeron al final.")
    }

    private func openNewAccount(_ app: XCUIApplication) {
        app.launchForUITest(pro: true)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let add = app.buttons["accounts_add_button"]
        XCTAssertTrue(add.waitForExistence(timeout: 15), "No apareció «Añadir» en Cuentas.")
        add.tap()
        XCTAssertTrue(app.staticTexts["asistente_question"].waitForExistence(timeout: 5),
                      "«Nueva cuenta» no abrió el asistente.")
    }

    func test_asistenteDeCuenta_saldo_tecleaMilesSeguidos() {
        let app = XCUIApplication()
        openNewAccount(app)
        // Tipo, moneda y nombre con lo que proponen, hasta la pregunta del saldo.
        let next = app.buttons["asistente_next"]
        let balance = app.textFields["asistente_cuenta_saldo"]
        for _ in 0..<4 where !balance.exists {
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            next.tap()
            _ = balance.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(balance.waitForExistence(timeout: 5), "El asistente no llegó al saldo.")
        balance.tap()
        checkThousands(balance, app: app, name: "cursor-asistente-cuenta")
    }

    func test_formularioDeCuenta_saldo_tecleaMilesSeguidos() {
        let app = XCUIApplication()
        openNewAccount(app)
        let useForm = app.buttons["asistente_use_form"]
        XCTAssertTrue(useForm.waitForExistence(timeout: 10), "Sin «Usar formulario».")
        useForm.tap()
        let balance = app.textFields["account_balance_field"]
        XCTAssertTrue(balance.waitForExistence(timeout: 5), "No apareció el saldo del formulario.")
        balance.tap()
        checkThousands(balance, app: app, name: "cursor-formulario-cuenta")
    }
}
