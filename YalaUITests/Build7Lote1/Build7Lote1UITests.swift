//
//  Build7Lote1UITests.swift
//  YalaUITests
//
//  Comentarios de la build 7, lote 1 (card YAL-677): la × de «Presupuestos para ti» descarta la propuesta sin abrir la
//  hoja, y no vuelve tras reiniciar la app.
//

import XCTest

final class Build7Lote1UITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func lanzar(reset: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        // Al reiniciar, sin la semilla: sembrar borra lo pospuesto (`PresupuestosIASiembra`) y el caso no mediría nada.
        let semilla = reset ? ["-uitest-presupuestos-ia", "para-ti"] : []
        app.launchForUITest(reset: reset, pro: true, seed: nil, deeplink: "budgets",
                            extraArguments: semilla + ["-uitest-insights-ai-consent"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        return app
    }

    private func texto(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["presupuestosIA_paraTi_entrada_texto"].firstMatch
    }

    func test_descartarPropuesta_noAbreLaHoja_yNoVuelveTrasReiniciar() {
        var app = lanzar(reset: true)
        let descartar = app.buttons["presupuestosIA_paraTi_descartar"].firstMatch
        XCTAssertTrue(descartar.waitForExistence(timeout: 15), "No sale la × de la propuesta.")
        XCTAssertGreaterThanOrEqual(descartar.frame.width, 44)
        XCTAssertGreaterThanOrEqual(descartar.frame.height, 44)
        let primera = texto(app).label

        descartar.tap()
        let cambio = expectation(for: NSPredicate(format: "label != %@", primera), evaluatedWith: texto(app))
        XCTAssertEqual(XCTWaiter.wait(for: [cambio], timeout: 5), .completed, "La × no quitó la propuesta: \(primera)")
        XCTAssertFalse(app.buttons["presupuestosIA_paraTi_cerrar"].exists, "La × abrió la hoja.")
        let segunda = texto(app).label

        app.terminate()
        app = lanzar(reset: false)
        XCTAssertTrue(texto(app).waitForExistence(timeout: 15), "No sale la entrada tras reiniciar.")
        let misma = expectation(for: NSPredicate(format: "label == %@", segunda), evaluatedWith: texto(app))
        XCTAssertEqual(XCTWaiter.wait(for: [misma], timeout: 10), .completed,
                       "Tras reiniciar volvió otra cosa: «\(texto(app).label)», se esperaba «\(segunda)».")
    }
}
