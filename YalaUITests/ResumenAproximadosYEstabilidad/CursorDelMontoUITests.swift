//
//  CursorDelMontoUITests.swift
//  YalaUITests / ResumenAproximadosYEstabilidad
//
//  Card `tablero-el-cursor-del-monto-retrocede-con-la-com-ajas` (encargo del 29-nov-2026): fuera de Nuevo registro, los
//  campos de monto reformateaban con la coma de miles sin recolocar el cursor, y teclear 1, 0, 4, 9, 5, 0, 0 dejaba el
//  último dígito delante del penúltimo. Aquí se teclea dígito a dígito, como un dedo, en el importe de una transferencia
//  y en el tope de un presupuesto (asistente y formulario). Cada caso deja su captura en `YALA_CAPTURE_DIR` (si está
//  puesto) antes de afirmar nada.
//
//  Scheme Yala Dev. Corre sola: `-only-testing:YalaUITests/CursorDelMontoUITests`.
//

import XCTest

final class CursorDelMontoUITests: XCTestCase {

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
            print("CursorDelMontoUITests: captura no guardada: \(error)")
        }
    }

    private func text(_ field: XCUIElement) -> String { (field.value as? String) ?? "" }

    /// Un dígito por llamada, como un dedo: así cada reformateo pasa antes del siguiente.
    private func typeDigits(_ digits: String, into field: XCUIElement) {
        for digit in digits { field.typeText(String(digit)) }
    }

    /// Teclea 1049500, borra dos, sigue y pone decimales: el monto sale siempre como se tecleó.
    private func checkThousands(_ field: XCUIElement, app: XCUIApplication, name: String) {
        field.tap()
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

    func test_transferencia_importeDeOrigen_tecleaMilesSeguidos() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let new = app.buttons["fab_new_transaction"]
        XCTAssertTrue(new.waitForExistence(timeout: 15), "Sin el botón de nuevo registro en el Panel.")
        app.openNewRecordFromFAB()
        app.chooseNewTransactionType("transfer")
        // El importe propio de la transferencia sale con dos monedas: de la cuenta en soles a la de dólares del seed.
        _ = app.openSelectorFirstRow(chip: "new_transaction_source_chip", rowPrefix: "account_selector_row_")
        let source = app.buttons["account_selector_row_Cuenta Principal"]
        XCTAssertTrue(source.waitForExistence(timeout: 5), "Sin la cuenta en soles en el selector.")
        source.tap()
        _ = app.openSelectorFirstRow(chip: "new_transaction_destination_chip", rowPrefix: "account_selector_row_")
        let destination = app.buttons["account_selector_row_Ahorros USD"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5), "Sin la cuenta en dólares en el selector.")
        destination.tap()
        let amount = app.textFields["transfer_source_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "Sin el importe de la transferencia.")
        checkThousands(amount, app: app, name: "cursor-transferencia")
    }

    func test_presupuesto_topeDelAsistenteYDelFormulario_tecleaMilesSeguidos() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let create = app.buttons["budgets_create_button"]
        XCTAssertTrue(create.waitForExistence(timeout: 15), "No apareció «Nuevo presupuesto».")
        create.tap()
        let next = app.buttons["asistente_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "«Nuevo presupuesto» no abrió el asistente.")
        next.tap()                                   // Todos mis gastos
        next.tap()                                   // Mensual
        let wizardCap = app.textFields["asistente_presupuesto_tope"]
        XCTAssertTrue(wizardCap.waitForExistence(timeout: 5), "Sin el tope del asistente.")
        checkThousands(wizardCap, app: app, name: "cursor-presupuesto-asistente")

        // El formulario, con el tope vacío para teclear de nuevo.
        app.buttons["asistente_use_form"].tap()
        let formCap = app.textFields["budget_amount_field"]
        XCTAssertTrue(formCap.waitForExistence(timeout: 5), "«Usar formulario» no abrió el formulario.")
        // El cursor al final (el tope está alineado a la derecha) y un ⌫ por llamada, como un dedo.
        formCap.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        for _ in 0..<(text(formCap).count + 2) { formCap.typeText(XCUIKeyboardKey.delete.rawValue) }
        // Vacío, el campo enseña su ejemplo «0.00».
        XCTAssertTrue(["", "0.00"].contains(text(formCap)), "No se pudo vaciar el tope del formulario: \(text(formCap))")
        typeDigits("1049500", into: formCap)
        capture(app, "cursor-presupuesto-1049500")
        XCTAssertEqual(text(formCap), "1,049,500", "Formulario: el monto no salió como se tecleó.")
    }
}
