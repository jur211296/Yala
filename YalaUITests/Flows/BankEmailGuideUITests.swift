//
//  BankEmailGuideUITests.swift
//  YalaUITests
//
//  «Correo del banco» (2.3): Ajustes enseña la dirección `auto+…@yalainbox.com` (sin cupo desde el 2026-11-29:
//  `CorreoBancoGratisUITests`), y cada correo tiene su
//  guía por pasos. El paso de Gmail que pide el código lo enseña en cuanto llega.
//
//  Sin servidor ni nube: `-uitest-bank-email` saca la fila y contesta con una dirección fija. Qué decide si la fila sale
//  (nube + sesión, fuera de solo-grupos) lo prueban los unit tests de `BankEmailEntryLogic`, sin el seam.
//  El paso «Abrir Gmail» saca de la app y no se toca: para llegar al del código, la guía arranca con su avance guardado
//  (`-stepGuide.progress.bankEmailGmail 2`, que el dominio de argumentos impone sobre `-uitest-reset`).
//

import XCTest

final class BankEmailGuideUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_bankEmail_showsTheAddress_andTheGmailGuideStartsByCopyingIt() {
        let app = launchAndOpenBankEmail()

        let address = app.descendants(matching: .any)["bank_email_address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5), "No salió la dirección de Yala.")
        XCTAssertEqual(address.label, "auto+k7m2xq9wpb@yalainbox.com")

        app.buttons["bank_email_provider_gmail"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["bank_email_guide_gmail"].waitForExistence(timeout: 5),
                      "No se abrió la guía de Gmail.")
        assertProgress("Paso 1 de 5", in: app)

        // Copiar la dirección ES el paso: queda hecho y el siguiente pide abrir Gmail.
        let action = app.buttons["step_guide_action"]
        XCTAssertTrue(action.label.contains("Copiar dirección"), "El primer paso no copia la dirección: «\(action.label)».")
        action.tap()
        assertProgress("Paso 2 de 5", in: app)
        XCTAssertTrue(app.buttons["step_guide_action"].label.contains("Abrir Gmail"),
                      "El segundo paso no abre Gmail: «\(app.buttons["step_guide_action"].label)».")
    }

