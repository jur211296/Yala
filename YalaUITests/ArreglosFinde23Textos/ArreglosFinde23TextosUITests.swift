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

        let siri = app.buttons["profile_siri_shortcuts"]
        var swipes = 0
        while !siri.exists && swipes < 8 { app.swipeUp(); swipes += 1 }
        XCTAssertTrue(siri.waitForExistence(timeout: 5), "No apareció la fila de Siri.")
        XCTAssertTrue(siri.label.contains("Siri & Shortcuts"),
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

    /// La dirección ya estaba confirmada y Gmail no manda otro correo: «Ya la confirmé en Gmail» lleva al filtro.
    func test_gmailConfirm_withoutAnything_alreadyConfirmedExitMovesToTheFilter() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "2"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 3 de 5", in: app)
        let exit = app.buttons["step_guide_secondary_action"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5), "El paso de confirmar no tiene salida si no llega nada.")
        XCTAssertTrue(exit.label.contains("Ya la confirmé en Gmail"), "«\(exit.label)»")
        exit.tap()
        assertProgress("Paso 4 de 5", in: app)
    }

    /// El paso de añadir la dirección pregunta con qué cuenta de Gmail se abre (varias cuentas en Safari).
    func test_gmailAdd_asksWhichGmailAccountToOpen() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "1"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 2 de 5", in: app)
        let field = app.textFields["bank_email_gmail_account"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Falta el campo del correo de Gmail.")
        XCTAssertTrue(app.buttons["step_guide_action"].label.contains("Abrir Gmail"))
    }

    // MARK: - Esqueleto del Panel

    /// Con datos en la última carga, el esqueleto es la forma de un Panel con filas, sin «Crea tu primera cuenta».
    func test_panelSkeleton_withDataLastTime_showsTheDataShape_withoutFirstAccountBlock() {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, extraArguments: ["-uitest-skeleton-had-data", "-uitest-panel-skeleton-hold"])
        let shape = app.descendants(matching: .any)["panel_data_shape_skeleton"]
        XCTAssertTrue(shape.waitForExistence(timeout: 30), "No salió el esqueleto con forma de Panel.")
        XCTAssertFalse(app.buttons["panel_create_first_account"].exists,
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

    private func launchAndOpenBankEmail(extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bank-email"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        app.openProfile(timeout: 20)
        XCTAssertTrue(app.buttons["profile_accounts"].waitForExistence(timeout: 10), "No se abrió Ajustes.")
        let row = app.buttons["profile_bank_email"]
        var attempts = 0
        while !(row.exists && row.isHittable) && attempts < 10 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No apareció la fila «Correo del banco».")
        row.tap()
        XCTAssertTrue(app.buttons["bank_email_provider_gmail"].waitForExistence(timeout: 10), "No se abrió «Correo del banco».")
        return app
    }

    private func assertProgress(_ expected: String, in app: XCUIApplication) {
        let progress = app.descendants(matching: .any)["step_guide_progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5), "Falta el progreso de arriba.")
        let matched = expectation(for: NSPredicate(format: "label CONTAINS %@", expected), evaluatedWith: progress)
        XCTAssertEqual(XCTWaiter().wait(for: [matched], timeout: 5), .completed,
                       "El progreso no dice «\(expected)»: «\(progress.label)».")
    }
}
