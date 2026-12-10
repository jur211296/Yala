//
//  ComoPedir24CapturasUITests.swift
//  YalaUITests
//
//  Capturas del después de la parte 3 de tutoriales 2.4: el «?» de Yala IA, la hoja «Cómo pedirle cosas» en sus tres
//  pestañas, el ejemplo escrito en el campo y la fila de «Aprende Yala» con su hoja sin Pro. Solo guardan imágenes y no
//  afirman nada. Sin `YALA_CAPTURE_DIR` se saltan. `YALA_CAPTURE_DARK=1`: tema Oscuro; `YALA_CAPTURE_AX=1`: AX5.
//

import XCTest

final class ComoPedir24CapturasUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var dir: String? { env["YALA_CAPTURE_DIR"].flatMap { $0.isEmpty ? nil : $0 } }
    private var dark: Bool { env["YALA_CAPTURE_DARK"] == "1" }
    private var ax: Bool { env["YALA_CAPTURE_AX"] == "1" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard dir != nil else { throw XCTSkip("Solo con YALA_CAPTURE_DIR.") }
        XCUIDevice.shared.appearance = dark ? .dark : .light
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    private var argumentosDeModo: [String] {
        var argumentos = ["-userTheme", dark ? "2" : "1"]
        if ax { argumentos += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        return argumentos
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        sleep(1)
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir else { return }
        let modo = (dark ? "oscuro" : "claro") + (ax ? "-ax5" : "")
        do {
            try shot.pngRepresentation.write(
                to: URL(fileURLWithPath: dir).appendingPathComponent("despues-\(modo)-\(name).png"))
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    func test_capturas_chat() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, deeplink: "records", aiChatReady: true,
                            extraArguments: ["-uitest-chat-suggestions"] + argumentosDeModo)
        _ = app.waitForUITestReady(timeout: 90)
        guard app.openYalaAIFromFAB(timeout: 15), app.textFields["chat_input"].waitForExistence(timeout: 10) else {
            XCTFail("No se abrió Yala IA."); return
        }
        capture(app, "1-chat-con-interrogacion")
        app.buttons["chat_como_pedir"].tap()
        _ = app.descendants(matching: .any)["comoPedir24_tabs"].waitForExistence(timeout: 5)
        capture(app, "2-hoja-anotar")
        app.swipeUp()
        capture(app, "3-hoja-anotar-evita")
        app.swipeDown()
        if app.buttons["Preguntar"].waitForExistence(timeout: 3) { app.buttons["Preguntar"].tap() }
        capture(app, "4-hoja-preguntar")
        if app.buttons["Crear"].waitForExistence(timeout: 3) { app.buttons["Crear"].tap() }
        capture(app, "5-hoja-crear")
        if app.buttons["Anotar"].waitForExistence(timeout: 3) { app.buttons["Anotar"].tap() }
        let ejemplo = app.buttons["comoPedir24_example_anotar.good.2"]
        if ejemplo.waitForExistence(timeout: 3) { ejemplo.tap() }
        _ = app.buttons["chat_send"].waitForExistence(timeout: 5)
        capture(app, "6-ejemplo-escrito")
    }

    func test_capturas_biblioteca_sinPro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, extraArguments: argumentosDeModo)
        _ = app.waitForUITestReady()
        let profile = app.buttons["profile_avatar"]
        guard profile.waitForExistence(timeout: 20) else { XCTFail("Sin Panel."); return }
        profile.tap()
        let tutoriales = app.buttons["profile_help_tutorials"]
        var n = 0
        while !(tutoriales.exists && tutoriales.isHittable) && n < 20 { app.swipeUp(); n += 1 }
        tutoriales.tap()
        let fila = app.buttons["tutorial24_row_yalaIA"]
        n = 0
        while !(fila.exists && fila.isHittable) && n < 20 { app.swipeUp(); n += 1 }
        capture(app, "7-biblioteca-fila-yala-ia")
        fila.tap()
        _ = app.descendants(matching: .any)["comoPedir24_tabs"].waitForExistence(timeout: 5)
        capture(app, "8-biblioteca-hoja-sin-pro")
    }
}
