//
//  PulidoTextoGrandeLimpiezaOtraMoneda23UITests.swift
//  YalaUITests
//
//  Pulido 2.3 (30-nov-2026), puntos 1, 2 y 4. Pensado para el iPhone SE (3.ª gen.) con el texto al máximo:
//  - 1: «Planificación», «Presupuestos» y «Tendencias» no se parten con guion (capturas: el guion no llega al árbol de
//    accesibilidad, la etiqueta es siempre la palabra entera);
//  - 2: en la hoja de fecha de Nuevo registro, con texto de accesibilidad, los atajos van uno debajo del otro a todo lo
//    ancho: «Hoy» y «Anteayer» se leen enteros. Esto sí se afirma: en fila, cada atajo medía un tercio de la pantalla;
//  - 4: Presupuestos en tema claro, para la captura del contraste de «Mensual».
//  Con `YALA_CAPTURE_DIR` guarda las capturas (`YALA_CAPTURE_PREFIX` = antes/despues).
//

import XCTest

final class PulidoTextoGrandeLimpiezaOtraMoneda23UITests: XCTestCase {

    private static let axXXXL = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: - Apoyo

    private var captureDir: String? { ProcessInfo.processInfo.environment["YALA_CAPTURE_DIR"] }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = captureDir else { return }
        let prefix = ProcessInfo.processInfo.environment["YALA_CAPTURE_PREFIX"] ?? "captura"
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)-\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            print("PulidoTextoGrandeLimpiezaOtraMoneda23UITests: captura no guardada: \(error)")
        }
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }

    private var window: CGRect { XCUIApplication().windows.firstMatch.frame }

    /// Arrastres cortos hasta dejar el borde de arriba de `element` a un cuarto de la pantalla.
    private func bringNearTop(_ element: XCUIElement, in app: XCUIApplication) {
        var swipes = 0
        while !(element.exists && element.frame.minY < window.height * 0.8) && swipes < 20 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        var nudges = 0
        while element.exists && abs(element.frame.minY - window.height * 0.3) > 40 && nudges < 6 {
            let delta = element.frame.minY - window.height * 0.3
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -delta)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
            pause(0.5)
            nudges += 1
        }
    }

    // MARK: - 1 · Títulos sin guion

    func test_1_panelPlanificacion_textoAlMaximo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", budgetStates: true,
                            extraArguments: ["-UIPreferredContentSizeCategoryName", Self.axXXXL])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let budgets = element(app, "panel_budgets_card")
        bringNearTop(budgets, in: app)
        XCTAssertTrue(budgets.exists, "Sin la tarjeta de Presupuestos en el Panel.")
        // La sección se titula encima de la tarjeta: se deja a la vista para la captura.
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: 160)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        pause(1)
        capture(app, "1-panel-planificacion-ax5")
        XCTAssertLessThanOrEqual(budgets.frame.maxX, window.maxX + 1, "La tarjeta de Presupuestos se sale por la derecha.")
    }

    func test_1_guiaDeTendencias_textoAlMaximo() {
        let app = XCUIApplication()
        let tabs = #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#
        app.launchForUITest(pro: true, seed: "minimal",
                            extraArguments: ["-tabBarConfiguration", tabs, "-uitest-show-guides",
                                             "-UIPreferredContentSizeCategoryName", Self.axXXXL])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "El chip Tendencias no apareció.")
        chip.tap()
        let dismiss = app.buttons["contextual_guide_dismiss"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 10), "La guía de primera visita de Tendencias no salió.")
        pause(1)
        capture(app, "1-guia-tendencias-ax5")
    }

    /// El «Tenden-cias» medido el 30-nov no venía de la guía (su título es «¿Cómo va tu dinero?») sino de los accesos al
    /// final de Estadísticas › Resumen, que partían también «Distri-bución», «Regis-tros» y «Presu-puestos».
    func test_1_resumenAccesos_textoAlMaximo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", deeplink: "statistics",
                            extraArguments: ["-UIPreferredContentSizeCategoryName", Self.axXXXL])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let budgets = app.buttons["insights_goto_budgets"]
        var swipes = 0
        while !(budgets.exists && budgets.frame.maxY < window.height * 0.85 && budgets.frame.minY > 0) && swipes < 30 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        XCTAssertTrue(budgets.exists, "Sin los accesos de Resumen.")
        pause(1)
        capture(app, "1-resumen-accesos-ax5")
        for id in ["insights_goto_distribution", "insights_goto_trends", "insights_goto_records", "insights_goto_budgets"] {
            let tile = app.buttons[id]
            XCTAssertTrue(tile.exists, "Sin \(id).")
            XCTAssertLessThanOrEqual(tile.frame.maxX, window.maxX + 1, "\(id) se sale por la derecha.")
        }
    }

    // MARK: - 2 · Hoja de fecha

    func test_2_hojaDeFecha_textoAlMaximo_atajosEnteros() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal",
                            extraArguments: ["-UIPreferredContentSizeCategoryName", Self.axXXXL])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let new = app.buttons["fab_new_transaction"]
        XCTAssertTrue(new.waitForExistence(timeout: 15), "Sin el botón de nuevo registro en el Panel.")
        app.openNewRecordFromFAB()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        let date = app.buttons["new_transaction_date_chip"]
        XCTAssertTrue(date.waitForExistence(timeout: 10), "Sin el chip de fecha.")
        // Con el teclado del monto puesto el chip puede quedar tapado: se baja antes de tocarlo.
        if app.keyboards.firstMatch.exists {
            let question = app.staticTexts["new_transaction_amount_question"]
            if question.waitForExistence(timeout: 5) {
                _ = app.waitForSettledLayout(of: question)
                question.tap()
            }
            _ = app.keyboards.firstMatch.waitForNonExistence(timeout: 5)
        }
        var drags = 0
        // El marco primero: `isHittable` lanza si el chip está entero fuera de pantalla (regla de testing).
        while !(date.frame.minY > 0 && date.frame.maxY < window.height * 0.8 && date.isHittable) && drags < 12 {
            app.swipeUp(velocity: .slow)
            drags += 1
        }
        _ = app.waitForSettledLayout(of: date)
        date.tap()

        let today = app.buttons["date_quick_today"]
        let dayBefore = app.buttons["date_quick_dayBeforeYesterday"]
        XCTAssertTrue(today.waitForExistence(timeout: 10), "No se abrió la hoja de fecha.")
        _ = app.waitForSettledLayout(of: today)
        pause(1)
        capture(app, "2-hoja-fecha-ax5")
        XCTAssertTrue(dayBefore.exists, "Sin el atajo Anteayer.")
        // En fila, cada atajo medía ~⅓ de la pantalla y «Anteayer» salía «An…». Apilados, cada uno va a lo ancho.
        for atajo in [today, dayBefore] {
            XCTAssertGreaterThan(atajo.frame.width, window.width * 0.6,
                                 "\(atajo.identifier) no va a todo lo ancho con texto de accesibilidad.")
            XCTAssertGreaterThanOrEqual(atajo.frame.minX, window.minX - 1)
            XCTAssertLessThanOrEqual(atajo.frame.maxX, window.maxX + 1)
        }
        XCTAssertLessThan(today.frame.maxY, dayBefore.frame.minY + 1, "Los atajos no van uno debajo del otro.")
    }

    // MARK: - 4 · «Mensual» en tema claro

    func test_4_presupuestos_temaClaro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", budgetStates: true, extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.selectTab(.planning)
        let picker = app.buttons["budgets_period_type_picker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 15), "Sin el selector de período de Presupuestos.")
        pause(1.5)
        capture(app, "4-presupuestos-claro")

        // El menú del tipo (Semanal / Mensual / Anual / Único) con «Mensual» elegido.
        picker.tap()
        pause(1.5)
        capture(app, "4-menu-tipo-claro")
        // Dentro de un `Menu` el id no llega: se elige por la etiqueta (regla de testing).
        let monthly = app.buttons["Mensual"].firstMatch
        if monthly.exists { monthly.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap() }
        pause(1)

        // El asistente de «Nuevo presupuesto» y, desde él, el formulario con su selector de tipo.
        // El «+» flotante de Presupuestos se retiró con el «+» único (L01): el botón vigente es el de la página.
        let create = app.buttons["budgets_create_button"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), "Sin «Nuevo presupuesto».")
        create.tap()
        let useForm = app.buttons["asistente_use_form"]
        XCTAssertTrue(useForm.waitForExistence(timeout: 10), "No se abrió el asistente de presupuesto.")
        pause(1)
        capture(app, "4-asistente-claro")
        // Segundo paso: el período, con «Mensual» elegido de fábrica.
        let next = app.buttons["asistente_next"]
        if next.waitForExistence(timeout: 5) {
            next.tap()
            let periodMonthly = app.buttons["asistente_presupuesto_periodo_monthly"]
            if periodMonthly.waitForExistence(timeout: 5) {
                pause(1)
                capture(app, "4-asistente-periodo-claro")
            }
        }
        useForm.tap()
        let segmented = element(app, "budget_editor_period_picker")
        if segmented.waitForExistence(timeout: 10) {
            bringNearTop(segmented, in: app)
            pause(1)
            capture(app, "4-editor-tipo-claro")
        }
    }
}
