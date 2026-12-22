//
//  PrestamosFlujoCapturasUITests.swift
//  YalaUITests
//
//  Capturas de los préstamos con personas en el mes en curso del flujo de caja (YAL-126): «Diego te devuelve», «A Diego» y
//  el préstamo sin fecha en gris. Solo a mano, con `TEST_RUNNER_CAPTURA_DIR`; tema con `TEST_RUNNER_CAPTURA_TEMA=claro`,
//  tamaño de texto con `TEST_RUNNER_CAPTURA_TEXTO=<categoría>`. La cifra la fijan los unitarios de `PrestamosFlujo20261221`.
//

import XCTest

final class PrestamosFlujoCapturasUITests: XCTestCase {

    func test_capturas() throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["CAPTURA_DIR"] else { throw XCTSkip("Solo a mano, con TEST_RUNNER_CAPTURA_DIR.") }
        continueAfterFailure = false
        var sufijo = "oscuro"
        var extra = ["-uitest-seed-person-loans", "-uitest-seed-person-loans-flujo",
                     "-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"groups\",\"reports\"]}""#]
        if env["CAPTURA_TEMA"] == "claro" { extra += ["-userTheme", "1"]; sufijo = "claro" }
        if let size = env["CAPTURA_TEXTO"] { extra += ["-UIPreferredContentSizeCategoryName", size]; sufijo += "-ax" }

        let app = XCUIApplication()
        app.launchForUITest(pro: false, seed: "grupos", cloudSession: true, groupsConsent: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        XCTAssertTrue(chip.waitForExistence(timeout: 15))
        // Con texto grande el chip queda a la derecha, fuera de la pantalla.
        let window = app.windows.firstMatch.frame
        for _ in 0..<3 where chip.frame.maxX > window.maxX { app.buttons["report_chip_comparativa"].swipeLeft() }
        chip.tap()
        let skip = app.buttons["coach_mark_skip"]
        if skip.waitForExistence(timeout: 4) { skip.tap(); _ = skip.waitForNonExistence(timeout: 5) }
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 20), "El plan no está.")
        for n in 1...9 {
            _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: 1.0)
            let url = URL(fileURLWithPath: folder).appendingPathComponent("flujo-\(n)-\(sufijo).png")
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
            app.swipeUp(velocity: .slow)
        }
    }
}
