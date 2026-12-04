//
//  ActivarParteConversacionUITests.swift
//  YalaUITests / ActivarParteQAGuiado23
//
//  Card «Activar la parte personal desde una cuenta de solo Grupos usa el onboarding viejo de 4 pasos, no la bienvenida
//  2.3» (QA guiado de la build 13, 30-nov-2026). Activar la parte personal abre la conversación de tres preguntas de la
//  bienvenida (Y23-04) y termina en la llegada con el mazo de Primeros pasos (Y23-05).
//
//  Sesión solo Grupos (`groupInvite`) → Ajustes → «Activar Yala completo». Sin `-uitest-cloud-chooser` ni App Attest
//  fingido solo queda la opción privada: la activación va directa a la puerta de iCloud, que bajo XCUITest deja pasar.
//  El teléfono es uno de ANTES de 2.3 (`-uitest-reset` sin `-uitest-fresh-install`), así que el mazo solo sale si la
//  activación marca la instalación como nueva: `-uitest-show-setup-deck` solo deja que se vea bajo `-uitest`.
//

import XCTest

final class ActivarParteConversacionUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func openTheActivation(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(groupInvite: true, extraArguments: extraArguments)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        let activate = app.buttons["profile_activate_full_yala"]
        XCTAssertTrue(activate.waitForExistence(timeout: 10),
                      "No apareció «Activar Yala completo» en el Perfil de un usuario solo Grupos.")
        activate.tap()
        return app
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// La activación abre la conversación, no el onboarding de pasos. La negativa se apoya en la positiva: la pregunta ya
    /// está en pantalla, así que no puede cumplirse por no haber cargado nada.
    func test_activarLaPartePersonal_abreLaConversacion() {
        let app = openTheActivation()

        XCTAssertTrue(app.staticTexts["welcome_chat_question"].waitForExistence(timeout: 30),
                      "Activar la parte personal no abrió la conversación de la bienvenida 2.3.")
        XCTAssertFalse(app.textFields["onboarding_name_field"].exists, "Salió el onboarding viejo (paso de nombre).")
        XCTAssertFalse(app.buttons["onboarding_next_button"].exists, "Salió el onboarding viejo («Siguiente»).")
        let destination = app.descendants(matching: .any)["welcome_chat_destination"]
        XCTAssertTrue(destination.waitForExistence(timeout: 5), "Falta el pie de «Tu Yala».")
        XCTAssertTrue(destination.label.contains("iCloud"), "Con la opción privada el pie dice «\(destination.label)».")
        attach(app, "activacion-conversacion")
    }

    /// Las tres preguntas y «Entrar a Yala»: la hoja se cierra, la app pasa a completa y el Panel llega con el mazo de Primeros
    /// pasos, porque la conversación ya no crea cuenta. Con la barra de antes de 2.3 guardada (la de `-uitest-reset`),
    /// que es también la de un teléfono que tuvo Yala antes: así cerraba la app al terminar.
    func test_conversacionEntera_entraAYalaConElMazo() {
        let app = openTheActivation(extraArguments: ["-uitest-show-setup-deck"])

        XCTAssertTrue(app.staticTexts["welcome_chat_question"].waitForExistence(timeout: 30), "No llegó la conversación.")
        let yes = app.buttons["welcome_chat_name_yes"]
        let field = app.textFields["welcome_chat_name_field"]
        if yes.waitForExistence(timeout: 3) {
            yes.tap()
        } else {
            XCTAssertTrue(field.waitForExistence(timeout: 5), "No llegó la pregunta del nombre.")
            field.tap()
            field.typeText("Ana")
            app.buttons["welcome_chat_name_send"].tap()
        }
        let currency = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "welcome_chat_currency_"))
            .firstMatch
        XCTAssertTrue(currency.waitForExistence(timeout: 10), "No llegó la pregunta de la moneda.")
        currency.tap()
        let both = app.buttons["welcome_chat_tracking_both"]
        XCTAssertTrue(both.waitForExistence(timeout: 10), "No llegó la pregunta de qué llevar.")
        both.tap()
        let enter = app.buttons["welcome_chat_enter"]
        XCTAssertTrue(enter.waitForExistence(timeout: 10), "La conversación no terminó.")
        attach(app, "activacion-conversacion-final")
        enter.tap()

        // Con gastos de grupo ya puenteados, la activación pregunta antes si se ven en lo personal.
        let keep = app.buttons["full_activation_history_keep"]
        if keep.waitForExistence(timeout: 5) { keep.tap() }

        let deck = app.buttons["setup_deck_current"]
        XCTAssertTrue(deck.waitForExistence(timeout: 30), "Tras activar la parte personal no salió Primeros pasos.")
        // La semilla `minimal` ya trae cuentas, registros y presupuestos, así que el mazo da esos pasos por hechos y no
        // arranca en el 1: lo que se fija aquí es que salga, que es lo que la marca de la activación decide.
        XCTAssertTrue(deck.label.contains("Primeros pasos"), "El mazo dice «\(deck.label)».")
        XCTAssertFalse(app.staticTexts["welcome_chat_question"].exists, "La conversación siguió abierta tras «Entrar».")
        attach(app, "activacion-llegada-mazo")
    }
}
