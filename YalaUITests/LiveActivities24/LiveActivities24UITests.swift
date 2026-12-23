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

    /// Cancela la grabación en curso, que es lo que retira su tarjeta. Si la prueba acaba grabando, la tarjeta se queda
    /// viva y, al instalar la app para la corrida siguiente, iOS la abre él mismo para atenderla, sin los argumentos de
    /// la prueba: la primera prueba encuentra ese proceso en la bienvenida y espera `uitest_ready` 120 s en vano. Así
    /// caía la del pago planificado, que no tenía nada mal (YAL-659, medido el 2026-12-22 en el registro del simulador:
    /// «liveactivitiesd: Launching com.jurgenschmidt.yala.dev»).
    @MainActor
    private func cancelRecording(_ app: XCUIApplication) {
        let cancel = app.buttons["voice_cancel"]
        guard cancel.exists else { return }
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 10), "«Cancelar» no cerró la grabación: su tarjeta sigue viva.")
    }

    func test_voice_pausesWhenLeavingYala_andResumesWithSeguir() {
        let app = XCUIApplication()
        addTeardownBlock { @MainActor in self.cancelRecording(app) }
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

    /// La fila del gasto EN LA BANDEJA, por su identificador. Hasta el 14-dic-2026 se buscaba cualquier elemento con
    /// «PRUEBA-Tambo» en la etiqueta, y el registro ya guardado sale en «Últimos registros» del Panel, que sigue en el
    /// árbol de accesibilidad detrás de la hoja de la Bandeja: «Guardar» caía según si el Panel lo había pintado ya
    /// (YAL-425, 1 de 3 en la Mini con la Bandeja sin la fila en el vídeo).
    private func pruebaRow(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["inbox_draft_row_PRUEBA-Tambo"]
    }

    /// La Bandeja ya pintó su lista: la semilla deja otros pendientes. Sin esto, una ausencia se leería también con la
    /// lista aún vacía.
    private func waitForInboxRows(_ app: XCUIApplication) {
        let anyRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "inbox_draft_row_")).firstMatch
        XCTAssertTrue(anyRow.waitForExistence(timeout: 15), "La Bandeja no pintó ningún pendiente (inbox_draft_row_…).")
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
        waitForInboxRows(app)
        XCTAssertFalse(pruebaRow(app).waitForExistence(timeout: 3),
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
