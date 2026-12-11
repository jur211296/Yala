//
//  Cuentas24UITests.swift
//  YalaUITests
//
//  Cuentas 2.4 (decisión de Jürgen del 2026-12-09), puntos 3, 5 y 6:
//  - Ajustes › Cuentas enseña cuántas activas y el total arriba, y tocar una cuenta abre la cuenta (su análisis), no el
//    formulario; el formulario se abre con «Editar».
//  - El formulario abre con la vista previa de la tarjeta, que cambia mientras se escribe el nombre, y con el color.
//  - El widget «Tu gasto del mes» enseña sus dos vistas: «Dónde gastas» y «Con qué cuenta».
//

import XCTest

final class Cuentas24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openAccountsSettings() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        return app
    }

    private func firstAccountRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "accounts_row_")).firstMatch
    }

    // MARK: - 5 · Ajustes › Cuentas

    func test_ajustesCuentas_totalArriba_yTocarAbreLaCuenta() {
        let app = openAccountsSettings()
        XCTAssertTrue(app.descendants(matching: .any)["accounts_header_total"].waitForExistence(timeout: 10),
                      "Falta el total de las activas arriba de Ajustes › Cuentas.")
        let row = firstAccountRow(app)
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No hay filas de cuentas activas.")
        capture(app, "ajustes-cuentas")
        row.tap()

        let sheet = app.descendants(matching: .any)["account_detail_sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "Tocar la cuenta no abrió la cuenta (account_detail_sheet).")
        XCTAssertFalse(app.textFields["account_name_field"].exists, "Tocar la cuenta abrió el formulario directo.")

        let edit = app.buttons["account_detail_edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "La cuenta abierta no ofrece «Editar».")
        edit.tap()
        XCTAssertTrue(app.textFields["account_name_field"].waitForExistence(timeout: 10),
                      "«Editar» no abrió el formulario.")
    }

    // MARK: - 6 · Formulario con vista previa y color

    func test_formulario_vistaPreviaCambiaConElNombre_yTieneColor() {
        let app = openAccountsSettings()
        let row = firstAccountRow(app)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let edit = app.buttons["account_detail_edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        edit.tap()

        let preview = app.descendants(matching: .any)["account_form_preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "El formulario no enseña la vista previa de la tarjeta.")
        let name = app.textFields["account_name_field"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(" Previa")

        let updated = NSPredicate(format: "label CONTAINS %@", "Previa")
        expectation(for: updated, evaluatedWith: preview)
        waitForExpectations(timeout: 5)

        // El color vuelve al formulario: su sección, con sus muestras y el «+» del color propio.
        let colorPlus = app.buttons.matching(NSPredicate(format: "label == %@", "Seleccionar color")).firstMatch
        XCTAssertTrue(colorPlus.waitForExistence(timeout: 5), "El formulario no deja elegir color.")
        capture(app, "formulario-vista-previa")
    }

    // MARK: - 3 · Tu gasto del mes

    func test_widgetGastoDelMes_tieneSusDosVistas() {
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true, seed: "realista",
            extraArguments: [
                "-panelSectionsHidden", "tools",
                "-panelDistribucionOrder", "gasto_del_mes,categorias_torta,subcategorias_torta,gastos_por_naturaleza",
            ])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        let comercios = app.descendants(matching: .any)["gasto_mes_comercios"]
        var intentos = 0
        while !comercios.exists && intentos < 12 {
            app.swipeUp(velocity: .slow)
            intentos += 1
        }
        XCTAssertTrue(comercios.waitForExistence(timeout: 10), "El widget no enseña «Dónde gastas» (gasto_mes_comercios).")
        XCTAssertTrue(app.descendants(matching: .any)["gasto_mes_comercio_1"].exists, "El ranking no tiene primer comercio.")
        capture(app, "widget-donde-gastas")

        let cuentas = app.buttons["Con qué cuenta"].firstMatch
        XCTAssertTrue(cuentas.waitForExistence(timeout: 5))
        _ = app.waitForSettledLayout(of: cuentas)
        cuentas.tap()
        XCTAssertTrue(app.descendants(matching: .any)["gasto_mes_cuentas"].waitForExistence(timeout: 5),
                      "«Con qué cuenta» no enseña el reparto por cuenta.")
        XCTAssertFalse(comercios.exists)
        capture(app, "widget-con-que-cuenta")
    }

    // MARK: - 5 · Archivadas: desarchivar varias, «Deshacer» y el plan gratis

    /// La semilla `cuentas-24` (`DevSeedCuentas24`): 15 activas y 4 archivadas.
    private func openArchived(pro: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: pro, seed: "cuentas-24")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let archived = app.buttons["accounts_archived_row"]
        var swipes = 0
        while !archived.isHittable && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(archived.waitForExistence(timeout: 10), "No está la fila «Archivadas» (accounts_archived_row).")
        archived.tap()
        XCTAssertTrue(app.buttons["archived_row_Archivada QA 1"].waitForExistence(timeout: 10),
                      "La lista de archivadas no enseña las de la semilla.")
        return app
    }

    func test_archivadas_desarchivarTres_yDeshacerLasDejaArchivadas() {
        let app = openArchived(pro: true)
        app.buttons["archived_select_toggle"].tap()
        for index in 1...3 {
            app.buttons["archived_row_Archivada QA \(index)"].tap()
        }
        XCTAssertTrue(app.staticTexts["archived_selected_count"].label.contains("3"), "No cuenta 3 seleccionadas.")
        app.buttons["archived_unarchive_button"].tap()

        let undo = app.buttons["archived_unarchive_undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Desarchivar no dejó el aviso con «Deshacer».")
        XCTAssertFalse(app.buttons["archived_row_Archivada QA 1"].exists, "La cuenta desarchivada sigue en Archivadas.")
        XCTAssertTrue(app.buttons["archived_row_Archivada QA 4"].exists, "Se desarchivó una que no estaba marcada.")
        capture(app, "archivadas-deshacer")
        undo.tap()
        for index in 1...3 {
            XCTAssertTrue(app.buttons["archived_row_Archivada QA \(index)"].waitForExistence(timeout: 5),
                          "«Deshacer» no volvió a archivar «Archivada QA \(index)».")
        }
    }

    func test_archivadas_planGratis_avisaAntesYNoDesarchiva() {
        let app = openArchived(pro: false)
        app.buttons["archived_select_toggle"].tap()
        app.buttons["archived_row_Archivada QA 1"].tap()
        app.buttons["archived_unarchive_button"].tap()

        let notNow = app.alerts.buttons["Ahora no"].firstMatch
        XCTAssertTrue(notNow.waitForExistence(timeout: 5), "Con el plan gratis no avisó del límite antes de desarchivar.")
        XCTAssertTrue(app.alerts.buttons["Ver Yala Pro"].firstMatch.exists, "El aviso no ofrece Yala Pro.")
        capture(app, "archivadas-limite-gratis")
        notNow.tap()
        XCTAssertTrue(app.buttons["archived_row_Archivada QA 1"].waitForExistence(timeout: 5),
                      "Con el plan gratis la cuenta se desarchivó igual.")
        XCTAssertFalse(app.buttons["archived_unarchive_undo"].exists, "Salió el aviso de desarchivar sin desarchivar.")
    }
}