    func test_gmailGuide_showsTheConfirmationCode_whenItArrived() {
        let app = launchAndOpenBankEmail(extra: ["-uitest-bank-email-gmail-code", "-stepGuide.progress.bankEmailGmail", "2"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 3 de 5", in: app)

        let code = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "482913765")).firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 5), "El paso de confirmación no enseña el código de Gmail.")
        XCTAssertTrue(app.buttons["step_guide_action"].label.contains("Copiar código"))
        app.buttons["step_guide_action"].tap()
        assertProgress("Paso 4 de 5", in: app)
    }

    /// Sin nada de Gmail (bug del 2026-11-24): el paso busca solo, dice que todavía no llegó y cuánto falta, y el botón
    /// espera su turno en vez de no hacer nada.
    func test_gmailGuide_withoutTheConfirmation_searchesAndSaysItHasNotArrived() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "2"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 3 de 5", in: app)
        XCTAssertTrue(app.buttons["step_guide_action"].label.contains("Buscar ahora"),
                      "Sin confirmación, el paso no ofrece buscarla: «\(app.buttons["step_guide_action"].label)».")
        let status = app.staticTexts["bank_email_gmail_status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5), "El paso no dice qué pasó con la búsqueda.")
        XCTAssertTrue(status.label.contains("Todavía no llegó"), "«\(status.label)»")
        XCTAssertFalse(app.buttons["step_guide_action"].isEnabled, "Entre una búsqueda y otra, el botón espera su turno.")
        assertProgress("Paso 3 de 5", in: app)
    }

    /// Lo que manda Gmail desde 2025 es un enlace, sin código: el paso ofrece abrirlo en Google.
    func test_gmailGuide_withTheLink_offersToConfirmOnGoogle() {
        let app = launchAndOpenBankEmail(extra: ["-uitest-bank-email-gmail-link", "-stepGuide.progress.bankEmailGmail", "2"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 3 de 5", in: app)
        let action = app.buttons["step_guide_action"]
        XCTAssertTrue(action.waitForExistence(timeout: 5))
        XCTAssertTrue(action.label.contains("Confirmar en Google"), "Con el enlace, el paso no ofrece abrirlo: «\(action.label)».")
        XCTAssertFalse(app.staticTexts["bank_email_gmail_status"].exists, "Con el enlace ya no se busca nada.")
    }

    /// Un paso hecho se vuelve a abrir (pedido de Jürgen del 2026-11-23): llegó al paso 3 sin terminar el 1, toca
    /// «Volver a este paso» en el 1 y queda activo con su botón; la dirección sigue a mano en la cabecera.
    func test_gmailGuide_goesBackToADoneStep() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "2"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 3 de 5", in: app)
        XCTAssertTrue(app.buttons["bank_email_guide_copy"].waitForExistence(timeout: 5),
                      "La cabecera no ofrece copiar la dirección.")
        XCTAssertFalse(app.buttons["step_guide_reopen_2"].exists, "El paso activo no se «vuelve a abrir».")

        let reopen = app.buttons["step_guide_reopen_0"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5), "El paso hecho no ofrece volver a él.")
        reopen.tap()
        assertProgress("Paso 1 de 5", in: app)
        XCTAssertTrue(app.buttons["step_guide_action"].label.contains("Copiar dirección"),
                      "Al volver, el paso 1 no es el activo: «\(app.buttons["step_guide_action"].label)».")
        XCTAssertFalse(app.buttons["step_guide_reopen_1"].exists, "El paso 2 debía volver a pendiente.")
    }

    /// Card «Reenvío desde Gmail» (2.3.1): el paso de agregar la dirección dice, con su aviso propio y a la vista, que
    /// «Reenviar una copia del correo entrante» manda TODO el correo a Yala, no solo el del banco.
    func test_gmailGuide_addStepWarnsThatGmailForwardsAllYourEmail() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "1"])
        app.buttons["bank_email_provider_gmail"].tap()
        assertProgress("Paso 2 de 5", in: app)
        let warning = app.descendants(matching: .any)["bank_email_gmail_forwards_everything"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5), "El paso 2 no avisa de que Gmail reenvía todo el correo.")
        XCTAssertTrue(warning.label.contains("todo tu correo"), "El aviso no dice que va todo el correo: «\(warning.label)».")
        XCTAssertTrue(warning.label.contains("no solo el de tu banco"), "El aviso no lo separa del banco: «\(warning.label)».")
        // Va bajo el texto del paso, junto al botón que abre Gmail: se baja hasta él para la captura.
        let window = app.windows.firstMatch.frame
        var swipes = 0
        while warning.frame.maxY > window.maxY - window.height * 0.25, swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "gmail-aviso-reenvia-todo"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func test_outlookGuide_isARuleInThreeSteps() {
        let app = launchAndOpenBankEmail()
        app.buttons["bank_email_provider_outlook"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["bank_email_guide_outlook"].waitForExistence(timeout: 5))
        assertProgress("Paso 1 de 3", in: app)
    }

    // MARK: - Helpers

    private func launchAndOpenBankEmail(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bank-email"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        let profile = app.buttons["profile_avatar"]
        XCTAssertTrue(profile.waitForExistence(timeout: 20), "No apareció profile_avatar.")
        profile.tap()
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
        let predicate = NSPredicate(format: "label CONTAINS %@", expected)
        let matched = expectation(for: predicate, evaluatedWith: progress)
        XCTAssertEqual(XCTWaiter().wait(for: [matched], timeout: 5), .completed,
                       "El progreso no dice «\(expected)»: «\(progress.label)».")
    }
}
