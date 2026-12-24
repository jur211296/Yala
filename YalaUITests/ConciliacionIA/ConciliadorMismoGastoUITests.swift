//
//  ConciliadorMismoGastoUITests.swift
//  YalaUITests
//
//  «¿Son el mismo gasto?» en el conciliador (YAL-712), con el PDF inventado del perfil `parejas`: el permiso de IA en iCloud,
//  las respuestas una por una, deshacer y guardar. Con `TEST_RUNNER_CAPTURA_DIR` deja además las capturas del PR
//  (`TEST_RUNNER_CAPTURA_OSCURO=1`, `TEST_RUNNER_CAPTURA_TEXTO=<categoría de texto>`).
//

import XCTest

final class ConciliadorMismoGastoUITests: XCTestCase {

    private let entorno = ProcessInfo.processInfo.environment
    private var oscuro: Bool { entorno["CAPTURA_OSCURO"] == "1" }

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = oscuro ? .dark : .light
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    /// Con la IA salen cuatro pares; «Sí», «No» y «Deshacer» mueven la tarjeta, la cuenta y lo que falta.
    func test_conLaIA_preguntaUnaPorUna_yGuarda() {
        let app = abrirResultado(permiso: "conciliador_ai_allow")
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "1 de 4"))
        XCTAssertTrue(esperar(app, "conciliador_result_title", contiene: "2"), "Lo que se pregunta contó como falta.")
        captura(app, "1-varios")

        app.buttons["conciliador_same_yes"].tap()
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "2 de 4"))
        captura(app, "2-uno-resuelto")

        app.buttons["conciliador_same_no"].tap()
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "3 de 4"))
        XCTAssertTrue(esperar(app, "conciliador_result_title", contiene: "3"), "«Agregar aparte» no sumó a lo que falta.")

        app.buttons["conciliador_same_undo"].tap()
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "2 de 4"))
        XCTAssertTrue(esperar(app, "conciliador_result_title", contiene: "2"), "«Deshacer» no lo quitó de lo que falta.")

        app.buttons["conciliador_same_yes"].tap()
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "3 de 4"))
        app.buttons["conciliador_same_yes"].tap()
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "4 de 4"))
        app.buttons["conciliador_same_yes"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_same_done"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["conciliador_same_yes"].exists)
        captura(app, "3-todo-resuelto")

        app.buttons["conciliador_register"].tap()
        XCTAssertTrue(app.staticTexts["conciliador_done_title"].waitForExistence(timeout: 8))
        captura(app, "4-listo")
    }

    /// «Ahora no» sigue con lo que ven las reglas del teléfono: tres pares, sin el que solo ve la IA.
    func test_ahoraNo_sigueConLasReglas() {
        let app = abrirResultado(permiso: "conciliador_ai_not_now", capturaPermiso: true)
        XCTAssertTrue(esperar(app, "conciliador_same_count", contiene: "1 de 3"))
        captura(app, "5-sin-ia")
        if entorno["CAPTURA_TEXTO"] != nil {
            app.swipeUp()
            captura(app, "6-sin-ia-abajo")
        }
    }

    // MARK: - Andamio

    private func abrirResultado(permiso: String, capturaPermiso: Bool = false) -> XCUIApplication {
        var args = ["-uitest-conciliador", "parejas", "-userTheme", oscuro ? "8" : "1"]  // `AppTheme`: Liquid Glass, el de fábrica, y claro
        if let texto = entorno["CAPTURA_TEXTO"] { args += ["-UIPreferredContentSizeCategoryName", texto] }
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", aiConsent: true, extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 15) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let cuenta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Sueldo.")).firstMatch
        for _ in 0..<8 where !cuenta.exists { primera.swipeLeft() }
        XCTAssertTrue(cuenta.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Sueldo».")
        cuenta.tap()
        let fila = app.buttons["account_detail_reconcile"]
        XCTAssertTrue(fila.waitForExistence(timeout: 8))
        for _ in 0..<4 where !fila.isHittable { app.swipeUp() }
        fila.tap()
        let pdf = app.buttons["conciliador_pick_pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 8))
        for _ in 0..<4 where !pdf.isHittable { app.swipeUp() }
        pdf.tap()

        let boton = app.buttons[permiso].firstMatch
        XCTAssertTrue(boton.waitForExistence(timeout: 20), "En iCloud no pidió el permiso antes de usar la IA.")
        XCTAssertFalse(app.staticTexts["conciliador_result_title"].exists, "Enseñó el resultado antes de contestar.")
        if capturaPermiso { captura(app, "0-permiso") }
        boton.tap()
        XCTAssertTrue(app.staticTexts["conciliador_result_title"].waitForExistence(timeout: 20))
        return app
    }

    private func esperar(_ app: XCUIApplication, _ id: String, contiene texto: String) -> Bool {
        app.staticTexts.matching(identifier: id).matching(NSPredicate(format: "label CONTAINS %@", texto))
            .firstMatch.waitForExistence(timeout: 6)
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta = entorno["CAPTURA_DIR"] else { return }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "asienta")], timeout: 0.8)
        let prefijo = entorno["CAPTURA_PREFIJO"] ?? (oscuro ? "oscuro" : "claro")
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(carpeta)/\(prefijo)-\(nombre).png"))
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}
