//
//  PagoPlanificadoCuentaYBandejaUITests.swift
//  YalaUITests
//
//  Encargo del 7-dic-2026. (1) «¿De qué cuenta sale?» va antes del monto: elegir la tarjeta con línea en dólares y
//  cambiarle la moneda a USD pone el monto en dólares, el resumen lo dice y el pago se crea en esa cuenta. (2) Un pago
//  que vence hoy aparece en la Bandeja al crearlo, sin cerrar y volver a abrir Yala. Cada caso deja sus capturas.
//

import XCTest

final class PagoPlanificadoCuentaYBandejaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - La cuenta antes del monto

    func test_cuentaAntesDelMonto_conLineaEnDolares_creaElPagoEnUSD() {
        let app = abrirAsistente(seed: "tarjeta-dos-lineas")

        app.buttons["asistente_pago_tipo_leisureSubscription"].tap()
        siguiente(app)
        pregunta(app, es: "¿Cómo lo llamamos?")
        let nombre = app.textFields["asistente_pago_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.reemplazarTexto("PRUEBA-Netflix")
        siguiente(app)

        pregunta(app, es: "¿De qué cuenta sale?")
        XCTAssertTrue(app.buttons["asistente_next"].isEnabled, "La cuenta propuesta no llega marcada.")
        adjuntar(app, "1-cuenta-propuesta")
        let tarjeta = app.buttons["asistente_pago_cuenta_Visa QA"]
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "La tarjeta con varias divisas no aparece.")
        tarjeta.tap()
        let usd = app.buttons["asistente_pago_cuenta_moneda_USD"]
        XCTAssertTrue(usd.waitForExistence(timeout: 5), "La tarjeta con línea en dólares no ofrece cambiar la moneda.")
        usd.tap()
        XCTAssertTrue(usd.isSelected, "La moneda USD no quedó elegida.")
        adjuntar(app, "2-cuenta-usd")
        siguiente(app)

        pregunta(app, es: "¿Cuánto pagas cada vez?")
        XCTAssertTrue(app.staticTexts["asistente_pago_monto_moneda"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["asistente_pago_monto_moneda"].label, "USD",
                       "El monto no se pide en la moneda de la cuenta elegida.")
        let monto = app.textFields["asistente_pago_monto"]
        monto.tap()
        monto.typeText("15.99")
        adjuntar(app, "3-monto-en-usd")
        cerrarTeclado(app)
        siguiente(app)

        pregunta(app, es: "¿Cada cuánto toca pagar?")
        siguiente(app)
        siguiente(app)   // ¿Qué día?
        siguiente(app)   // ¿Te avisamos?
        pregunta(app, es: "¿Algo más?")
        XCTAssertFalse(app.descendants(matching: .any)["asistente_pago_extra_cuenta"].exists,
                       "La cuenta se vuelve a preguntar en «¿Algo más?».")
        siguiente(app)

        pregunta(app, es: "¿Lo creamos así?")
        let filaCuenta = app.descendants(matching: .any)["asistente_pago_resumen_cuenta"]
        XCTAssertTrue(filaCuenta.waitForExistence(timeout: 5), "El resumen no enseña la cuenta.")
        XCTAssertTrue(filaCuenta.label.contains("Visa QA") && filaCuenta.label.contains("USD"),
                      "El resumen no dice cuenta y moneda: «\(filaCuenta.label)».")
        adjuntar(app, "4-resumen")
        app.buttons["asistente_next"].tap()
        XCTAssertTrue(app.buttons["asistente_next"].waitForNonExistence(timeout: 10), "La hoja no se cerró al crear.")

        let fila = app.staticTexts["PRUEBA-Netflix"].firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El pago creado no sale en la lista.")
        fila.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "15.99")).firstMatch
            .waitForExistence(timeout: 10), "El detalle no enseña el monto.")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Visa QA")).firstMatch
            .exists, "El detalle no enseña la cuenta elegida.")
        adjuntar(app, "5-detalle")
    }

    // MARK: - El pago de hoy, en la Bandeja al instante

    func test_pagoDeHoy_apareceEnLaBandeja_sinRelanzar() {
        let app = abrirAsistente(seed: "minimal")

        app.buttons["asistente_pago_tipo_utilities"].tap()
        siguiente(app)
        let nombre = app.textFields["asistente_pago_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.reemplazarTexto("PRUEBA-Luz hoy")
        siguiente(app)
        pregunta(app, es: "¿De qué cuenta sale?")
        siguiente(app)
        let monto = app.textFields["asistente_pago_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 5))
        monto.tap()
        monto.typeText("42")
        cerrarTeclado(app)
        siguiente(app)

        pregunta(app, es: "¿Cada cuánto toca pagar?")
        app.buttons["asistente_pago_frecuencia_once"].tap()
        siguiente(app)
        // «Una vez» llega con la fecha de hoy.
        siguiente(app)
        siguiente(app)   // ¿Te avisamos?
        siguiente(app)   // ¿Algo más?
        pregunta(app, es: "¿Lo creamos así?")
        app.buttons["asistente_next"].tap()
        XCTAssertTrue(app.buttons["asistente_next"].waitForNonExistence(timeout: 10), "La hoja no se cerró al crear.")
        adjuntar(app, "6-pago-creado")

        // A la Bandeja, sin cerrar la app.
        app.selectTab(.panel)
        let bandeja = app.buttons["panel_inbox_button"]
        XCTAssertTrue(bandeja.waitForExistence(timeout: 10), "No apareció la Bandeja en el Panel.")
        bandeja.tap()
        let borrador = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "PRUEBA-Luz hoy")).firstMatch
        XCTAssertTrue(borrador.waitForExistence(timeout: 10),
                      "El pago de hoy no aparece en la Bandeja hasta relanzar la app.")
        XCTAssertEqual(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "PRUEBA-Luz hoy")).count, 1,
                       "El pago de hoy sale duplicado en la Bandeja.")
        adjuntar(app, "7-bandeja")
    }

    // MARK: - Ayudas

    private func abrirAsistente(seed: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: seed, deeplink: "scheduledPayments")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let crear = app.buttons["scheduled_payments_create_button"]
        XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció «Nuevo pago planificado».")
        crear.tap()
        XCTAssertTrue(app.staticTexts["asistente_question"].waitForExistence(timeout: 5),
                      "«Nuevo pago planificado» no abrió el asistente.")
        return app
    }

    private func pregunta(_ app: XCUIApplication, es texto: String, file: StaticString = #filePath, line: UInt = #line) {
        let titulo = app.staticTexts["asistente_question"]
        let predicado = NSPredicate(format: "label == %@", texto)
        let espera = expectation(for: predicado, evaluatedWith: titulo)
        let resultado = XCTWaiter.wait(for: [espera], timeout: 5)
        XCTAssertEqual(resultado, .completed, "Se esperaba «\(texto)» y se ve «\(titulo.label)».", file: file, line: line)
    }

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(boton.isEnabled, "«Siguiente» apagado.", file: file, line: line)
        boton.tap()
    }

    private func cerrarTeclado(_ app: XCUIApplication) {
        guard app.keyboards.count > 0 else { return }
        app.staticTexts["asistente_question"].tap()
        _ = app.keyboards.firstMatch.waitForNonExistence(timeout: 3)
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        Thread.sleep(forTimeInterval: 0.45)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = nombre
        shot.lifetime = .keepAlways
        add(shot)
    }
}

private extension XCUIElement {
    /// Borra lo propuesto y escribe (el nombre llega con el del tipo).
    func reemplazarTexto(_ texto: String) {
        let actual = value as? String ?? ""
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: actual.count) + texto)
    }
}
