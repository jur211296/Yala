//
//  LiveActivities24UITests.swift
//  YalaUITests
//
//  Live Activities 2.4. Un XCUITest no toca la pantalla bloqueada: los botones de la tarjeta se fingen con los ganchos
//  de `LiveActivities24PruebaUI`, que pasan por el mismo camino que el botón real, y aquí se mira lo que la persona ve
//  al volver a Yala:
//
//  - la voz se pausa al salir de Yala y «Seguir» la retoma;
//  - «Deshacer» de la tarjeta de Apple Pay devuelve el gasto a la Bandeja (y, de control, «Guardar» lo saca de ella);
//  - «Editar» de la tarjeta del pago planificado abre el editor de ese pago.
//
//  Convenciones: CLAUDE.md (sin sleeps, scheme Yala Dev).
//

import XCTest

final class LiveActivities24UITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    // MARK: - Voz

    func test_voice_pausesWhenLeavingYala_andResumesWithSeguir() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, aiConsent: true, extraArguments: ["-uitest-voice-result", "one"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.revealPanelFAB().tap()
        let voice = app.buttons["fab_voice"]
        XCTAssertTrue(voice.waitForExistence(timeout: 5), "El menú del FAB no ofreció voz (fab_voice).")
        voice.tap()
        XCTAssertTrue(app.buttons["voice_done"].waitForExistence(timeout: 15), "La hoja no abrió escuchando (voice_done).")

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 15), "Yala no pasó a segundo plano.")
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "Yala no volvió delante.")

        let resume = app.buttons["voice_resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10), "Al volver, la grabación no estaba en pausa (voice_resume).")
        XCTAssertFalse(app.buttons["voice_done"].exists, "En pausa no tiene que ofrecer «Listo».")
        resume.tap()
        XCTAssertTrue(app.buttons["voice_done"].waitForExistence(timeout: 10), "«Seguir» no volvió a escuchar (voice_done).")
    }

    // MARK: - Apple Pay

    private func launchApplePay(_ mode: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-live-applepay", mode])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["inbox_close"].waitForExistence(timeout: 30), "No se abrió la Bandeja (inbox_close).")
        return app
    }

    private func pruebaRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).containing(NSPredicate(format: "label CONTAINS[c] %@", "PRUEBA-Tambo")).firstMatch
    }

    func test_applePay_undoFromTheCard_returnsTheExpenseToTheInbox() {
        let app = launchApplePay("guardar-deshacer")
        XCTAssertTrue(pruebaRow(app).waitForExistence(timeout: 10),
                      "Tras «Deshacer» de la tarjeta, el gasto no volvió a la Bandeja.")
    }

    /// Control del caso de arriba: sin «Deshacer», «Guardar» lo saca de la Bandeja. Sin esto, el de arriba pasaría
    /// también si «Guardar» no guardara nada.
    func test_applePay_saveFromTheCard_takesTheExpenseOutOfTheInbox() {
        let app = launchApplePay("guardar")
        XCTAssertFalse(pruebaRow(app).waitForExistence(timeout: 5),
                       "Tras «Guardar» de la tarjeta, el gasto seguía en la Bandeja.")
    }

    // MARK: - Pago planificado

    func test_scheduledPayment_editFromTheCard_opensThatPaymentsEditor() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, scheduledSeedDay: 1, extraArguments: ["-uitest-live-edit-tap", "Netflix"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(element(app, "scheduled_detail_status").waitForExistence(timeout: 15),
                      "«Editar» de la tarjeta no abrió el detalle del pago.")
        let name = app.textFields["scheduled_name_field"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "«Editar» de la tarjeta no abrió el editor del pago.")
        XCTAssertEqual(name.value as? String, "Netflix", "El editor abrió otro pago.")
    }
}
