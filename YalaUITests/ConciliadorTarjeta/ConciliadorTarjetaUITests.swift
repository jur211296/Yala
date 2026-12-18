//
//  ConciliadorTarjetaUITests.swift
//  YalaUITests
//
//  El conciliador en una tarjeta de crédito (card YAL-566), sin IA: la semilla `-uitest-conciliador tarjeta` siembra
//  «PRUEBA Visa» (S/, corte el 20) con su línea «PRUEBA Visa US$» y un estado de cuenta INVENTADO en las dos monedas
//  (`ConciliadorSemillaUITest`). Cubre: la fila en la hoja de la tarjeta, el ciclo en vez del mes, el resultado en soles y
//  en dólares con su barra, la cuota ya registrada desmarcada, «Registrar» que guarda cada fila en su línea y que volver
//  a conciliar el mismo ciclo ya no las muestra.
//
//  Las capturas de la evidencia salen del mismo recorrido con `TEST_RUNNER_CAPTURA_DIR` (y opcionales
//  `TEST_RUNNER_CAPTURA_OSCURO=1`, `TEST_RUNNER_CAPTURA_TEXTO`); sin la carpeta, `test_capturas` se salta.
//

import XCTest

final class ConciliadorTarjetaUITests: XCTestCase {

    private var carpeta: String?
    private var prefijo = "claro"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        carpeta = env["CAPTURA_DIR"]
        prefijo = env["CAPTURA_PREFIJO"] ?? (env["CAPTURA_OSCURO"] == "1" ? "oscuro" : "claro")
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    // MARK: - Andamio

    private func lanzar(capturas: Bool = false) -> XCUIApplication {
        var args = ["-uitest-conciliador", "tarjeta"]
        let env = ProcessInfo.processInfo.environment
        if capturas {
            XCUIDevice.shared.appearance = env["CAPTURA_OSCURO"] == "1" ? .dark : .light
            args += ["-userTheme", env["CAPTURA_OSCURO"] == "1" ? "2" : "1"]
            if let texto = env["CAPTURA_TEXTO"] { args += ["-UIPreferredContentSizeCategoryName", texto] }
        }
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", aiConsent: true, extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForExistence(timeout: 15), "La app no llegó al Panel.")
        return app
    }

    /// Abre la hoja de «PRUEBA Visa» desde el carrusel del Panel.
    private func abrirTarjeta(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let first = app.buttons["panel_account_card_0"]
        if !first.waitForExistence(timeout: 3) {
            app.buttons["panel_panorama_header"].tap()
        }
        XCTAssertTrue(first.waitForExistence(timeout: 5), "No apareció la primera tarjeta.", file: file, line: line)
        let tarjeta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Visa.")).firstMatch
        var swipes = 0
        while !tarjeta.exists && swipes < 8 {
            first.swipeLeft()
            swipes += 1
        }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Visa».", file: file, line: line)
        tarjeta.tap()
        XCTAssertTrue(app.descendants(matching: .any)["account_detail_sheet"].firstMatch.waitForExistence(timeout: 8),
                      "No abrió la hoja de la tarjeta.", file: file, line: line)
    }

    /// Baja por la hoja hasta la fila «¿No cuadra con tu banco?».
    private func filaConciliar(_ app: XCUIApplication) -> XCUIElement {
        let fila = app.buttons["account_detail_reconcile"]
        var swipes = 0
        while !(fila.exists && fila.isHittable) && swipes < 5 {
            app.swipeUp()
            swipes += 1
        }
        return fila
    }

