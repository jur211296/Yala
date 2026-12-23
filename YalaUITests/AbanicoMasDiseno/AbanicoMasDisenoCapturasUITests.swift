//
//  AbanicoMasDisenoCapturasUITests.swift
//  YalaUITests
//
//  Card YAL-710: el abanico del «+» abierto, para sacarle capturas desde el Mac mientras dura la pulsación (el XCUITest no
//  puede capturar con el dedo puesto). Solo corre si se pide con `YALA_CAPTURES`; lo que se comprueba de verdad está en
//  `AbanicoMasDisenoTests` y `MenuRapidoArrastrarUITests`.
//

import XCTest

final class AbanicoMasDisenoCapturasUITests: XCTestCase {

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["YALA_CAPTURES"] != nil, "Solo para capturas.")
    }

    private struct Caso {
        let nombre: String
        var pro = true
        var argumentos: [String] = []
        /// Dónde se deja el dedo; `nil`, sobre el «+».
        var dedo: CGVector?
    }

    func test_abanicoAbierto() {
        let claro = ["-userTheme", "1"]
        let letraGrande = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
        let casos = [
            Caso(nombre: "claro", argumentos: claro),
            Caso(nombre: "oscuro"),
            Caso(nombre: "voz-claro", argumentos: claro, dedo: CGVector(dx: -169, dy: -79)),
            Caso(nombre: "ia-oscuro", dedo: CGVector(dx: 0, dy: -186)),
            Caso(nombre: "sin-pro-claro", pro: false, argumentos: claro),
            Caso(nombre: "letra-grande-claro", argumentos: claro + letraGrande)
        ]
        for caso in casos {
            let app = XCUIApplication()
            app.launchForUITest(pro: caso.pro, seed: "realista", extraArguments: caso.argumentos)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            let mas = app.buttons["fab_new_transaction"]
            XCTAssertTrue(mas.waitForExistence(timeout: 15) && mas.waitForHittable(timeout: 10))
            let centro = mas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            print("ABANICO-\(caso.nombre)")
            if let dedo = caso.dedo {
                centro.press(forDuration: 0.6, thenDragTo: centro.withOffset(dedo), withVelocity: .fast,
                             thenHoldForDuration: 5)
            } else {
                mas.press(forDuration: 5)
            }
            app.terminate()
        }
    }
}
