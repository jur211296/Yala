//
//  MonedaPresupuestoUITests.swift
//  YalaUITests
//
//  Elegir la moneda del presupuesto (YAL-918), con euros de moneda principal: el asistente y el formulario proponen
//  euros; con una sola cuenta en dólares, el formulario pasa a dólares; y la elegida a mano se queda, con el límite
//  convertido. Deja las capturas del cambio.
//

import XCTest

final class MonedaPresupuestoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_asistente_proponeLaPrincipal_yAlElegirOtraConvierteElTope() {
        let app = abrir()
        app.buttons["budgets_create_button"].tap()
        siguiente(app)                                   // Todos mis gastos
        siguiente(app)                                   // Mensual
        let capsula = app.buttons["asistente_presupuesto_currency_capsule"]
        XCTAssertTrue(capsula.waitForExistence(timeout: 5), "El tope no deja elegir la moneda.")
        XCTAssertEqual(capsula.value as? String, "EUR", "El asistente no propone la moneda principal.")
        let tope = app.textFields["asistente_presupuesto_tope"]
        tope.tap()
        tope.typeText("500")
        adjuntar(app, "asistente-tope-euros")
        capsula.tap()
        elegir(app, "PEN")
        XCTAssertEqual(capsula.value as? String, "PEN")
        let convertido = monto(tope)
        XCTAssertGreaterThan(convertido, 1_000, "500 € no se convirtieron a soles: \(convertido)")
        adjuntar(app, "asistente-tope-soles")