    /// Abre el conciliador y lee el PDF inventado hasta el resultado (o un estado sin lista).
    private func conciliar(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let fila = filaConciliar(app)
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "Falta la fila del conciliador en la tarjeta.",
                      file: file, line: line)
        fila.tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_setup_title"].firstMatch.waitForExistence(timeout: 8),
                      "No abrió el conciliador.", file: file, line: line)
        app.buttons["conciliador_pick_pdf"].tap()
    }

    private func existe(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 0) -> Bool {
        let elemento = app.descendants(matching: .any)[id].firstMatch
        return timeout > 0 ? elemento.waitForExistence(timeout: timeout) : elemento.exists
    }

    /// Baja hasta que el elemento se pueda tocar (con texto grande la lista es larga).
    private func bajarHasta(_ app: XCUIApplication, _ elemento: XCUIElement) {
        var vueltas = 0
        while !(elemento.exists && elemento.isHittable) && vueltas < 8 {
            app.swipeUp()
            vueltas += 1
        }
    }

    // MARK: - Casos

    /// Fila en la tarjeta → ciclo → soles y dólares con su barra → la cuota desmarcada con su aviso → «Registrar» guarda
    /// lo de las dos monedas, cada fila en su línea → volver a conciliar el mismo ciclo ya no muestra esas filas.
    func test_tarjeta_cicloDosMonedasCuotaYRegistrar() {
        let app = lanzar()
        abrirTarjeta(app)

        // El ciclo, no el mes: el selector dice «Ciclo».
        let fila = filaConciliar(app)
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "La tarjeta de crédito tiene que ofrecer conciliar.")
        fila.tap()
        let rotulo = app.staticTexts["conciliador_period_label"]
        XCTAssertTrue(rotulo.waitForExistence(timeout: 8), "Falta el rótulo del período.")
        XCTAssertNotEqual(rotulo.label, "Mes", "En una tarjeta con día de corte se elige el ciclo, no el mes.")
        app.buttons["conciliador_pick_pdf"].tap()

        // Soles: falta el restaurante (fila 3); la cuota (fila 2) va aparte, desmarcada.
        XCTAssertTrue(existe(app, "conciliador_result_title", timeout: 20), "La lectura no llegó al resultado.")
        XCTAssertTrue(existe(app, "conciliador_currency_PEN"), "Falta el segmento de soles.")
        XCTAssertTrue(existe(app, "conciliador_currency_USD"), "Falta el segmento de dólares.")
        XCTAssertTrue(app.buttons["conciliador_currency_PEN"].label.contains("1"),
                      "Con un registro por registrar, el segmento de soles dice cuántos faltan, no «Cuadra».")
        XCTAssertTrue(existe(app, "conciliador_mark_3"), "En soles falta el restaurante.")
        XCTAssertFalse(existe(app, "conciliador_mark_5"), "Spotify es de los dólares: no va en la lista de soles.")
        XCTAssertFalse(existe(app, "conciliador_mark_2"), "La cuota no es un faltante.")
        XCTAssertTrue(existe(app, "conciliador_balance_bar"), "Falta la barra del saldo.")
        let plegable = app.buttons["conciliador_installments_toggle"]
        bajarHasta(app, plegable)
        XCTAssertTrue(plegable.exists, "Falta la sección «Ya registradas en cuotas».")
        plegable.tap()
        let cuota = app.buttons["conciliador_installment_mark_2"]
        XCTAssertTrue(cuota.waitForExistence(timeout: 3), "La cuota 2 de 6 tiene que salir en su sección.")
        XCTAssertFalse(cuota.isSelected, "La cuota ya registrada sale desmarcada.")

        // Dólares: la lista y la barra siguen a la moneda elegida.
        let dolares = app.buttons["conciliador_currency_USD"]
        var subidas = 0
        while !(dolares.exists && dolares.isHittable) && subidas < 8 {
            app.swipeDown()
            subidas += 1
        }
        dolares.tap()
        XCTAssertTrue(existe(app, "conciliador_mark_5", timeout: 3), "En dólares falta Spotify.")
        XCTAssertFalse(existe(app, "conciliador_mark_3"), "El restaurante es de los soles.")

        // «Registrar» guarda lo marcado de las dos monedas.
        let registrar = app.buttons["conciliador_register"]
        bajarHasta(app, registrar)
        XCTAssertTrue(registrar.waitForExistence(timeout: 5))
        XCTAssertTrue(registrar.isEnabled, "Con lo de las dos monedas categorizado, «Registrar» se puede tocar.")
        registrar.tap()
        XCTAssertTrue(existe(app, "conciliador_done_title", timeout: 10), "«Registrar» no llegó al cierre.")
        XCTAssertTrue(existe(app, "conciliador_done_line_PEN"), "El cierre va por moneda: falta la de soles.")
        XCTAssertTrue(existe(app, "conciliador_done_line_USD"), "El cierre va por moneda: falta la de dólares.")
        app.buttons["conciliador_done"].tap()

        // El mismo ciclo otra vez: lo registrado ya está en cada línea y no vuelve a faltar.
        XCTAssertTrue(app.descendants(matching: .any)["account_detail_sheet"].firstMatch.waitForExistence(timeout: 8))
        conciliar(app)
        let resultado = app.descendants(matching: .any)["conciliador_result_title"].firstMatch
        let cuadra = app.descendants(matching: .any)["conciliador_state_title"].firstMatch
        let llego = resultado.waitForExistence(timeout: 20) || cuadra.exists
        XCTAssertTrue(llego, "La segunda lectura no llegó a ninguna pantalla.")
        XCTAssertFalse(existe(app, "conciliador_mark_3"), "El restaurante ya se registró en la línea de soles.")
        if existe(app, "conciliador_currency_USD") { app.buttons["conciliador_currency_USD"].tap() }
        XCTAssertFalse(existe(app, "conciliador_mark_5"), "Spotify ya se registró en la línea de dólares.")
    }

    /// Las capturas de la evidencia del PR: fila, ciclo, soles, dólares, cuotas y cierre. No fija nada.
    func test_capturas() throws {
        try XCTSkipIf(carpeta == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        continueAfterFailure = true
        let app = lanzar(capturas: true)
        abrirTarjeta(app)
        _ = filaConciliar(app)
        pausa(0.8)
        foto(app, "01-fila")
        app.buttons["account_detail_reconcile"].tap()
        _ = existe(app, "conciliador_setup_title", timeout: 8)
        pausa(0.8)
        foto(app, "02-ciclo")
        app.buttons["conciliador_pick_pdf"].tap()
        _ = existe(app, "conciliador_result_title", timeout: 20)
        pausa(0.8)
        foto(app, "03-soles")
        let plegable = app.buttons["conciliador_installments_toggle"]
        bajarHasta(app, plegable)
        if plegable.exists { plegable.tap() }
        pausa(0.8)
        foto(app, "04-cuotas")
        let dolares = app.buttons["conciliador_currency_USD"]
        var subidas = 0
        while !(dolares.exists && dolares.isHittable) && subidas < 8 {
            app.swipeDown()
            subidas += 1
        }
        if dolares.exists { dolares.tap() }
        pausa(0.8)
        foto(app, "05-dolares")
        let registrar = app.buttons["conciliador_register"]
        bajarHasta(app, registrar)
        if registrar.exists { registrar.tap() }
        _ = existe(app, "conciliador_done_title", timeout: 10)
        pausa(0.8)
        foto(app, "06-cierre")
    }

    private func foto(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta else { return }
        let url = URL(fileURLWithPath: carpeta).appendingPathComponent("\(prefijo)-\(nombre).png")
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }

    private func pausa(_ segundos: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: segundos)
    }
}
