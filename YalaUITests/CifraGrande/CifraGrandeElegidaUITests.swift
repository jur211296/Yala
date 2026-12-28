//
//  CifraGrandeElegidaUITests.swift
//  YalaUITests
//
//  La cifra grande se elige una vez y vale en toda la app (YAL-24): recién instalada, el Panel y Estadísticas enseñan «Tu
//  saldo hoy» con el mismo importe; cambiarla en Estadísticas la cambia en el Panel, y sigue al reabrir.
//

import XCTest

final class CifraGrandeElegidaUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_choiceIsSharedBetweenStatisticsAndPanel_andSurvivesRelaunch() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-dos-lineas")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        let panelCaption = app.staticTexts["panel_hero_caption"]
        let panelFigure = app.descendants(matching: .any)["panel_hero_figure"].firstMatch
        XCTAssertTrue(panelCaption.waitForExistence(timeout: 10), "El Panel no enseña el nombre de la cifra.")
        XCTAssertEqual(panelCaption.label, "Tu saldo hoy")
        let balance = panelFigure.label
        attach(app, "1-panel-de-fabrica")

        // Estadísticas: la misma cifra, con el mismo nombre.
        openStatistics(app)
        let statsCaption = app.staticTexts["stats_hero_caption"].firstMatch
        XCTAssertTrue(statsCaption.waitForExistence(timeout: 15), "Estadísticas no enseña el nombre de la cifra.")
        XCTAssertEqual(statsCaption.label, "Tu saldo hoy")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", balance)).firstMatch
            .waitForExistence(timeout: 5), "Estadísticas no enseña el importe del Panel (\(balance)).")
        attach(app, "2-estadisticas-de-fabrica")

        // Se cambia ahí, desde su nombre. Dentro del menú, por la etiqueta: el identificador no llega.
        app.buttons["stats_hero_figure_menu"].firstMatch.tap()
        let money = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tu dinero hoy")).firstMatch
        XCTAssertTrue(money.waitForExistence(timeout: 5), "El menú no ofrece «Tu dinero hoy».")
        attach(app, "3-menu")
        money.tap()
        XCTAssertTrue(waitForLabel(statsCaption, "Tu dinero hoy"), "Estadísticas no cambió de cifra.")
        attach(app, "4-estadisticas-elegida")

        // El Panel también, y el saldo pasa a la línea chica.
        app.tabBars.buttons["Panel"].tap()
        XCTAssertTrue(waitForLabel(panelCaption, "Tu dinero hoy"), "El Panel no siguió a la elección de Estadísticas.")
        XCTAssertNotEqual(panelFigure.label, balance, "El Panel cambió el nombre pero no el importe.")
        XCTAssertTrue(app.descendants(matching: .any)["panel_hero_balance_line"].firstMatch.waitForExistence(timeout: 5))
        attach(app, "5-panel-elegida")

        // Y sigue al reabrir.
        app.terminate()
        app.launchForUITest(reset: false, seed: "tarjeta-dos-lineas")
        XCTAssertTrue(app.waitForUITestReady())
        XCTAssertTrue(panelCaption.waitForExistence(timeout: 10))
        XCTAssertEqual(panelCaption.label, "Tu dinero hoy", "La elección no se conservó al reabrir.")
    }

    // MARK: - Ayudas

    private func openStatistics(_ app: XCUIApplication) {
        let tab = app.tabBars.buttons["Estadísticas"]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "No está la pestaña Estadísticas.")
        tab.tap()
    }

    private func waitForLabel(_ element: XCUIElement, _ label: String) -> Bool {
        let predicate = NSPredicate(format: "label == %@", label)
        return XCTWaiter().wait(for: [expectation(for: predicate, evaluatedWith: element)], timeout: 8) == .completed
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
