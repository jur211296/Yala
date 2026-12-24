//
//  ConciliacionCuotasUITests.swift
//  YalaUITests
//
//  Las compras en cuotas en el conciliador de la tarjeta (YAL-715), con el estado de cuenta inventado del perfil `cuotas`: lo
//  que viene elegido, cambiarlo, «No es esta» con «Deshacer» y guardar. Con `TEST_RUNNER_CAPTURA_DIR` deja además las capturas
//  del PR (`TEST_RUNNER_CAPTURA_OSCURO=1`, `TEST_RUNNER_CAPTURA_TEXTO=<categoría de texto>`).
//

import XCTest

final class ConciliacionCuotasUITests: XCTestCase {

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

    func test_comprasEnCuotas_eligeYGuarda() {
        let app = abrirResultado()
        captura(app, "1-arriba")
        if entorno["CAPTURA_TEXTO"] != nil {
            for paso in 2...6 {
                app.swipeUp(velocity: .slow)
                captura(app, "\(paso)-abajo")
            }
            return
        }

        // Ya son un gasto: la que trae el total viene a cuotas; la dudosa pregunta.
        let convertir = botones(app, "conciliador_own_convert_")
        XCTAssertEqual(convertir.count, 2)
        XCTAssertEqual(convertir.allElementsBoundByIndex.filter(\.isSelected).count, 1, "La dudosa no puede venir elegida.")

        let noEsEsta = botones(app, "conciliador_own_other_").firstMatch
        alcanzar(noEsEsta, en: app)
        noEsEsta.tap()
        let deshacer = botones(app, "conciliador_own_undo_").firstMatch
        XCTAssertTrue(deshacer.waitForExistence(timeout: 5))
        XCTAssertEqual(botones(app, "conciliador_own_convert_").count, 1)
        captura(app, "2-no-es-esta")
        alcanzar(deshacer, en: app)
        deshacer.tap()
        XCTAssertTrue(botones(app, "conciliador_own_other_").firstMatch.waitForExistence(timeout: 5))

        // Las que faltan: la completa viene elegida, salvo la que ya tiene una cuota suelta.
        let completas = botones(app, "conciliador_purchase_whole_")
        for _ in 0..<6 where completas.count < 2 || !completas.element(boundBy: 1).isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertEqual(completas.count, 2)
        XCTAssertEqual(completas.allElementsBoundByIndex.map(\.isSelected), [true, false])
        captura(app, "3-faltan")
        let sola = botones(app, "conciliador_purchase_single_").firstMatch
        alcanzar(sola, en: app)
        sola.tap()
        XCTAssertTrue(sola.isSelected)
        captura(app, "4-solo-esta-cuota")
        completas.firstMatch.tap()
        XCTAssertTrue(completas.firstMatch.isSelected)

        // Tocar el nombre deja corregir el total.
        let compra = completas.firstMatch.identifier.replacingOccurrences(of: "conciliador_purchase_whole_", with: "")
        app.buttons["conciliador_row_\(compra)"].firstMatch.tap()
        XCTAssertTrue(app.textFields["conciliador_edit_total"].waitForExistence(timeout: 5))
        captura(app, "5-corregir")
        app.buttons["conciliador_edit_save"].tap()

        let registrar = app.buttons["conciliador_register"]
        XCTAssertTrue(registrar.waitForExistence(timeout: 5))
        XCTAssertTrue(registrar.isEnabled, "Falta una categoría en la semilla.")
        registrar.tap()
        XCTAssertTrue(app.staticTexts["conciliador_done_title"].waitForExistence(timeout: 8))
        captura(app, "6-listo")
    }

    // MARK: - Andamio

    private func botones(_ app: XCUIApplication, _ prefijo: String) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefijo))
    }

    /// Lo deja en la franja central: debajo de la barra fija un toque cae en «Registrar».
    private func alcanzar(_ elemento: XCUIElement, en app: XCUIApplication) {
        XCTAssertTrue(elemento.waitForExistence(timeout: 5))
        let alto = app.frame.height
        for _ in 0..<6 where elemento.frame.midY > alto * 0.7 { app.swipeUp(velocity: .slow) }
        for _ in 0..<6 where elemento.frame.midY < alto * 0.15 { app.swipeDown(velocity: .slow) }
    }

    private func abrirResultado() -> XCUIApplication {
        var args = ["-uitest-conciliador", "cuotas", "-userTheme", oscuro ? "8" : "1"]
        if let texto = entorno["CAPTURA_TEXTO"] { args += ["-UIPreferredContentSizeCategoryName", texto] }
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", aiConsent: true, extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 15) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let tarjeta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Visa.")).firstMatch
        for _ in 0..<8 where !tarjeta.exists { primera.swipeLeft() }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Visa».")
        tarjeta.tap()
        let fila = app.buttons["account_detail_reconcile"]
        XCTAssertTrue(fila.waitForExistence(timeout: 8))
        for _ in 0..<4 where !fila.isHittable { app.swipeUp() }
        fila.tap()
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
            try app.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: "\(carpeta)/\(oscuro ? "oscuro" : "claro")-\(nombre).png"))
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}
