//
//  PrimerosPasosFotoYCortesiaUITests.swift
//  YalaUITests
//
//  Bugs del QA guiado de la 2.3 (build 13) en «Aprender a registrar»:
//   · La foto de la prueba de cortesía no ofrecía «Usar el recibo de ejemplo». Las imágenes viajaban en un `@State` que
//     la hoja leía solo dentro de su cierre (la trampa de `.sheet(isPresented:)` de `swiftui-ds.md`), y la hoja llegaba
//     sin ellas. Es intermitente: se corre con `-test-iterations 3`.
//   · La franja «Prueba de cortesía: …» salía cortada en el iPhone 14. Cada caso adjunta la captura de la franja.
//  Dos entradas: con el consentimiento de IA ya aceptado (abre la hoja en el mismo toque) y aceptándolo en el aviso.
//

import XCTest

final class PrimerosPasosFotoYCortesiaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func tapWhenSettled(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10,
                                file: StaticString = #filePath, line: UInt = #line) {
        let target = element(app, id)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "No apareció «\(id)».", file: file, line: line)
        _ = app.waitForSettledLayout(of: target)
        target.tap()
    }

    /// Lleva la práctica hasta «Ahora con una foto»: a mano se cierra sin guardar y la voz se omite.
    private func openPhotoTrial(acceptsConsentFirst: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var extra = ["-uitest-fresh-install", "-uitest-show-setup-deck"]
        if acceptsConsentFirst { extra.append("-uitest-ai-consent") }
        app.launchForUITest(seed: "una-cuenta", extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap no completó.")

        let deck = app.buttons["setup_deck_current"]
        expectation(for: NSPredicate(format: "label CONTAINS %@", "2 de 7"), evaluatedWith: deck)
        waitForExpectations(timeout: 10)
        tapWhenSettled(app, "setup_deck_current")
        tapWhenSettled(app, "record_tutorial_start_manual")
        tapWhenSettled(app, "new_transaction_close")

        // Entre maneras: la siguiente es la voz; se omite y queda la foto.
        XCTAssertTrue(element(app, "record_tutorial_headline").waitForExistence(timeout: 10))
        tapWhenSettled(app, "record_tutorial_skip")
        XCTAssertTrue(app.staticTexts["Prueba de cortesía: una vez, gratis."].waitForExistence(timeout: 5),
                      "La tarjeta de la foto dice que es una prueba de cortesía.")
        attach(app, "entre-maneras-foto")
        tapWhenSettled(app, "record_tutorial_try")

        if !acceptsConsentFirst {
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 10), "Sin consentimiento, la foto lo pide antes.")
            alert.buttons.element(boundBy: 0).tap()
        }
        return app
    }

    private func assertExampleReceiptOffered(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element(app, "courtesy_trial_strip").waitForExistence(timeout: 10),
                      "No subió la hoja de la foto con su franja de cortesía.", file: file, line: line)
        attach(app, "hoja-foto")
        XCTAssertTrue(element(app, "image_example_receipt").waitForExistence(timeout: 5),
                      "La foto de la práctica no ofrece «Usar el recibo de ejemplo».", file: file, line: line)
    }

    /// La franja de cortesía de la voz y de Yala IA, a la vista para la captura (la de la foto la adjuntan los casos de
    /// arriba). El micrófono se concede antes desde el simulador (`simctl privacy grant microphone`).
    func test_courtesyStrips_voiceAndAI() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta",
                            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-ai-consent"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap no completó.")
        let deck = app.buttons["setup_deck_current"]
        expectation(for: NSPredicate(format: "label CONTAINS %@", "2 de 7"), evaluatedWith: deck)
        waitForExpectations(timeout: 10)
        tapWhenSettled(app, "setup_deck_current")
        tapWhenSettled(app, "record_tutorial_start_manual")
        tapWhenSettled(app, "new_transaction_close")

        // Voz: su franja, y «Omitir» desde la franja.
        tapWhenSettled(app, "record_tutorial_try")
        XCTAssertTrue(element(app, "courtesy_trial_strip").waitForExistence(timeout: 10), "La voz no enseña su franja.")
        attach(app, "franja-voz")
        tapWhenSettled(app, "courtesy_trial_skip")

        // Foto omitida; Yala IA: el aviso del chat y su franja.
        tapWhenSettled(app, "record_tutorial_skip")
        tapWhenSettled(app, "record_tutorial_try")
        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 5) { alert.buttons.element(boundBy: 0).tap() }
        XCTAssertTrue(element(app, "courtesy_trial_strip").waitForExistence(timeout: 10), "Yala IA no enseña su franja.")
        attach(app, "franja-ia")
    }

    func test_photoTrial_withConsentAccepted_offersTheExampleReceipt() {
        let app = openPhotoTrial(acceptsConsentFirst: true)
        assertExampleReceiptOffered(app)
    }

    func test_photoTrial_acceptingConsentInTheAlert_offersTheExampleReceipt() {
        let app = openPhotoTrial(acceptsConsentFirst: false)
        assertExampleReceiptOffered(app)
    }
}
