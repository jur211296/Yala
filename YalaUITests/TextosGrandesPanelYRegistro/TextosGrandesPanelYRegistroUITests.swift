//
//  TextosGrandesPanelYRegistroUITests.swift
//  YalaUITests
//
//  Texto grande en el Panel y Nuevo registro (29-nov-2026): el par Presupuestos / Pagos planificados, la fila del monto
//  con CHF, los chips de abajo en el iPhone SE a AX5, «Entradas y salidas», el grupo del Flujo, el selector de Tendencias
//  y la rejilla del filtro de categorías. Cada caso deja su captura en `YALA_CAPTURE_DIR` (si está puesto) antes de
//  afirmar nada, para el antes y el después; los que solo capturan se saltan sin esa carpeta.
//
//  Scheme Yala Dev. Corre sola: `-only-testing:YalaUITests/TextosGrandesPanelYRegistroUITests`. Los casos del SE se miden
//  de verdad en el iPhone SE (3.ª gen), pero sus aserciones valen en cualquier iPhone.
//

import XCTest

final class TextosGrandesPanelYRegistroUITests: XCTestCase {

    private static let axXL = "UICTContentSizeCategoryAccessibilityXL"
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
            print("TextosGrandesPanelYRegistroUITests: captura no guardada: \(error)")
        }
    }

    private func sizeArgs(_ size: String?) -> [String] {
        guard let size else { return [] }
        return ["-UIPreferredContentSizeCategoryName", size]
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }

    private var window: CGRect { XCUIApplication().windows.firstMatch.frame }

    /// Arrastres cortos y lentos hasta que `element` quede entero en la franja central de la pantalla.
    private func scrollIntoView(_ element: XCUIElement, in app: XCUIApplication, maxDrags: Int = 16) {
        var drags = 0
        while !(element.exists && element.frame.minY > window.height * 0.15 && element.frame.maxY < window.height * 0.8)
                && drags < maxDrags {
            let goingDown = !element.exists || element.frame.minY > window.height * 0.5
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goingDown ? 0.7 : 0.4))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goingDown ? 0.4 : 0.7))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
            pause(0.4)
            drags += 1
        }
    }

    // MARK: - 1 · El par Presupuestos / Pagos planificados

    private func pair(size: String?, name: String) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", budgetStates: true, extraArguments: sizeArgs(size))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let budgets = element(app, "panel_budgets_card")
        let scheduled = element(app, "panel_scheduled_card")
        var swipes = 0
        while !(budgets.exists && budgets.frame.minY < window.height * 0.8) && swipes < 16 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        XCTAssertTrue(budgets.exists, "Sin la tarjeta de Presupuestos en el Panel.")
        // Arrastres cortos hasta dejar la tarjeta con su borde de arriba a un cuarto de la pantalla, para verla entera.
        var nudges = 0
        while abs(budgets.frame.minY - window.height * 0.25) > 40 && nudges < 6 {
            let delta = budgets.frame.minY - window.height * 0.25
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -delta)),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
            pause(0.5)
            nudges += 1
        }
        _ = app.waitForSettledLayout(of: budgets)
        capture(app, name)

        XCTAssertTrue(scheduled.exists, "Sin la tarjeta pequeña de Pagos planificados junto a Presupuestos.")
        XCTAssertEqual(budgets.frame.minY, scheduled.frame.minY, accuracy: 1, "El par no empieza a la misma altura.")
        XCTAssertEqual(budgets.frame.height, scheduled.frame.height, accuracy: 1,
                       "Presupuestos y Pagos planificados no miden lo mismo: el par queda desparejo.")
    }

    func test_1_par_textoNormal() {
        pair(size: nil, name: "1-par-panel-normal")
    }

    func test_1_par_textoGrande() {
        pair(size: Self.axXL, name: "1-par-panel-ax")
    }

    func test_1_par_textoAlMaximo() {
        pair(size: Self.axXXXL, name: "1-par-panel-ax5")
    }

    // MARK: - 2 · La fila del monto con CHF

    private func openNewRecord(_ app: XCUIApplication) -> XCUIElement {
        let new = app.buttons["fab_new_transaction"]
        XCTAssertTrue(new.waitForExistence(timeout: 15), "Sin el botón de nuevo registro en el Panel.")
        app.openNewRecordFromFAB()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        return amount
    }

    private func closeKeyboard(_ app: XCUIApplication) {
        let question = app.staticTexts["new_transaction_amount_question"]
        guard question.waitForExistence(timeout: 5) else { return }
        _ = app.waitForSettledLayout(of: question)
        question.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
    }

    /// Escribe `text` de una vez y comprueba que el monto lo tiene; si falta algo, lo borra y lo repite tecla a tecla.
    /// En una ráfaga, con la app lenta, el campo reescribe el texto para poner la coma de miles y se pierden las teclas que
    /// llegan mientras («1,249», «12,495»): es un bug de la app con su card (YAL-483), y este caso mide si la fila cabe, no
    /// la ráfaga. De una en una solo como segunda vía: cuando XCTest deja de recibir el fin de las animaciones cada llamada
    /// espera 60 s (ticket `2026-12-02-xcuitest-esperas-de-60s-tras-escribir-el-monto`).
    private func writeAmount(_ field: XCUIElement, _ text: String) {
        func digits() -> String { ((field.value as? String) ?? "").filter { $0.isNumber || $0 == "." } }
        func lands(_ wanted: String, timeout: TimeInterval) -> Bool {
            let landed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in digits() == wanted }, object: nil)
            return XCTWaiter().wait(for: [landed], timeout: timeout) == .completed
        }
        field.typeText(text)
        if lands(text, timeout: 3) { return }
        for _ in 0..<(text.count + 3) where !digits().isEmpty && field.value as? String != field.placeholderValue {
            field.typeText(XCUIKeyboardKey.delete.rawValue)
        }
        var expected = ""
        for key in text {
            expected.append(key)
            field.typeText(String(key))
            XCTAssertTrue(lands(expected, timeout: 10), "La tecla «\(key)» no llegó al monto: «\(digits())».")
        }
    }

    private func amountRow(size: String?, name: String) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal",
                            extraArguments: sizeArgs(size) + ["-uitest-seed-foreign-account", "CHF"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let amount = openNewRecord(app)
        let capsule = app.buttons["new_transaction_currency_capsule"]
        XCTAssertTrue(capsule.waitForExistence(timeout: 5), "Sin la cápsula de moneda.")
        capsule.tap()
        let option = app.buttons["new_transaction_currency_option_CHF"].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "La cápsula no ofreció CHF.")
        option.tap()
        amount.tap()
        writeAmount(amount, "1249.5")
        closeKeyboard(app)
        _ = app.waitForSettledLayout(of: amount)
        capture(app, name)

        let w = window
        XCTAssertGreaterThanOrEqual(capsule.frame.minX, w.minX, "La cápsula «Fr. ▾» se sale por la izquierda.")
        XCTAssertLessThanOrEqual(capsule.frame.maxX, w.maxX, "La cápsula «Fr. ▾» se sale por la derecha.")
        XCTAssertGreaterThanOrEqual(amount.frame.minX, w.minX, "El monto se sale por la izquierda.")
        XCTAssertLessThanOrEqual(amount.frame.maxX, w.maxX, "El monto se sale por la derecha.")
        XCTAssertEqual(amount.value as? String, "1,249.50", "El monto no es el escrito.")
    }

    func test_2_montoCHF_textoNormal() {
        amountRow(size: nil, name: "2-monto-chf-normal")
    }

    func test_2_montoCHF_textoGrande() {
        amountRow(size: Self.axXL, name: "2-monto-chf-ax")
    }

    func test_2_montoCHF_textoAlMaximo() {
        amountRow(size: Self.axXXXL, name: "2-monto-chf-ax5")
    }

    // MARK: - 3 · Los chips de abajo con el texto al máximo (iPhone SE)

    func test_3_chips_textoAlMaximo_seVenYSeTocan() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "una-cuenta", extraArguments: sizeArgs(Self.axXXXL))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        _ = openNewRecord(app)
        // El teclado puede llegar un instante después de abrir: se espera antes de decidir si hay que cerrarlo.
        if app.keyboards.firstMatch.waitForExistence(timeout: 2) { closeKeyboard(app) }
        let date = app.buttons["new_transaction_date_chip"]
        let missing = element(app, "new_transaction_missing_line")
        XCTAssertTrue(date.waitForExistence(timeout: 5), "Sin el chip de fecha.")
        let save = app.buttons["new_transaction_save"]
        XCTAssertTrue(missing.waitForExistence(timeout: 5), "Sin la línea de lo que falta.")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Sin «Guardar».")
        // Lo que tapa por abajo empieza en la línea de lo que falta si va en la barra, o en «Guardar» si la línea bajó al
        // final del formulario (SE a AX5, desde el lote de asistentes de 2.4): el mínimo de los dos vale en los dos casos,
        // porque en el formulario la línea va siempre debajo de los chips.
        func coverTop() -> CGFloat { min(missing.frame.minY, save.frame.minY) }
        pause(1)
        capture(app, "3-chips-se-ax5-arriba")

        // Un dedo de verdad: arrastres largos desde la mitad del formulario. Uno corto (35 % de la pantalla, con pausa al
        // final) no llegaba y el ticket lo leyó como «no se puede subir» (medido el 29-nov-2026 en el SE a AX5: con
        // arrastres largos el chip queda en y 312 y la barra empieza en 431).
        var drags = 0
        while date.frame.maxY > coverTop() && drags < 6 {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)))
            pause(0.8)
            drags += 1
        }
        capture(app, "3-chips-se-ax5-abajo")
        XCTAssertLessThanOrEqual(date.frame.maxY, coverTop(),
                                 "La fila de chips sigue bajo la barra de «Guardar» tras \(drags) arrastres.")
        date.tap()
        XCTAssertTrue(element(app, "date_picker_calendar").waitForExistence(timeout: 5),
                      "Tocar el chip de fecha no abrió el selector.")
    }

    // MARK: - 5 · «Entradas y salidas» (solo captura: el eje no está en el árbol de accesibilidad)

    private func trendsCashFlow(size: String?, name: String) throws {
        try XCTSkipIf(captureDir == nil, "Solo captura, con YALA_CAPTURE_DIR.")
        let app = XCUIApplication()
        let tabs = #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#
        app.launchForUITest(pro: true, seed: "realista",
                            extraArguments: ["-tabBarConfiguration", tabs, "-defaultPeriod", "thisMonth"] + sizeArgs(size))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "El chip Tendencias no apareció.")
        chip.tap()
        let chart = element(app, "cash_flow_chart")
        var swipes = 0
        while !(chart.exists && chart.isHittable && chart.frame.maxY < window.height * 0.8) && swipes < 14 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        pause(1)
        capture(app, name)
    }

    func test_5_entradasYSalidas_textoNormal() throws {
        try trendsCashFlow(size: nil, name: "5-fechas-normal")
    }

    func test_5_entradasYSalidas_textoAlMaximo() throws {
        try trendsCashFlow(size: Self.axXXXL, name: "5-fechas-ax5")
    }

    // MARK: - 6 · Palabras cortadas con guion (solo captura)

    func test_6a_grupoDelFlujo_textoAlMaximo() throws {
        try XCTSkipIf(captureDir == nil, "Solo captura, con YALA_CAPTURE_DIR.")
        let app = XCUIApplication()
        let tabs = #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#
        app.launchForUITest(pro: true, seed: "realista",
                            extraArguments: ["-tabBarConfiguration", tabs, "-defaultPeriod", "thisMonth"]
                                + sizeArgs(Self.axXXXL))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        TextosGrandesNavegacion.openCashFlowPlan(app)
        let header = app.descendants(matching: .any).matching(identifier: "cashflow_group_header").firstMatch
        scrollIntoView(header, in: app, maxDrags: 20)
        pause(1)
        capture(app, "6-grupo-flujo-ax5")
    }

    func test_6b_tendencias_textoAlMaximo() throws {
        try XCTSkipIf(captureDir == nil, "Solo captura, con YALA_CAPTURE_DIR.")
        let app = XCUIApplication()
        let tabs = #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#
        app.launchForUITest(pro: true, seed: "realista",
                            extraArguments: ["-tabBarConfiguration", tabs, "-defaultPeriod", "thisMonth"]
                                + sizeArgs(Self.axXXXL))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "El chip Tendencias no apareció.")
        chip.tap()
        pause(2)
        capture(app, "6-tendencias-consejos-ax5")
        let selector = app.buttons["cashflow_view_total"]
        scrollIntoView(selector, in: app)
        pause(1)
        capture(app, "6-tendencias-selector-ax5")
    }

    func test_6c_filtroDeCategorias_textoNormal() throws {
        try XCTSkipIf(captureDir == nil, "Solo captura, con YALA_CAPTURE_DIR.")
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let chip = element(app, "records_quick_category")
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip «Categoría».")
        chip.tap()
        let tiles = app.buttons.matching(identifier: "records_quick_category_tile")
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 5), "No se abrió la hoja de categorías.")
        pause(1)
        capture(app, "6-categorias-normal")
        let entertainment = tiles.containing(NSPredicate(format: "label CONTAINS %@", "Entretenimiento")).firstMatch
        var swipes = 0
        while entertainment.exists && !entertainment.isHittable && swipes < 6 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        pause(1)
        capture(app, "6-categorias-normal-entretenimiento")
    }
}
