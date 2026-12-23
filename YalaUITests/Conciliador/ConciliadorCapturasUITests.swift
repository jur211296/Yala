//
//  ConciliadorCapturasUITests.swift
//  YalaUITests
//
//  Capturas del conciliador de 2.4 para la evidencia del PR. No fija nada. Se corre a mano con
//  `TEST_RUNNER_CAPTURA_DIR=<carpeta>`; opcionales `TEST_RUNNER_CAPTURA_OSCURO=1`, `TEST_RUNNER_CAPTURA_TEMA` (`AppTheme`), `TEST_RUNNER_CAPTURA_TEXTO`
//  (categoría de texto, p. ej. `UICTContentSizeCategoryAccessibilityXXXL`) y `TEST_RUNNER_CAPTURA_PREFIJO`. Sin la
//  carpeta, se salta. Datos: la semilla `ConciliadorSemillaUITest` (PDF inventado, cuenta «PRUEBA Sueldo»).
//

import XCTest

final class ConciliadorCapturasUITests: XCTestCase {

    private var folder: String?
    private var prefijo = "claro"

    override func setUpWithError() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        folder = env["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        prefijo = env["CAPTURA_PREFIJO"] ?? (env["CAPTURA_OSCURO"] == "1" ? "oscuro" : "claro")
        XCUIDevice.shared.appearance = env["CAPTURA_OSCURO"] == "1" ? .dark : .light
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    /// Entrada, ajustes, lectura, resultado («A S/ X»; «Cuadra» al mover el taxi en efectivo) y cierre.
    func test_capturas_flujo() {
        let app = lanzar("datos")
        abrirCuenta(app)
        shot(app, "01-entrada")
        app.buttons["account_detail_reconcile"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_setup_title"].firstMatch.waitForExistence(timeout: 8))
        pause(0.8)
        shot(app, "02-carga")
        app.buttons["conciliador_pick_pdf"].tap()
        pause(0.5)
        shot(app, "03-lectura")
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_result_title"].firstMatch.waitForExistence(timeout: 20))
        pause(0.8)
        shot(app, "04-resultado-a")
        app.swipeUp()
        pause(0.6)
        shot(app, "05-resultado-abajo")
        // «Cuadra»: el taxi en efectivo se mueve a otra cuenta y el saldo llega al del banco. Con texto de
        // accesibilidad la barra y sus botones van al final de la lista, así que se baja hasta cada cosa.
        let mover = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "conciliador_move_")).firstMatch
        var vueltas = 0
        while !(mover.exists && mover.isHittable) && vueltas < 10 {
            app.swipeUp()
            vueltas += 1
        }
        if mover.exists {
            let etiqueta = mover.label
            mover.tap()
            let opcion = app.buttons.matching(NSPredicate(format: "label == %@", etiqueta))
            if opcion.count > 1 { opcion.element(boundBy: opcion.count - 1).tap() } else { opcion.firstMatch.tap() }
            pause(0.8)
            shot(app, "05b-resultado-cuadra")
        }
        // La transferencia es un ingreso sin categoría: se desmarca para poder registrar el resto.
        let registrar = app.buttons["conciliador_register"]
        let transferencia = app.buttons["conciliador_mark_7"]
        if !(registrar.exists && registrar.isEnabled) {
            vueltas = 0
            while !(transferencia.exists && transferencia.isHittable) && vueltas < 12 {
                app.swipeDown()
                vueltas += 1
            }
            if transferencia.exists { transferencia.tap() }
        }
        vueltas = 0
        while !(registrar.exists && registrar.isHittable) && vueltas < 15 {
            app.swipeUp()
            vueltas += 1
        }
        pause(0.4)
        if registrar.exists && registrar.isEnabled {
            registrar.tap()
            if app.descendants(matching: .any)["conciliador_done_title"].firstMatch.waitForExistence(timeout: 10) {
                pause(0.6)
                shot(app, "06-cierre")
            }
        }
    }

    /// Los cuatro estados raros y «Todo cuadra».
    func test_capturas_estados() {
        for (perfil, id, nombre) in [("cuadra", "conciliador_state_ok", "07-cuadra"),
                                     ("vacio", "conciliador_state_empty", "08-vacio"),
                                     ("error", "conciliador_state_pages", "09-paginas"),
                                     ("tiempo", "conciliador_state_pages", "09-paginas-tiempo"),
                                     ("otra", "conciliador_state_other", "10-otra-cuenta"),
                                     ("nada", "conciliador_state_nothing", "11-nada-leido")] {
            let app = lanzar(perfil)
            abrirCuenta(app)
            app.buttons["account_detail_reconcile"].tap()
            XCTAssertTrue(app.buttons["conciliador_pick_pdf"].waitForExistence(timeout: 8))
            app.buttons["conciliador_pick_pdf"].tap()
            if app.descendants(matching: .any)[id].firstMatch.waitForExistence(timeout: 30) {
                pause(0.6)
                shot(app, nombre)
            } else {
                XCTFail("No salió \(id) con el perfil \(perfil).")
            }
            app.terminate()
        }
    }

    /// La segunda vez sin Pro: la insignia y la oferta.
    func test_capturas_ofertaPro() {
        let app = lanzar("datos", extra: ["-uitest-conciliador-regalo-usado"])
        abrirCuenta(app)
        shot(app, "12-fila-pro")
        app.buttons["account_detail_reconcile"].tap()
        if app.descendants(matching: .any)["upgrade_prompt_title"].firstMatch.waitForExistence(timeout: 8) {
            pause(0.8)
            shot(app, "13-oferta-pro")
        }
    }

    // MARK: - Andamio

    private func lanzar(_ perfil: String, extra: [String] = []) -> XCUIApplication {
        // El tema de fábrica es Liquid Glass: sin `CAPTURA_TEMA` (valor de `AppTheme`), claro = 1 y oscuro = 2.
        let env = ProcessInfo.processInfo.environment
        let tema = env["CAPTURA_TEMA"] ?? (env["CAPTURA_OSCURO"] == "1" ? "2" : "1")
        var args = ["-uitest-conciliador", perfil, "-userTheme", tema] + extra
        if let size = ProcessInfo.processInfo.environment["CAPTURA_TEXTO"] {
            args += ["-UIPreferredContentSizeCategoryName", size]
        }
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", aiConsent: true, extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForExistence(timeout: 15), "La app no llegó al Panel.")
        return app
    }

    private func abrirCuenta(_ app: XCUIApplication) {
        let first = app.buttons["panel_account_card_0"]
        if !first.waitForExistence(timeout: 3) {
            app.buttons["panel_panorama_header"].tap()
        }
        XCTAssertTrue(first.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Sueldo.")).firstMatch
        var swipes = 0
        while !card.exists && swipes < 8 {
            first.swipeLeft()
            swipes += 1
        }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Sueldo».")
        card.tap()
        XCTAssertTrue(app.descendants(matching: .any)["account_detail_sheet"].firstMatch.waitForExistence(timeout: 8))
        let fila = app.buttons["account_detail_reconcile"]
        var bajadas = 0
        while !(fila.exists && fila.isHittable) && bajadas < 4 {
            app.swipeUp()
            bajadas += 1
        }
        pause(0.8)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(prefijo)-\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }
}
