//
//  PanelQuickActionsLargeTextUITests.swift
//  YalaUITests
//
//  Mejoras necesarias 2.3 · Panel (PN-6 de la revisión por vistas): con el texto en tamaños de accesibilidad, las
//  acciones rápidas del Panel se salían de la pantalla. Desde la variante B del encargo «Fluidez del scroll» (Jürgen,
//  2-dic-2026) ya no hay fila bajo la cifra: las acciones viven en el menú del «+» flotante. Lo que se sigue afirmando
//  es lo mismo para quien usa texto grande: con AX5 el «+» y cada opción de su menú quedan enteros dentro de la ventana.
//
//  Seed `realista` y scheme Yala Dev.
//

import XCTest

final class PanelQuickActionsLargeTextUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private let menuOptionIDs = ["fab_voice", "fab_image", "fab_manual"]

    func test_accessibilityXXXL_everyQuickActionIsWhollyOnScreen() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let plus = app.buttons["fab_new_transaction"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 15), "No aparece el «+» en el Panel (fab_new_transaction).")
        XCTAssertTrue(plus.waitForHittable(timeout: 10), "Con AX5 el «+» del Panel no es alcanzable.")
        let window = app.windows.firstMatch.frame
        assertWhollyInside(plus.frame, window, "el «+»")

        plus.tap()
        XCTAssertTrue(app.buttons["fab_manual"].waitForExistence(timeout: 5), "Con AX5 el «+» no abrió su menú.")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "panel-acciones-ax5"
        shot.lifetime = .keepAlways
        add(shot)

        for id in menuOptionIDs {
            let option = app.buttons[id].firstMatch
            XCTAssertTrue(option.exists, "Con AX5 falta la opción \(id) en el menú del «+».")
            assertWhollyInside(option.frame, window, "la opción \(id)")
        }
    }

    /// Control a tamaño normal: no hay fila de acciones bajo la cifra y el «+» está a la vista sin desplazar. Sin esto
    /// el caso de arriba pasaría también con la fila de vuelta y el «+» escondido tras ella.
    func test_defaultTextSize_noActionsRow_plusOnScreen() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let plus = app.buttons["fab_new_transaction"].firstMatch
        XCTAssertTrue(plus.waitForExistence(timeout: 15), "No aparece el «+» en el Panel (fab_new_transaction).")
        XCTAssertTrue(plus.waitForHittable(timeout: 10), "El «+» del Panel no es alcanzable sin desplazar.")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "panel-acciones-normal"
        shot.lifetime = .keepAlways
        add(shot)

        XCTAssertFalse(app.descendants(matching: .any)["panel_quick_actions"].exists,
                       "Volvió la fila de acciones bajo la cifra del Panel (variante B).")
    }

    private func assertWhollyInside(_ frame: CGRect, _ bounds: CGRect, _ what: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(frame.minX, bounds.minX - 0.5,
                                    "Con AX5 \(what) empieza fuera de la ventana (\(frame), ventana \(bounds)).",
                                    file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxX, bounds.maxX + 0.5,
                                 "Con AX5 \(what) se sale por la derecha (\(frame), ventana \(bounds)).",
                                 file: file, line: line)
        XCTAssertLessThanOrEqual(frame.maxY, bounds.maxY + 0.5,
                                 "Con AX5 \(what) se sale por abajo (\(frame), ventana \(bounds)).",
                                 file: file, line: line)
    }
}
