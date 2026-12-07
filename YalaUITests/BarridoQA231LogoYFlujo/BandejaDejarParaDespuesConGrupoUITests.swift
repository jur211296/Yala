//
//  BandejaDejarParaDespuesConGrupoUITests.swift
//  YalaUITests / BarridoQA231LogoYFlujo
//
//  Barrido de QA de 2.3.1 con el logo y Flujo de caja dentro (6-dic-2026). La card «Bandeja: “Dejar para después” con
//  un grupo elegido no guarda el grupo» se cerró en el lote nocturno D (decisión A de Jürgen del 4-dic): su «hecha
//  cuando» es que un borrador dejado para después con un grupo vuelva con ese grupo elegido. Las pruebas unitarias
//  fijan la lógica y el cableado del editor; aquí se recorre el flujo entero, también tras cerrar y reabrir la app.
//

import XCTest

final class BandejaDejarParaDespuesConGrupoUITests: XCTestCase {

    private static let seed = "grupos-invitado"
    private static let draft = "Almuerzo equipo"
    private static let group = "Viaje a Cusco"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test_dejarParaDespues_conGrupo_vuelveConElGrupo_tambienAlReabrir() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: Self.seed)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")

        // 1. Elegir el grupo en «Compartido» y dejar el borrador para después.
        openDraft(app)
        let chip = app.buttons["draft_editor_group_chip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "No está el botón «Compartido».")
        XCTAssertNotEqual(chip.value as? String, Self.group, "control: el borrador sembrado no trae grupo.")
        chip.tap()
        let groupRow = app.buttons[Self.group].firstMatch
        XCTAssertTrue(groupRow.waitForExistence(timeout: 5), "La hoja «¿Con quién lo compartes?» no ofrece el grupo.")
        groupRow.tap()
        XCTAssertTrue(waitForValue(chip, Self.group), "El botón «Compartido» no enseña el grupo elegido.")
        leaveForLater(app)

        // 2. Al reabrirlo, vuelve con el grupo.
        openDraft(app)
        XCTAssertTrue(waitForValue(app.buttons["draft_editor_group_chip"], Self.group),
                      "El borrador volvió sin el grupo elegido.")
        leaveForLater(app)

        // 3. Tras cerrar y reabrir la app sin borrar nada, sigue con el grupo.
        app.terminate()
        app.launchForUITest(reset: false, pro: true, seed: Self.seed)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente tras reabrir.")
        openDraft(app)
        XCTAssertTrue(waitForValue(app.buttons["draft_editor_group_chip"], Self.group),
                      "Tras reabrir la app, el borrador volvió sin el grupo elegido.")
    }

    // MARK: - Pasos

    private func openDraft(_ app: XCUIApplication) {
        let row = app.buttons["inbox_draft_row_\(Self.draft)"]
        if !row.exists {
            let inbox = app.buttons["panel_inbox_button"]
            XCTAssertTrue(inbox.waitForExistence(timeout: 15), "La app no llegó al Panel.")
            inbox.tap()
        }
        XCTAssertTrue(row.waitForExistence(timeout: 8), "No apareció el borrador «\(Self.draft)».")
        row.tap()
        XCTAssertTrue(app.buttons["inbox_approve_button"].waitForExistence(timeout: 8), "No abrió el editor.")
    }

    private func leaveForLater(_ app: XCUIApplication) {
        let later = app.buttons["Dejar para después"]
        XCTAssertTrue(later.waitForExistence(timeout: 5), "No está «Dejar para después».")
        later.tap()
        XCTAssertTrue(app.buttons["inbox_draft_row_\(Self.draft)"].waitForExistence(timeout: 8),
                      "«Dejar para después» no volvió a la Bandeja.")
    }

    private func waitForValue(_ element: XCUIElement, _ expected: String, timeout: TimeInterval = 5) -> Bool {
        let predicate = NSPredicate(format: "value == %@", expected)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
