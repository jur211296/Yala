//
//  ConciliadorEditarFilaUITests.swift
//  YalaUITests
//
//  «Editar» una fila de la conciliación, con el diseño habitual de editar un registro: el nombre y la categoría se tocan; el
//  monto y la fecha del banco no. En una compra en cuotas completa, el total y la fecha sí. Con `TEST_RUNNER_CAPTURA_DIR` deja
//  las capturas (`TEST_RUNNER_CAPTURA_OSCURO=1`, `TEST_RUNNER_CAPTURA_TEXTO=<categoría de texto>`).
//

import XCTest

final class ConciliadorEditarFilaUITests: XCTestCase {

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

    /// Una fila normal: cambia el nombre y la lista lo enseña; el monto y la fecha se ven y no se tocan.
    func test_filaNormal_editaElNombre_yElBancoNoSeToca() {
        let app = abrirResultado(perfil: "datos", cuenta: "PRUEBA Sueldo.")
        let fila = primeraFila(app)
        let id = fila.identifier
        fila.tap()
        let nombre = app.textFields["conciliador_edit_name"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        captura(app, "fila")
        XCTAssertFalse(app.textFields["conciliador_edit_total"].exists)
        XCTAssertFalse(app.buttons["conciliador_edit_date"].exists)
        XCTAssertTrue(app.buttons["conciliador_edit_category"].exists)

        nombre.tap()
        nombre.typeText(" nuevo")
        captura(app, "fila-teclado")
        guardar(app)
        XCTAssertTrue(nombre.waitForNonExistence(timeout: 5))
        let despues = app.buttons[id].firstMatch
        XCTAssertTrue(despues.waitForExistence(timeout: 5))
        XCTAssertTrue(despues.label.contains("nuevo"), "La lista no enseña el nombre editado: \(despues.label)")
    }

    /// Una compra en cuotas completa: el total y la fecha se corrigen.
    func test_compraCompleta_corrigeElTotal() {
        let app = abrirResultado(perfil: "cuotas", cuenta: "PRUEBA Visa.")
        let completas = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "conciliador_purchase_whole_"))
        for _ in 0..<8 where completas.count == 0 || !completas.firstMatch.isHittable { app.swipeUp(velocity: .slow) }
        let id = completas.firstMatch.identifier.replacingOccurrences(of: "conciliador_purchase_whole_", with: "conciliador_row_")
        app.buttons[id].firstMatch.tap()
        let total = app.textFields["conciliador_edit_total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_edit_date"].firstMatch.exists)
        captura(app, "compra")

        // Por el borde derecho: en el centro, el cursor cae al principio y borrar no quita nada.
        total.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let antes = (total.value as? String) ?? ""
        total.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: antes.count + 2) + "4321")
        captura(app, "compra-teclado")
        guardar(app)
        XCTAssertTrue(total.waitForNonExistence(timeout: 5))
        let despues = app.buttons[id].firstMatch
        XCTAssertTrue(despues.waitForExistence(timeout: 5))
        XCTAssertTrue(despues.label.contains(" -4,321.00"),
                      "La lista no enseña el total corregido: \(despues.label)")
    }

    /// «Guardar» queda entero encima del teclado; se toca con la hoja ya quieta.
    private func guardar(_ app: XCUIApplication) {
        let boton = app.buttons["conciliador_edit_save"].firstMatch
        XCTAssertTrue(app.waitForSettledLayout(of: boton), "«Guardar» no dejó de moverse")
        let teclado = app.keyboards.firstMatch
        if entorno["CAPTURA_TEXTO"] == nil, teclado.exists {
            XCTAssertLessThanOrEqual(boton.frame.maxY, teclado.frame.minY + 1, "El teclado tapa «Guardar»")
        }
        boton.tap()
    }

    // MARK: - Andamio

    private func primeraFila(_ app: XCUIApplication) -> XCUIElement {
        let filas = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "conciliador_row_"))
        XCTAssertTrue(filas.firstMatch.waitForExistence(timeout: 5))
        // Arrastres cortos: con texto grande, un desliz entero deja la fila bajo la barra de arriba.
        for _ in 0..<8 where filas.firstMatch.frame.midY > app.frame.height * 0.6 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                       withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        return filas.firstMatch
    }

    private func abrirResultado(perfil: String, cuenta: String) -> XCUIApplication {
        var args = ["-uitest-conciliador", perfil, "-userTheme", oscuro ? "8" : "1"]
        if let texto = entorno["CAPTURA_TEXTO"] { args += ["-UIPreferredContentSizeCategoryName", texto] }
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", aiConsent: true, extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 15) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let tarjeta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", cuenta)).firstMatch
        for _ in 0..<8 where !tarjeta.exists { primera.swipeLeft() }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No hay tarjeta de «\(cuenta)».")
        tarjeta.tap()
        let entrada = app.buttons["account_detail_reconcile"]
        XCTAssertTrue(entrada.waitForExistence(timeout: 8))
        for _ in 0..<4 where !entrada.isHittable { app.swipeUp() }
        entrada.tap()
        let pdf = app.buttons["conciliador_pick_pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 8))
        for _ in 0..<4 where !pdf.isHittable { app.swipeUp() }
        pdf.tap()
        XCTAssertTrue(app.staticTexts["conciliador_result_title"].waitForExistence(timeout: 25))
        return app
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta = entorno["CAPTURA_DIR"] else { return }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "asienta")], timeout: 0.8)
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            let sufijo = entorno["CAPTURA_TEXTO"] == nil ? "" : "-texto-grande"
            try app.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: "\(carpeta)/\(oscuro ? "oscuro" : "claro")-\(nombre)\(sufijo).png"))
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}
