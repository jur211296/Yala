//
//  HallazgosLoteAUITests.swift
//  YalaUITests
//
//  Lote A de hallazgos de 2.3.1 (guardados que pierden o ensucian datos en Grupos y la Bandeja), los dos que se ven:
//
//  - h-ccbb43d7c5: con dos saldos iniciales viejos de la misma pareja y moneda, la pregunta de «Reemplazar» al añadir
//    enseñaba solo el más antiguo, aunque al confirmar se funden los dos. Ahora los nombra a los dos.
//  - h-8e4d4771d2: la hoja de voz con varios registros se quedaba a media altura, con una fila a la vista. Ahora pasa a
//    grande sola, como la de la foto (decisión 80 de la revisión 2.3).
//
//  Cada caso deja su captura (el antes y el después los saca el mismo caso sobre el árbol de antes y el de después).
//

import XCTest

final class HallazgosLoteAUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @discardableResult
    private func reveal(_ app: XCUIApplication, _ element: XCUIElement, swipes: Int = 8) -> XCUIElement {
        var tries = 0
        while !(element.exists && element.isHittable) && tries < swipes {
            app.swipeUp()
            tries += 1
        }
        return element
    }

    /// Añadir un saldo de Beto a Ana con dos viejos de esa pareja: la pregunta nombra los dos (50 y 30).
    func test_addingOverTwoLegacyBalances_asksNamingBoth() {
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true,
            seed: "grupos-invitado",
            deeplink: "groups",
            extraArguments: ["-uitest-invitee-admin", "-uitest-opening-balance-legacy-pair"]
        )
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let card = app.buttons.matching(identifier: "group_card").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), "No apareció la tarjeta del grupo.")
        XCTAssertTrue(card.waitForHittable(timeout: 10), "La tarjeta del grupo existe pero no es alcanzable.")
        card.tap()
        let members = app.buttons["group_members_button"]
        XCTAssertTrue(members.waitForExistence(timeout: 15), "El detalle no montó.")
        members.tap()

        let add = reveal(app, app.buttons["opening_balance_add"])
        XCTAssertTrue(add.waitForExistence(timeout: 10), "Un admin no ve «Añadir saldo inicial».")
        add.tap()
        app.buttons["opening_balance_debtor"].tap()
        let beto = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Beto")).firstMatch
        XCTAssertTrue(beto.waitForExistence(timeout: 5), "El selector de «Quién debe» no ofrece a Beto.")
        beto.tap()
        XCTAssertTrue(app.buttons["opening_balance_creditor"].waitForExistence(timeout: 5))
        app.buttons["opening_balance_creditor"].tap()
        let ana = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Ana")).firstMatch
        XCTAssertTrue(ana.waitForExistence(timeout: 5), "El selector de «A quién» no ofrece a Ana.")
        ana.tap()

        let amount = app.textFields["opening_balance_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        amount.typeText("80")
        let save = app.buttons["opening_balance_save"]
        XCTAssertTrue(save.waitForHittable(timeout: 5), "«Guardar» no se puede tocar.")
        save.tap()

        let confirm = app.buttons["opening_balance_replace_confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "No salió la pregunta de «Reemplazar».")
        attachScreenshot("hallazgos-lote-a-reemplazar")
        let alert = app.alerts.firstMatch
        let text = alert.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | ")
        XCTAssertTrue(text.contains("50"), "La pregunta no nombra el saldo de 50: \(text)")
        XCTAssertTrue(text.contains("30"), "La pregunta no nombra el saldo de 30: \(text)")
    }

    /// La voz con dos registros: la hoja pasa a grande sola al enseñar lo entendido.
    func test_voiceWithTwoRecords_growsTheSheetToLarge() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, aiConsent: true, extraArguments: ["-uitest-voice-result", "two"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.revealPanelFAB().tap()
        let voice = app.buttons["fab_voice"]
        XCTAssertTrue(voice.waitForExistence(timeout: 5), "El menú del FAB no ofreció voz (fab_voice).")
        voice.tap()
        let done = app.buttons["voice_done"]
        XCTAssertTrue(done.waitForExistence(timeout: 15), "La hoja no abrió escuchando (voice_done).")
        done.tap()

        let count = app.staticTexts["multi_review_count"]
        XCTAssertTrue(count.waitForExistence(timeout: 15), "La voz con dos registros tiene que usar la hoja de varios.")
        // La hoja de UIKit crece una vuelta después: se espera a que la cabecera suba al cuarto de arriba.
        let window = app.windows.firstMatch.frame
        let grown = NSPredicate { _, _ in count.frame.minY < window.minY + window.height * 0.25 }
        let expectation = XCTNSPredicateExpectation(predicate: grown, object: nil)
        let result = XCTWaiter().wait(for: [expectation], timeout: 5)
        attachScreenshot("hallazgos-lote-a-voz-varios")
        XCTAssertEqual(result, .completed,
                       "La hoja de voz con varios siguió a media altura: cabecera en y=\(count.frame.minY) de \(window.height).")
    }
}
