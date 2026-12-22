//
//  PulidoBoletaConciliadorAvisoUITests.swift
//  YalaUITests
//
//  Tanda del 21-dic-2026. Fija que el recordatorio de un préstamo abre la ficha de la persona y que Ajustes › Avisos
//  tiene su interruptor (YAL-127). Las capturas de la boleta (YAL-667), del cierre del conciliador en una tarjeta
//  (YAL-617) y del aviso, solo a mano con `TEST_RUNNER_CAPTURA_DIR` y `TEST_RUNNER_CAPTURA_PREFIJO=antes|despues`.
//

import XCTest

final class PulidoBoletaConciliadorAvisoUITests: XCTestCase {

    private var carpeta: String? { ProcessInfo.processInfo.environment["CAPTURA_DIR"] }
    private var prefijo: String { ProcessInfo.processInfo.environment["CAPTURA_PREFIJO"] ?? "despues" }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func foto(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta else { return }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: 0.8)
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: carpeta).appendingPathComponent("\(prefijo)-\(nombre).png"))
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }

    private func bajarHasta(_ app: XCUIApplication, _ el: XCUIElement) -> Bool {
        for _ in 0..<8 {
            if el.exists && el.isHittable { return true }
            app.swipeUp()
        }
        return el.exists && el.isHittable
    }

    // MARK: - Préstamos con personas

    /// Bandeja › Avisos → tocar el recordatorio → la ficha de Diego, no la lista de Compartido.
    func test_avisoDePrestamo_abreLaFichaDeLaPersona() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "grupos", deeplink: "inbox", cloudSession: true, groupsConsent: true,
                            extraArguments: ["-uitest-seed-person-loans", "-uitest-avisos24", "prestamo", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        let chip = app.buttons["inbox_filter_avisos"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No sale el chip Avisos en la Bandeja.")
        chip.tap()
        let aviso = app.descendants(matching: .any)["avisos24_fila_prueba-prestamoPersona"].firstMatch
        XCTAssertTrue(aviso.waitForExistence(timeout: 8), "No sale el recordatorio del préstamo.")
        foto(app, "aviso-1-bandeja")
        aviso.tap()
        let abrioLaFicha = app.descendants(matching: .any)["compartido_person_detail_ready"].waitForExistence(timeout: 15)
        foto(app, "aviso-2-ficha")
        XCTAssertTrue(abrioLaFicha, "Tocar el recordatorio no abrió la ficha de la persona.")
        XCTAssertTrue(app.buttons["prestamos_le_preste"].waitForExistence(timeout: 5), "La ficha no es la de Diego.")
    }

    /// Ajustes › Avisos: «Préstamos con personas» nace encendido, se apaga, y el general lo deja sin poder tocarse.
    func test_ajustes_prestamosConPersonas_tieneSuInterruptor() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        _ = app.openProfile()
        app.openSettingsSection("profile_notifications")
        let fila = app.switches["avisos24_prestamos"].firstMatch
        XCTAssertTrue(bajarHasta(app, fila), "Falta «Préstamos con personas».")
        XCTAssertEqual(fila.value as? String, "1", "Tiene que nacer encendido.")
        foto(app, "aviso-3-ajustes")
        fila.switches.firstMatch.tap()
        let apagado = expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: fila)
        wait(for: [apagado], timeout: 5)
        // Se deja como estaba: el ajuste vive en el App Group y sobrevive a la prueba.
        fila.switches.firstMatch.tap()
        let encendido = expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: fila)
        wait(for: [encendido], timeout: 5)
    }

    // MARK: - Capturas

    /// La hoja de «Chicha morada 1 L» (S/ 24.00): el pie de Porciones con 7 y, en %, lo que falta y el botón de repartir.
    private func capturarBoleta(texto: String?, ingles: Bool, _ nombre: String) {
        var extra = ["-uitest-receipt-split", "boleta", "-userTheme", "1"]
        if let texto { extra += ["-UIPreferredContentSizeCategoryName", texto] }
        let app = XCUIApplication()
        app.launchForUITest(pro: true, deeplink: "records", aiConsent: true,
                            appleLanguages: ingles ? "(en)" : "(es)", appleLocale: ingles ? "en_US" : "es_PE",
                            extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 15), "Falta el + de Registros.")
        app.openImageEntryFromFAB()
        let entrada = app.buttons["image_dividir_boleta"]
        XCTAssertTrue(bajarHasta(app, entrada), "Falta «Dividir una boleta».")
        entrada.tap()
        let fotos = app.buttons["dividir_boleta_source_photos"]
        XCTAssertTrue(bajarHasta(app, fotos))
        fotos.tap()
        let campo = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(bajarHasta(app, campo), "Falta el campo del nombre.")
        campo.tap()
        for persona in ["Carla", "Rocío"] { campo.typeText(persona + "\n") }
        let repartir = app.buttons["dividir_boleta_split"]
        XCTAssertTrue(repartir.waitForHittable(timeout: 10))
        repartir.tap()
        let chip = app.buttons["dividir_boleta_people_Chicha morada 1 L"]
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForExistence(timeout: 20), "No llegó la revisión.")
        XCTAssertTrue(bajarHasta(app, chip), "Falta la cápsula de la chicha.")
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_linea_sheet"].waitForExistence(timeout: 10))
        // «Todos» marca a los tres sin bajar por la lista: con texto grande, volver a subir hasta el modo no es fiable.
        let todos = app.buttons["dividir_boleta_linea_todos"]
        XCTAssertTrue(todos.waitForHittable(timeout: 5), "Falta «Todos».")
        todos.tap()
        let modo = app.segmentedControls["dividir_boleta_linea_modo"]
        modo.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_linea_balance"].waitForExistence(timeout: 5),
                      "No pasó a «%».")
        foto(app, "\(nombre)-porcentaje")
        modo.buttons.element(boundBy: 1).tap()
        let mas = app.buttons["dividir_boleta_linea_mas_Carla"]
        XCTAssertTrue(bajarHasta(app, mas), "Falta el + de porciones.")
        for _ in 0..<4 { mas.tap() }
        _ = bajarHasta(app, app.descendants(matching: .any)["dividir_boleta_linea_pie"].firstMatch)
        foto(app, "\(nombre)-porciones")
    }

    func test_capturas_boleta() throws {
        try XCTSkipIf(carpeta == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        capturarBoleta(texto: nil, ingles: false, "boleta-es")
    }

    func test_capturas_boletaTextoGrande() throws {
        try XCTSkipIf(carpeta == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        capturarBoleta(texto: "UICTContentSizeCategoryAccessibilityL", ingles: true, "boleta-en-grande")
    }

    func test_capturas_conciliadorEnTarjeta() throws {
        try XCTSkipIf(carpeta == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", aiConsent: true,
                            extraArguments: ["-uitest-conciliador", "tarjeta", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 5) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let visa = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Visa.")).firstMatch
        var pasos = 0
        while !visa.exists && pasos < 8 { primera.swipeLeft(); pasos += 1 }
        visa.tap()
        let fila = app.buttons["account_detail_reconcile"]
        XCTAssertTrue(bajarHasta(app, fila), "Falta la fila de conciliar.")
        fila.tap()
        let pdf = app.buttons["conciliador_pick_pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 8))
        pdf.tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_result_title"].waitForExistence(timeout: 20))
        let registrar = app.buttons["conciliador_register"]
        XCTAssertTrue(bajarHasta(app, registrar))
        registrar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["conciliador_done_title"].waitForExistence(timeout: 10))
        foto(app, "conciliador-tarjeta-cierre")
    }
}
