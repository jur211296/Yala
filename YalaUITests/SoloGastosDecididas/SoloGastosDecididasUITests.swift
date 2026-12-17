//
//  SoloGastosDecididasUITests.swift
//  YalaUITests
//
//  «Solo gastos», decisiones de Jürgen del 4-dic-2026, vistas en pantalla: Primeros pasos crea la cuenta sin preguntar el
//  saldo, y en Editar cuenta «Añadir línea en otra divisa» no pide saldo. Los gemelos sin el modo y el aviso de cambio de
//  moneda los fijan las pruebas unitarias (`SoloGastosDecididasTests`). Deja capturas.
//

import XCTest

final class SoloGastosDecididasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// `-uitest-expenses-only` PERSISTE en el simulador: un arranque con `-uitest-reset` lo apaga (molde de
    /// `SoloGastosCuentasUITests`).
    override func tearDown() {
        let cleanup = XCUIApplication()
        cleanup.launchForUITest(seed: nil)
        _ = cleanup.waitForUITestReady()
        cleanup.terminate()
        super.tearDown()
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func tapWhenSettled(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10,
                                file: StaticString = #filePath, line: UInt = #line) {
        let target = element(app, id)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "No apareció «\(id)».", file: file, line: line)
        _ = app.waitForSettledLayout(of: target)
        target.tap()
    }

    func test_primerosPasos_conSoloGastos_noPreguntaElSaldo() {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck",
                                                        "-uitest-expenses-only"])
        XCTAssertTrue(app.waitForUITestReady())
        tapWhenSettled(app, "setup_deck_current")
        tapWhenSettled(app, "first_account_start")
        tapWhenSettled(app, "first_account_kind_checking")
        tapWhenSettled(app, "first_account_currency_continue")
        XCTAssertTrue(element(app, "first_account_name_field").waitForExistence(timeout: 10), "No llegó al nombre.")
        attach(app, "primeros-pasos-solo-gastos-nombre")
        tapWhenSettled(app, "first_account_send")

        XCTAssertTrue(element(app, "first_account_done").waitForExistence(timeout: 10),
                      "Con «Solo gastos», tras el nombre debía llegar «¡Lista!».")
        XCTAssertFalse(element(app, "first_account_amount").exists, "Con «Solo gastos» sigue la pregunta del saldo.")
        attach(app, "primeros-pasos-solo-gastos-lista")
    }

    func test_editarCuenta_conSoloGastos_lineaNuevaSinSaldo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: ["-uitest-expenses-only"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let fila = app.buttons["accounts_row_Cuenta Principal"]
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "Falta «Cuenta Principal» en Cuentas.")
        app.openAccountForm(fromRow: fila)  // Cuentas 2.4: la fila abre la cuenta; el formulario, «Editar».
        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 8), "No abrió Editar cuenta.")

        let anadir = element(app, "account_lines_add")
        // `isHittable` lanza con el elemento fuera de pantalla (`testing.md`): se mira su marco contra la ventana.
        let window = app.windows.firstMatch.frame
        var swipes = 0
        while (!anadir.exists || anadir.frame.maxY > window.maxY - 140) && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(anadir.exists, "Con «Solo gastos», Editar cuenta debe conservar «Otras divisas».")
        attach(app, "editar-cuenta-solo-gastos-otras-divisas")
        anadir.tap()

        let usd = element(app, "account_line_currency_USD")
        XCTAssertTrue(usd.waitForExistence(timeout: 10), "No se abrió «Añadir línea en otra divisa».")
        XCTAssertFalse(app.textFields["account_line_balance_field"].exists,
                       "Con «Solo gastos» la línea nueva no debe preguntar el saldo.")
        usd.tap()
        let confirmar = app.buttons["account_line_add_confirm"]
        XCTAssertTrue(confirmar.waitForExistence(timeout: 5))
        XCTAssertTrue(confirmar.isEnabled, "Con la divisa elegida basta para añadir la línea.")
        attach(app, "editar-cuenta-solo-gastos-linea-sin-saldo")
    }

    /// El aviso al cambiar la moneda de una cuenta con «Solo gastos»: abre con dónde se verán los gastos, no con el saldo.
    /// Sobre «PRUEBA-Cambio de divisa» (`-uitest-seed-cambio-divisa`), sin transferencias ni gastos de grupo: la «Cuenta
    /// Principal» de la semilla `minimal` tiene transferencias, su moneda sale bloqueada y no hay fila que tocar (YAL-129).
    func test_cambioDeMoneda_conSoloGastos_hablaDeLosGastos() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: ["-uitest-expenses-only", "-uitest-seed-cambio-divisa"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let fila = app.buttons["accounts_row_PRUEBA-Cambio de divisa"]
        var swipes = 0
        while !fila.exists && swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "Falta la cuenta sembrada en Cuentas.")
        app.openAccountForm(fromRow: fila)  // Cuentas 2.4: la fila abre la cuenta; el formulario, «Editar».
        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 8), "No abrió Editar cuenta.")

        tapWhenSettled(app, "account_currency_link")
        let usd = element(app, "currency_selector_row_USD")
        XCTAssertTrue(usd.waitForExistence(timeout: 10), "No se abrió el selector de moneda.")
        usd.tap()
        if app.textFields["account_name_field"].waitForExistence(timeout: 3) == false {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        tapWhenSettled(app, "toolbar_save_button")

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "Al guardar la moneda nueva no salió ningún aviso.")
        attach(app, "aviso-cambio-de-moneda-solo-gastos")
        let gastos = alert.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "gastos de esta cuenta"))
        XCTAssertTrue(gastos.firstMatch.exists, "El aviso con «Solo gastos» no habla de los gastos: «\(alert.label)».")
    }
}
