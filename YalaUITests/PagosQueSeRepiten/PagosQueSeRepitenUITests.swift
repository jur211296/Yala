//
//  PagosQueSeRepitenUITests.swift
//  YalaUITests
//
//  «Pagos que se repiten» en Pagos planificados (card YAL-34): el banner dice cuántos encontró, su hoja los enseña, tocar
//  uno crea el pago con lo detectado y «No es fijo» descarta el otro.
//
//  Semilla `cuenta-con-movimientos` (cuentas en soles y en dólares, ningún pago planificado) más
//  `-uitest-seed-cobros-sin-plan` (`DevSeedCobrosSinPlan`): tres Netflix de S/ 44,90 y tres ChatGPT de 20 dólares.
//  Scheme Yala Dev. Corre sola: `-only-testing:YalaUITests/PagosQueSeRepitenUITests`.
//

import XCTest

final class PagosQueSeRepitenUITests: XCTestCase {

    private let netflix = "recurring_proposal_row_brand:netflix|PEN"
    private let chatGPT = "recurring_proposal_row_brand:chatgpt|USD"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "cuenta-con-movimientos", deeplink: "scheduledPayments",
                            extraArguments: ["-uitest-seed-cobros-sin-plan", "-uitest-undo-notice-seconds", "60"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func test_bannerOpensTheProposals_createsOne_andDismissesTheOther() {
        let app = launch()

        // 1. El banner cuenta los dos.
        let banner = element(app, "recurring_proposals_banner")
        XCTAssertTrue(banner.waitForExistence(timeout: 20), "Con cobros sin plan no salió el banner de «Pagos que se repiten».")
        XCTAssertTrue(banner.label.contains("2 pagos"), "El banner no cuenta los dos cobros que se repiten: «\(banner.label)».")
        capture(app, "1-banner")
        XCTAssertTrue(banner.waitForHittable(timeout: 5), "El banner no se puede tocar.")
        banner.tap()

        // 2. La hoja enseña cada uno en su divisa y con su cuenta.
        let netflixRow = element(app, netflix)
        let chatGPTRow = element(app, chatGPT)
        XCTAssertTrue(netflixRow.waitForExistence(timeout: 10), "La hoja no propone Netflix.")
        XCTAssertTrue(chatGPTRow.exists, "La hoja no propone la suscripción en dólares.")
        XCTAssertTrue(netflixRow.label.contains("S/") && netflixRow.label.contains("44.90"), "Netflix: «\(netflixRow.label)».")
        XCTAssertTrue(chatGPTRow.label.contains("$") && chatGPTRow.label.contains("20.00"), "ChatGPT: «\(chatGPTRow.label)».")
        XCTAssertTrue(chatGPTRow.label.contains("Dólares QA"), "ChatGPT no dice su cuenta: «\(chatGPTRow.label)».")
        _ = app.waitForSettledLayout(of: netflixRow)
        capture(app, "2-hoja")

        // 3. Tocar Netflix abre el formulario con lo detectado; guardarlo crea el pago.
        netflixRow.tap()
        let name = app.textFields["scheduled_name_field"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "Tocar la propuesta no abrió el formulario.")
        XCTAssertEqual(name.value as? String, "Netflix", "El nombre no llegó al formulario.")
        XCTAssertEqual(app.textFields["scheduled_amount_field"].value as? String, "44.90", "El importe no llegó al formulario.")
        capture(app, "3-formulario")
        let save = app.buttons["toolbar_save_button"]
        XCTAssertTrue(save.waitForHittable(timeout: 5), "El formulario no deja guardar.")
        save.tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 10), "Guardar no cerró el formulario.")
        XCTAssertTrue(netflixRow.waitForNonExistence(timeout: 10), "Netflix ya tiene pago y la hoja lo sigue proponiendo.")
        XCTAssertTrue(chatGPTRow.exists, "Crear el pago de Netflix se llevó la propuesta de ChatGPT.")

        // 4. «No es fijo» descarta ChatGPT. Sin nada por responder, la hoja se cierra y el banner se va.
        _ = app.waitForSettledLayout(of: chatGPTRow)
        chatGPTRow.swipeLeft()
        let notFixed = app.buttons["recurring_proposal_swipe_not_fixed"].firstMatch
        XCTAssertTrue(notFixed.waitForExistence(timeout: 5), "Deslizar la fila no ofreció «No es fijo».")
        notFixed.tap()
        XCTAssertTrue(chatGPTRow.waitForNonExistence(timeout: 10), "«No es fijo» no quitó la propuesta.")
        XCTAssertTrue(banner.waitForNonExistence(timeout: 10), "Sin propuestas, el banner sigue.")

        // 5. «Ver» del aviso lleva al mes del primer cobro, y ahí está el pago creado.
        let see = app.buttons["recurring_created_view"]
        XCTAssertTrue(see.waitForHittable(timeout: 10), "No salió el aviso del pago creado con «Ver».")
        see.tap()
        let created = app.buttons.matching(
            NSPredicate(format: "identifier == 'scheduled_payment_row' AND label BEGINSWITH 'Netflix'")).firstMatch
        XCTAssertTrue(created.waitForExistence(timeout: 10), "El pago de Netflix no está en Pagos planificados.")
        capture(app, "4-creado")
    }
}
