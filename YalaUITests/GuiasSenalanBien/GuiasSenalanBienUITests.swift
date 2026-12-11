//
//  GuiasSenalanBienUITests.swift
//  YalaUITests
//
//  Lote 2 de la observación en vivo del iPhone 14 (25-nov-2026): las guías señalan donde deben.
//  · Paso 6 con Más desplazado: la guía lleva Estadísticas a la vista antes de enmarcar y, al terminar, vuelve al Panel.
//  · Aviso «Tus presupuestos viven en Más» con la barra encogida: la despliega y tocar «Más» sigue la guía.
//  La lógica y el cableado los fijan los tests de `YalaTests/GuiasSenalanBien/`. Las historias que responden en toda la
//  zona no tienen caso aquí: medido el 2026-11-25, el toque sintético de XCUITest justo encima del botón no llega a la
//  zona (con `axe` sí, a 450, 600 y 738 pt); lo fija el cableado de `GuiasHistoriasZonaTests` y el guion de iPhone.
//

import XCTest

final class GuiasSenalanBienUITests: XCTestCase {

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

    /// Paso 6 con Más desplazado hasta abajo: la guía sube Estadísticas a la vista y «Entendido» vuelve al Panel.
    func test_paso6_conMasDesplazado_enfocaEstadisticas_yVuelveAlPanel() {
        let app = XCUIApplication()
        app.launchForUITest(
            seed: "cuenta-con-movimientos",
            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-setup-deck-at", "6"])
        XCTAssertTrue(app.waitForUITestReady())

        // Más, desplazado hasta abajo: Estadísticas queda fuera de la vista.
        app.selectTab(.more)
        let insights = app.buttons["more_card_insights"].firstMatch
        XCTAssertTrue(insights.waitForExistence(timeout: 10))
        for _ in 0..<4 { app.swipeUp() }
        let window = app.frame
        let navBottom = app.navigationBars.firstMatch.frame.maxY
        // Vista Más 2.4 (opción B): Más mide poco más de una pantalla y en un iPhone grande Estadísticas puede seguir a
        // la vista tras desplazar. Ya no es una condición del escenario: se anota y la prueba sigue con lo que fija (la
        // guía enmarca Estadísticas entera a la vista y «Entendido» vuelve al Panel). El desplazamiento hasta la sección
        // lo fija `GuiasPaso6Tests.moreRevealsTheTarget`.
        let statsAlreadyVisible = insights.exists && insights.frame.minY >= navBottom && insights.frame.maxY <= window.maxY
        attach(app, statsAlreadyVisible ? "mas-desplazado-estadisticas-a-la-vista" : "mas-desplazado")

        // De vuelta al Panel, el paso 6.
        app.selectTabExpandingCompactBar(.panel)
        tapWhenSettled(app, "setup_deck_current")
        let card = element(app, "place_guide_card")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        // Lo enmarcado a la vista: las tres de Estadísticas entre la barra de arriba y el borde de abajo.
        let deadline = Date().addingTimeInterval(5)
        func statsVisible() -> Bool {
            ["more_card_insights", "more_card_trends", "more_card_categories"].allSatisfy { id in
                let card = app.buttons[id].firstMatch
                return card.exists && card.frame.minY >= navBottom - 1 && card.frame.maxY <= window.maxY
            }
        }
        while !statsVisible() && Date() < deadline { _ = card.waitForExistence(timeout: 0.3) }
        XCTAssertTrue(statsVisible(), "La guía lleva Estadísticas a la vista antes de enmarcarla.")
        sleep(1)
        attach(app, "paso6-foco")

        // «Entendido»: el paso queda hecho y vuelve al Panel, con el mazo en el paso 7.
        tapWhenSettled(app, "place_guide_advance")
        let panelTab = app.tabEntry(.panel)
        let onPanel = NSPredicate(format: "isSelected == true")
        expectation(for: onPanel, evaluatedWith: panelTab)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(element(app, "setup_deck_current").waitForExistence(timeout: 5))
        sleep(1)
        attach(app, "paso6-vuelve-al-panel")
    }

    /// Paso 3 terminado con la barra de pestañas ENCOGIDA: el aviso «Tus presupuestos viven en Más» la despliega, y
    /// tocar «Más» sigue la guía hasta Presupuestos.
    ///
    /// Con texto XXXL (el mayor que no es de accesibilidad): el Panel progresivo del paso 3 casi cabe en la pantalla a
    /// tamaño normal y ningún arrastre encogía la barra (medido el 7-dic-2026 en la Max: ni seis arrastres de hasta el 70 %
    /// del alto). Con el texto grande el contenido pasa del alto de la pantalla y el arrastre tiene recorrido. Lo que se
    /// prueba —que el aviso despliega la barra y que tocar «Más» sigue la guía— no depende del tamaño del texto.
    func test_avisoVivenEnMas_despliegaLaBarra_yTocarMasSigue() {
        let app = XCUIApplication()
        app.launchForUITest(
            seed: "cuenta-con-movimientos",
            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-setup-deck-at", "3",
                             "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        XCTAssertTrue(app.waitForUITestReady())
        let deck = element(app, "setup_deck_current")
        XCTAssertTrue(deck.waitForExistence(timeout: 10))

        // Se arrastra hasta que «Más» desaparezca, con techo de intentos. El Panel progresivo del paso 3 casi cabe en la
        // pantalla y tres arrastres cortos no lo movían lo bastante para encoger la barra (lote 2.3.1 «cierre de sesión y
        // pruebas», card «La prueba de la guía no encoge la barra»): cada intento arrastra más que el anterior.
        let more = app.tabEntry(.more)
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        let drags: [(from: CGFloat, to: CGFloat)] = [(0.7, 0.55), (0.75, 0.45), (0.8, 0.35), (0.85, 0.25), (0.85, 0.2), (0.85, 0.15)]
        for drag in drags where more.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: drag.from))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: drag.to)))
            _ = more.waitForNonExistence(timeout: 1)
        }
        XCTAssertFalse(more.exists, "El escenario necesita la barra encogida, sin «Más» a la vista.")
        if !deck.isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.33)))
        }

        // Paso 3, de punta a punta.
        tapWhenSettled(app, "setup_deck_current")
        tapWhenSettled(app, "first_budget_start")
        tapWhenSettled(app, "first_budget_scope_all")
        tapWhenSettled(app, "first_budget_period_monthly")
        tapWhenSettled(app, "first_budget_limit")
        element(app, "first_budget_limit").typeText("600")
        tapWhenSettled(app, "first_budget_limit_send")
        tapWhenSettled(app, "first_budget_name_yes")
        tapWhenSettled(app, "first_budget_alert_none")
        tapWhenSettled(app, "first_budget_panel_yes")
        tapWhenSettled(app, "first_budget_done")

        // El aviso: la barra desplegada, con «Más» a la vista.
        XCTAssertTrue(element(app, "place_guide_card").waitForExistence(timeout: 10))
        XCTAssertTrue(more.waitForExistence(timeout: 3), "Con el aviso a la vista, la barra va desplegada.")
        sleep(1)
        attach(app, "aviso-viven-en-mas")

        // Tocar «Más» sigue la guía: ya dentro, Presupuestos enmarcado y «Entendido».
        more.tap()
        XCTAssertTrue(element(app, "place_guide_advance").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["more_card_budgets"].firstMatch.waitForExistence(timeout: 3))
        sleep(1)
        attach(app, "aviso-dentro-de-mas")
        tapWhenSettled(app, "place_guide_advance")
    }
}
