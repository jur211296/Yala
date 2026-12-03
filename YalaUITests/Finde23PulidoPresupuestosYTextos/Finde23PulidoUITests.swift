//
//  Finde23PulidoUITests.swift
//  YalaUITests
//
//  Pulido de 2.3 (fin de semana del 29-nov-2026): la tarjeta pequeña de Presupuestos del Panel, el saludo del paso 1 con
//  texto grande, el «≈ S/» de Nuevo registro con otras monedas y el cursor del monto al llegar a miles. Cada caso deja su
//  captura en `YALA_CAPTURE_DIR` (si está puesto) antes de afirmar nada, para el antes y el después.
//
//  Scheme Yala Dev. Corre sola: `-only-testing:YalaUITests/Finde23PulidoUITests`. El saludo se mide de verdad en el
//  iPhone SE (3.ª gen), pero las aserciones valen en cualquier iPhone.
//

import XCTest

final class Finde23PulidoUITests: XCTestCase {

    private static let axXXXL = "UICTContentSizeCategoryAccessibilityXXXL"
    private static let axXL = "UICTContentSizeCategoryAccessibilityXL"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Apoyo

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURE_DIR"] else { return }
        let prefix = ProcessInfo.processInfo.environment["YALA_CAPTURE_PREFIX"] ?? "captura"
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)-\(name).png")
        do {
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            print("Finde23PulidoUITests: captura no guardada: \(error)")
        }
    }

    private func sizeArgs(_ size: String?) -> [String] {
        guard let size else { return [] }
        return ["-UIPreferredContentSizeCategoryName", size]
    }

    // MARK: - 8 · Cursor del monto al llegar a miles

    private func openNewRecord(_ app: XCUIApplication) -> XCUIElement {
        let new = app.buttons["fab_new_transaction"]
        XCTAssertTrue(new.waitForExistence(timeout: 15), "Sin el botón de nuevo registro en el Panel.")
        app.openNewRecordFromFAB()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        return amount
    }

    private func chooseCurrency(_ app: XCUIApplication, _ code: String) -> Bool {
        let capsule = app.buttons["new_transaction_currency_capsule"]
        guard capsule.waitForExistence(timeout: 5) else { return false }
        capsule.tap()
        let option = app.buttons["new_transaction_currency_option_\(code)"].firstMatch
        guard option.waitForExistence(timeout: 5) else { return false }
        option.tap()
        return true
    }

    /// Lo que se ve en el campo, sin el «0.00» de ejemplo.
    private func amountText(_ field: XCUIElement) -> String {
        (field.value as? String) ?? ""
    }

    /// Teclear 1, 0, 4, 9, 5, 0, 0 seguidos da «1,049,500»; borrar y poner decimales sigue cayendo al final.
    private func typeThousands(currency: String?, name: String) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let amount = openNewRecord(app)
        if let currency {
            XCTAssertTrue(chooseCurrency(app, currency), "La cápsula no ofreció \(currency).")
        }
        amount.tap()
        for digit in "1049500" { amount.typeText(String(digit)) }
        capture(app, "\(name)-1049500")
        XCTAssertEqual(amountText(amount), "1,049,500", "El monto no salió como se tecleó.")

        // Borrar dos desde el final y seguir escribiendo. Un ⌫ por llamada, como un dedo: dos en la misma ráfaga
        // llegan antes de que SwiftUI recoloque el cursor y uno cayó tras la coma (1 de 2 corridas, 29-nov-2026).
        amount.typeText(XCUIKeyboardKey.delete.rawValue)
        amount.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertEqual(amountText(amount), "10,495", "Borrar desde el final no quitó los últimos dígitos.")
        amount.typeText("77")
        XCTAssertEqual(amountText(amount), "1,049,577")

        // Decimales al final.
        amount.typeText(".25")
        capture(app, "\(name)-decimales")
        XCTAssertEqual(amountText(amount), "1,049,577.25")
    }

    func test_cursor_soles_tecleaMilesSeguidos() {
        typeThousands(currency: nil, name: "8-cursor-pen")
    }

    func test_cursor_dolares_tecleaMilesSeguidos() {
        typeThousands(currency: "USD", name: "8-cursor-usd")
    }

    // MARK: - 1 y 2 · Tarjeta pequeña de Presupuestos del Panel

    private func budgetsCard(size: String?, name: String) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", budgetStates: true, extraArguments: sizeArgs(size))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let choose = app.buttons["panel_budgets_choose_which"]
        var swipes = 0
        while !(choose.exists && choose.isHittable) && swipes < 14 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        XCTAssertTrue(choose.exists, "«Elegir cuáles» no salió en el Panel.")
        // Que la tarjeta quede en la franja central para verla entera.
        if choose.frame.maxY > app.windows.firstMatch.frame.height * 0.7 { app.swipeUp(velocity: .slow) }
        _ = app.waitForSettledLayout(of: choose)
        capture(app, name)

        let card = element(app, "panel_budgets_card")
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Sin la tarjeta de Presupuestos.")
        let title = card.staticTexts.matching(NSPredicate(format: "label == %@", "Presupuestos")).firstMatch
        XCTAssertTrue(title.exists, "Sin el título de la tarjeta.")
        let inset: CGFloat = 8
        XCTAssertGreaterThanOrEqual(title.frame.minY, card.frame.minY + inset,
                                    "El título se sale por arriba de la tarjeta (borde superior cortado).")
        XCTAssertLessThanOrEqual(choose.frame.maxY, card.frame.maxY - inset,
                                 "«Elegir cuáles» queda al ras del fondo de la tarjeta.")
        // El monto excedido entero: «Te pasaste por» y la cifra, sin cortar.
        let over = card.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Te pasaste por")).firstMatch
        if over.exists {
            XCTAssertLessThanOrEqual(over.frame.maxX, card.frame.maxX, "El monto excedido se sale de la tarjeta.")
        }
    }

    func test_presupuestos_tarjetaPequena_textoNormal() {
        budgetsCard(size: nil, name: "1-presupuestos-normal")
    }

    func test_presupuestos_tarjetaPequena_textoGrande() {
        budgetsCard(size: Self.axXL, name: "1-presupuestos-ax")
    }

    // MARK: - 3 · Saludo del paso 1

    private func greeting(size: String?, name: String) {
        let app = XCUIApplication()
        app.launchForUITest(
            seed: nil,
            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-userName", "Jürgen Schmidt"]
                + sizeArgs(size))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let title = element(app, "setup_deck_greeting_title")
        XCTAssertTrue(title.waitForExistence(timeout: 15), "Sin el saludo del paso 1.")
        let deck = element(app, "setup_deck_current")
        XCTAssertTrue(deck.waitForExistence(timeout: 10), "Sin el mazo.")
        _ = app.waitForSettledLayout(of: deck)
        capture(app, name)

        let window = app.windows.firstMatch.frame
        let greetingBlock = element(app, "setup_deck_greeting")
        XCTAssertLessThanOrEqual(greetingBlock.frame.height, window.height * 0.25,
                                 "El saludo ocupa más de un cuarto de la pantalla.")
        XCTAssertLessThan(deck.frame.minY, window.height * 0.5, "El mazo empieza por debajo de media pantalla.")
    }

    func test_saludo_paso1_textoNormal() {
        greeting(size: nil, name: "3-saludo-normal")
    }

    func test_saludo_paso1_textoAlMaximo() {
        greeting(size: Self.axXXXL, name: "3-saludo-ax5")
    }

    // MARK: - 4 · «≈ S/» junto al monto en otra moneda

    private func estimate(currency: String, foreignAccount: Bool, size: String?, name: String) {
        let app = XCUIApplication()
        var extra = sizeArgs(size)
        if foreignAccount { extra += ["-uitest-seed-foreign-account", currency] }
        app.launchForUITest(pro: true, seed: "minimal", extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let amount = openNewRecord(app)
        XCTAssertTrue(chooseCurrency(app, currency), "La cápsula no ofreció \(currency).")
        amount.tap()
        amount.typeText("1249.5")
        // El teclado se cierra tocando la pregunta, con la pantalla quieta, y se comprueba que se cerró: sin eso el «≈»
        // se mediría en la forma de teclado abierto (molde de `NuevoRegistroB1UITests`).
        let question = app.staticTexts["new_transaction_amount_question"]
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Sin la pregunta del monto.")
        _ = app.waitForSettledLayout(of: question)
        question.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
        let equivalence = element(app, "new_transaction_equivalence")
        XCTAssertTrue(equivalence.waitForExistence(timeout: 5), "Sin el «≈» en \(currency).")
        _ = app.waitForSettledLayout(of: equivalence)
        capture(app, name)

        // En la misma línea: el centro del «≈» cae dentro del alto del monto y su base, en la mitad de abajo.
        // Debajo: empieza por debajo del monto.
        let a = amount.frame
        let e = equivalence.frame
        if e.minY < a.maxY - 2 {
            XCTAssertGreaterThan(e.midY, a.midY, "El «≈» va por encima del centro del monto: no está en su línea.")
            XCTAssertLessThanOrEqual(e.maxY, a.maxY + 2, "El «≈» baja de la línea del monto.")
        }
        XCTAssertLessThanOrEqual(e.maxX, app.windows.firstMatch.frame.maxX, "El «≈» se sale por la derecha.")
    }

    func test_estimado_dolares_textoNormal() {
        estimate(currency: "USD", foreignAccount: false, size: nil, name: "4-estimado-usd-normal")
    }

    func test_estimado_euros_textoNormal() {
        estimate(currency: "EUR", foreignAccount: true, size: nil, name: "4-estimado-eur-normal")
    }

    func test_estimado_francos_textoNormal() {
        estimate(currency: "CHF", foreignAccount: true, size: nil, name: "4-estimado-chf-normal")
    }

    func test_estimado_dolares_textoGrande() {
        estimate(currency: "USD", foreignAccount: false, size: Self.axXL, name: "4-estimado-usd-ax")
    }

    func test_estimado_francos_textoGrande() {
        estimate(currency: "CHF", foreignAccount: true, size: Self.axXL, name: "4-estimado-chf-ax")
    }
}
