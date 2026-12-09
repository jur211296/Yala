//
//  TextosGrandesCapturasUITests.swift
//  YalaUITests
//
//  Capturas del lote «Texto grande en Tendencias y Flujo de caja, primera fila del filtro de categorías y aviso de
//  ejemplo en el idioma de la app», antes y después. No fija nada. Se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`;
//  opcionales `TEST_RUNNER_CAPTURA_TEXTO` (categoría de texto) y `TEST_RUNNER_CAPTURA_PREFIJO`. Sin la carpeta, se salta.
//

import XCTest

final class TextosGrandesCapturasUITests: XCTestCase {

    private var folder: String?
    private var prefijo = "despues"

    override func setUpWithError() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        folder = env["CAPTURA_DIR"]
        prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    private var sizeArgs: [String] {
        ProcessInfo.processInfo.environment["CAPTURA_TEXTO"].map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
    }

    private func launch(seed: String = "realista", deeplink: String? = nil) -> XCUIApplication {
        let args = ["-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#,
                    "-defaultPeriod", "thisMonth"]
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: seed, deeplink: deeplink, extraArguments: args + sizeArgs)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        return app
    }

    /// Tendencias de arriba abajo: el saldo grande, «Entradas y salidas» y «Gasto por día de la semana».
    func test_1_tendencias() {
        let app = launch()
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "El chip Tendencias no apareció.")
        chip.tap()
        pause(2)
        shot(app, "tendencias-00")
        for tramo in 1...14 {
            drag(app)
            shot(app, String(format: "tendencias-%02d", tramo))
        }
    }

    /// El mes del plan (nombres de línea) y el detalle de una línea con sus seis meses.
    func test_2_flujoDeCaja() {
        let app = launch()
        TextosGrandesNavegacion.openCashFlowPlan(app)
        shot(app, "flujo-0-mes")
        for tramo in 1...8 {
            drag(app)
            shot(app, "flujo-\(tramo)-mes")
        }
    }

    /// El detalle de una línea, con su mes y sus seis meses. En su propio arranque: de vuelta arriba en el mes, los
    /// deslizamientos rápidos caían en la fila de chips y cambiaban de informe.
    func test_2b_detalleDeLinea() {
        captureLine(launch())
    }

    private func captureLine(_ app: XCUIApplication) {
        TextosGrandesNavegacion.openCashFlowPlan(app)
        TextosGrandesNavegacion.openLine(app, index: 0)
        XCTAssertTrue(app.staticTexts["cashflow_detail_month"].waitForExistence(timeout: 10),
                      "No se abrió el detalle de la línea.")
        pause(1)
        shot(app, "linea-0")
        for tramo in 1...6 {
            let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)))
            pause(0.8)
            shot(app, "linea-\(tramo)")
        }
    }

    /// «Categoría ▾» de Registros: al abrir, tras elegir una categoría y tras elegir una segunda.
    func test_3_filtroDeCategorias() {
        let app = launch(seed: "minimal", deeplink: "records")
        let chip = app.descendants(matching: .any)["records_quick_category"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip «Categoría».")
        chip.tap()
        let tiles = app.buttons.matching(identifier: "records_quick_category_tile")
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 5), "No se abrió la hoja de categorías.")
        pause(1)
        shot(app, "categorias-0-abre")
        tiles.element(boundBy: 0).tap()
        pause(3)
        shot(app, "categorias-1-elige")
        drag(app)
        shot(app, "categorias-2-baja")
    }

    /// El aviso de ejemplo en inglés: fuera de Perú (dólares) y en Perú (BCP).
    func test_4_avisoDeEjemplo() {
        for (nombre, locale, moneda, banco) in [("eeuu", "en_US", "USD", "bank_notices_bank_other"),
                                                 ("peru", "en_PE", "PEN", "bank_notices_bank_bcp")] {
            let app = XCUIApplication()
            app.launchForUITest(seed: "minimal", appleLanguages: "(en)", appleLocale: locale,
                                extraArguments: ["-defaultCurrencyCode", moneda] + sizeArgs
                                    + XCUIApplication.bankNoticeSeedArguments(TextosGrandesNavegacion.bank(banco)))
            XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
            TextosGrandesNavegacion.openBankSample(app, bankID: banco)
            pause(1)
            shot(app, "aviso-\(nombre)-0")
            let button = app.buttons["bank_notice_test_button"]
            if button.exists, button.isHittable { button.tap() }
            pause(1.5)
            shot(app, "aviso-\(nombre)-1-probado")
            app.terminate()
        }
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

/// Caminos compartidos por las capturas y las pruebas del lote.
enum TextosGrandesNavegacion {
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

    /// Ajustes › Integraciones › Avisos de apps › «Cuenta para <app>», hasta el aviso de ejemplo (el texto con la tarjeta
    /// «****»). Integraciones 2.4 (parte 2): la app se siembra con `XCUIApplication.bankNoticeSeedArguments`.
    @discardableResult
    static func openBankSample(_ app: XCUIApplication, bankID: String) -> XCUIElement {
        app.openBankNoticePage(bank(bankID))
        let button = app.buttons["bank_notice_test_button"]
        scrollTo(button, in: app)
        let sample = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", " · ")).firstMatch
        XCTAssertTrue(sample.waitForExistence(timeout: 5), "No se ve el aviso de ejemplo.")
        return sample
    }

    /// `bank_notices_bank_bcp` → `bcp`: el id de la fila de antes, que siguen usando las pruebas, a la app que se siembra.
    static func bank(_ bankID: String) -> String { bankID.replacingOccurrences(of: "bank_notices_bank_", with: "") }

    static func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var scrolls = 0
        while !(element.exists && element.isHittable) && scrolls < 14 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "No apareció \(element.identifier).")
    }
}
