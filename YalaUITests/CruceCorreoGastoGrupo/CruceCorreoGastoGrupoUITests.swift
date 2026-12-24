//
//  CruceCorreoGastoGrupoUITests.swift
//  YalaUITests
//
//  YAL-705: el correo de Movistar (S/ 89.90) frente a «Internet», un gasto de grupo planificado (S/ 89.00, tu cuota
//  S/ 44.50). La semilla `-uitest-inbox-group-planned` pone los dos y la pareja que diría la IA liviana; la pregunta, la
//  unión y el formulario prellenado son los de producción. Y la fila «Ciclo» de «Conciliar con tu banco», en una línea.
//
//  Las capturas de la evidencia salen con `TEST_RUNNER_CAPTURA_DIR` (y `TEST_RUNNER_CAPTURA_PREFIJO`); sin la carpeta,
//  los casos `test_capturas_*` se saltan.
//

import XCTest

final class CruceCorreoGastoGrupoUITests: XCTestCase {

    private var carpeta: String? { ProcessInfo.processInfo.environment["CAPTURA_DIR"] }
    private var prefijo: String { ProcessInfo.processInfo.environment["CAPTURA_PREFIJO"] ?? "despues" }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Andamio

    private func captura(_ nombre: String, _ app: XCUIApplication) {
        let imagen = app.screenshot()
        let adjunto = XCTAttachment(screenshot: imagen)
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
        guard let carpeta else { return }
        do {
            try imagen.pngRepresentation.write(to: URL(fileURLWithPath: carpeta).appendingPathComponent("\(prefijo)-\(nombre).png"))
        } catch {
            XCTFail("No se pudo guardar la captura \(nombre): \(error)")
        }
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func abrirBandeja(exacto: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-inbox-group-planned"] + (exacto ? ["exact"] : []))
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let bandeja = app.buttons["panel_inbox_button"]
        XCTAssertTrue(bandeja.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        bandeja.tap()
        XCTAssertTrue(app.buttons["inbox_draft_row_Internet"].waitForExistence(timeout: 10), "Falta «Internet».")
        return app
    }

    private func abrirConciliador(texto: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true, seed: "minimal", aiConsent: true, appleLanguages: "(es-PE)", appleLocale: "es_PE",
            // En Perú el ciclo se escribe «21 de nov. – 20 de dic.», el texto largo que se partía.
            extraArguments: ["-uitest-conciliador", "tarjeta"]
                + (texto.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []))
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 5) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 8), "No apareció la primera tarjeta.")
        let tarjeta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Visa.")).firstMatch
        var vueltas = 0
        while !tarjeta.exists && vueltas < 8 { primera.swipeLeft(); vueltas += 1 }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Visa».")
        tarjeta.tap()
        XCTAssertTrue(elemento(app, "account_detail_sheet").waitForExistence(timeout: 8), "No abrió la hoja de la tarjeta.")
        let fila = app.buttons["account_detail_reconcile"]
        vueltas = 0
        while !(fila.exists && fila.isHittable) && vueltas < 8 { app.swipeUp(); vueltas += 1 }
        fila.tap()
        XCTAssertTrue(elemento(app, "conciliador_setup_title").waitForExistence(timeout: 8), "No abrió el conciliador.")
        return app
    }

    // MARK: - Casos

    func test_movistar_preguntaPorElGastoDeGrupo_siPrellenaElTotalReal_ySeparar() {
        let app = abrirBandeja()
        let si = app.buttons["inbox_planned_question_yes"]
        XCTAssertTrue(si.waitForExistence(timeout: 8), "No salió «¿Es tu gasto de grupo…?».")
        XCTAssertTrue(elemento(app, "inbox_planned_question_title").label.contains("Internet"))
        let detalle = app.staticTexts["inbox_planned_question_group_detail"].label
        XCTAssertTrue(detalle.contains("89.90") && detalle.contains("44.95"), "Falta el total o la cuota: \(detalle)")
        captura("bandeja", app)

        si.tap()
        XCTAssertTrue(si.waitForNonExistence(timeout: 5), "La pregunta siguió tras «Sí».")
        XCTAssertFalse(app.buttons["inbox_draft_row_MOVISTAR"].exists, "El correo quedó suelto.")
        let fila = app.buttons["inbox_draft_row_Internet"]
        XCTAssertTrue(fila.label.contains("44.95"), "La fila no tomó la cuota nueva: \(fila.label)")
        captura("bandeja-tras-si", app)

        fila.tap()
        let separar = app.buttons["inbox_joined_separate"]
        XCTAssertTrue(separar.waitForExistence(timeout: 8), "Falta «Separar» en el formulario del gasto de grupo.")
        XCTAssertTrue(app.textFields.matching(NSPredicate(format: "value CONTAINS %@", "89.90")).firstMatch.exists,
                      "El formulario no abrió con el total real.")
        captura("formulario", app)

        separar.tap()
        XCTAssertTrue(app.buttons["inbox_draft_row_MOVISTAR"].waitForExistence(timeout: 8), "El correo no volvió.")
        XCTAssertFalse(si.exists, "Tras separar no se vuelve a preguntar.")
        XCTAssertTrue(app.buttons["inbox_draft_row_Internet"].label.contains("44.50"), "La cuota no volvió.")
    }

    func test_repartoExacto_avisaEnElFormulario() {
        let app = abrirBandeja(exacto: true)
        let si = app.buttons["inbox_planned_question_yes"]
        XCTAssertTrue(si.waitForExistence(timeout: 8), "No salió la pregunta.")
        si.tap()
        XCTAssertTrue(si.waitForNonExistence(timeout: 5))
        app.buttons["inbox_draft_row_Internet"].tap()
        XCTAssertTrue(elemento(app, "group_expense_exact_total_notice").waitForExistence(timeout: 8),
                      "Falta el aviso de que el total cambió.")
        captura("formulario-exacto", app)
    }

    func test_ciclo_enUnaLinea_yCambiaDePeriodo() {
        let app = abrirConciliador()
        let selector = app.buttons["conciliador_month_picker"]
        XCTAssertTrue(selector.waitForExistence(timeout: 5), "Falta el selector de «Ciclo».")
        let antes = selector.value as? String ?? ""
        XCTAssertTrue(antes.contains("de "), "El período no salió con el texto largo de Perú: «\(antes)».")
        XCTAssertLessThan(selector.frame.height, 34, "El período se parte en dos líneas.")
        selector.tap()
        let otro = app.buttons.matching(NSPredicate(
            format: "label CONTAINS %@ AND label != %@ AND identifier != %@", "–", antes, "conciliador_month_picker")).firstMatch
        XCTAssertTrue(otro.waitForExistence(timeout: 5), "El menú no ofrece otros períodos.")
        let elegido = otro.label
        otro.tap()
        let cambio = expectation(for: NSPredicate(format: "value == %@", elegido), evaluatedWith: selector)
        wait(for: [cambio], timeout: 5)
    }

    // MARK: - Capturas

    func test_capturas_bandeja() throws {
        try XCTSkipIf(carpeta == nil, "Solo para la evidencia.")
        captura("bandeja", abrirBandeja())
    }

    func test_capturas_ciclo() throws {
        try XCTSkipIf(carpeta == nil, "Solo para la evidencia.")
        captura("ciclo", abrirConciliador())
    }

    func test_capturas_cicloTextoGrande() throws {
        try XCTSkipIf(carpeta == nil, "Solo para la evidencia.")
        let app = abrirConciliador(texto: "UICTContentSizeCategoryAccessibilityL")
        let selector = elemento(app, "conciliador_month_picker")
        var vueltas = 0
        while !(selector.exists && selector.isHittable) && vueltas < 5 { app.swipeUp(); vueltas += 1 }
        captura("ciclo-texto-grande", app)
    }
}
