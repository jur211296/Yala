//
//  ArreglosFinde23TextosUITests.swift
//  YalaUITests
//
//  Lote «Arreglos 2.3 (3 de 3)»: Yala en inglés con el iPhone en español, el pie de «Tu Yala» con una sesión vieja en el
//  llavero, la salida «Ya la confirmé en Gmail», el campo del correo de Gmail y el esqueleto del Panel con datos.
//
//  `launchForUITest` fija el iPhone en español (`-AppleLanguages (es)`), y `-uitest-reset` borra el idioma elegido dentro
//  de Yala (`AppBootstrapper`), así que cambiarlo aquí no se arrastra al test siguiente.
//

import XCTest

final class ArreglosFinde23TextosUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Idioma

    /// Con Yala en inglés, la fila de Ajustes y la pestaña de búsqueda salen en inglés aunque el iPhone esté en español.
    func test_yalaInEnglish_siriRowAndSearchTabFollowYalasLanguage() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")

        app.openProfile()
        app.openSettingsSection("profile_personalization")
        let row = app.buttons["personalization_row_app_language"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No apareció «Idioma de la app».")
        row.tap()
        let english = app.buttons["app_language_option_en"]
        XCTAssertTrue(english.waitForExistence(timeout: 10), "No se abrió el selector de idioma de Yala.")
        english.tap()
        XCTAssertTrue(english.waitForNonExistence(timeout: 10), "El selector no se cerró.")

        // Ajustes vuelve en Personalización (ver `AppLanguageSettingsReturnUITests`): «Back» a la raíz.
        let back = app.buttons.matching(NSPredicate(format: "label IN %@", ["Back", "Atrás"])).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 15), "Ajustes no volvió tras cambiar el idioma.")
        back.tap()

        // Integraciones 2.4: la fila de Siri pasó a Integraciones; la última fila de Preferencias es la que se mira.
        let siri = app.buttons["profile_integraciones"]
        var swipes = 0
        while !siri.exists && swipes < 8 { app.swipeUp(); swipes += 1 }
        XCTAssertTrue(siri.waitForExistence(timeout: 5), "No apareció la fila de Integraciones.")
        XCTAssertTrue(siri.label.contains("Integrations"),
                      "La fila sigue el idioma del teléfono, no el de Yala: «\(siri.label)».")

        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "Cerrar"])).firstMatch
        while !close.exists && swipes > 0 { app.swipeDown(); swipes -= 1 }
        XCTAssertTrue(close.waitForExistence(timeout: 10), "No apareció la X de Ajustes.")
        close.tap()

        let search = app.tabBars.buttons["Search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10),
                      "La pestaña de búsqueda no salió como «Search»: \(app.tabBars.buttons.allElementsBoundByIndex.map(\.label)).")
        XCTAssertFalse(app.tabBars.buttons["Buscar"].exists, "Queda «Buscar» en el idioma del teléfono.")
    }

    // MARK: - Pie de «Tu Yala»

    /// Una sesión vieja en el llavero (sobrevive a desinstalar) no puede pintar «En tu cuenta de Yala» si se entra con
    /// iCloud. La sesión se finge con `-uitest-fake-cloud-session`; las cuatro pantallas del alta dicen «En tu iCloud».
    func test_welcome_iCloudWithALeftoverSession_saysInYourICloudOnEveryStep() {
        let app = XCUIApplication()
        app.launchForUITest(reset: true, skipOnboarding: false, seed: nil, extraArguments: ["-uitest-fake-cloud-session"])
        let iCloud = app.buttons["welcome_access_icloud"]
        XCTAssertTrue(iCloud.waitForExistence(timeout: 60), "No apareció la vitrina.")
        iCloud.tap()

        let field = app.textFields["welcome_chat_name_field"]
        XCTAssertTrue(field.waitForExistence(timeout: 20),
                      "Con iCloud se escribe el nombre: no se propone el de la sesión vieja.")
        assertDestinationIsICloud(app, step: "nombre")
        field.tap()
        field.typeText("Ana")
        app.buttons["welcome_chat_name_send"].tap()

        let region = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "welcome_chat_currency_")).firstMatch
        XCTAssertTrue(region.waitForExistence(timeout: 10), "No llegó la pregunta de la moneda.")
        assertDestinationIsICloud(app, step: "moneda")
        region.tap()

        let expenses = app.buttons["welcome_chat_tracking_expenses"]
        XCTAssertTrue(expenses.waitForExistence(timeout: 10), "No llegó la pregunta de qué llevar.")
        assertDestinationIsICloud(app, step: "qué llevar")
        expenses.tap()

        XCTAssertTrue(app.buttons["welcome_chat_enter"].waitForExistence(timeout: 10), "La conversación no terminó.")
        assertDestinationIsICloud(app, step: "final")
    }

    private func assertDestinationIsICloud(_ app: XCUIApplication, step: String) {
        let destination = app.descendants(matching: .any)["welcome_chat_destination"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5), "Falta el pie de «Tu Yala» (\(step)).")
        XCTAssertTrue(destination.label.contains("iCloud"), "Paso \(step): el pie dice «\(destination.label)».")
        XCTAssertFalse(destination.label.contains("cuenta de Yala"), "Paso \(step): «\(destination.label)».")
    }

    // MARK: - Reenviar desde Gmail

    /// La dirección ya estaba confirmada y Gmail no manda otro correo: se sigue al filtro. Integraciones 2.4 (parte 2):
    /// en la guía de un paso por pantalla «Siguiente» está siempre abajo, así que no hace falta «Ya la confirmé en Gmail».
    func test_gmailConfirm_withoutAnything_alreadyConfirmedExitMovesToTheFilter() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "5"])
        assertStep(5, in: app)
        XCTAssertFalse(app.staticTexts["integracion_guia_confirm_done"].exists, "No llegó nada y dice que ya reenvía.")
        let next = app.buttons["integracion_guia_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5) && next.isEnabled, "El paso de confirmar no tiene salida si no llega nada.")
        next.tap()
        assertStep(6, in: app)
    }

    /// El paso de añadir la dirección pregunta con qué cuenta de Gmail se abre (varias cuentas en Safari).
    func test_gmailAdd_asksWhichGmailAccountToOpen() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "4"])
        assertStep(4, in: app)
        let field = app.textFields["integracion_guia_gmail_account"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Falta el campo del correo de Gmail.")
        XCTAssertTrue(app.buttons["integracion_guia_fac_abrirCorreo"].label.contains("Abrir Gmail"))
    }

    // MARK: - Esqueleto del Panel

    /// Con datos en la última carga, el esqueleto es la forma de un Panel con filas, sin «Crea tu primera cuenta».
    func test_panelSkeleton_withDataLastTime_showsTheDataShape_withoutFirstAccountBlock() {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, extraArguments: ["-uitest-skeleton-had-data", "-uitest-panel-skeleton-hold"])
        let shape = app.descendants(matching: .any)["panel_data_shape_skeleton"]
        XCTAssertTrue(shape.waitForExistence(timeout: 30), "No salió el esqueleto con forma de Panel.")
        XCTAssertFalse(app.buttons["fab_create_first_account"].exists,
                       "El esqueleto enseña el bloque de «Crea tu primera cuenta» a quien ya tenía datos.")
    }

    /// Sin datos, el esqueleto sigue siendo el de primera vez.
    func test_panelSkeleton_withoutData_keepsTheFirstTimeSkeleton() {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, extraArguments: ["-uitest-panel-skeleton-hold"])
        XCTAssertTrue(app.buttons["profile_avatar"].waitForExistence(timeout: 30), "No llegó al Panel.")
        XCTAssertFalse(app.descendants(matching: .any)["panel_data_shape_skeleton"].exists,
                       "Sin datos no hay forma de Panel con filas.")
    }

    // MARK: - Helpers

    /// Integraciones 2.4 (parte 2): la guía de Correos de un paso por pantalla; los de Gmail son 4 reenvío · 5 confirmar ·
    /// 6 filtro, y el avance se guarda en la misma clave.
    private func launchAndOpenBankEmail(extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bank-email"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        app.openIntegracionGuide("correos")
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_correos"].firstMatch.waitForExistence(timeout: 10),
                      "No se abrió la guía de Correos.")
        return app
    }

    private func assertStep(_ index: Int, in app: XCUIApplication) {
        let dot = app.buttons["integracion_guia_dot_\(index)"]
        XCTAssertTrue(dot.waitForExistence(timeout: 5), "Falta la rayita \(index).")
        let selected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: dot)
        XCTAssertEqual(XCTWaiter().wait(for: [selected], timeout: 5), .completed, "La guía no está en el paso \(index + 1).")
    }
}
