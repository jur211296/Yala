//
//  Integraciones24CapturasUITests.swift
//  YalaUITests
//
//  Capturas del «después» de Integraciones 2.4 (parte 1) para el cierre. Solo guardan imágenes y no afirman nada: sin
//  `YALA_CAPTURE_DIR` se saltan. `YALA_CAPTURE_PREFIX` nombra la tanda (claro, oscuro, ax5, se…); con
//  `YALA_CAPTURE_LIGHT=1` lanza con el tema Claro de Yala, y si no, el de fábrica con el aparato en oscuro.
//

import XCTest

final class Integraciones24CapturasUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var dir: String? { env["YALA_CAPTURE_DIR"].flatMap { $0.isEmpty ? nil : $0 } }
    private var prefix: String { env["YALA_CAPTURE_PREFIX"] ?? "despues" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard dir != nil else { throw XCTSkip("Solo con YALA_CAPTURE_DIR.") }
        XCUIDevice.shared.appearance = env["YALA_CAPTURE_LIGHT"] == "1" ? .light : .dark
    }

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-uitest-integraciones"] + extra
        if env["YALA_CAPTURE_LIGHT"] == "1" { args += ["-userTheme", "1"] }
        if let size = env["YALA_CAPTURE_TEXT"] { args += ["-UIPreferredContentSizeCategoryName", size] }
        app.launchForUITest(extraArguments: args)
        _ = app.waitForUITestReady()
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        sleep(1)
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir else { return }
        do {
            try shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)-\(name).png"))
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func back(_ app: XCUIApplication) {
        let button = app.buttons.matching(NSPredicate(format: "label IN %@", ["Atrás", "Back"])).firstMatch
        if button.waitForExistence(timeout: 5) { button.tap() }
        sleep(1)
    }

    private func detalle(_ app: XCUIApplication, _ kind: String, _ name: String) {
        let row = app.buttons["integraciones_row_\(kind)"]
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 6 { app.swipeUp(); swipes += 1 }
        guard row.waitForExistence(timeout: 5) else { return }
        row.tap()
        _ = app.descendants(matching: .any)["integracion_detail_\(kind)"].firstMatch.waitForExistence(timeout: 10)
        sleep(1)
        capture(app, name)
        back(app)
        for _ in 0..<swipes { app.swipeDown() }
    }

    func test_1_todoFuncionando() {
        let app = launch(["-uitest-integraciones-avisos", "yape,bcp", "-uitest-integraciones-applepay", "YES",
                          "-uitest-integraciones-correo", "YES", "-uitest-bank-email", "-uitest-conecta-tu-ia-demo"])
        app.openProfile()
        let row = app.buttons["profile_integraciones"]
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 12 { app.swipeUp(); swipes += 1 }
        capture(app, "1-preferencias")
        guard row.exists else { return }
        row.tap()
        _ = app.descendants(matching: .any)["integraciones_root"].firstMatch.waitForExistence(timeout: 10)
        sleep(2)
        capture(app, "2-integraciones")
        app.buttons["integraciones_help"].tap()
        sleep(1)
        capture(app, "3-ayuda")
        app.buttons["integraciones_help_done"].tap()
        sleep(1)
        detalle(app, "avisos", "4-detalle-avisos")
        detalle(app, "applePay", "5-detalle-applepay")
        detalle(app, "correos", "6-detalle-correos")
        detalle(app, "siri", "7-detalle-siri")
        detalle(app, "claude", "8-detalle-claude")
        detalle(app, "grok", "9-detalle-grok-sin-conectar")
        let grok = app.buttons["integraciones_row_grok"]
        if grok.waitForExistence(timeout: 5) {
            grok.tap()
            let problems = app.buttons["integracion_problems"]
            if problems.waitForExistence(timeout: 5) {
                problems.tap()
                capture(app, "10-tienes-problemas")
            }
        }
    }

    func test_2_primeraVezSinCuenta() {
        let app = launch([])
        app.openIntegraciones()
        sleep(2)
        capture(app, "11-integraciones-primera-vez")
        detalle(app, "avisos", "12-detalle-avisos-sin-conectar")
        detalle(app, "correos", "13-detalle-correos-sin-cuenta")
    }

    func test_3_conProblemas() {
        let app = launch(["-uitest-integraciones-avisos", "yape,bcp", "-uitest-integraciones-avisos-callada", "bcp"])
        app.openIntegraciones()
        sleep(2)
        detalle(app, "avisos", "14-detalle-avisos-revisar")
    }
}
