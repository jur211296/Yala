//
//  ArreglosFinde23FlujoUITests.swift
//  YalaUITests
//
//  Arreglos 2.3 (2 de 3), 28-nov-2026. Con texto al máximo, la hoja del detalle de una línea del Flujo de caja era más
//  ancha que la pantalla: «Cómo se calcula» y «Llevas S/ …» fijaban su ancho también en la forma apilada y la hoja
//  entera se salía por la izquierda. Este caso fija que sus textos quedan dentro de la ventana.
//

import XCTest

final class ArreglosFinde23FlujoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_textoAlMaximo_detalleDeLinea_noSeSaleDeLaPantalla() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: [
            "-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#,
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        ArreglosFinde23FlujoNavegacion.openCashFlowPlan(app)
        ArreglosFinde23FlujoNavegacion.openLine(app, index: 2)

        let sheet = app.scrollViews["cashflow_cell_detail"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 8), "No se abrió el detalle de la línea.")
        let window = app.windows.firstMatch.frame

        let method = app.descendants(matching: .any)["cashflow_detail_method"].firstMatch
        var tries = 0
        while !method.exists && tries < 6 {
            sheet.swipeUp(velocity: .slow)
            tries += 1
        }
        XCTAssertTrue(method.waitForExistence(timeout: 5), "No aparece «Cómo se calcula» en la hoja.")
        XCTAssertGreaterThanOrEqual(method.frame.minX, window.minX - 1,
                                    "El método se sale por la izquierda: \(method.frame) en \(window)")
        XCTAssertLessThanOrEqual(method.frame.maxX, window.maxX + 1,
                                 "El método se sale por la derecha: \(method.frame) en \(window)")
        XCTAssertGreaterThanOrEqual(sheet.frame.minX, window.minX - 1, "La hoja es más ancha que la pantalla.")
        XCTAssertLessThanOrEqual(sheet.frame.maxX, window.maxX + 1, "La hoja es más ancha que la pantalla.")
    }
}

/// Lo que comparten la prueba y el conductor de capturas para llegar al Flujo de caja.
enum ArreglosFinde23FlujoNavegacion {
    static func openCashFlowPlan(_ app: XCUIApplication) {
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip de Flujo de caja.")
        // Con texto al máximo en el SE la fila de chips no cabe: se desliza hasta que el chip queda dentro.
        let window = app.windows.firstMatch.frame
        var swipes = 0
        while chip.frame.maxX > window.maxX || chip.frame.minX < window.minX, swipes < 6 {
            let fila = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: window.width * 0.8, dy: chip.frame.midY))
            fila.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: window.width * 0.15, dy: chip.frame.midY)))
            swipes += 1
        }
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["cashflow_setup_view"].firstMatch.waitForExistence(timeout: 15),
                      "La vista de Flujo de caja no montó.")
        skipCoachMark(app)
        let create = app.buttons["primary_button"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), "No apareció «Crear mi plan».")
        create.tap()
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 15), "El plan no se creó.")
        skipCoachMark(app)
    }

    static func openLine(_ app: XCUIApplication, index: Int) {
        let rows = app.buttons.matching(identifier: "cashflow_detail_line")
        let row = rows.element(boundBy: index)
        var tries = 0
        while !row.exists && tries < 12 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No hay fila \(index) en el mes.")
        tries = 0
        while row.exists, row.frame.maxY > app.frame.height * 0.7, tries < 8 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        row.tap()
    }

    static func skipCoachMark(_ app: XCUIApplication) {
        let skip = app.buttons["coach_mark_skip"]
        if skip.waitForExistence(timeout: 4) {
            skip.tap()
            _ = skip.waitForNonExistence(timeout: 5)
        }
    }
}
