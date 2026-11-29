//
//  CambioDePeriodoCapturasUITests.swift
//  YalaUITests / CambioDePeriodoSinDatosViejos
//
//  Capturas del antes y el después del lote (cambio de período, cabecera de Pagos planificados, Nuevo registro con
//  importe). NO es una prueba: solo corre a mano, con `TEST_RUNNER_CAPTURA_DIR`; en el CI y el gate se salta.
//

import XCTest

final class CambioDePeriodoCapturasUITests: XCTestCase {
    private var folder: String?

    override func setUpWithError() throws {
        continueAfterFailure = true
        folder = ProcessInfo.processInfo.environment["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    /// Resumen: este mes, el instante tras tocar «‹» (la pasada del mes pasado retrasada 4 s) y el mes pasado ya
    /// calculado.
    func test_capturas_resumenAlCambiarDePeriodo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: [
            "-uitest-stats-calculation-delay-seconds", "4", "-defaultPeriod", "thisMonth", "-userTheme", "1",
        ])
        XCTAssertTrue(app.waitForUITestReady())
        app.selectTab(.statistics)
        app.buttons["detail_chip_insights"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["insights_health_strip"].waitForExistence(timeout: 20))
        pause(1)
        shot("1-resumen-este-mes")
        app.buttons["stats_period_previous"].tap()
        pause(0.8)
        shot("1-resumen-tras-cambiar-de-periodo")
        pause(6)
        shot("1-resumen-mes-pasado-calculado")
    }

    func test_capturas_cabeceraPagos() {
        for dark in [false, true] {
            XCUIDevice.shared.appearance = dark ? .dark : .light
            let app = XCUIApplication()
            app.launchForUITest(pro: true, extraArguments: dark ? [] : ["-userTheme", "1"])
            XCTAssertTrue(app.waitForUITestReady())
            app.openScheduledPaymentsList()
            pause(1)
            shot(dark ? "3-pagos-cabecera-oscuro" : "3-pagos-cabecera-claro")
            app.terminate()
        }
    }

    func test_capturas_nuevoRegistroConImporte() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.buttons["panel_action_new"].tap()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        amount.tap()
        amount.typeText("45.90")
        let start = Date()
        app.chooseNewTransactionType("income", timeout: 70)
        let elapsed = Date().timeIntervalSince(start)
        shot("4-nuevo-registro-importe-\(Int(elapsed.rounded()))s")
    }

    private func shot(_ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }
}
