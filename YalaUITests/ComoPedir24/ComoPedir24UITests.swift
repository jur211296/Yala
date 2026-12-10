//
//  ComoPedir24UITests.swift
//  YalaUITests
//
//  Tutoriales 2.4, parte 3. (1) «?» en Yala IA abre «Cómo pedirle cosas» y tocar un ejemplo lo escribe en el campo sin
//  enviarlo; «Mejor evita» no se toca. (2) La fila de «Aprende Yala» abre la misma hoja y, sin Pro, el ejemplo abre la
//  oferta. (3) Segundo teléfono: con datos no salen Primeros pasos ni las guías de pantalla, tampoco mientras los datos
//  bajan; cada caso con su control sin la entrada (`-uitest-second-phone`, `-uitest-second-phone-waiting`, leídos por
//  `ReturningUserBeginnerTips`), que lo hace discriminante.
//

import XCTest

final class ComoPedir24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Yala IA

    func test_chat_interrogacion_abreLaHoja_yElEjemploSeEscribeSinEnviar() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, deeplink: "records", aiChatReady: true,
                            extraArguments: ["-uitest-chat-suggestions"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        XCTAssertTrue(app.openYalaAIFromFAB(timeout: 15), "No aparece la entrada de Yala IA.")
        let input = app.textFields["chat_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10), "No se abrió Yala IA.")

        let ayuda = app.buttons["chat_como_pedir"]
        XCTAssertTrue(ayuda.waitForExistence(timeout: 5), "Falta el «?» de Yala IA.")
        ayuda.tap()
        XCTAssertTrue(app.descendants(matching: .any)["comoPedir24_tabs"].waitForExistence(timeout: 5),
                      "El «?» no abrió «Cómo pedirle cosas».")

        // «Mejor evita» se lee, no se toca.
        let evita = app.descendants(matching: .any)["comoPedir24_avoid_anotar.avoid.1"]
        XCTAssertTrue(evita.waitForExistence(timeout: 5), "Falta «Mejor evita».")
        XCTAssertFalse(app.buttons["comoPedir24_avoid_anotar.avoid.1"].exists, "«Mejor evita» no es un botón.")

        let ejemplo = app.buttons["comoPedir24_example_anotar.good.1"]
        XCTAssertTrue(ejemplo.waitForExistence(timeout: 5))
        ejemplo.tap()

        XCTAssertTrue(app.descendants(matching: .any)["comoPedir24_tabs"].waitForNonExistence(timeout: 5),
                      "La hoja no se cerró al tocar el ejemplo.")
        let escrito = input.waitForValue(containing: "25", timeout: 5)
        XCTAssertTrue(escrito, "El ejemplo no se escribió en el campo: «\(input.value as? String ?? "")».")
        // Escrito y sin enviar: el botón de enviar está, y el hilo sigue en el inicio (sin mensajes).
        XCTAssertTrue(app.buttons["chat_send"].waitForExistence(timeout: 5), "No quedó listo para enviar.")
        XCTAssertFalse(app.buttons["chat_new_conversation"].exists, "Se envió solo: hay conversación.")
    }

    // MARK: - La biblioteca

    func test_biblioteca_filaYalaIA_abreLaMismaHoja_ySinProElEjemploOfrecePro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        let profile = app.buttons["profile_avatar"]
        XCTAssertTrue(profile.waitForExistence(timeout: 20))
        profile.tap()
        let tutoriales = bajarHasta(app.buttons["profile_help_tutorials"], en: app)
        tutoriales.tap()
        let fila = bajarHasta(app.buttons["tutorial24_row_yalaIA"], en: app)
        XCTAssertEqual(fila.value as? String, "Nuevo", "La fila de Yala IA no dice «Nuevo».")
        fila.tap()

        XCTAssertTrue(app.descendants(matching: .any)["comoPedir24_tabs"].waitForExistence(timeout: 5),
                      "La fila no abrió «Cómo pedirle cosas».")
        XCTAssertTrue(app.descendants(matching: .any)["comoPedir24_subtitle"].label.contains("Pro"),
                      "Sin Pro, la hoja no dice que enviar es de Pro.")
        app.buttons["comoPedir24_example_anotar.good.1"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["upgrade_prompt_cta"].waitForExistence(timeout: 8),
                      "Sin Pro, el ejemplo no abrió la oferta de Pro.")
    }

    // MARK: - Segundo teléfono

    private func lanzarPanel(seed: String?, extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: seed, adoptedCloudStorage: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        XCTAssertTrue(app.buttons["profile_avatar"].waitForExistence(timeout: 20), "No llegó al Panel.")
        return app
    }

    private static let conMazoYGuias = ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-show-guides"]

    func test_segundoTelefono_conDatos_noSalenPrimerosPasosNiGuias() {
        let app = lanzarPanel(seed: "cuenta-con-movimientos",
                              extra: Self.conMazoYGuias + ["-uitest-second-phone"])
        XCTAssertFalse(app.descendants(matching: .any)["setup_deck"].waitForExistence(timeout: 6),
                       "Primeros pasos salió en el segundo teléfono con datos.")
        XCTAssertFalse(app.buttons["contextual_guide_dismiss"].exists, "Salió una guía de pantalla.")
    }

    /// Control: la misma semilla sin la entrada enseña Primeros pasos, así que el caso de arriba no es verde por la semilla.
    func test_control_mismaSemillaSinEntrada_salePrimerosPasos() {
        let app = lanzarPanel(seed: "cuenta-con-movimientos", extra: Self.conMazoYGuias)
        XCTAssertTrue(app.descendants(matching: .any)["setup_deck"].waitForExistence(timeout: 15),
                      "Sin la entrada del segundo teléfono, Primeros pasos debía salir.")
    }

    /// La guía de Estadísticas (Resumen): sale con la semilla mínima, así que sirve de control.
    private func abrirEstadisticas(extra: [String]) -> XCUIApplication {
        let app = lanzarPanel(seed: "minimal", extra: ["-uitest-show-guides"] + extra)
        app.selectTab(.statistics)
        XCTAssertTrue(app.staticTexts["stats_hero_caption"].waitForExistence(timeout: 15), "No se abrió Estadísticas.")
        return app
    }

    func test_segundoTelefono_mientrasBajanLosDatos_noSaleNingunaGuia() {
        let app = abrirEstadisticas(extra: ["-uitest-second-phone-waiting"])
        XCTAssertFalse(app.buttons["contextual_guide_dismiss"].waitForExistence(timeout: 6),
                       "Salió la guía de Estadísticas mientras bajaban los datos.")
    }

    /// Control: la misma pantalla sin la entrada enseña su guía.
    func test_control_estadisticasSinEntrada_saleLaGuia() {
        let app = abrirEstadisticas(extra: [])
        XCTAssertTrue(app.buttons["contextual_guide_dismiss"].firstMatch.waitForExistence(timeout: 15),
                      "Sin la entrada, la guía de Estadísticas debía salir.")
    }

    // MARK: - Ayudas

    @discardableResult
    private func bajarHasta(_ elemento: XCUIElement, en app: XCUIApplication, max: Int = 14) -> XCUIElement {
        var n = 0
        while !(elemento.exists && elemento.isHittable) && n < max {
            app.swipeUp()
            n += 1
        }
        XCTAssertTrue(elemento.exists, "No apareció \(elemento).")
        return elemento
    }
}

private extension XCUIElement {
    /// Espera a que el valor del campo contenga un texto.
    func waitForValue(containing texto: String, timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "value CONTAINS %@", texto)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
