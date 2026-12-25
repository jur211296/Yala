//
//  LoteCincoDetallesChicosUITests.swift
//  YalaUITests
//
//  YAL-773: un pago planificado de monto variable se lee «≈ -S/ 90.00», y los totales que lo suman llevan «≈». Semilla
//  `minimal`: «Internet» (90) y «Seguro» (180) son de monto variable. Se mira el mes SIGUIENTE, donde todo está por pagar
//  sea el día que sea: en el mes en curso la semilla de registros paga lo que cae en los últimos 7 días.
//
//  Con `TEST_RUNNER_CAPTURA_DIR` deja sus capturas (opcional `TEST_RUNNER_CAPTURA_PREFIJO`). Con
//  `TEST_RUNNER_CAPTURA_SOLO=1` no comprueba nada: sirve para el «antes».
//

import XCTest

final class LoteCincoDetallesChicosUITests: XCTestCase {

    private let entorno = ProcessInfo.processInfo.environment
    private var comprueba: Bool { entorno["CAPTURA_SOLO"] == nil }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_pagoVariable_laMarcaVaDelanteYElTotalLaLleva() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        app.openScheduledPaymentsList()
        let chips = app.segmentedControls["scheduled_tab_picker"].firstMatch
        XCTAssertTrue(chips.waitForExistence(timeout: 5))
        chips.buttons.element(boundBy: 2).tap()
        let siguiente = app.buttons["period_navigation_next"].firstMatch
        XCTAssertTrue(siguiente.waitForExistence(timeout: 5))
        siguiente.tap()
        let total = app.descendants(matching: .any)["scheduled_hero_pending"].firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        let lista = app.buttons["scheduled_view_mode_list"].firstMatch
        XCTAssertTrue(lista.waitForExistence(timeout: 5))
        lista.tap()
        captura(app, "pagos-1-lista-arriba")
        if comprueba { XCTAssertTrue(total.label.contains("≈"), "«Te falta pagar» suma estimados: «\(total.label)».") }

        let estimadas = app.buttons.matching(identifier: "scheduled_payment_row")
            .matching(NSPredicate(format: "label CONTAINS '≈'"))
        let fila = estimadas.firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "La semilla trae dos pagos de monto variable.")
        for _ in 0..<8 where fila.frame.maxY > app.frame.height * 0.75 { app.swipeUp(velocity: .slow) }
        captura(app, "pagos-2-fila-variable")
        if comprueba {
            XCTAssertTrue(fila.label.contains("≈ -"), "La marca va delante del signo: «\(fila.label)».")
            XCTAssertFalse(fila.label.contains("-≈"))
        }

        let calendario = app.buttons["scheduled_view_mode_calendar"].firstMatch
        for _ in 0..<8 where calendario.frame.minY < app.frame.minY + 140 { app.swipeDown(velocity: .slow) }
        calendario.tap()
        let porPagar = app.descendants(matching: .any)["scheduled_calendar_total_to_pay"].firstMatch
        XCTAssertTrue(porPagar.waitForExistence(timeout: 5))
        if comprueba {
            XCTAssertTrue((porPagar.value as? String ?? "").contains("≈"), "«Por pagar» suma los estimados.")
        }
        captura(app, "pagos-3-calendario")
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta = entorno["CAPTURA_DIR"] else { return }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "asienta")], timeout: 0.8)
        let prefijo = entorno["CAPTURA_PREFIJO"].map { "\($0)-" } ?? ""
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(carpeta)/\(prefijo)\(nombre).png"))
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}
