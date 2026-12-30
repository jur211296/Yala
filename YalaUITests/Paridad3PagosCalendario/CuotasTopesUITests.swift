//
//  CuotasTopesUITests.swift
//  YalaUITests
//
//  PAGO-75 (YAL-873): el formulario de cuotas tiene los topes de la web. Con una TEA de más de 1000 % lo dice bajo el
//  campo y no deja guardar; al corregirla, sí. Semilla `tarjeta-limite`, idioma fijo de la suite (es-419).
//

import XCTest

final class CuotasTopesUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let captura = app.screenshot()
        let foto = XCTAttachment(screenshot: captura)
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
        // Con `TEST_RUNNER_TOPES_CAPTURAS=<carpeta>` la guarda además ahí en png, para la evidencia.
        if let carpeta = ProcessInfo.processInfo.environment["TOPES_CAPTURAS"] {
            let url = URL(fileURLWithPath: carpeta).appendingPathComponent("\(nombre).png")
            do { try captura.pngRepresentation.write(to: url) } catch { print("CuotasTopesUITests: \(error)") }
        }
    }

    func test_teaDeMasDeMilPorCiento_loDiceYNoGuarda() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-limite", deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Supermercado QA'")).firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No está «Supermercado QA» en Registros.")
        fila.tap()
        let pasar = app.buttons["transaction_detail_convert_installments"]
        XCTAssertTrue(pasar.waitForExistence(timeout: 10), "El detalle no ofrece «Pasar a cuotas».")
        let pie = app.buttons["transaction_detail_duplicate"]
        for _ in 0..<4 where pasar.frame.maxY > pie.frame.minY - 8 {
            let origen = pie.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -1.5))
            origen.press(forDuration: 0.05, thenDragTo: origen.withOffset(CGVector(dx: 0, dy: -220)))
        }
        pasar.tap()

        let guardar = app.buttons["cuotas_editor_save"]
        XCTAssertTrue(guardar.waitForExistence(timeout: 10), "No se abrió el formulario de cuotas.")
        let conIntereses = app.switches["cuotas_editor_with_interest"]
        XCTAssertTrue(conIntereses.waitForExistence(timeout: 5), "No está «Con intereses».")
        conIntereses.switches.firstMatch.tap()

        let tasa = app.textFields["cuotas_editor_rate"]
        XCTAssertTrue(tasa.waitForExistence(timeout: 5), "No está la TEA.")
        tasa.tap()
        tasa.typeText("1500")
        let nota = app.staticTexts["cuotas_editor_rate_footer"]
        let aviso = expectation(for: NSPredicate(format: "label CONTAINS '1000'"), evaluatedWith: nota)
        wait(for: [aviso], timeout: 5)
        XCTAssertFalse(guardar.isEnabled, "«Guardar» encendido con una TEA de 1500 %.")
        adjuntar(app, "cuotas-tea-1500")

        // 1500 → 150: vale.
        tasa.typeText(XCUIKeyboardKey.delete.rawValue)
        let normal = expectation(for: NSPredicate(format: "NOT label CONTAINS '1000'"), evaluatedWith: nota)
        wait(for: [normal], timeout: 5)
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con una TEA de 150 %.")
    }
}
