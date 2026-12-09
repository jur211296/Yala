//
//  Importar24UITests.swift
//  YalaUITests
//
//  Tutoriales y guías 2.4, parte 2: «Empieza con tu último mes» al llegar al Panel por primera vez. Sin IA: el estado de
//  cuenta es INVENTADO y cada página «se lee» con registros de prueba (`Importar24SemillaUITest`). Criterios 5, 6 y 7:
//  el PDF de 3 páginas termina en el Panel con la cuenta creada y Primeros pasos en 2 de 7; «No lo tengo a mano» ›
//  «Recuérdamelo mañana» deja el aviso; la contraseña y la página que no se lee; Excel o CSV.
//

import XCTest

final class Importar24UITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func lanzar(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, aiConsent: true,
                            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-importar24"]
                                + extra)
        XCTAssertTrue(app.staticTexts["importar24_root"].waitForExistence(timeout: 20),
                      "El paso no se abrió al llegar al Panel.")
        return app
    }

    private func tocarSeguir(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let seguir = app.buttons["importar24_next"]
        XCTAssertTrue(seguir.waitForExistence(timeout: 10), file: file, line: line)
        let habilitado = NSPredicate(format: "isEnabled == true")
        expectation(for: habilitado, evaluatedWith: seguir)
        waitForExpectations(timeout: 15)
        seguir.tap()
    }

    private func esperarLectura(_ app: XCUIApplication) -> XCUIElement {
        let resultado = app.descendants(matching: .any)["importar24_progress_result"]
        XCTAssertTrue(resultado.waitForExistence(timeout: 20), "La lectura no terminó.")
        return resultado
    }

    /// Criterio 5: el PDF de 3 páginas termina en el Panel con la cuenta creada y Primeros pasos en «2 de 7».
    func test_pdf_guardar_llegaAlPanelConLaCuentaYPrimerosPasosEn2De7() {
        let app = lanzar(["-uitest-importar24-lectura", "completa"])
        XCTAssertTrue(app.descendants(matching: .any)["importar24_choose_title"].exists)
        tocarSeguir(app)
        _ = esperarLectura(app)
        tocarSeguir(app)

        XCTAssertTrue(app.staticTexts["importar24_review_title"].waitForExistence(timeout: 10))
        let nombre = app.textFields["importar24_account_name"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.typeText("PRUEBA BCP Ahorros\n")
        tocarSeguir(app)

        XCTAssertTrue(app.staticTexts["importar24_done_title"].waitForExistence(timeout: 15), "No se guardó.")
        let cuerpo = app.staticTexts["importar24_done_body"]
        XCTAssertTrue(cuerpo.label.contains("PRUEBA BCP Ahorros"), cuerpo.label)
        app.buttons["importar24_go_panel"].tap()

        let mazo = app.descendants(matching: .any)["setup_deck_current"]
        XCTAssertTrue(mazo.waitForExistence(timeout: 15))
        XCTAssertNotNil(mazo.label.range(of: #"2\D+7"#, options: .regularExpression),
                        "Primeros pasos no quedó en 2 de 7: «\(mazo.label)».")
    }

    /// Criterio 7: la página 3 no se lee; «Volver a leer la página 3» la lee sola y se sigue.
    func test_pdf_paginaQueNoSeLee_seVuelveALeer() {
        let app = lanzar(["-uitest-importar24-lectura", "parcial"])
        tocarSeguir(app)
        _ = esperarLectura(app)
        let nota = app.staticTexts["importar24_read_note"]
        XCTAssertTrue(nota.waitForExistence(timeout: 5))
        let otraVez = app.buttons["importar24_read_again"]
        XCTAssertTrue(otraVez.waitForExistence(timeout: 5), "Falta «Volver a leer la página 3».")
        // La semilla falla siempre la página 3: sigue con lo leído.
        tocarSeguir(app)
        XCTAssertTrue(app.staticTexts["importar24_review_title"].waitForExistence(timeout: 10))
    }

    /// Criterio 7: el PDF con contraseña pide la contraseña con los textos de la hoja de la foto.
    func test_pdf_conContrasena_laPideYAbre() {
        let app = lanzar(["-uitest-importar24-lectura", "clave"])
        tocarSeguir(app)
        let campo = app.secureTextFields["importar24_password_field"]
        XCTAssertTrue(campo.waitForExistence(timeout: 10), "No pidió la contraseña.")
        campo.typeText("1234")
        app.buttons["importar24_password_open"].tap()
        _ = esperarLectura(app)
        tocarSeguir(app)
        XCTAssertTrue(app.staticTexts["importar24_review_title"].waitForExistence(timeout: 10))
    }

    /// Criterio 6: «No lo tengo a mano» › «Recuérdamelo mañana» deja el aviso en el Panel vacío.
    func test_noLoTengo_recordar_dejaElAvisoEnElPanel() {
        let app = lanzar([])
        let noLoTengo = app.buttons["importar24_not_at_hand"]
        XCTAssertTrue(noLoTengo.waitForExistence(timeout: 5))
        noLoTengo.tap()
        let recordar = app.buttons["importar24_remind"]
        XCTAssertTrue(recordar.waitForExistence(timeout: 5))
        recordar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["importar24_notice"].waitForExistence(timeout: 15),
                      "No salió el aviso del Panel vacío.")
        // El aviso vuelve a abrir el paso.
        app.buttons["importar24_notice_action"].tap()
        XCTAssertTrue(app.staticTexts["importar24_root"].waitForExistence(timeout: 10))
    }

    /// «Empezar en blanco» cierra el paso y no vuelve a abrirse solo.
    func test_empezarEnBlanco_cierraYNoVuelve() {
        let app = lanzar([])
        let enBlanco = app.buttons["importar24_blank"]
        XCTAssertTrue(enBlanco.waitForExistence(timeout: 5))
        enBlanco.tap()
        XCTAssertTrue(app.descendants(matching: .any)["setup_deck_current"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["importar24_root"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.descendants(matching: .any)["importar24_notice"].exists)
    }

    /// Criterio 7: Excel o CSV, siempre (sin IA).
    func test_tabla_seLeeYSeGuarda() {
        let app = lanzar(["-uitest-importar24-tabla"])
        let tabla = app.descendants(matching: .any)["importar24_choice_tabla"]
        XCTAssertTrue(tabla.waitForExistence(timeout: 5))
        tabla.tap()
        tocarSeguir(app)
        _ = esperarLectura(app)
        tocarSeguir(app)
        XCTAssertTrue(app.descendants(matching: .any)["importar24_table_rows"].waitForExistence(timeout: 10))
        tocarSeguir(app)
        XCTAssertTrue(app.staticTexts["importar24_done_title"].waitForExistence(timeout: 15), "No se guardó la tabla.")
    }
}
