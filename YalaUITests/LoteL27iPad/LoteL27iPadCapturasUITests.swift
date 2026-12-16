//
//  LoteL27iPadCapturasUITests.swift
//  YalaUITests
//
//  Capturas del lote L27 · iPad (antes y después). No fija nada: se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`;
//  opcionales `TEST_RUNNER_CAPTURA_GIRADO=1` (horizontal) y `TEST_RUNNER_CAPTURA_PREFIJO` (`antes` / `despues`). Sin la
//  carpeta, se salta. Molde: `PagosChipsVistaCapturasUITests`.
//

import XCTest

final class LoteL27iPadCapturasUITests: XCTestCase {
    private var folder: String?
    private var prefix = "despues"
    private var suffix = "v"

    override func setUpWithError() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        folder = env["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        prefix = env["CAPTURA_PREFIJO"] ?? "despues"
        suffix = env["CAPTURA_GIRADO"] == "1" ? "h" : "v"
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    private func launch(deeplink: String?, aiChatReady: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: deeplink, aiChatReady: aiChatReady)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        if suffix == "h" { XCUIDevice.shared.orientation = .landscapeLeft }
        pause(2)
        return app
    }

    func test_capturas() {
        // Registro abierto al lado: la lista marca su fila.
        var app = launch(deeplink: "records")
        let rows = app.buttons.matching(identifier: "record_row")
        if rows.element(boundBy: 2).waitForExistence(timeout: 15) { rows.element(boundBy: 2).tap() }
        pause(2)
        shot("75-registro")

        // Presupuesto abierto al lado.
        app = launch(deeplink: "budgets")
        let budgets = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "budget_row_"))
        if budgets.firstMatch.waitForExistence(timeout: 15) { budgets.firstMatch.tap() }
        pause(2)
        shot("75-presupuesto")

        // Vacío del detalle con Yala IA abierto.
        app = launch(deeplink: "records", aiChatReady: true)
        if app.openYalaAIFromFAB(timeout: 10) { _ = app.textFields["chat_input"].waitForExistence(timeout: 10) }
        pause(2)
        shot("76-vacio-con-ia")

        // Buscar con resultados.
        app = launch(deeplink: nil)
        app.selectTab(.search)
        let field = app.searchFields.firstMatch
        if field.waitForExistence(timeout: 10) { field.typeText("taxi") }
        pause(2)
        shot("77-buscar")

        // Configurar Panel: hoja que la ventana agranda.
        app = launch(deeplink: "panel")
        let configure = app.buttons["panel_sections_config"].firstMatch
        if configure.waitForExistence(timeout: 10) { configure.tap() }
        pause(2)
        shot("80-configurar-panel")

        // Ajustes desde el Panel.
        app = launch(deeplink: "panel")
        let avatar = app.buttons["profile_avatar"].firstMatch
        if avatar.waitForExistence(timeout: 10) { avatar.tap() }
        _ = app.buttons["profile_accounts"].waitForExistence(timeout: 10)
        pause(2)
        shot("78-ajustes-panel")
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func shot(_ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(prefix)-\(name)-\(suffix).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            // La de la pantalla y no la de la app: girado, la de la app sale con la orientación cambiada.
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }
}
