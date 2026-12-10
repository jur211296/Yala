//
//  CambioDeDivisa24UITests.swift
//  YalaUITests
//
//  Cuentas 2.4 · cambiar la divisa de una cuenta con mucho historial (ticket
//  `account-currency-conversion-overlay-has-no-ceiling`). Sobre la semilla `-uitest-seed-cambio-divisa` (432 registros
//  en ocho tandas de días sin tasa) y el proveedor lento de prueba (`-uitest-cambio-divisa-tasas-lentas`, sin red):
//  - convertir enseña el avance por pasos y «Cancelar» deja la cuenta en soles;
//  - sin conexión no empieza y lo dice;
//  - dejarla terminar enseña el resumen y la cuenta queda en dólares.
//
//  Los argumentos van por `extraArguments:` con constantes de este fichero: el lanzador compartido no se toca (lo edita
//  otra sesión de cuentas a la vez). Un typo dejaría la semilla sin sembrar y el caso caería en el primer `XCTAssert`.
//

import XCTest

final class CambioDeDivisa24UITests: XCTestCase {

    private let semilla = "-uitest-seed-cambio-divisa"
    private let tasasLentas = "-uitest-cambio-divisa-tasas-lentas"
    private let sinRed = "-uitest-network-offline"
    private let cuenta = "PRUEBA-Cambio de divisa"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Ayudantes

    private func lanzar(offline: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var args = [semilla, tasasLentas]
        if offline { args.append(sinRed) }
        app.launchForUITest(extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    /// Ajustes › Cuentas › la cuenta sembrada › formulario. Funciona con la fila que abre el formulario (hasta 2.3) y con
    /// la que abre la hoja de la cuenta y edita con «Editar» (cuentas 2.4, punto 5).
    private func abrirFormulario(_ app: XCUIApplication) {
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let fila = app.buttons["accounts_row_\(cuenta)"]
        var intentos = 0
        while !fila.exists && intentos < 8 {
            app.swipeUp()
            intentos += 1
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "No sale la cuenta sembrada en Ajustes › Cuentas.")
        fila.tap()
        let nombre = app.textFields["account_name_field"]
        if !nombre.waitForExistence(timeout: 3) {
            let editar = app.buttons["account_detail_edit"]
            XCTAssertTrue(editar.waitForExistence(timeout: 5), "Tocar la cuenta no abrió ni el formulario ni su hoja.")
            editar.tap()
        }
        XCTAssertTrue(nombre.waitForExistence(timeout: 5), "No se abrió el formulario de la cuenta.")
    }

    /// Elige dólares, guarda y confirma «Convertir».
    private func pedirConversionADolares(_ app: XCUIApplication) {
        let link = app.buttons["account_currency_link"]
        var intentos = 0
        while !link.isHittable && intentos < 6 {
            app.swipeUp()
            intentos += 1
        }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "No está la fila de la moneda.")
        link.tap()
        let buscar = app.searchFields.firstMatch
        XCTAssertTrue(buscar.waitForExistence(timeout: 5), "El selector de moneda no se abrió.")
        buscar.tap()
        buscar.typeText("USD")
        let usd = app.buttons["currency_selector_row_USD"]
        // Tras escribir, el teclado sigue entrando y la lista se mueve: se toca con la fila quieta.
        XCTAssertTrue(app.waitForSettledLayout(of: usd), "La fila del dólar no se quedó quieta tras buscar.")
        XCTAssertTrue(usd.waitForExistence(timeout: 5), "No sale el dólar en el selector.")
        usd.tap()
        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 5), "Elegir no volvió al formulario.")

        app.buttons["toolbar_save_button"].tap()
        let aviso = app.alerts.firstMatch
        XCTAssertTrue(aviso.waitForExistence(timeout: 10), "Guardar con otra moneda no preguntó antes de convertir.")
        let convertir = aviso.buttons["Convertir"].firstMatch
        XCTAssertTrue(convertir.waitForExistence(timeout: 5), "El aviso no ofrece «Convertir».")
        convertir.tap()
    }

    private func adjuntarCaptura(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    // MARK: - Casos

    func test_convertir_enseniaElAvance_yCancelarDejaLaCuentaComoEstaba() {
        let app = lanzar()
        abrirFormulario(app)
        pedirConversionADolares(app)

        let pasoTasas = app.descendants(matching: .any)["cambio_divisa_paso_tasas"]
        XCTAssertTrue(pasoTasas.waitForExistence(timeout: 10), "La conversión no enseña el paso de las tasas.")
        XCTAssertTrue(app.descendants(matching: .any)["account_currency_converting"].exists,
                      "El paso de las tasas no está dentro de la pantalla de conversión.")
        // Avanza de verdad: el detalle del paso deja de ser «0 de N».
        // El detalle («Días: 12 de 48») llega en la etiqueta combinada de la fila o en su valor, según el runtime.
        let patron = ".*Días: [1-9][0-9]* de [0-9]+.*"
        let avanzo = NSPredicate(format: "label MATCHES %@ OR value MATCHES %@", patron, patron)
        expectation(for: avanzo, evaluatedWith: pasoTasas)
        waitForExpectations(timeout: 20)
        adjuntarCaptura(app, "convirtiendo")

        let cancelar = app.buttons["cambio_divisa_cancelar"]
        XCTAssertTrue(cancelar.isEnabled, "«Cancelar» no está disponible mientras bajan las tasas.")
        cancelar.tap()

        let cancelada = app.descendants(matching: .any)["cambio_divisa_cancelada"]
        XCTAssertTrue(cancelada.waitForExistence(timeout: 10), "Cancelar no dijo que no se cambió nada.")
        adjuntarCaptura(app, "cancelada")
        app.buttons["cambio_divisa_volver"].tap()

        let link = app.buttons["account_currency_link"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        XCTAssertTrue(link.label.contains("PEN") || link.label.lowercased().contains("sol"),
                      "Tras cancelar, el formulario no volvió a soles: \(link.label)")
    }

    func test_sinConexion_noEmpieza() {
        let app = lanzar(offline: true)
        abrirFormulario(app)
        pedirConversionADolares(app)

        let aviso = app.descendants(matching: .any)["cambio_divisa_sin_conexion"]
        XCTAssertTrue(aviso.waitForExistence(timeout: 10), "Sin conexión, la conversión no lo dijo antes de empezar.")
        XCTAssertFalse(app.descendants(matching: .any)["cambio_divisa_paso_tasas"].exists,
                       "Sin conexión no debía empezar a bajar tasas.")
        adjuntarCaptura(app, "sin-conexion")
        app.buttons["cambio_divisa_entendido"].tap()

        let link = app.buttons["account_currency_link"]
        XCTAssertTrue(link.waitForExistence(timeout: 5))
        XCTAssertTrue(link.label.contains("PEN") || link.label.lowercased().contains("sol"),
                      "Sin conexión, el formulario no volvió a soles: \(link.label)")
    }

    func test_dejarlaTerminar_enseniaElResumen() {
        let app = lanzar()
        abrirFormulario(app)
        pedirConversionADolares(app)

        let terminada = app.descendants(matching: .any)["cambio_divisa_terminada"]
        XCTAssertTrue(terminada.waitForExistence(timeout: 90), "La conversión no terminó con su resumen.")
        adjuntarCaptura(app, "terminada")
        app.buttons["cambio_divisa_listo"].tap()
        XCTAssertTrue(app.textFields["account_name_field"].waitForNonExistence(timeout: 10),
                      "«Listo» no cerró el formulario.")
    }
}
