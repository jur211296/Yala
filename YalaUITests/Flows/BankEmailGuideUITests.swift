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
//  (`-stepGuide.progress.bankEmailGmail N`, que el dominio de argumentos impone sobre `-uitest-reset`).
//
//  Desde 2.4 (Integraciones, parte 2) es la guía de un paso por pantalla (`IntegracionGuiaView`): lo que se elige va en
//  el paso 2 y los de Gmail son 0 remitentes · 1 correo · 2 dirección · 3 escritorio · 4 reenvío · 5 confirmar ·
//  6 filtro · 7 espera. Lo que comprobaba cada caso sigue igual; cambian el camino y los identificadores.
//

import XCTest

final class BankEmailGuideUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private static let confirmar = 5

    func test_bankEmail_showsTheAddress_andTheGmailGuideStartsByCopyingIt() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "2"])
        assertStep(2, in: app)
        let address = app.descendants(matching: .any)["integracion_guia_address"].firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 5), "No salió la dirección de Yala.")
        XCTAssertEqual(address.label, "auto+k7m2xq9wpb@yalainbox.com")

        // Copiar la dirección es lo que deja listo este paso; el de agregarla en Gmail ofrece abrir Gmail.
        let copy = app.buttons["integracion_guia_fac_copiarDireccionCorreo"]
        XCTAssertTrue(copy.waitForExistence(timeout: 5), "El paso no copia la dirección.")
        XCTAssertTrue(copy.label.contains("Copiar dirección"), "«\(copy.label)»")
        app.buttons["integracion_guia_next"].tap()
        app.buttons["integracion_guia_next"].tap()
        assertStep(4, in: app)
        let open = app.buttons["integracion_guia_fac_abrirCorreo"]
        XCTAssertTrue(open.waitForExistence(timeout: 5) && open.label.contains("Abrir Gmail"),
                      "El paso de agregar la dirección no abre Gmail: «\(open.label)».")
    }

    func test_gmailGuide_showsTheConfirmationCode_whenItArrived() {
        let app = launchAndOpenBankEmail(extra: ["-uitest-bank-email-gmail-code", "-stepGuide.progress.bankEmailGmail", "5"])
        assertStep(Self.confirmar, in: app)
        let action = app.buttons["integracion_guia_fac_confirmarGmail"]
        XCTAssertTrue(action.waitForExistence(timeout: 5))
        XCTAssertTrue(action.label.contains("482913765"), "El paso de confirmación no enseña el código: «\(action.label)».")
        action.tap()
        XCTAssertTrue(app.buttons["integracion_guia_fac_confirmarGmail"].label.contains("Copiado"))
    }

    /// Sin nada de Gmail (bug del 2026-11-24): el paso busca solo, dice que todavía no llegó y cuánto falta, y el botón
    /// espera su turno en vez de no hacer nada.
    func test_gmailGuide_withoutTheConfirmation_searchesAndSaysItHasNotArrived() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "5"])
        assertStep(Self.confirmar, in: app)
        XCTAssertTrue(app.buttons["integracion_guia_fac_confirmarGmail"].waitForExistence(timeout: 5),
                      "Sin confirmación, el paso no ofrece buscarla.")
        let status = app.staticTexts["bank_email_gmail_status"]
        XCTAssertTrue(status.waitForExistence(timeout: 15), "El paso no dice qué pasó con la búsqueda.")
        XCTAssertTrue(status.label.contains("Todavía no llegó"), "«\(status.label)»")
        XCTAssertFalse(app.buttons["integracion_guia_fac_confirmarGmail"].isEnabled,
                       "Entre una búsqueda y otra, el botón espera su turno.")
        assertStep(Self.confirmar, in: app)
    }

    /// Lo que manda Gmail desde 2025 es un enlace, sin código: el paso ofrece abrirlo en Google.
    func test_gmailGuide_withTheLink_offersToConfirmOnGoogle() {
        let app = launchAndOpenBankEmail(extra: ["-uitest-bank-email-gmail-link", "-stepGuide.progress.bankEmailGmail", "5"])
        assertStep(Self.confirmar, in: app)
        let action = app.buttons["integracion_guia_fac_confirmarGmail"]
        XCTAssertTrue(action.waitForExistence(timeout: 5))
        XCTAssertTrue(action.label.contains("Confirmar en Gmail"), "Con el enlace, el paso no ofrece abrirlo: «\(action.label)».")
        XCTAssertFalse(app.staticTexts["bank_email_gmail_status"].exists, "Con el enlace ya no se busca nada.")
    }

    /// Volver a un paso ya visto (pedido de Jürgen del 2026-11-23): desde el de confirmar, la rayita del paso de la
    /// dirección vuelve a él, con su botón de copiar.
    func test_gmailGuide_goesBackToADoneStep() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "5"])
        assertStep(Self.confirmar, in: app)
        XCTAssertFalse(app.buttons["integracion_guia_dot_6"].isEnabled, "Un paso sin ver no se puede tocar.")
        app.buttons["integracion_guia_dot_2"].tap()
        assertStep(2, in: app)
        XCTAssertTrue(app.buttons["integracion_guia_fac_copiarDireccionCorreo"].waitForExistence(timeout: 5),
                      "Al volver, el paso de la dirección no ofrece copiarla.")
    }

    /// Card «Reenvío desde Gmail» (2.3.1): el paso de agregar la dirección dice, con su aviso propio y a la vista, que
    /// «Reenviar una copia del correo entrante» manda TODO el correo a Yala, no solo el del banco.
    func test_gmailGuide_addStepWarnsThatGmailForwardsAllYourEmail() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "4"])
        assertStep(4, in: app)
        let warning = app.descendants(matching: .any)["bank_email_gmail_forwards_everything"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5), "El paso no avisa de que Gmail reenvía todo el correo.")
        XCTAssertTrue(warning.label.contains("todo tu correo"), "El aviso no dice que va todo el correo: «\(warning.label)».")
        XCTAssertTrue(warning.label.contains("no solo el de tu banco"), "El aviso no lo separa del banco: «\(warning.label)».")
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

    /// Outlook: abrir sus reglas y crear una regla, y luego la espera (6 pasos en total, dos menos que Gmail).
    func test_outlookGuide_isARuleInThreeSteps() {
        let app = launchAndOpenBankEmail(extra: ["-stepGuide.progress.bankEmailGmail", "1"])
        assertStep(1, in: app)
        app.buttons["integracion_guia_choice_outlook"].tap()
        XCTAssertTrue(app.buttons["integracion_guia_dot_5"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["integracion_guia_dot_6"].exists, "Outlook tiene seis pasos.")
        app.buttons["integracion_guia_next"].tap()
        app.buttons["integracion_guia_next"].tap()
        let open = app.buttons["integracion_guia_fac_abrirCorreo"]
        XCTAssertTrue(open.waitForExistence(timeout: 5) && open.label.contains("Outlook"), "«\(open.label)»")
    }

    // MARK: - Helpers

    private func launchAndOpenBankEmail(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bank-email"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        app.openIntegracionGuide("correos")
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_correos"].firstMatch.waitForExistence(timeout: 10),
                      "No se abrió la guía de Correos.")
        return app
    }

    /// El paso que se ve: su rayita está elegida.
    private func assertStep(_ index: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let dot = app.buttons["integracion_guia_dot_\(index)"]
        XCTAssertTrue(dot.waitForExistence(timeout: 5), "Falta la rayita \(index).", file: file, line: line)
        let selected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: dot)
        XCTAssertEqual(XCTWaiter().wait(for: [selected], timeout: 5), .completed,
                       "La guía no está en el paso \(index + 1).", file: file, line: line)
    }
}
