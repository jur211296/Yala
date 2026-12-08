//
//  StepGuideUITests.swift
//  YalaUITests
//
//  Las guías por pasos con la forma de la referencia del 2026-09-15 (`YalaStepGuide`). Fija el antes → después:
//  «Registrar con Apple Pay» ya no es el carrusel de vídeo de los tutoriales, y la guía de Face ID ya no es una lista
//  fija. En Face ID: progreso doble arriba, un solo paso accionable, garantía y dos salidas al pie. Apple Pay es desde
//  2.4 la guía de un paso por pantalla de Integraciones.
//
//  El idioma lo fija `launchForUITest` (es_PE), así que el texto del progreso se compara en español.
//  Abrir Atajos (paso 1 de Apple Pay) saca de la app y no se toca aquí: el avance se prueba con «Hecho» en Face ID.
//

import XCTest

final class StepGuideUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Apple Pay

    /// Desde 2.4 (Integraciones, parte 2) Apple Pay es la guía de un paso por pantalla (`IntegracionGuiaView`), en la
    /// sección «Integraciones» de Tutoriales: arriba las rayitas y «x de n», un solo paso a la vista con lo que Yala deja
    /// listo, «¿Tienes problemas?» (sustituye a «Me atasqué») y abajo Atrás y Siguiente. Sin «Listo» que deje terminar
    /// sin hacer los pasos: el último espera el primer pago.
    func test_applePayTutorial_opensAsStepGuide() {
        let app = launchAndOpenProfile()
        tapRow("profile_help_tutorials", in: app)
        tapRow("tutorial_row_guia_applePay", in: app)

        XCTAssertTrue(
            app.descendants(matching: .any)["integracion_guia_applePay"].firstMatch.waitForExistence(timeout: 5),
            "«Apple Pay» de Tutoriales no abrió la guía de pasos."
        )
        // Seis pasos y la espera del primer pago.
        XCTAssertTrue(app.buttons["integracion_guia_dot_6"].exists && !app.buttons["integracion_guia_dot_7"].exists)
        XCTAssertTrue(app.buttons["integracion_guia_dot_0"].isSelected, "No empieza en el paso 1.")
        XCTAssertTrue(app.buttons["integracion_guia_fac_abrirAtajos"].exists, "El paso 1 no ofrece abrir Atajos.")
        XCTAssertTrue(app.buttons["integracion_guia_problems"].exists, "Falta «¿Tienes problemas?».")
        XCTAssertFalse(app.buttons["step_guide_stuck"].exists, "Sigue «Me atasqué».")
        XCTAssertTrue(app.buttons["integracion_guia_next"].exists && app.buttons["integracion_guia_back"].exists)
        XCTAssertFalse(app.buttons["primary_button"].exists, "«Listo» deja terminar sin hacer los pasos.")
    }

    /// Lo que Yala sabe de verdad: sin ningún pago de Apple Pay todavía, el último paso lo espera y no celebra nada
    /// (antes, la cabecera decía «Todavía no llegó ningún pago de Apple Pay»; lote 03 de las necesarias 2.3).
    func test_applePayGuide_headerSaysNoPaymentHasArrivedYet() {
        let app = launchAndOpenProfile()
        tapRow("profile_help_tutorials", in: app)
        tapRow("tutorial_row_guia_applePay", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_applePay"].firstMatch.waitForExistence(timeout: 5),
                      "No se abrió la guía.")
        let escuchando = app.staticTexts["integracion_guia_listening"]
        for _ in 0..<7 where !escuchando.exists {
            app.buttons["integracion_guia_next"].tap()
            _ = escuchando.waitForExistence(timeout: 1)
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "applepay-esperando"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(escuchando.exists, "El último paso no dice que espera el primer pago.")
        XCTAssertFalse(app.staticTexts["integracion_guia_arrived"].exists, "Celebra sin que haya llegado ningún pago.")
    }

    // MARK: - Face ID

    func test_faceIDGuide_doneAdvancesTheOnlyActiveStep() {
        let app = launchAndOpenProfile()
        tapRow("profile_security_faceid", in: app)

        XCTAssertTrue(
            app.descendants(matching: .any)["faceid_guide_root"].waitForExistence(timeout: 5),
            "No se abrió la guía de Face ID."
        )
        assertProgress("Paso 1 de 3", in: app)
        assertSingleActiveStep(0, of: 3, in: app)
        XCTAssertTrue(app.descendants(matching: .any)["step_guide_preview"].exists, "Falta «Lo que vas a ver».")
        assertRemaining("Te faltan 3 pasos", in: app)

        for next in 1...2 {
            app.buttons["step_guide_action"].tap()
            assertProgress("Paso \(next + 1) de 3", in: app)
            assertSingleActiveStep(next, of: 3, in: app)
            XCTAssertFalse(app.buttons["primary_button"].exists, "«Listo» antes del último paso.")
        }
        assertRemaining("Te falta 1 paso", in: app)

        // Con el último hecho no queda paso accionable, el progreso se queda en «3 de 3» y ahora sí sale «Listo».
        app.buttons["step_guide_action"].tap()
        assertProgress("Paso 3 de 3", in: app)
        XCTAssertFalse(app.buttons["step_guide_action"].exists, "Quedó un botón de paso con todos hechos.")
        XCTAssertTrue(app.buttons["primary_button"].waitForExistence(timeout: 5), "Con todo hecho falta «Listo».")
        XCTAssertFalse(app.descendants(matching: .any)["step_guide_remaining"].exists)

        // «Listo» cierra la guía y vuelve a Ajustes.
        app.buttons["primary_button"].tap()
        XCTAssertTrue(
            app.buttons["profile_security_faceid"].waitForExistence(timeout: 5),
            "«Listo» no volvió a Ajustes."
        )
    }

    /// «Tu avance se guarda» es verdad: salir a medias y volver deja la guía donde estaba (L15-10).
    func test_faceIDGuide_keepsItsProgress_whenLeftHalfway() {
        let app = launchAndOpenProfile()
        tapRow("profile_security_faceid", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["faceid_guide_root"].waitForExistence(timeout: 5))
        app.buttons["step_guide_action"].tap()
        assertProgress("Paso 2 de 3", in: app)

        // El «Atrás» de la guía es un botón propio de la barra (`YalaToolbarButton`), con su etiqueta en español.
        app.navigationBars.buttons["Atrás"].firstMatch.tap()
        tapRow("profile_security_faceid", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["faceid_guide_root"].waitForExistence(timeout: 5))
        assertProgress("Paso 2 de 3", in: app)
        assertSingleActiveStep(1, of: 3, in: app)
        assertRemaining("Te faltan 2 pasos", in: app)
    }

    // MARK: - Ayudas

    private func assertRemaining(_ expected: String, in app: XCUIApplication) {
        let remaining = app.staticTexts["step_guide_remaining"]
        XCTAssertTrue(remaining.waitForExistence(timeout: 5), "Falta la línea de lo que queda.")
        XCTAssertTrue(remaining.label.hasPrefix(expected), "El pie dice «\(remaining.label)», no «\(expected)…».")
        XCTAssertTrue(remaining.label.contains("tu avance se guarda"), "Falta «tu avance se guarda»: «\(remaining.label)».")
    }

    private func launchAndOpenProfile() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        let profile = app.buttons["profile_avatar"]
        XCTAssertTrue(profile.waitForExistence(timeout: 20), "No apareció profile_avatar.")
        profile.tap()
        // Espera a que Ajustes esté en pantalla antes de bajar: un deslizamiento sobre el Panel, con la hoja todavía
        // entrando, no la recorre.
        XCTAssertTrue(app.buttons["profile_accounts"].waitForExistence(timeout: 10), "No se abrió Ajustes.")
        return app
    }

    /// Baja hasta la fila y la toca. Las listas montan solo las celdas visibles.
    private func tapRow(_ identifier: String, in app: XCUIApplication) {
        let row = app.buttons[identifier]
        var attempts = 0
        while !(row.exists && row.isHittable) && attempts < 10 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No apareció \(identifier).")
        row.tap()
    }

    private func assertProgress(_ expected: String, in app: XCUIApplication) {
        let progress = app.descendants(matching: .any)["step_guide_progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5), "Falta el progreso de arriba.")
        let predicate = NSPredicate(format: "label CONTAINS %@", expected)
        let matched = expectation(for: predicate, evaluatedWith: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [matched], timeout: 5), .completed,
                       "El progreso dice «\(progress.label)», no «\(expected)».")
    }

    /// Un solo botón dentro de la lista, y el estado de cada paso coherente con él.
    private func assertSingleActiveStep(_ active: Int, of total: Int, in app: XCUIApplication) {
        XCTAssertEqual(app.buttons.matching(identifier: "step_guide_action").count, 1,
                       "Debe haber un solo paso accionable.")
        for index in 0..<total {
            let step = app.staticTexts["step_guide_step_\(index)"]
            XCTAssertTrue(step.waitForExistence(timeout: 5), "Falta el paso \(index + 1).")
            let expected = index < active ? "Hecho" : (index == active ? "Paso actual" : "Pendiente")
            XCTAssertEqual(step.value as? String, expected, "Paso \(index + 1) en estado inesperado.")
        }
    }
}
