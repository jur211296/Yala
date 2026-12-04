//
//  BandejaAsociarPagoHechoUITests.swift
//  YalaUITests
//
//  Lote L09 (card «Bandeja: enlace "Asociar un pago ya hecho" en un pago planificado», Jürgen 1-dic): desde el pendiente
//  de un pago planificado en la Bandeja se elige un registro ya guardado y el pago queda cumplido sin crear otro registro.
//  La semilla (`-uitest-inbox-planned-match`) pone el pendiente de Luz del Sur; `minimal` trae gastos de los últimos días,
//  que son los candidatos.
//

import XCTest

final class BandejaAsociarPagoHechoUITests: XCTestCase {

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

    func test_plannedDraft_linksAnExistingRecord_andLeavesTheInbox() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-inbox-planned-match"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inboxButton = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inboxButton.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inboxButton.tap()

        let luz = app.buttons["inbox_draft_row_Luz del Sur"]
        XCTAssertTrue(luz.waitForExistence(timeout: 10), "No está el pendiente del pago planificado Luz del Sur.")
        luz.tap()

        let link = app.buttons["draft_editor_link_existing"]
        XCTAssertTrue(link.waitForExistence(timeout: 5), "La hoja del pago planificado no ofrece asociar un registro.")
        attachScreenshot("planificado-con-enlace", of: app)
        link.tap()

        let candidate = app.buttons["scheduled_paid_candidate"].firstMatch
        XCTAssertTrue(candidate.waitForExistence(timeout: 5), "No salió la lista de registros de esas fechas.")
        XCTAssertFalse(app.buttons["scheduled_paid_record_now"].exists,
                       "Desde la Bandeja no se ofrece «Apuntarlo ahora»: eso es el «Guardar» del pendiente.")
        attachScreenshot("elegir-registro", of: app)
        candidate.tap()

        let yes = app.alerts.buttons["scheduled_paid_confirm_yes"].firstMatch
        XCTAssertTrue(yes.waitForExistence(timeout: 5), "No preguntó si es ese el pago.")
        yes.tap()

        XCTAssertTrue(link.waitForNonExistence(timeout: 5), "La hoja del pendiente siguió abierta tras asociar.")
        XCTAssertTrue(luz.waitForNonExistence(timeout: 5), "El pendiente de Luz del Sur siguió en la Bandeja.")
        attachScreenshot("bandeja-tras-asociar", of: app)
    }

    /// El caso de Jürgen (2-dic): Apple One (-14,58) e iCloud+ (-12,76) y dos cobros «APPLE.COM/BILL». Cada pregunta
    /// va con el cobro de importe más parecido, aunque el de -12,72 llegue más cerca de la fecha de Apple One.
    func test_applePair_asksEachSubscriptionWithTheCloserAmount() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-inbox-apple-pair"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inboxButton = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inboxButton.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inboxButton.tap()

        let cards = app.descendants(matching: .any).matching(identifier: "inbox_planned_question")
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 10), "No salió ninguna pregunta «¿Es tu pago…?».")
        attachScreenshot("bandeja-apple-one-e-icloud", of: app)

        let iCloudRow = chargeRow(below: "iCloud+", in: app)
        XCTAssertTrue(iCloudRow?.contains("12.72") == true, "iCloud+ no va con el cobro de 12,72: \(iCloudRow ?? "sin pregunta")")
        let appleOneRow = chargeRow(below: "Apple One", in: app)
        XCTAssertTrue(appleOneRow?.contains("14.80") == true,
                      "Apple One no va con el cobro de 14,80: \(appleOneRow ?? "sin pregunta")")
        attachScreenshot("bandeja-apple-one", of: app)
    }

    /// El cobro de la tarjeta «¿Es tu pago «name»?»: la fila de APPLE.COM/BILL que va justo debajo de su título. Las dos
    /// tarjetas van en días distintos y la lista no monta lo que está fuera de pantalla, así que se baja hasta verla.
    private func chargeRow(below name: String, in app: XCUIApplication) -> String? {
        let window = app.windows.firstMatch
        for _ in 0..<5 {
            let title = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", "«\(name)»")).firstMatch
            if title.exists, !title.frame.isEmpty {
                let rows = app.buttons.matching(identifier: "inbox_draft_row_APPLE.COM/BILL").allElementsBoundByIndex
                    .filter { $0.exists && $0.frame.minY > title.frame.minY }
                if let row = rows.min(by: { $0.frame.minY < $1.frame.minY }) { return row.label }
            }
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        return nil
    }

    /// Card «sugerir subcategoría y cuenta mientras editas la descripción»: el correo llega sin subcategoría; al borrar
    /// su descripción y escribir «MIFARMA» (en la lista común como farmacia), la subcategoría se sugiere sola.
    func test_typingANewDescription_suggestsTheSubcategoryLive() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-inbox-planned-match",
                                             "-uitest-comercios-comun-lista", "MIFARMA=pharmacy"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inboxButton = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inboxButton.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inboxButton.tap()

        let email = app.buttons["inbox_draft_row_LUZ DEL SUR SAA"]
        XCTAssertTrue(email.waitForExistence(timeout: 10), "No está el correo de Luz del Sur.")
        email.tap()
        let note = app.textFields["draft_editor_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 5), "No se abrió la hoja.")
        let chip = app.buttons["draft_editor_subcategory_chip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        let before = chip.label

        // El toque al borde derecho deja el cursor al final del texto; uno al centro lo deja a la mitad.
        note.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        note.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30))
        let emptied = note.value as? String ?? ""
        XCTAssertTrue(emptied.isEmpty || emptied == note.placeholderValue,
                      "La descripción no quedó vacía antes de escribir: \(emptied)")
        note.typeText("MIFARMA")
        let changed = NSPredicate(format: "label != %@", before)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation(for: changed, evaluatedWith: chip)], timeout: 5), .completed,
                       "La subcategoría no cambió al escribir una descripción que la memoria conoce: \(chip.label)")
        attachScreenshot("sugerencia-en-vivo", of: app)
    }

    func test_plainDraft_doesNotOfferTheLink() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-inbox-planned-match"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inboxButton = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inboxButton.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inboxButton.tap()

        let email = app.buttons["inbox_draft_row_LUZ DEL SUR SAA"]
        XCTAssertTrue(email.waitForExistence(timeout: 10), "No está el correo de Luz del Sur.")
        email.tap()
        XCTAssertTrue(app.textFields["draft_editor_note"].waitForExistence(timeout: 5), "No se abrió la hoja.")
        XCTAssertFalse(app.buttons["draft_editor_link_existing"].exists,
                       "Un pendiente que no es de un pago planificado no tiene planificado que asociar.")
    }
}
