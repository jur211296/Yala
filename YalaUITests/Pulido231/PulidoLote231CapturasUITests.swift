//
//  PulidoLote231CapturasUITests.swift
//  YalaUITests
//
//  Capturas del lote de pulido 2.3.1 (7-dic-2026): el chip «Elegir categorías» del formulario de presupuesto con una y
//  con dos categorías elegidas en el asistente, y la línea «Combustible» del flujo de caja de los datos de ejemplo.
//  No fija nada. Se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`; sin ella, se salta. Opcionales:
//  `TEST_RUNNER_CAPTURA_PREFIJO` (por defecto «despues»), `TEST_RUNNER_CAPTURA_TEXTO` (categoría de texto),
//  `TEST_RUNNER_CAPTURA_IDIOMA` (p. ej. «en») y `TEST_RUNNER_CAPTURA_BUSCA` (nombre de la línea; por defecto
//  «Combustible»).
//

import XCTest

final class PulidoLote231CapturasUITests: XCTestCase {

    private var folder: String?
    private var env: [String: String] { ProcessInfo.processInfo.environment }

    override func setUpWithError() throws {
        continueAfterFailure = true
        folder = ProcessInfo.processInfo.environment["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    private var prefijo: String { env["CAPTURA_PREFIJO"] ?? "despues" }

    private func extraArguments(reportsInTabBar: Bool = false) -> [String] {
        var extra: [String] = []
        if reportsInTabBar {
            // Con texto de accesibilidad o en el SE, la tarjeta de «Más» queda fuera del alcance de XCUITest.
            extra += ["-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#]
        }
        if let size = env["CAPTURA_TEXTO"] { extra += ["-UIPreferredContentSizeCategoryName", size] }
        return extra
    }

    // MARK: - Chip de categorías del presupuesto

    func test_capturas_chipCategoriasPresupuesto() {
        for cuantas in [1, 2] {
            let app = XCUIApplication()
            launch(app, deeplink: "budgets", extraArguments: extraArguments())
            XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
            let crear = app.buttons["budgets_create_button"]
            XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció «Nuevo presupuesto».")
            crear.tap()
            let categorias = app.buttons["asistente_presupuesto_alcance_categorias"]
            XCTAssertTrue(categorias.waitForExistence(timeout: 5), "No se abrió el asistente.")
            categorias.tap()
            let siguiente = app.buttons["asistente_next"]
            XCTAssertTrue(siguiente.waitForExistence(timeout: 5))
            siguiente.tap()
            let tiles = app.buttons.matching(identifier: "asistente_presupuesto_categoria")
            XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 5), "No hay categorías que elegir.")
            let altoVentana = app.frame.height
            for indice in 0..<cuantas where indice < tiles.count {
                let tile = tiles.element(boundBy: indice)
                // Con el texto grande la segunda tarjeta queda bajo el borde: se sube hasta la franja central.
                var subidas = 0
                while tile.frame.maxY > altoVentana * 0.7, subidas < 6 {
                    app.swipeUp(velocity: .slow)
                    pause(1.0)
                    subidas += 1
                }
                tile.tap()
            }
            app.buttons["asistente_use_form"].tap()
            let chip = app.buttons["budget_what_counts_choose"]
            XCTAssertTrue(chip.waitForExistence(timeout: 10), "El formulario no tiene el chip «Elegir categorías».")
            let alto = app.frame.height
            var intentos = 0
            while !(chip.frame.minY > alto * 0.2 && chip.frame.maxY < alto * 0.6), intentos < 8 {
                if chip.frame.minY <= alto * 0.2 { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
                pause(1.0)
                intentos += 1
            }
            pause(0.8)
            shot(app, "\(prefijo)-presupuesto-\(cuantas)cat")
            app.terminate()
        }
    }

    // MARK: - Línea «Combustible» del flujo de caja

    func test_capturas_lineaCombustibleFlujo() {
        let busca = env["CAPTURA_BUSCA"] ?? "Combustible"
        let app = XCUIApplication()
        launch(app, extraArguments: extraArguments(reportsInTabBar: true))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip de Flujo de caja.")
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["cashflow_setup_view"].firstMatch.waitForExistence(timeout: 15),
                      "La vista de Flujo de caja no montó.")
        skipCoachMark(app)
        let create = app.buttons["primary_button"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), "No apareció «Crear mi plan».")
        create.tap()
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 15), "El plan no se creó.")
        skipCoachMark(app)

        let fila = app.buttons.matching(identifier: "cashflow_detail_line")
            .matching(NSPredicate(format: "label CONTAINS[c] %@", busca)).firstMatch
        let alto = app.frame.height
        var intentos = 0
        while !(fila.exists && fila.frame.maxY < alto * 0.75 && fila.frame.minY > alto * 0.2), intentos < 20 {
            if fila.exists && fila.frame.minY <= alto * 0.2 {
                app.swipeDown(velocity: .slow)
            } else {
                app.swipeUp(velocity: .slow)
            }
            pause(1.0)
            intentos += 1
        }
        XCTAssertTrue(fila.exists, "No hay una línea «\(busca)» en el mes.")
        pause(0.8)
        shot(app, "\(prefijo)-flujo-combustible")
    }

    // MARK: - Ayudas

    /// El idioma va por los parámetros del lanzador: `launchForUITest` pone `-AppleLanguages (es)` DESPUÉS de los
    /// argumentos extra, así que uno puesto ahí no toma.
    private func launch(_ app: XCUIApplication, deeplink: String? = nil, extraArguments: [String]) {
        if let idioma = env["CAPTURA_IDIOMA"] {
            app.launchForUITest(pro: true, seed: "realista", deeplink: deeplink,
                                appleLanguages: "(\(idioma))", appleLocale: idioma, extraArguments: extraArguments)
        } else {
            app.launchForUITest(pro: true, seed: "realista", deeplink: deeplink, extraArguments: extraArguments)
        }
    }

    private func skipCoachMark(_ app: XCUIApplication) {
        let skip = app.buttons["coach_mark_skip"]
        if skip.waitForExistence(timeout: 4) {
            skip.tap()
            _ = skip.waitForNonExistence(timeout: 5)
        }
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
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
