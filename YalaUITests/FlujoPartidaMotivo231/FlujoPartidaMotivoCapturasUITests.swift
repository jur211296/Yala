//
//  FlujoPartidaMotivoCapturasUITests.swift
//  YalaUITests / FlujoPartidaMotivo231
//
//  Capturas de la fila de la partida en el detalle del mes (opción A, 6-dic-2026) con la semilla realista: el mes en
//  curso (un motivo, tipo de cambio) y el anterior (varios: tipo de cambio y transferencias), cerrado y con el reparto
//  abierto. No fija nada. Se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`; opcionales
//  `TEST_RUNNER_CAPTURA_IDIOMA` (`en`…), `TEST_RUNNER_CAPTURA_TEXTO` (categoría de texto) y
//  `TEST_RUNNER_CAPTURA_PREFIJO`. Sin la carpeta, se salta.
//

import XCTest

final class FlujoPartidaMotivoCapturasUITests: XCTestCase {

    private var folder: String?

    override func setUpWithError() throws {
        continueAfterFailure = true
        folder = ProcessInfo.processInfo.environment["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    func test_capturas() {
        let env = ProcessInfo.processInfo.environment
        var extra: [String] = []
        if let size = env["CAPTURA_TEXTO"] { extra += ["-UIPreferredContentSizeCategoryName", size] }
        let prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
        let idioma = env["CAPTURA_IDIOMA"] ?? "es"
        let locale = idioma == "es" ? "es_PE" : "en_US@rg=pezzzz"

        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", appleLanguages: "(\(idioma))", appleLocale: locale,
                            extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        // Por «Más» y su tarjeta, por la etiqueta del idioma: `openReport` busca la pestaña en español y, en el SE, avisa en
        // falso porque la tarjeta queda fuera de pantalla hasta desplazar.
        let more = app.tabBars.firstMatch.buttons[idioma == "es" ? "Más" : "More"]
        XCTAssertTrue(more.waitForExistence(timeout: 10), "No apareció «Más».")
        more.tap()
        let card = app.buttons["more_card_flujoDeCaja"]
        var tries = 0
        while !(card.exists && card.isHittable), tries < 8 { app.swipeUp(); tries += 1 }
        card.tap()
        XCTAssertTrue(app.descendants(matching: .any)["cashflow_setup_view"].firstMatch.waitForExistence(timeout: 15),
                      "La vista de Flujo de caja no montó.")
        skipCoachMark(app)
        let create = app.buttons["primary_button"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), "No apareció «Crear mi plan».")
        create.tap()
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 15), "El plan no se creó.")
        skipCoachMark(app)
        alInicio(app)
        shot(app, "\(prefijo)-1-mes-en-curso")

        select(app, offset: -1)
        alInicio(app)
        shot(app, "\(prefijo)-2-mes-pasado")

        let fila = app.descendants(matching: .any)["cashflow_story_adjustment"].firstMatch
        // Con el texto de accesibilidad grande la fila queda bajo el pliegue: se baja hasta ella.
        var bajadas = 0
        while !(fila.exists && fila.isHittable), bajadas < 8 { app.swipeUp(velocity: .slow); bajadas += 1 }
        if bajadas > 0 {
            pause(1)
            shot(app, "\(prefijo)-2b-mes-pasado-fila")
        }
        if fila.exists, fila.isHittable {
            fila.tap()
            pause(1)
            shot(app, "\(prefijo)-3-mes-pasado-reparto")
        }
    }

    private func alInicio(_ app: XCUIApplication) {
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        pause(1.5)
    }

    private func select(_ app: XCUIApplication, offset: Int) {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .month, value: offset, to: Date()) ?? Date()
        let comps = calendar.dateComponents([.year, .month], from: date)
        let key = String(format: "%04d-%02d", comps.year ?? 0, comps.month ?? 0)
        let capsule = app.buttons["cashflow_month_capsule_\(key)"]
        if capsule.waitForExistence(timeout: 5) { capsule.tap() }
        pause(1.2)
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
