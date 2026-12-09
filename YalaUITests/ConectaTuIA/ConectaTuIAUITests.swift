//
//  ConectaTuIAUITests.swift
//  YalaUITests
//
//  «Conecta tu IA» (2.3, opción C de Jürgen del 23-nov):
//  - Ajustes › Tu IA sin la cuenta de Yala: lo dice primero y los pasos salen apagados; ChatGPT avisa del plan de pago.
//  - Con el conector de mentira (`-uitest-conecta-tu-ia-demo`): Claude y ChatGPT conectados, y «Desconectar» quita uno
//    tras confirmar.
//  - La Bandeja vacía (`-uitest-inbox-empty`) tiene la puerta «Apunta desde tu IA», que abre la página en una hoja.
//  - Con borradores de una IA (`-uitest-inbox-ai-drafts`) la fila dice «Claude» o «ChatGPT», sale el chip «De tu IA» y
//    la puerta ya no.
//  Scheme Yala Dev, seed `minimal`, la app en español (`launchForUITest`).
//

import XCTest

final class ConectaTuIAUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    /// Integraciones 2.4: Ajustes › Integraciones › Claude › «Ver los pasos otra vez» (antes, la fila «Tu IA»). Desde la
    /// parte 2 abre la guía de un paso por pantalla, que empieza por «¿Qué IA usas?».
    private func openTuIA(_ app: XCUIApplication) {
        app.openIntegracionGuide("claude")
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_ia"].firstMatch.waitForExistence(timeout: 10),
                      "El detalle de Claude no abrió la guía de tu IA.")
    }

    /// Del primer paso de la guía de las IA al de la dirección, con esa IA elegida.
    private func goToAddress(_ app: XCUIApplication, ia: String) {
        let choice = app.buttons["integracion_guia_choice_\(ia)"]
        XCTAssertTrue(choice.waitForExistence(timeout: 5), "La guía no ofrece \(ia).")
        choice.tap()
        app.buttons["integracion_guia_next"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_address"].firstMatch.waitForExistence(timeout: 5),
                      "No se llegó al paso de la dirección.")
    }

    private func openInbox(_ app: XCUIApplication) {
        let inbox = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inbox.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inbox.tap()
    }

    func test_ajustes_sinLaCuentaDeYala_loDicePrimero_yChatGPTAvisaDelPlan() {
        // Integraciones 2.4: sin la cuenta, el detalle de la IA en Ajustes dice por qué la necesita; la página «Conecta
        // tu IA» sin cuenta se abre desde la Bandeja vacía, como antes.
        let ajustes = launch()
        ajustes.openIntegracion("claude")
        XCTAssertTrue(ajustes.descendants(matching: .any)["integracion_needs_account"].firstMatch.waitForExistence(timeout: 5),
                      "Sin la cuenta de Yala, el detalle de Claude tiene que decir qué falta.")
        let app = launch(["-uitest-inbox-empty"])
        openInbox(app)
        app.buttons["inbox_conecta_ia_connect"].tap()
        // Integraciones 2.4 (parte 2): la hoja abre la guía de un paso por pantalla; los pasos siguen a la vista y, sin
        // la cuenta, el de la dirección dice qué falta y no deja copiar.
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_ia"].firstMatch.waitForExistence(timeout: 10),
                      "Faltan los pasos.")
        goToAddress(app, ia: "claude")
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_needs_account"].firstMatch.exists,
                      "Sin la cuenta de Yala, la guía tiene que decir qué falta.")
        XCTAssertFalse(app.buttons["integracion_guia_fac_copiarDireccionIA"].isEnabled, "Sin la cuenta, «Copiar» va apagado.")
        capture(app, "despues-1-ajustes-tu-ia-sin-cuenta")
        app.buttons["integracion_guia_back"].tap()
        goToAddress(app, ia: "chatgpt")
        app.buttons["integracion_guia_next"].tap()
        let body = app.staticTexts["integracion_guia_body"]
        XCTAssertTrue(body.waitForExistence(timeout: 5) && body.label.contains("plan de pago"),
                      "ChatGPT tiene que avisar del plan de pago y el modo desarrollador: «\(body.label)».")
    }

    func test_ajustes_conLaDemo_listaLasConectadas_yDesconectarQuitaUna() {
        let app = launch(["-uitest-conecta-tu-ia-demo"])
        openTuIA(app)
        goToAddress(app, ia: "claude")
        XCTAssertFalse(app.descendants(matching: .any)["integracion_guia_needs_account"].firstMatch.exists,
                       "Con la cuenta de Yala no hay aviso.")
        XCTAssertTrue(app.buttons["integracion_guia_fac_copiarDireccionIA"].isEnabled)
        capture(app, "despues-2-ajustes-tu-ia-conectadas")
        // Integraciones 2.4: las conectadas y «Desconectar» viven en el detalle de cada IA (parte 1); desconectar una,
        // tras confirmar, no se lleva la otra.
        app.buttons["integracion_guia_exit"].tap()
        let toggle = app.switches["integracion_ia_toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "Falta «Desconectar» de Claude.")
        toggle.switches.firstMatch.tap()
        let confirm = app.alerts.buttons["Desconectar"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Desconectar tiene que preguntar antes.")
        confirm.tap()
        XCTAssertTrue(toggle.waitForNonExistence(timeout: 10), "Claude sigue conectada tras desconectar.")
        let back = app.buttons.matching(NSPredicate(format: "label IN %@", ["Atrás", "Back"])).firstMatch
        back.tap()
        let chatgpt = app.descendants(matching: .any)["integraciones_chip_chatgpt"].firstMatch
        XCTAssertTrue(chatgpt.waitForExistence(timeout: 5))
        let conectada = expectation(for: NSPredicate(format: "label CONTAINS %@", "Conectado"), evaluatedWith: chatgpt)
        XCTAssertEqual(XCTWaiter().wait(for: [conectada], timeout: 10), .completed, "ChatGPT no se tenía que ir.")
    }

    func test_bandejaVacia_tieneLaPuerta_queAbreLaPaginaEnUnaHoja() {
        let app = launch(["-uitest-inbox-empty"])
        openInbox(app)
        let card = app.descendants(matching: .any)["inbox_conecta_ia_card"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "La Bandeja vacía tiene que ofrecer «Apunta desde tu IA».")
        capture(app, "despues-3-bandeja-vacia-puerta")
        app.buttons["inbox_conecta_ia_connect"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_ia"].firstMatch.waitForExistence(timeout: 10),
                      "«Conectar» no abrió la guía.")
        // Integraciones 2.4 (parte 2): en la hoja, «Salir» la cierra (antes, «Listo»).
        let done = app.buttons["integracion_guia_exit"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "La hoja necesita «Salir».")
        done.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 10), "Al cerrar, vuelve la Bandeja.")
    }

    func test_bandeja_conBorradoresDeUnaIA_diceSuNombre_yFiltraDeTuIA() {
        let app = launch(["-uitest-inbox-ai-drafts"])
        openInbox(app)
        XCTAssertTrue(app.staticTexts["Claude"].firstMatch.waitForExistence(timeout: 10), "La fila tiene que decir «Claude».")
        XCTAssertTrue(app.staticTexts["ChatGPT"].firstMatch.exists, "La fila tiene que decir «ChatGPT».")
        XCTAssertFalse(app.staticTexts["Tu IA"].firstMatch.exists, "Con el nombre conocido no sale «Tu IA».")
        let chip = app.buttons["inbox_filter_fromAI"]
        XCTAssertTrue(chip.exists, "Con borradores de una IA sale el chip «De tu IA».")
        XCTAssertFalse(app.descendants(matching: .any)["inbox_conecta_ia_card"].firstMatch.exists,
                       "Quien ya usa su IA no necesita la puerta.")
        capture(app, "despues-4-bandeja-claude-y-filtro")
        chip.tap()
        XCTAssertTrue(app.staticTexts["Claude"].firstMatch.waitForExistence(timeout: 5), "El filtro tiene que dejar lo de la IA.")
    }

    func test_bandejaSinNadaDeUnaIA_noTieneElChip() {
        let app = launch()
        openInbox(app)
        XCTAssertTrue(app.buttons["inbox_filter_pending"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["inbox_filter_fromAI"].exists, "Sin borradores de una IA, el chip no sale.")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
