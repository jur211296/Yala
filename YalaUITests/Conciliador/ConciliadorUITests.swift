//
//  ConciliadorUITests.swift
//  YalaUITests
//
//  El conciliador de 2.4 desde la hoja de la cuenta, sin IA: el estado de cuenta es un PDF INVENTADO y cada página
//  «se lee» con movimientos de prueba (`ConciliadorSemillaUITest`). La cuenta «PRUEBA Sueldo» la siembra la propia
//  semilla. Cubre: el regalo sin Pro, la lectura, el resultado (A1) con lo que falta marcado, «Registrar» que guarda
//  directo, la oferta de Pro con el regalo usado y dos estados raros (todo cuadra, una página que no se lee).
//

import XCTest

final class ConciliadorUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Andamio

    private func lanzar(_ perfil: String, regaloUsado: Bool = false, pro: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var extra = ["-uitest-conciliador", perfil]
        if regaloUsado { extra.append("-uitest-conciliador-regalo-usado") }
        app.launchForUITest(pro: pro, seed: "minimal", aiConsent: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForExistence(timeout: 10), "La app no llegó al Panel.")
        return app
    }

    /// Abre la hoja de «PRUEBA Sueldo» desde el carrusel del Panel.
    private func abrirCuenta(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let first = app.buttons["panel_account_card_0"]
        if !first.waitForExistence(timeout: 3) {
            app.buttons["panel_panorama_header"].tap()
        }
        XCTAssertTrue(first.waitForExistence(timeout: 5), "No apareció la primera tarjeta.", file: file, line: line)
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Sueldo.")).firstMatch
        var swipes = 0
        while !card.exists && swipes < 8 {
            first.swipeLeft()
            swipes += 1
        }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Sueldo».", file: file, line: line)
        card.tap()
        XCTAssertTrue(app.descendants(matching: .any)["account_detail_sheet"].firstMatch.waitForExistence(timeout: 8),
                      "No abrió la hoja de la cuenta.", file: file, line: line)
    }

    /// Toca «¿No cuadra con tu banco?» bajando por la hoja si hace falta.
    private func tocarConciliar(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let fila = app.buttons["account_detail_reconcile"]
        var swipes = 0
        while !(fila.exists && fila.isHittable) && swipes < 4 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "Falta la fila del conciliador.", file: file, line: line)
        fila.tap()
    }

    private func leerPDF(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_setup_title"].firstMatch.waitForExistence(timeout: 8),
                      "No abrió el conciliador.", file: file, line: line)
        app.buttons["conciliador_pick_pdf"].tap()
    }

    /// Desplaza la lista hasta que el elemento queda entre la barra de arriba y el panel de abajo. `isHittable` no basta: en
    /// un iPhone SE dice que sí con la fila tapada por el panel, y el toque caía en él (YAL-773).
    private func subirSobreLaBarra(_ app: XCUIApplication, _ elemento: XCUIElement,
                                   file: StaticString = #filePath, line: UInt = #line) {
        let panel = app.descendants(matching: .any)["conciliador_balance_bar"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5), "Falta el panel del saldo.", file: file, line: line)
        // El panel empieza unos puntos por encima de su primer texto.
        let techo = app.navigationBars.firstMatch.frame.maxY
        let suelo = panel.frame.minY - 24
        for _ in 0..<12 {
            if elemento.exists, elemento.frame.minY >= techo, elemento.frame.maxY <= suelo { return }
            let sube = !elemento.exists || elemento.frame.maxY > suelo
            let centro = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(
                CGVector(dx: 0, dy: (techo + suelo) / 2))
            centro.press(forDuration: 0.05, thenDragTo: centro.withOffset(CGVector(dx: 0, dy: sube ? -120 : 80)))
        }
        XCTFail("El elemento no llegó a verse sobre el panel de abajo.", file: file, line: line)
    }

    // MARK: - Casos

    /// Sin Pro y sin usar el regalo: la fila dice «1 gratis al mes»; la lectura del PDF da el resultado con lo que falta ya
    /// marcado, y «Registrar» guarda directo y gasta el regalo.
    func test_regalo_pdf_resultado_registrar() {
        let app = lanzar("datos")
        abrirCuenta(app)
        XCTAssertTrue(app.descendants(matching: .any)["account_detail_reconcile_gift"].firstMatch
            .waitForExistence(timeout: 5), "Sin Pro, la fila tiene que decir que hay una gratis al mes.")
        tocarConciliar(app)
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_gift_note"].firstMatch.waitForExistence(timeout: 5),
                      "Falta el aviso del regalo.")
        leerPDF(app)

        let titulo = app.descendants(matching: .any)["conciliador_result_title"].firstMatch
        XCTAssertTrue(titulo.waitForExistence(timeout: 20), "La lectura no llegó al resultado.")
        let marcas = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "conciliador_mark_"))
        XCTAssertEqual(marcas.count, 4, "Faltan 4 movimientos del banco: delivery, taxi, supermercado y transferencia.")
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_balance_tag"].firstMatch.exists,
                      "Falta la etiqueta del saldo.")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "conciliador_amount_")).firstMatch.exists,
                      "Falta el monto distinto (grifo).")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "conciliador_move_")).firstMatch.exists,
                      "Falta el registro que solo está en Yala (taxi en efectivo).")

        // La transferencia de +200 es un ingreso: la lectura no le pone categoría, así que «Registrar» espera y lo dice.
        let registrar = app.buttons["conciliador_register"]
        XCTAssertTrue(registrar.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_need_category"].firstMatch.exists,
                      "Falta el aviso de que un marcado no tiene categoría.")
        XCTAssertFalse(registrar.isEnabled, "Con un marcado sin categoría, «Registrar» no se puede tocar.")
        // Desmarcarla (fila 7: la tercera de la página 2) deja registrar el resto.
        let transferencia = app.buttons["conciliador_mark_7"]
        subirSobreLaBarra(app, transferencia)
        transferencia.tap()
        XCTAssertTrue(registrar.waitForExistence(timeout: 2))
        XCTAssertTrue(registrar.isEnabled, "Sin el marcado sin categoría, «Registrar» tiene que poder tocarse.")
        XCTAssertFalse(app.descendants(matching: .any)["conciliador_need_category"].firstMatch.exists)
        registrar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_done_title"].firstMatch.waitForExistence(timeout: 10),
                      "«Registrar» no llegó a la pantalla final.")
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_gift_used"].firstMatch.exists,
                      "La pantalla final tiene que decir que se usó la conciliación gratis.")
    }

    /// Con la gratis del mes ya usada en otra cuenta y sin Pro, la fila dice «Pro» y tocarla abre la oferta, no el conciliador.
    func test_regaloUsado_abreLaOfertaPro() {
        let app = lanzar("datos", regaloUsado: true)
        abrirCuenta(app)
        XCTAssertTrue(app.descendants(matching: .any)["account_detail_reconcile_pro"].firstMatch
            .waitForExistence(timeout: 5), "Con el regalo usado, la fila tiene que llevar la insignia Pro.")
        tocarConciliar(app)
        XCTAssertTrue(app.descendants(matching: .any)["upgrade_prompt_title"].firstMatch.waitForExistence(timeout: 8),
                      "No abrió la oferta de Pro.")
        XCTAssertFalse(app.descendants(matching: .any)["conciliador_setup_title"].firstMatch.exists,
                       "Sin Pro y sin regalo no se abre el conciliador.")
    }

    /// Con Pro y un estado de cuenta igual a Yala: «Todo cuadra».
    func test_pro_todoCuadra() {
        let app = lanzar("cuadra", pro: true)
        abrirCuenta(app)
        XCTAssertFalse(app.descendants(matching: .any)["account_detail_reconcile_gift"].firstMatch.exists,
                       "Con Pro la fila no habla de regalo.")
        tocarConciliar(app)
        leerPDF(app)
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_state_ok"].firstMatch.waitForExistence(timeout: 20),
                      "Con todo igual tenía que salir «Todo cuadra».")
    }

    /// Sin registros del mes y con un ingreso sin categoría: «vacío» no deja un botón apagado, lleva a la lista.
    func test_vacioSinCategoria_llevaALaLista() {
        let app = lanzar("vacio", pro: true)
        abrirCuenta(app)
        tocarConciliar(app)
        leerPDF(app)
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_state_empty"].firstMatch.waitForExistence(timeout: 20),
                      "Sin registros del mes tenía que salir «vacío».")
        let elegir = app.buttons["conciliador_pick_categories"]
        XCTAssertTrue(elegir.waitForExistence(timeout: 5), "Con la transferencia sin categoría falta «Elegir categorías».")
        elegir.tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_result_title"].firstMatch.waitForExistence(timeout: 10),
                      "«Elegir categorías» tenía que abrir la lista.")
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_need_category"].firstMatch.exists,
                      "En la lista se explica qué fila espera su categoría.")
    }

    /// La página 2 no se lee: se dice cuál y se puede seguir con lo leído.
    func test_paginaQueNoSeLee_sigueConLoLeido() {
        let app = lanzar("error", pro: true)
        abrirCuenta(app)
        tocarConciliar(app)
        leerPDF(app)
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_state_pages"].firstMatch.waitForExistence(timeout: 30),
                      "Faltó el aviso de la página que no se leyó.")
        app.buttons["conciliador_continue_partial"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_result_title"].firstMatch.waitForExistence(timeout: 10),
                      "«Seguir con lo leído» no llegó al resultado.")
    }

    /// A la página 2 se le acaba el tiempo: el aviso no dice que no se lee bien, y volver a leer pide solo esa página.
    func test_paginaQueTardaDemasiado_loDiceYSePuedeReleer() {
        let app = lanzar("tiempo", pro: true)
        abrirCuenta(app)
        tocarConciliar(app)
        leerPDF(app)
        let estado = app.descendants(matching: .any)["conciliador_state_pages"].firstMatch
        XCTAssertTrue(estado.waitForExistence(timeout: 30), "Faltó el aviso de la página que tardó demasiado.")
        XCTAssertTrue(app.staticTexts["La página 2 tardó demasiado en leerse. Intenta de nuevo."].exists,
                      "El aviso no dice que se agotó el tiempo.")
        XCTAssertFalse(app.staticTexts["La página 2 no se lee bien"].exists)
        app.buttons["conciliador_read_again"].tap()
        XCTAssertTrue(estado.waitForExistence(timeout: 30), "Volver a leer no terminó.")
        XCTAssertTrue(app.buttons["conciliador_continue_partial"].exists, "Se perdió lo leído de la página 1.")
    }
}
