//
//  ArreglosFinde23CapturasUITests.swift
//  YalaUITests
//
//  Capturas del lote «Arreglos 2.3 (2 de 3)», antes y después. No fija nada. Se corre a mano con
//  `TEST_RUNNER_CAPTURA_DIR=<carpeta>`; opcionales `TEST_RUNNER_CAPTURA_TEXTO` (categoría de texto) y
//  `TEST_RUNNER_CAPTURA_PREFIJO`. Sin la carpeta, se salta.
//

import XCTest

final class ArreglosFinde23CapturasUITests: XCTestCase {

    private var folder: String?
    private var prefijo = "despues"

    override func setUpWithError() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        folder = env["CAPTURA_DIR"]
        prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    private func launch(seed: String = "realista", extra: [String] = []) -> XCUIApplication {
        var args = ["-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#,
                    "-defaultPeriod", "thisMonth"]
        if let size = ProcessInfo.processInfo.environment["CAPTURA_TEXTO"] {
            args += ["-UIPreferredContentSizeCategoryName", size]
        }
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: seed, extraArguments: args + extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        return app
    }

    /// El mes en curso de arriba abajo (cabeceras, «no considerados») y el detalle de una línea.
    func test_1_flujoDeCaja() {
        let app = launch()
        ArreglosFinde23FlujoNavegacion.openCashFlowPlan(app)
        shot(app, "flujo-0-mes")
        for tramo in 1...9 {
            drag(app)
            shot(app, "flujo-\(tramo)-mes-bajando")
        }
        // Vuelve arriba y abre una línea.
        for _ in 0..<12 { app.swipeDown(velocity: .fast) }
        ArreglosFinde23FlujoNavegacion.openLine(app, index: 2)
        let sheet = app.scrollViews["cashflow_cell_detail"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 8), "No se abrió el detalle de la línea.")
        pause(1)
        shot(app, "linea-0-arriba")
        for tramo in 1...4 {
            let desde = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            desde.press(forDuration: 0.05, thenDragTo: sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)))
            pause(0.8)
            shot(app, "linea-\(tramo)-bajando")
        }
    }

    /// Un mes pasado del plan: los ingresos por debajo dicen en pasado lo que faltó.
    func test_2_flujoMesPasado() {
        let app = launch()
        ArreglosFinde23FlujoNavegacion.openCashFlowPlan(app)
        let calendar = Calendar.current
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: .now) ?? .now
        let key = String(format: "%04d-%02d", calendar.component(.year, from: lastMonth),
                         calendar.component(.month, from: lastMonth))
        let capsule = app.descendants(matching: .any)["cashflow_month_capsule_\(key)"].firstMatch
        XCTAssertTrue(capsule.waitForExistence(timeout: 5), "No está la cápsula de \(key).")
        capsule.tap()
        pause(1.5)
        shot(app, "pasado-0-mes")
        for tramo in 1...6 {
            drag(app)
            shot(app, "pasado-\(tramo)-bajando")
        }
    }

    /// Tendencias con «Ver proyectado»: la gráfica, la cifra al cierre y su rótulo; y «Tu mes en pocas palabras».
    func test_3_tendencias() {
        let app = launch()
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "El chip Tendencias no apareció.")
        chip.tap()
        let toggle = app.descendants(matching: .any)["trend_projected_toggle"].firstMatch
        var tries = 0
        while !(toggle.exists && toggle.isHittable) && tries < 10 { drag(app); tries += 1 }
        if toggle.exists {
            if !app.descendants(matching: .any)["trend_projected_caption"].firstMatch.waitForExistence(timeout: 2) {
                toggle.tap()
            }
        }
        pause(1.5)
        shot(app, "tendencias-0")
        for tramo in 1...10 {
            drag(app)
            shot(app, "tendencias-\(tramo)")
        }
    }

    /// La hoja de una tarjeta con saldo negativo y «Editar cuenta › Tu saldo»: el mismo formato de moneda.
    func test_4_saldoDeTarjeta() {
        let app = launch(seed: "tarjeta-corte", extra: ["-defaultPeriod", "last30Days"])
        let first = app.buttons["panel_account_card_0"]
        if !first.waitForExistence(timeout: 5) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(first.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Visa QA.")).firstMatch
        var swipes = 0
        while !card.exists && swipes < 6 { first.swipeLeft(); swipes += 1 }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No hay tarjeta Visa QA.")
        card.tap()
        pause(1.5)
        shot(app, "saldo-0-hoja")
        let edit = app.buttons["account_detail_edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "Falta Editar en la hoja.")
        edit.tap()
        let says = app.descendants(matching: .any)["account_balance_yala_says"].firstMatch
        var tries = 0
        while tries < 14 {
            if says.exists, says.frame.maxY < app.frame.height * 0.8, says.frame.minY > 80 { break }
            let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                        withVelocity: .slow, thenHoldForDuration: 0.3)
            tries += 1
        }
        pause(1)
        shot(app, "saldo-1-editar")
    }

    // MARK: - Ayudas

    private func drag(_ app: XCUIApplication) {
        let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.75))
        desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.35)),
                    withVelocity: .slow, thenHoldForDuration: 0.3)
        pause(0.6)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(prefijo)-\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }
}
