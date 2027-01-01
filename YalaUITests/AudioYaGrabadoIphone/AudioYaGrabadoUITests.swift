//
//  AudioYaGrabadoUITests.swift
//  YalaUITests
//
//  Usar un audio ya grabado (card YAL-941): «Elegir un audio» en la hoja de voz y una nota de voz compartida que se lee al
//  llegar. La extensión es otro proceso y XCUITest no la conduce: el seam `uitest-stage` de `<scheme>://shared-audio` deja
//  en `PendingAudio/` lo que ella dejaría (`UITestSharedAudioStage`). El audio se abre y se convierte de verdad; lo que
//  «entiende» la IA es el resultado fijo de `-uitest-voice-result`.
//

import XCTest

final class AudioYaGrabadoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, aiConsent: true, extraArguments: ["-uitest-voice-result", "one", "-uitest-voice-live"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func share(_ modo: String) throws {
        XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: "yaladev://shared-audio?uitest-stage=\(modo)")))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let open = springboard.alerts.buttons.element(boundBy: 1)
        if springboard.alerts.firstMatch.waitForExistence(timeout: 2), open.exists { open.tap() }
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// El botón está mientras escucha; abre Archivos, y cancelar devuelve la hoja a escuchar.
    func test_chooseAudio_isOfferedWhileListening_andCancellingKeepsListening() {
        let app = launch()
        app.revealPanelFAB().tap()
        let voice = app.buttons["fab_voice"]
        XCTAssertTrue(voice.waitForExistence(timeout: 5), "El menú del FAB no ofreció voz (fab_voice).")
        voice.tap()
        let choose = app.buttons["voice_choose_audio"]
        XCTAssertTrue(choose.waitForExistence(timeout: 15), "La hoja de voz no ofrece «Elegir un audio».")
        XCTAssertTrue(app.buttons["voice_done"].isHittable, "«Listo» tiene que seguir a la vista.")
        sleep(3)
        capture("despues-escuchando-elegir-un-audio")
        choose.tap()

        let cancel = app.navigationBars.buttons.matching(
            NSPredicate(format: "label IN %@", ["Cancelar", "Cancel", "Cerrar", "Close"])).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 15), "No se abrió Archivos.")
        capture("archivos-abierto")
        cancel.tap()
        XCTAssertTrue(app.buttons["voice_done"].waitForExistence(timeout: 10), "Al cancelar Archivos, la hoja tenía que seguir escuchando.")
    }

    /// Una nota de voz compartida se lee y llega a la misma revisión que una grabación.
    func test_sharedVoiceNote_isReadWithItsName_andReachesTheReview() throws {
        let app = launch()
        try share("readable")
        let reading = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Nota de voz.ogg")).firstMatch
        XCTAssertTrue(reading.waitForExistence(timeout: 20), "Mientras lee, la hoja dice el nombre del audio.")
        capture("despues-leyendo-nota-compartida")
        XCTAssertTrue(app.staticTexts["voice_review_title"].waitForExistence(timeout: 15), "La nota compartida no llegó a la revisión.")
        XCTAssertTrue(app.buttons["voice_save"].exists)
        capture("despues-revision-nota-compartida")
    }

    /// Lo que no se puede leer lo dice, y no deja un borrador.
    func test_unreadableSharedAudio_saysSo_andOffersAnotherOne() throws {
        let app = launch()
        try share("unreadable")
        XCTAssertTrue(app.staticTexts["voice_failure_title"].waitForExistence(timeout: 20)
            || app.descendants(matching: .any)["voice_failure"].exists, "Un archivo ilegible tiene que decirlo.")
        XCTAssertTrue(app.buttons["voice_choose_audio"].exists, "Del fallo se sale eligiendo otro audio.")
        XCTAssertFalse(app.staticTexts["voice_review_title"].exists)
        capture("despues-audio-que-no-se-lee")
    }
}
