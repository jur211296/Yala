//
//  BandejaSugerenciasChipsUITests.swift
//  YalaUITests
//
//  Bandeja · chips de descripciones anteriores al editar un pendiente, como en Nuevo registro (pedido de Jürgen,
//  3-dic-2026). La semilla `realista` trae «Bus» en tus gastos y el pendiente «Almuerzo equipo» en la Bandeja: al borrar
//  su descripción y escribir «bu», sale la fila de chips; tocar uno pone su texto exacto y la fila se va.
//
//  `test_capturas` no afirma los chips: es la misma prueba en la base (antes) y en el árbol (después), con el texto de
//  siempre y con texto de accesibilidad grande.
//

import XCTest

final class BandejaSugerenciasChipsUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func keep(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Abre el pendiente «Almuerzo equipo», vacía su descripción y escribe `text`.
    @discardableResult
    private func openDraftAndType(_ text: String, in app: XCUIApplication) -> XCUIElement {
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inbox = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inbox.waitForExistence(timeout: 15), "No apareció el botón de la Bandeja en el Panel.")
        inbox.tap()
        let row = app.buttons["inbox_draft_row_Almuerzo equipo"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No está el pendiente «Almuerzo equipo».")
        row.tap()
        let note = app.textFields["draft_editor_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 8), "No se abrió la hoja del pendiente.")
        // El toque al borde derecho deja el cursor al final del texto.
        note.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        note.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30))
        note.typeText(text)
        return note
    }

    func test_typingSuggestsPreviousDescriptions_andTappingFillsTheExactText() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "realista")
        let note = openDraftAndType("bu", in: app)
        let subcategory = app.buttons["draft_editor_subcategory_chip"]
        XCTAssertTrue(subcategory.waitForExistence(timeout: 5))
        let subcategoryBefore = subcategory.label

        let row = app.descendants(matching: .any)["draft_editor_description_suggestions"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No salió la fila de sugerencias al escribir «bu».")
        XCTAssertEqual(row.label, "Descripciones que ya usaste", "La fila no lleva la etiqueta de Nuevo registro.")
        let chip = app.buttons.matching(identifier: "draft_editor_description_suggestion").firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "No hay ningún chip en la fila.")
        let text = chip.label
        XCTAssertTrue(text.lowercased().hasPrefix("bu") || text.lowercased().contains(" bu"),
                      "El primer chip no empieza por lo escrito: \(text)")
        keep(app, "despues-chips")
        // La hoja recentra el campo cuando entra la fila, sube el teclado o llega la sugerencia en vivo (350 ms).
        XCTAssertTrue(app.waitForSettledLayout(of: chip), "La fila de chips no se asentó.")
        chip.tap()

        XCTAssertEqual(note.value as? String, text, "Tocar el chip no puso su texto exacto.")
        // Y la subcategoría de tus registros con ese texto, en el acto (la del pendiente era otra).
        let changed = NSPredicate(format: "label != %@", subcategoryBefore)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation(for: changed, evaluatedWith: subcategory)], timeout: 3),
                       .completed, "Tocar el chip no sugirió la subcategoría de tus registros: \(subcategory.label)")
        XCTAssertTrue(app.buttons.matching(identifier: "draft_editor_description_suggestion").firstMatch
                        .waitForNonExistence(timeout: 5),
                      "Tras elegir un chip siguen saliendo otros.")
        keep(app, "despues-chip-elegido")
    }

    func test_capturas() {
        for (size, suffix) in [(nil, ""), ("UICTContentSizeCategoryAccessibilityL", "-texto-grande")] as [(String?, String)] {
            let app = XCUIApplication()
            var extra: [String] = []
            if let size { extra += ["-UIPreferredContentSizeCategoryName", size] }
            app.launchForUITest(seed: "realista", extraArguments: extra)
            openDraftAndType("bu", in: app)
            // Lo que haya debajo del campo tras escribir: los chips (después) o nada (antes).
            _ = app.buttons.matching(identifier: "draft_editor_description_suggestion").firstMatch
                .waitForExistence(timeout: 4)
            keep(app, "captura\(suffix)")
            app.terminate()
        }
    }
}
