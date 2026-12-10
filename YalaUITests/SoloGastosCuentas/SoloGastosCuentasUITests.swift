//
//  SoloGastosCuentasUITests.swift
//  YalaUITests
//
//  Crear y editar una cuenta con «Solo gastos» sin hablar de saldos (lote A de la auditoría 2.4: R3, R4 y K3).
//  Editar enseña «Gastado hasta hoy» en vez de «Ajuste» y «Nuevo saldo»; el asistente va en cuatro pasos, sin el del
//  saldo; el formulario de crear no pide «Saldo inicial». Cada caso con el modo tiene su gemelo sin él: fuera del modo
//  nada cambia.
//

import XCTest

final class SoloGastosCuentasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// `-uitest-expenses-only` PERSISTE en el simulador (app y App Group): un arranque con `-uitest-reset` lo apaga, o
    /// los casos y los unit tests de después salen sin ingresos (`ExpensesOnlyHeroesUITests`).
    override func tearDown() {
        let cleanup = XCUIApplication()
        cleanup.launchForUITest(seed: nil)
        _ = cleanup.waitForUITestReady()
        cleanup.terminate()
        super.tearDown()
    }

    // MARK: - Editar cuenta (R3)

    func test_editarCuenta_conSoloGastos_enseniaGastadoHastaHoy_sinSaldos() {
        let app = abrirCuentas(soloGastos: true)
        abrirCuentaPrincipal(app)

        let gastado = app.descendants(matching: .any)["account_spent_to_date"].firstMatch
        XCTAssertTrue(gastado.waitForExistence(timeout: 8), "Editar cuenta con «Solo gastos» no enseña «Gastado hasta hoy».")
        XCTAssertTrue(app.buttons["account_add_missing_expense"].exists, "Falta «Agregar un gasto que faltó».")
        XCTAssertFalse(app.descendants(matching: .any)["account_balance_yala_says"].exists,
                       "Con «Solo gastos», Editar cuenta sigue enseñando «Editar el saldo».")
        XCTAssertFalse(app.textFields["account_balance_field"].exists, "Con «Solo gastos» sigue el campo del saldo.")
        XCTAssertFalse(app.descendants(matching: .any)["account_counts_in_money_toggle"].exists,
                       "Con «Solo gastos» sigue «Sumar en Tu dinero hoy».")
    }

    /// «Agregar un gasto que faltó» guarda lo escrito fuera de la hoja: si SwiftUI rehace su contenido al volver a Yala
    /// (`-uitest-rebuild-form-on-return` lo fuerza), el importe sigue ahí (`swiftui-ds.md`, «El contenido de una hoja
    /// puede rehacerse SIN cerrarla»). Sin el borrador, el formulario rehecho volvía con «0.00».
    func test_gastoQueFalto_conservaLoEscrito_siLaHojaSeRehace() {
        let app = abrirCuentas(soloGastos: true, extra: ["-uitest-rebuild-form-on-return"])
        abrirCuentaPrincipal(app)
        let agregar = app.buttons["account_add_missing_expense"]
        XCTAssertTrue(agregar.waitForExistence(timeout: 8), "Falta «Agregar un gasto que faltó».")
        agregar.tap()

        let importe = app.textFields["new_transaction_amount"]
        XCTAssertTrue(importe.waitForExistence(timeout: 10), "No se abrió Nuevo registro (new_transaction_amount).")
        importe.tap()
        importe.typeText("1234")
        let escrito = NSPredicate(format: "value CONTAINS '1234' OR value CONTAINS '1.234' OR value CONTAINS '1,234'")
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: escrito, object: importe)], timeout: 10),
                       .completed, "El importe no llegó al campo antes de salir de Yala.")

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 15), "Yala no pasó a segundo plano.")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "Yala no volvió delante.")

        XCTAssertTrue(importe.waitForExistence(timeout: 10), "Al volver, Nuevo registro ya no estaba.")
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: escrito, object: importe)], timeout: 5),
                       .completed,
                       "El formulario rehecho perdió lo escrito (valor: «\((importe.value as? String) ?? "")»).")
        let marca = app.descendants(matching: .any)["uitest_lifecycle"]
        XCTAssertTrue(((marca.value as? String) ?? "").contains("rehecho forzado"),
                      "El seam no rehízo el formulario: el caso no probó nada.")
    }

    func test_editarCuenta_sinElModo_sigueConElSaldo() {
        let app = abrirCuentas(soloGastos: false)
        abrirCuentaPrincipal(app)

        let yalaDice = app.descendants(matching: .any)["account_balance_yala_says"].firstMatch
        XCTAssertTrue(yalaDice.waitForExistence(timeout: 8), "Sin el modo, Editar cuenta perdió «Editar el saldo».")
        XCTAssertFalse(app.descendants(matching: .any)["account_spent_to_date"].exists,
                       "Sin el modo sale «Gastado hasta hoy».")
        XCTAssertFalse(app.buttons["account_add_missing_expense"].exists, "Sin el modo sale «Agregar un gasto que faltó».")
    }

    // MARK: - Nueva cuenta (R4 y K3)

    func test_asistente_conSoloGastos_vaEnCuatroPasos_sinSaldo() {
        let app = abrirCuentas(soloGastos: true)
        abrirAsistente(app)

        pregunta(app, es: "¿Qué tipo de cuenta es?")
        app.buttons["asistente_cuenta_tipo_cash"].tap()
        siguiente(app)
        XCTAssertTrue(app.staticTexts["Es la moneda en la que anotas sus gastos."].waitForExistence(timeout: 5),
                      "El paso de la moneda no dice «Es la moneda en la que anotas sus gastos.».")
        siguiente(app)
        let nombre = app.textFields["asistente_cuenta_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.typeText(" QA")
        siguiente(app)

        // Tras el nombre, el resumen: el paso del saldo no existe.
        pregunta(app, es: "¿La creamos así?")
        XCTAssertFalse(app.buttons["asistente_cuenta_resumen_saldo"].exists, "El resumen sigue con la fila del saldo.")
    }

    func test_asistente_sinElModo_sigueConElSaldo() {
        let app = abrirCuentas(soloGastos: false)
        abrirAsistente(app)

        pregunta(app, es: "¿Qué tipo de cuenta es?")
        app.buttons["asistente_cuenta_tipo_cash"].tap()
        siguiente(app)
        XCTAssertTrue(app.staticTexts["Es la moneda en la que verás su saldo."].waitForExistence(timeout: 5),
                      "Sin el modo, el paso de la moneda perdió su texto de siempre.")
        XCTAssertFalse(app.staticTexts["Es la moneda en la que anotas sus gastos."].exists,
                       "Sin el modo, el paso de la moneda cambió de texto.")
        siguiente(app)
        let nombre = app.textFields["asistente_cuenta_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.typeText(" QA")
        siguiente(app)

        XCTAssertTrue(app.textFields["asistente_cuenta_saldo"].waitForExistence(timeout: 5),
                      "Sin el modo, el asistente se saltó el saldo.")
    }

    func test_formulario_conSoloGastos_noPideSaldoInicial() {
        let app = abrirCuentas(soloGastos: true)
        abrirAsistente(app)
        app.pasarAlFormularioDeNuevaCuenta()

        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 5), "No abrió el formulario.")
        XCTAssertFalse(app.textFields["account_balance_field"].exists, "Con «Solo gastos» el formulario pide saldo.")
    }

    func test_formulario_sinElModo_pideSaldoInicial() {
        let app = abrirCuentas(soloGastos: false)
        abrirAsistente(app)
        app.pasarAlFormularioDeNuevaCuenta()

        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 5), "No abrió el formulario.")
        XCTAssertTrue(app.textFields["account_balance_field"].waitForExistence(timeout: 5),
                      "Sin el modo, el formulario perdió «Saldo inicial».")
    }

    // MARK: - Ayudas

    private func abrirCuentas(soloGastos: Bool, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: (soloGastos ? ["-uitest-expenses-only"] : []) + extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        XCTAssertTrue(app.buttons["accounts_add_button"].waitForExistence(timeout: 15), "No abrió Cuentas.")
        return app
    }

    private func abrirCuentaPrincipal(_ app: XCUIApplication) {
        let fila = app.buttons["accounts_row_Cuenta Principal"]
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "Falta «Cuenta Principal» en Cuentas.")
        app.openAccountForm(fromRow: fila)  // Cuentas 2.4: la fila abre la cuenta; el formulario, «Editar».
        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 8), "No abrió Editar cuenta.")
    }

    private func abrirAsistente(_ app: XCUIApplication) {
        app.buttons["accounts_add_button"].tap()
        XCTAssertTrue(app.staticTexts["asistente_question"].waitForExistence(timeout: 5),
                      "«Nueva cuenta» no abrió el asistente.")
    }

    private func pregunta(_ app: XCUIApplication, es texto: String, file: StaticString = #filePath, line: UInt = #line) {
        let titulo = app.staticTexts["asistente_question"]
        let espera = expectation(for: NSPredicate(format: "label == %@", texto), evaluatedWith: titulo)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 5), .completed,
                       "Se esperaba «\(texto)» y se ve «\(titulo.label)».", file: file, line: line)
    }

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(boton.isEnabled, "«Siguiente» apagado.", file: file, line: line)
        boton.tap()
    }
}
