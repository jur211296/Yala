//
//  MenuRapidoArrastrarUITests.swift
//  YalaUITests
//
//  Refinamientos 2.4 · 1: con el abanico del «+» más grande (círculos de 64 pt a 168 pt del «+»), mantener el «+»,
//  arrastrar hasta un círculo y soltar sigue eligiendo esa opción. «Escribir» (a la izquierda del arco) abre Nuevo
//  registro: no pide red, consentimiento de IA ni Pro. Soltar casi encima del «+» no elige nada.
//  Convenciones: ver CLAUDE.md (sin sleeps, scheme Yala Dev).
//

import XCTest

final class MenuRapidoArrastrarUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func mantenerYSoltar(_ app: XCUIApplication, en desplazamiento: CGVector) {
        let mas = app.buttons["fab_new_transaction"]
        XCTAssertTrue(mas.waitForExistence(timeout: 10), "El «+» no apareció en el Panel.")
        let centro = mas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let destino = centro.withOffset(desplazamiento)
        centro.press(forDuration: 0.6, thenDragTo: destino, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// Arrastrar hasta el círculo de la izquierda del arco (a 168 pt) y soltar abre Nuevo registro.
    func test_arrastrarAlCirculoDeLaIzquierda_abreNuevoRegistro() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        mantenerYSoltar(app, en: CGVector(dx: -168, dy: 0))
        XCTAssertTrue(app.buttons["new_transaction_more"].waitForExistence(timeout: 8),
                      "Soltar sobre «Escribir» no abrió Nuevo registro.")
    }

    /// Soltar cerca del «+» (menos de la mitad del radio) cierra el abanico sin abrir nada.
    func test_soltarCercaDelMas_noAbreNada() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        mantenerYSoltar(app, en: CGVector(dx: -40, dy: -20))
        XCTAssertFalse(app.buttons["new_transaction_more"].waitForExistence(timeout: 3),
                       "Soltar junto al «+» abrió Nuevo registro.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].isHittable, "El «+» no volvió a quedar a mano.")
    }
}
