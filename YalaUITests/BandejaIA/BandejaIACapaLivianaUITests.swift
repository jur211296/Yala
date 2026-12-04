//
//  BandejaIACapaLivianaUITests.swift
//  YalaUITests
//
//  Capa de IA liviana de la Bandeja (2.3.1). La semilla `-uitest-bandeja-ia-apple` pone Apple One (−14,58) e iCloud
//  (−12,76) planificados y dos pagos de Apple Pay «APPLE.COM/BILL» (−14,80 ayer a las 23:50 y −12,72 hoy a la 1:00), que
//  entran por la cola de Apple Pay de producción. Sin la capa, desde el lote L09 las reglas ya preguntan cada cobro por su
//  planificado (antes, solo por Apple One y con el cobro equivocado); con la capa (`-uitest-bandeja-ia`, la IA fingida sin red), cada cobro dice «Apple» y
//  pregunta por su planificado. Deja las capturas de antes y después.
//

import XCTest

final class BandejaIACapaLivianaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attachScreenshot(_ name: String, of app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func openInbox(_ app: XCUIApplication) {
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inboxButton = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inboxButton.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inboxButton.tap()
    }

    private func questionTitles(_ app: XCUIApplication) -> [String] {
        app.staticTexts.matching(identifier: "inbox_planned_question_title").allElementsBoundByIndex.map(\.label)
    }

    /// Hasta el lote L09 (3-dic-2026), sin la capa la Bandeja preguntaba una sola vez, por Apple One y con el cobro
    /// equivocado. Desde L09 las reglas ya emparejan por importe: lo que la capa añade sin red es el nombre limpio.
    func test_sinCapa_lasReglasPreguntanCadaCobroPorImporte() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bandeja-ia-apple"])
        openInbox(app)

        let deadline = Date().addingTimeInterval(10)
        while questionTitles(app).count < 2, Date() < deadline {
            _ = app.staticTexts["inbox_planned_question_title"].waitForExistence(timeout: 1)
        }
        let titles = questionTitles(app)
        XCTAssertEqual(titles.count, 2, "Con las reglas del L09, cada cobro pregunta por su planificado: \(titles)")
        XCTAssertTrue(app.buttons["inbox_draft_row_APPLE.COM/BILL"].firstMatch.exists,
                      "Sin la capa, el cobro conserva su nombre de siempre.")
        let cards = app.otherElements.matching(identifier: "inbox_planned_question").allElementsBoundByIndex
        for card in cards {
            let title = card.staticTexts["inbox_planned_question_title"].label
            let row = card.buttons["inbox_draft_row_APPLE.COM/BILL"].firstMatch.label
            if title.contains("Apple One") { XCTAssertTrue(row.contains("14.80"), "Apple One con otro cobro: \(row)") }
            if title.contains("iCloud") { XCTAssertTrue(row.contains("12.72"), "iCloud con otro cobro: \(row)") }
        }
        attachScreenshot("antes-bandeja-sin-capa", of: app)
    }

    func test_conCapa_cadaCobroConSuPlanificado_yNombreLimpio() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bandeja-ia-apple", "-uitest-bandeja-ia", "-uitest-ai-consent"])
        openInbox(app)

        // La IA contesta después de guardar: la Bandeja se recarga sola cuando llegan las dos respuestas.
        let deadline = Date().addingTimeInterval(15)
        while questionTitles(app).count < 2, Date() < deadline {
            _ = app.staticTexts["inbox_planned_question_title"].waitForExistence(timeout: 1)
        }
        let titles = questionTitles(app)
        XCTAssertEqual(titles.count, 2, "Con la capa, cada cobro pregunta por su planificado: \(titles)")
        XCTAssertTrue(titles.contains { $0.contains("Apple One") }, "Falta la pregunta por Apple One: \(titles)")
        XCTAssertTrue(titles.contains { $0.contains("iCloud") }, "Falta la pregunta por iCloud: \(titles)")
        XCTAssertFalse(app.buttons["inbox_draft_row_APPLE.COM/BILL"].exists, "El nombre del cobro no quedó limpio.")
        XCTAssertTrue(app.buttons["inbox_draft_row_Apple"].firstMatch.exists, "El cobro no dice «Apple».")

        // Cada cobro va en la tarjeta de su planificado, por importe: −14,80 con Apple One y −12,72 con iCloud.
        let cards = app.otherElements.matching(identifier: "inbox_planned_question").allElementsBoundByIndex
        for card in cards {
            let title = card.staticTexts["inbox_planned_question_title"].label
            let row = card.buttons["inbox_draft_row_Apple"].firstMatch.label
            if title.contains("Apple One") { XCTAssertTrue(row.contains("14.80"), "Apple One con otro cobro: \(row)") }
            if title.contains("iCloud") { XCTAssertTrue(row.contains("12.72"), "iCloud con otro cobro: \(row)") }
        }
        attachScreenshot("despues-bandeja-con-capa", of: app)
    }
}
