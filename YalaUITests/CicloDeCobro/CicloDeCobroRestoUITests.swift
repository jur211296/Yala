//
//  CicloDeCobroRestoUITests.swift
//  YalaUITests
//
//  «Mi mes» en Presupuestos, en los avisos de Estadísticas y en Informes (YAL-27): el menú lo ofrece igual que el del
//  Panel, la cabecera dice las fechas, y un aviso habla del mismo ciclo y abre Presupuestos en él.
//

import XCTest

final class CicloDeCobroRestoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_payCycle_inBudgets_isChosenOnceAndFollowsTheArrows() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets", budgetStates: true)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let menu = app.buttons["budgets_period_type_picker"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15), "No está el menú de Presupuestos.")
        let header = app.staticTexts["period_navigation_label"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        XCTAssertEqual(header.label, "Este mes", "Sin elegirlo, Presupuestos sigue por mes de calendario.")

        // Sin día elegido dice qué es, y tocarla pregunta.
        menu.tap()
        let unset = item(app, "Mi mes")
        XCTAssertTrue(unset.waitForExistence(timeout: 5), "El menú no ofrece «Mi mes».")
        XCTAssertTrue(unset.label.contains("Empieza el día que te pagan"), unset.label)
        attach(app, "1-menu-sin-dia")
        unset.tap()
        let save = app.buttons["pay_cycle_day_save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5), "No salió «¿Qué día te pagan?».")
        app.buttons["pay_cycle_day_25"].tap()
        save.tap()

        XCTAssertTrue(wait(menu, "value == 'Mi mes'"), "La píldora no dice «Mi mes»: \(String(describing: menu.value))")
        XCTAssertTrue(wait(header, "label BEGINSWITH '25' AND label CONTAINS '24'"), "La cabecera no dice las fechas: \(header.label)")
        let current = header.label
        attach(app, "2-mi-mes")

        // De ciclo en ciclo, y la rueda ofrece los ciclos.
        app.buttons["period_navigation_previous"].tap()
        XCTAssertTrue(wait(header, "label BEGINSWITH '25' AND label != '\(current)'"), header.label)
        attach(app, "3-ciclo-anterior")
        header.tap()
        let wheel = app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout: 5), "No salió la rueda.")
        XCTAssertTrue("\(wheel.value ?? "")".contains("24"), "La rueda no enseña los ciclos: \(String(describing: wheel.value))")
        attach(app, "4-rueda")
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(wheel.waitForNonExistence(timeout: 5))

        // El detalle dice el mismo ciclo que la lista.
        let row = app.buttons["budget_row_QA 118"].firstMatch
        for _ in 0..<5 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["budget_detail"].waitForExistence(timeout: 10))
        attach(app, "5-detalle")
        app.navigationBars.buttons.firstMatch.tap()

        // «Mensual» vuelve al calendario, y el ciclo se ofrece ya con sus fechas y su día.
        for _ in 0..<5 where !menu.isHittable { app.swipeDown() }
        menu.tap()
        XCTAssertTrue(item(app, "Mi mes, 25").waitForExistence(timeout: 5), "«Mi mes» no lleva sus fechas.")
        XCTAssertTrue(item(app, "Día en que te pagan: 25").exists)
        attach(app, "6-menu-con-dia")
        item(app, "Mensual").tap()
        XCTAssertTrue(wait(header, "label == 'Este mes'"), header.label)
    }

    /// El cobro es mañana: el ciclo empezó el mes pasado y cierra hoy, así que su fecha no es la de fin de mes y los
    /// presupuestos sembrados el día 1 entran en él.
    func test_statisticsNotice_andReport_useTheSameCycle() throws {
        let today = Calendar.current.component(.day, from: .now)
        let lastDay = try XCTUnwrap(Calendar.current.range(of: .day, in: .month, for: .now)?.count)
        try XCTSkipIf(today == lastDay, "El último día del mes el ciclo de mañana es el mes de calendario.")
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true, seed: "realista", budgetStates: true, extraArguments: ["-cicloDeCobro.dia", "\(today + 1)"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        app.tabBars.buttons["Estadísticas"].tap()
        let menu = app.buttons["period_menu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        choosePayCycle(app, menu)
        let notice = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'insights_decide_budget_over' AND label CONTAINS 'cierra el'")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 15), "No está el aviso del presupuesto pasado.")
        XCTAssertTrue(notice.label.contains("cierra el \(today) "), "El aviso no cierra con el ciclo: \(notice.label)")
        let open = app.buttons["insights_decide_budget_over_open"].firstMatch
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        for _ in 0..<5 where !open.isHittable { app.swipeUp() }
        attach(app, "7-aviso-estadisticas")

        // El aviso abre Presupuestos en su ciclo, aunque allí nadie lo haya elegido.
        open.tap()
        let picker = app.buttons["budgets_period_type_picker"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 15), "El aviso no lleva a Presupuestos.")
        XCTAssertTrue(wait(picker, "value == 'Mi mes'"), "Presupuestos no habla del ciclo del aviso.")
        XCTAssertTrue(app.staticTexts["period_navigation_label"].firstMatch.label.hasPrefix("\(today + 1) "))

        // Informes: el mismo período, con su nombre y sus fechas.
        app.openReport("comparativa")
        XCTAssertTrue(app.descendants(matching: .any)["report_comparison_heading"].waitForExistence(timeout: 15))
        let report = item(app, "Mi mes, \(today + 1) ")
        XCTAssertTrue(report.waitForExistence(timeout: 5), "La píldora de Informes no dice el ciclo.")
        attach(app, "8-informes")
        report.tap()
        XCTAssertTrue(item(app, "Mes pasado").waitForExistence(timeout: 5))
        XCTAssertTrue(item(app, "Día en que te pagan: \(today + 1)").exists, "Informes no ofrece «Mi mes» y su día.")
        attach(app, "9-informes-menu")
    }

    // MARK: - Ayudas

    private func choosePayCycle(_ app: XCUIApplication, _ menu: XCUIElement) {
        menu.tap()
        item(app, "Mi mes, ").tap()
        let current = item(app, "Mi mes, Desde el día que te pagan")
        XCTAssertTrue(current.waitForExistence(timeout: 5), "«Mi mes» no se despliega.")
        current.tap()
    }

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