        // Al formulario pasa con la moneda elegida, y una cuenta en dólares ya no la cambia.
        app.buttons["asistente_use_form"].tap()
        let delFormulario = app.buttons["budget_editor_currency_capsule"]
        XCTAssertTrue(delFormulario.waitForExistence(timeout: 5))
        XCTAssertEqual(delFormulario.value as? String, "PEN", "La moneda elegida no pasó al formulario.")
        XCTAssertEqual(monto(app.textFields["budget_amount_field"]), convertido, accuracy: 0.01)
        adjuntar(app, "formulario-soles")
        tocarCuenta(app, Self.cuentaEnDolares)
        XCTAssertEqual(delFormulario.value as? String, "PEN", "Una cuenta pisó la moneda elegida a mano.")
    }

    func test_formulario_sigueALaUnicaCuenta_yAlEditarCambiaLaMoneda() {
        let app = abrir()
        app.abrirFormularioDeNuevoPresupuesto()
        let capsula = app.buttons["budget_editor_currency_capsule"]
        XCTAssertTrue(capsula.waitForExistence(timeout: 5))
        XCTAssertEqual(capsula.value as? String, "EUR", "El formulario no propone la moneda principal.")
        let nombre = app.textFields["budget_name_field"]
        nombre.tap()
        nombre.typeText("Moneda QA")
        let campo = app.textFields["budget_amount_field"]
        campo.tap()
        campo.typeText("500")
        adjuntar(app, "formulario-euros")

        tocarCuenta(app, Self.cuentaEnDolares)
        XCTAssertEqual(capsula.value as? String, "USD", "Con una sola cuenta en dólares no propone dólares.")
        let enDolares = monto(campo)
        XCTAssertNotEqual(enDolares, 500, accuracy: 0.01, "El límite no se convirtió al pasar a dólares.")
        tocarCuenta(app, Self.cuentaEnDolares)
        XCTAssertEqual(capsula.value as? String, "EUR", "Sin cuentas no vuelve a la principal.")
        XCTAssertEqual(monto(campo), 500, accuracy: 0.01, "De vuelta en euros, el límite no es el que se escribió.")
        app.buttons["toolbar_save_button"].tap()

        // Al editar: la moneda guardada, y se puede cambiar.
        let fila = app.buttons["budget_row_Moneda QA"]
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El presupuesto creado no aparece en la lista.")
        for _ in 0..<6 where !fila.isHittable { app.swipeUp() }
        fila.tap()
        let editar = app.buttons["pencil"].firstMatch
        XCTAssertTrue(editar.waitForExistence(timeout: 5))
        editar.tap()
        XCTAssertTrue(capsula.waitForExistence(timeout: 5))
        XCTAssertEqual(capsula.value as? String, "EUR")
        capsula.tap()
        adjuntar(app, "selector")
        elegir(app, "USD")
        XCTAssertEqual(capsula.value as? String, "USD")
        XCTAssertEqual(monto(campo), enDolares, accuracy: 0.01)
        app.buttons["toolbar_save_button"].tap()
        let gastado = app.descendants(matching: .any)["budget_detail_spent"].firstMatch
        XCTAssertTrue(gastado.waitForExistence(timeout: 5))
        adjuntar(app, "detalle-dolares")
    }

    /// Letra grande y tema claro: las dos pantallas, solo para mirarlas.
    func test_capturas_letraGrandeYClaro() {
        for (nombre, extra) in [
            ("letra-grande", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]),
            ("claro", ["-userTheme", "1"]),
        ] {
            let app = abrir(extra: extra)
            app.buttons["budgets_create_button"].tap()
            siguiente(app)
            siguiente(app)
            XCTAssertTrue(app.buttons["asistente_presupuesto_currency_capsule"].waitForExistence(timeout: 5))
            let tope = app.textFields["asistente_presupuesto_tope"]
            // Con la letra grande, el campo queda debajo del botón de abajo.
            for _ in 0..<4 where tope.frame.maxY > app.buttons["asistente_next"].frame.minY { app.swipeUp() }
            tope.tap()
            tope.typeText("1500")
            adjuntar(app, "\(nombre)-asistente")
            app.buttons["asistente_use_form"].tap()
            XCTAssertTrue(app.buttons["budget_editor_currency_capsule"].waitForExistence(timeout: 5))
            adjuntar(app, "\(nombre)-formulario")
            app.terminate()
        }
    }

    // MARK: - Ayudas

    private static let cuentaEnDolares = "Ahorros USD"

    private func abrir(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets",
                            extraArguments: ["-defaultCurrencyCode", "EUR"] + extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["budgets_create_button"].waitForExistence(timeout: 15))
        return app
    }

    private func siguiente(_ app: XCUIApplication) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5))
        boton.tap()
    }

    /// Los euros, dólares y la moneda actual salen arriba del selector; los soles se buscan.
    private func elegir(_ app: XCUIApplication, _ codigo: String) {
        let fila = app.buttons["currency_selector_row_\(codigo)"].firstMatch
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5), "No se abrió el selector de moneda.")
        if !fila.exists || !fila.isHittable {
            app.searchFields.firstMatch.tap()
            app.searchFields.firstMatch.typeText(codigo)
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        fila.tap()
        XCTAssertTrue(fila.waitForNonExistence(timeout: 5), "El selector no se cerró al elegir.")
    }

    /// Toca el chip de una cuenta en «Filtros» y vuelve arriba, donde está la moneda.
    private func tocarCuenta(_ app: XCUIApplication, _ nombre: String) {
        let chip = app.buttons[nombre].firstMatch
        for _ in 0..<8 where !(chip.exists && chip.isHittable) { app.swipeUp() }
        XCTAssertTrue(chip.isHittable, "No está el chip de «\(nombre)».")
        chip.tap()
        let capsula = app.buttons["budget_editor_currency_capsule"]
        for _ in 0..<8 where !(capsula.exists && capsula.isHittable) { app.swipeDown() }
    }

    private func monto(_ campo: XCUIElement) -> Double {
        let crudo = campo.value as? String ?? ""
        return Double(crudo.replacingOccurrences(of: ",", with: "")) ?? -1
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        Thread.sleep(forTimeInterval: 0.45)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = nombre
        shot.lifetime = .keepAlways
        add(shot)
    }
}
