//
//  Paso5ConGruposUITests.swift
//  YalaUITests / OnboardingViejoRetirado
//
//  Card «Retirar el onboarding de pasos viejo y no dar por hecho el paso 5 del mazo para quien ya usa Grupos»
//  (1-dic-2026). Quien ya está en un grupo no tiene nada que aprender en el paso 5 («Divide gastos con tu grupo»):
//  el mazo lo da por hecho y pasa al 6.
//
//  Este caso es el camino en frío (los grupos ya están al abrir la app), y ya pasaba antes del arreglo: es el control
//  de que el arreglo no lo rompe. Los dos caminos que fallaban —tocar el paso con la marca de la intro sin poner y
//  volver al Panel tras unirse a un grupo— necesitan un grupo que llegue con la app abierta, y el simulador no puede
//  crear ni unirse a uno (sin canal real): los fijan `YalaTests/OnboardingViejoRetirado/` y el guion del ticket.
//

import XCTest

final class Paso5ConGruposUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Con grupos sembrados y el mazo en el paso 5, el paso sale hecho y el mazo ya está en el 6.
    func test_conGrupos_elPaso5SaleHecho() {
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true, seed: "grupos",
            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-setup-deck-at", "5"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        let deck = app.buttons["setup_deck_current"]
        XCTAssertTrue(deck.waitForExistence(timeout: 20), "No salió el mazo de Primeros pasos.")
        attach(app, "paso5-con-grupos-mazo")
        let step = element(app, "setup_deck_step_groups")
        XCTAssertTrue(step.waitForExistence(timeout: 10), "No está el paso de Grupos en la fila.")
        let done = NSPredicate(format: "value ==[c] %@", "hecho")
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: done, object: step)], timeout: 10),
                       .completed, "Con grupos, el paso 5 dice «\(step.value ?? "")», no «hecho».")
        XCTAssertTrue(deck.label.contains("6 de 7"), "El mazo no pasó al paso 6: «\(deck.label)».")
    }
}
