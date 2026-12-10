//
//  LimiteDelPresupuestoUITests.swift
//  YalaUITests
//
//  Cómo se fija el límite de un presupuesto (Presupuestos y avisos con IA 2.4, lote 2). El editor ofrece las tres reglas
//  en un presupuesto mensual y ninguna en uno semanal; un presupuesto «según lo que ganas» se guarda y su límite sale
//  en la fila y en el detalle con la misma cifra y con la regla dicha. Seed `realista` (inventado, 730 días): tiene
//  ingresos y gastos de meses anteriores, así que la regla tiene datos.
//  `YALA_CAPTURES` (vía `TEST_RUNNER_YALA_CAPTURES`) guarda las capturas. Scheme Yala Dev.
//

import XCTest

final class LimiteDelPresupuestoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_editor_ofreceLasTresReglas_soloEnMensual() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.abrirFormularioDeNuevoPresupuesto(desde: app.buttons["budgets_create_button"])
        XCTAssertTrue(app.textFields["budget_name_field"].waitForExistence(timeout: 5), "No se montó el editor.")

        for id in ["budget_limit_rule_fixed", "budget_limit_rule_income", "budget_limit_rule_spending"] {
            XCTAssertTrue(app.buttons[id].waitForExistence(timeout: 5), "El editor mensual no ofrece \(id).")
        }
        XCTAssertEqual(app.buttons["budget_limit_rule_fixed"].value as? String, "1",
                       "Un presupuesto nuevo empieza con un monto fijo.")
        capture(app, "editor-tres-reglas")

        // Según lo que gastas: el pie dice cómo se recalcula.
        app.buttons["budget_limit_rule_spending"].tap()
        XCTAssertEqual(app.buttons["budget_limit_rule_spending"].value as? String, "1")
        XCTAssertTrue(app.staticTexts["budget_limit_rule_footer"].waitForExistence(timeout: 5))
        capture(app, "editor-segun-gasto")

        // Semanal: sin reglas (hablan del mes).
        let picker = app.segmentedControls["budget_editor_period_picker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        for _ in 0..<4 where picker.frame.maxY > app.windows.firstMatch.frame.maxY - 160 {
            app.swipeUp(velocity: .slow)
        }
        let semanal = picker.buttons.element(boundBy: 0)
        semanal.tap()
        XCTAssertTrue(semanal.isSelected, "No se eligió «Semanal».")
        XCTAssertTrue(app.buttons["budget_limit_rule_income"].waitForNonExistence(timeout: 5),
                      "Un presupuesto semanal no ofrece la regla.")
    }

    func test_segunLoQueGanas_seGuardaYCuadraEnLaFilaYElDetalle() throws {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.abrirFormularioDeNuevoPresupuesto(desde: app.buttons["budgets_create_button"])

        let nameField = app.textFields["budget_name_field"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "No se montó el editor.")
        nameField.tap()
        nameField.typeText("PRUEBA Ganas\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El Intro no cerró el teclado.")

        // La regla antes que el monto: el teclado numérico tapa lo de abajo y no tiene Intro.
        let income = app.buttons["budget_limit_rule_income"]
        XCTAssertTrue(income.waitForExistence(timeout: 5))
        income.tap()
        XCTAssertEqual(income.value as? String, "1")
        let percent = app.textFields["budget_limit_rule_percent_field"]
        XCTAssertTrue(percent.waitForExistence(timeout: 5), "Elegir «según lo que ganas» no pide el porcentaje.")
        // Al final del campo: un toque en medio deja el cursor delante del «20» y saldría «1020».
        percent.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        percent.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "10")
        XCTAssertEqual(percent.value as? String, "10", "El porcentaje no quedó en 10.")
        // El teclado numérico no tiene Intro: se cierra tocando un texto que no es control (los ingresos del mes).
        let ingresos = app.staticTexts["budget_limit_rule_income_detail"]
        XCTAssertTrue(ingresos.waitForExistence(timeout: 10), "El editor no enseña los ingresos del mes con los que calcula.")
        XCTAssertTrue(app.waitForSettledLayout(of: ingresos), "La sección de la regla no dejó de moverse.")
        ingresos.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado del porcentaje no se cerró.")

        let amountField = app.textFields["budget_amount_field"]
        amountField.tap()
        amountField.typeText("500")
        XCTAssertEqual(amountField.value as? String, "500", "El monto no quedó en 500.")
        capture(app, "editor-segun-ingresos")

        let save = app.buttons["toolbar_save_button"]
        XCTAssertTrue(save.isEnabled, "Guardar deshabilitado con nombre, monto y regla.")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 10), "El editor no se cerró al guardar.")

        let fila = row(app, "PRUEBA Ganas")
        // «10 % de lo que ganas»: el formato del idioma pone un espacio fino entre la cifra y el signo.
        XCTAssertNotNil(fila.label.range(of: #"10\W?% de lo que ganas"#, options: .regularExpression),
                        "La fila no dice la regla (VoiceOver): \(fila.label)")
        capture(app, "fila")
        let etiquetaFila = fila.label

        fila.tap()
        XCTAssertTrue(app.descendants(matching: .any)["budget_detail"].waitForExistence(timeout: 10))
        let regla = app.staticTexts["budget_detail_rule_label"]
        XCTAssertTrue(regla.waitForExistence(timeout: 5), "El detalle no dice cómo se fija el límite.")
        let gastado = app.staticTexts["budget_detail_spent"]
        XCTAssertTrue(gastado.waitForExistence(timeout: 5))
        // «S/ 1,234.00 de S/ 2,345.00»: el límite del detalle es el que lee la fila.
        let limite = try XCTUnwrap(gastado.label.components(separatedBy: " de ").last,
                                   "No se leyó el límite de «\(gastado.label)».")
        XCTAssertTrue(etiquetaFila.contains(limite), "La fila (\(etiquetaFila)) y el detalle (\(limite)) no cuadran.")
        capture(app, "detalle")
    }

    // MARK: - Helpers

    /// La fila del presupuesto, bajando la lista hasta tenerla en la franja central.
    private func row(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let element = app.buttons["budget_row_\(name)"]
        let window = app.windows.firstMatch.frame
        for _ in 0..<12 {
            if element.exists, element.frame.minY > window.minY + 120, element.frame.maxY < window.maxY - 140 {
                return element
            }
            app.swipeUp(velocity: .slow)
        }
        XCTFail("No se llegó a la fila de «\(name)».")
        return element
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURES"], !dir.isEmpty else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        do {
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            #if DEBUG
            print("LimiteDelPresupuestoUITests: Error: \(error)")
            #endif
        }
    }
}
