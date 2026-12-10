//
//  CambioDeDivisa24CapturasUITests.swift
//  YalaUITests
//
//  Cuentas 2.4 · capturas de la pantalla del cambio de divisa en claro, oscuro y AX5, para el informe de cierre. No
//  afirma nada que no afirme `CambioDeDivisa24UITests`: se corre a mano y las capturas se sacan del `.xcresult`
//  (adjuntos con nombre `<modo>-<pantalla>`).
//

import XCTest

final class CambioDeDivisa24CapturasUITests: XCTestCase {

    private let cuenta = "PRUEBA-Cambio de divisa"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    func test_capturas_claro() { capturar(modo: "claro", oscuro: false, ax5: false) }
    func test_capturas_oscuro() { capturar(modo: "oscuro", oscuro: true, ax5: false) }
    func test_capturas_ax5() { capturar(modo: "ax5", oscuro: false, ax5: true) }

    private func capturar(modo: String, oscuro: Bool, ax5: Bool) {
        XCUIDevice.shared.appearance = oscuro ? .dark : .light
        // El tema de fábrica es Liquid Glass: claro = 1 y oscuro = 2 (molde de `ConciliadorCapturasUITests`).
        var args = ["-uitest-seed-cambio-divisa", "-uitest-cambio-divisa-tasas-lentas", "-userTheme", oscuro ? "2" : "1"]
        if ax5 { args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady())

        abrirFormulario(app)
        pedirConversionADolares(app)
        let paso = app.descendants(matching: .any)["cambio_divisa_paso_tasas"]
        XCTAssertTrue(paso.waitForExistence(timeout: 10))
        let patron = ".*Días: [1-9][0-9]* de [0-9]+.*"
        let avanzo = NSPredicate(format: "label MATCHES %@ OR value MATCHES %@", patron, patron)
        expectation(for: avanzo, evaluatedWith: paso)
        waitForExpectations(timeout: 20)
        // Un segundo más para que salga «Quedan unos…».
        _ = app.descendants(matching: .any)["cambio_divisa_quedan"].waitForExistence(timeout: 4)
        adjuntar(app, "\(modo)-convirtiendo")

        let cancelar = app.buttons["cambio_divisa_cancelar"]
        if !cancelar.isHittable { app.swipeUp() }
        cancelar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["cambio_divisa_cancelada"].waitForExistence(timeout: 10))
        adjuntar(app, "\(modo)-cancelada")
        app.buttons["cambio_divisa_volver"].tap()

        // Otra vez, hasta el final: el resumen.
        pedirConversionADolares(app)
        XCTAssertTrue(app.descendants(matching: .any)["cambio_divisa_terminada"].waitForExistence(timeout: 90))
        adjuntar(app, "\(modo)-terminada")
    }

    private func abrirFormulario(_ app: XCUIApplication) {
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let fila = app.buttons["accounts_row_\(cuenta)"]
        var intentos = 0
        while !fila.exists && intentos < 10 {
            app.swipeUp()
            intentos += 1
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        fila.tap()
        let nombre = app.textFields["account_name_field"]
        if !nombre.waitForExistence(timeout: 3) {
            let editar = app.buttons["account_detail_edit"]
            XCTAssertTrue(editar.waitForExistence(timeout: 5))
            editar.tap()
        }
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
    }

    private func pedirConversionADolares(_ app: XCUIApplication) {
        let link = app.buttons["account_currency_link"]
        var intentos = 0
        while !link.isHittable && intentos < 8 {
            app.swipeUp()
            intentos += 1
        }
        link.tap()
        let buscar = app.searchFields.firstMatch
        XCTAssertTrue(buscar.waitForExistence(timeout: 5))
        buscar.tap()
        buscar.typeText("USD")
        let usd = app.buttons["currency_selector_row_USD"]
        // Tras escribir, el teclado sigue entrando y la lista se mueve: se toca con la fila quieta.
        XCTAssertTrue(app.waitForSettledLayout(of: usd), "La fila del dólar no se quedó quieta tras buscar.")
        XCTAssertTrue(usd.waitForExistence(timeout: 5))
        usd.tap()
        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 5))
        app.buttons["toolbar_save_button"].tap()
        let aviso = app.alerts.firstMatch
        XCTAssertTrue(aviso.waitForExistence(timeout: 10))
        aviso.buttons["Convertir"].firstMatch.tap()
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }
}
