//
//  CicloDeCobroUITests.swift
//  YalaUITests
//
//  «Mi mes» (YAL-788): la primera vez se elige el día en que te pagan, la opción lleva siempre qué es o sus fechas, vale
//  en el Panel y en Estadísticas, las flechas van de ciclo en ciclo y el menú cabe entero en un iPhone SE.
//

import XCTest

final class CicloDeCobroUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_payCycle_isChosenOnceAndWorksInPanelAndStatistics() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-dos-lineas")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        // Antes de elegir el día, la opción dice qué es; tocarla pregunta.
        let menu = app.buttons["period_menu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "El Panel no enseña el menú de período.")
        menu.tap()
        let unset = item(app, "Mi mes")
        XCTAssertTrue(unset.waitForExistence(timeout: 5), "El menú no ofrece «Mi mes».")
        XCTAssertTrue(unset.label.contains("Empieza el día que te pagan"), "«Mi mes» no dice qué es: \(unset.label)")
        XCTAssertFalse(item(app, "Día en que te pagan").exists)
        attach(app, "1-menu-sin-dia")
        unset.tap()

        let save = app.buttons["pay_cycle_day_save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5), "No salió «¿Qué día te pagan?».")
        XCTAssertFalse(save.isEnabled, "Se puede guardar sin elegir un día.")
        XCTAssertTrue(app.staticTexts["pay_cycle_day_cards"].exists, "La hoja no aclara lo de las tarjetas.")
        app.buttons["pay_cycle_day_25"].tap()
        XCTAssertTrue(app.staticTexts["pay_cycle_day_preview"].waitForExistence(timeout: 3))
        attach(app, "2-hoja-del-dia")
        save.tap()

        // El Panel: el nombre y sus fechas.
        XCTAssertTrue(wait(menu, "label BEGINSWITH 'Mi mes, 25'"), "El Panel no enseña «Mi mes» con sus fechas: \(menu.label)")
        attach(app, "3-panel")

        // El menú ya configurado: sus fechas, el día en su fila y todo a la vista, sin deslizar.
        menu.tap()
        let group = item(app, "Mi mes, 25")
        XCTAssertTrue(group.waitForExistence(timeout: 5), "«Mi mes» no lleva sus fechas.")
        XCTAssertTrue(item(app, "Día en que te pagan: 25").exists)
        attach(app, "4-menu-con-dia")
        let last = item(app, "Personalizado")
        // Contra la lista del menú y no contra la pantalla: iOS le pone un tope de alto y recorta lo que sobra.
        let list = app.collectionViews.containing(.button, identifier: last.label).firstMatch
        XCTAssertTrue(last.isHittable && list.frame.contains(last.frame), "«Personalizado» quedó fuera: \(last.frame) en \(list.frame)")
        XCTAssertTrue(item(app, "Esta semana").isHittable)
        // Desplegado, los dos ciclos con sus fechas.
        group.tap()
        XCTAssertTrue(item(app, "Mi mes pasado, 25").waitForExistence(timeout: 5), "«Mi mes pasado» no lleva sus fechas.")
        attach(app, "5-menu-desplegado")
        XCTAssertTrue(item(app, "Mi mes, Desde el día que te pagan").exists, "Desplegado, «Mi mes» no dice qué es.")
        item(app, "Mi mes pasado, 25").tap()
        XCTAssertTrue(wait(menu, "label BEGINSWITH 'Mi mes pasado, 25'"), menu.label)

        // Estadísticas: el mismo período, y las flechas van de ciclo en ciclo.
        app.tabBars.buttons["Estadísticas"].tap()
        let range = app.descendants(matching: .any)["stats_period_range"].firstMatch
        XCTAssertTrue(range.waitForExistence(timeout: 15))
        XCTAssertTrue(range.label.contains("25"), range.label)
        app.buttons["stats_period_next"].firstMatch.tap()
        XCTAssertTrue(wait(menu, "label == 'Mi mes'"), menu.label)
        XCTAssertFalse(app.buttons["stats_period_next"].firstMatch.isEnabled)
        attach(app, "6-estadisticas")
        app.buttons["stats_period_previous"].firstMatch.tap()
        XCTAssertTrue(wait(menu, "label BEGINSWITH 'Mi mes pasado'"), menu.label)
        app.buttons["stats_period_previous"].firstMatch.tap()
        XCTAssertTrue(wait(menu, "label BEGINSWITH '25'"), "Dos ciclos atrás no enseña su rango: \(menu.label)")
        XCTAssertTrue(range.label.contains("24"), range.label)
        // Ese ciclo más antiguo sigue siendo «Mi mes» en el menú, no un rango personalizado con su «Editar».
        menu.tap()
        XCTAssertTrue(item(app, "Personalizado").waitForExistence(timeout: 5))
        XCTAssertFalse(item(app, "Editar").exists)
        item(app, "Mes pasado").tap()
        XCTAssertTrue(wait(menu, "label == 'Mes pasado'"), menu.label)
        app.buttons["stats_period_previous"].firstMatch.tap()
        XCTAssertFalse(menu.label.hasPrefix("25"), "Desde «Mes pasado» las flechas van por meses de calendario.")
        menu.tap()
        item(app, "Mi mes, 25").tap()
        item(app, "Mi mes pasado").tap()
        XCTAssertTrue(wait(menu, "label BEGINSWITH 'Mi mes pasado'"), menu.label)

        // Cambiar el día con el ciclo puesto cambia las fechas.
        // Con un mes de calendario guardado como rango hay una fila más, y la del día va dentro de «Mi mes».
        menu.tap()
        XCTAssertTrue(item(app, "Editar").waitForExistence(timeout: 5))
        XCTAssertTrue(item(app, "Editar").isHittable)
        item(app, "Mi mes pasado, 25").tap()
        XCTAssertTrue(item(app, "Día en que te pagan: 25").waitForExistence(timeout: 5))
        item(app, "Día en que te pagan: 25").tap()
        XCTAssertTrue(app.buttons["pay_cycle_day_10"].waitForExistence(timeout: 5))
        app.buttons["pay_cycle_day_10"].tap()
        save.tap()
        XCTAssertTrue(wait(range, "label CONTAINS '10'"), "Las fechas no siguieron al día nuevo: \(range.label)")
        attach(app, "7-dia-cambiado")
    }

    // MARK: - Ayudas

    /// Dentro de un menú el identificador no llega: se busca por el principio de la etiqueta (título, subtítulo).
    private func item(_ app: XCUIApplication, _ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func wait(_ element: XCUIElement, _ format: String) -> Bool {
        let expectation = expectation(for: NSPredicate(format: format), evaluatedWith: element)
        return XCTWaiter().wait(for: [expectation], timeout: 8) == .completed
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
