//
//  Tutoriales24CapturasUITests.swift
//  YalaUITests
//
//  Capturas del antes y el después de «Aprende Yala» (tutoriales 2.4, parte 1). Solo guardan imágenes y no afirman nada,
//  para poder correr igual sobre la base (el antes) y sobre la rama (el después). Sin `YALA_CAPTURE_DIR` se saltan.
//  El prefijo del nombre va en `YALA_CAPTURE_PREFIX` («antes» o «despues»); `YALA_CAPTURE_DARK=1` las saca con el tema
//  Oscuro (sin él, Claro: `-userTheme`), y `YALA_CAPTURE_AX=1` con el texto más grande (AX5).
//

import XCTest

final class Tutoriales24CapturasUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var dir: String? { env["YALA_CAPTURE_DIR"].flatMap { $0.isEmpty ? nil : $0 } }
    private var prefix: String { env["YALA_CAPTURE_PREFIX"] ?? "despues" }
    private var dark: Bool { env["YALA_CAPTURE_DARK"] == "1" }
    private var ax: Bool { env["YALA_CAPTURE_AX"] == "1" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard dir != nil else { throw XCTSkip("Solo con YALA_CAPTURE_DIR.") }
        XCUIDevice.shared.appearance = dark ? .dark : .light
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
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
                to: URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)-\(modo)-\(name).png"))
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func scrollTo(_ app: XCUIApplication, _ element: XCUIElement, max: Int = 30) {
        var n = 0
        while !(element.exists && element.isHittable) && n < max { app.swipeUp(); n += 1 }
    }

    private func abrirTutoriales(_ app: XCUIApplication, extra: [String] = []) -> Bool {
        var argumentos = ["-userTheme", dark ? "2" : "1"] + extra
        if ax { argumentos += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launchForUITest(pro: true, extraArguments: argumentos)
        _ = app.waitForUITestReady()
        let profile = app.buttons["profile_avatar"]
        guard profile.waitForExistence(timeout: 20) else { return false }
        profile.tap()
        sleep(2)
        let help = app.buttons["profile_help_tutorials"]
        scrollTo(app, help)
        guard help.waitForExistence(timeout: 5) else { return false }
        help.tap()
        sleep(1)
        return true
    }

    func test_1_biblioteca() {
        let app = XCUIApplication()
        guard abrirTutoriales(app) else { return }
        capture(app, "1-lista-arriba")
        app.swipeUp()
        capture(app, "2-lista-medio")
        app.swipeUp()
        app.swipeUp()
        capture(app, "3-lista-abajo")
    }

    /// Un tutorial abierto: hoy, el de la Bandeja; desde 2.4, su historia, la guía y el último paso.
    func test_2_unTutorial() {
        let app = XCUIApplication()
        guard abrirTutoriales(app) else { return }
        let nueva = app.buttons["tutorial24_row_bandeja"]
        let fila = nueva.waitForExistence(timeout: 3) ? nueva : app.buttons["tutorial_row_inboxApproval"]
        scrollTo(app, fila)
        guard fila.waitForExistence(timeout: 5) else { return }
        fila.tap()
        capture(app, "4-tutorial-inicio")
        let siguiente = app.buttons.matching(NSPredicate(format: "label IN %@", ["Empezar", "Siguiente"])).firstMatch
        for paso in 5...8 where siguiente.waitForExistence(timeout: 4) {
            siguiente.tap()
            capture(app, "\(paso)-tutorial-paso")
        }
    }

    /// El del correo abre la guía de Integraciones; «Volver a ver las guías» dice que volverán a salir.
    func test_3_correoYGuias() {
        let app = XCUIApplication()
        guard abrirTutoriales(app) else { return }
        let correo = app.buttons["tutorial_row_guia_correos"]
        scrollTo(app, correo)
        guard correo.waitForExistence(timeout: 5) else { return }
        correo.tap()
        capture(app, "9-correo-guia")
        app.buttons["integracion_guia_exit"].firstMatch.tap()
        let reset = app.buttons["tutorial24_guides_reset"]
        scrollTo(app, reset)
        guard reset.waitForExistence(timeout: 5) else { return }
        reset.tap()
        capture(app, "10-guias-otra-vez")
    }

    /// La pantalla de inicio: un paso que se hace fuera de Yala.
    func test_4_pantallaDeInicio() {
        let app = XCUIApplication()
        guard abrirTutoriales(app) else { return }
        let fila = app.buttons["tutorial24_row_inicio"]
        scrollTo(app, fila)
        guard fila.waitForExistence(timeout: 5) else { return }
        fila.tap()
        let empezar = app.buttons["tutorial24_story_start"]
        guard empezar.waitForExistence(timeout: 5) else { return }
        empezar.tap()
        capture(app, "11-inicio-paso")
        for _ in 0..<3 where app.buttons["tutorial24_next"].waitForExistence(timeout: 3) {
            app.buttons["tutorial24_next"].tap()
        }
        capture(app, "12-inicio-hazlo")
    }

    /// El correo que lleva 2 días esperando: las tres causas y la confirmación de Gmail.
    func test_5_correoNoLlega() {
        let app = XCUIApplication()
        guard abrirTutoriales(app, extra: [Self.correoEsperaArgumento, Self.haceTresDias]) else { return }
        let correo = app.buttons["tutorial_row_guia_correos"]
        scrollTo(app, correo)
        capture(app, "13-correo-no-llega-fila")
        guard correo.waitForExistence(timeout: 5) else { return }
        correo.tap()
        capture(app, "14-correo-no-llega")
    }

    /// «Llévame ahí» de Tus gráficas: la guía de foco encima del Panel, con el nombre del tutorial, «x de n» y «Atrás».
    func test_6_guiaEncimaDelPanel() {
        let app = XCUIApplication()
        guard abrirTutoriales(app) else { return }
        let fila = app.buttons["tutorial24_row_graficas"]
        scrollTo(app, fila)
        guard fila.waitForExistence(timeout: 5) else { return }
        fila.tap()
        guard app.buttons["tutorial24_story_start"].waitForExistence(timeout: 5) else { return }
        app.buttons["tutorial24_story_start"].tap()
        let ir = app.buttons["tutorial24_do_go"]
        for _ in 0..<4 where !ir.exists { app.buttons["tutorial24_next"].tap() }
        guard ir.waitForExistence(timeout: 5) else { return }
        ir.tap()
        guard app.descendants(matching: .any)["place_guide_card"].waitForExistence(timeout: 15) else { return }
        capture(app, "15-guia-encima-1")
        app.buttons["place_guide_advance"].tap()
        capture(app, "16-guia-encima-2")
    }

    /// `UserDefaults` por argumento: la fecha desde la que espera el correo (`Tutorial24CorreoEspera.clave`).
    static let correoEsperaArgumento = "-tutorial24.correo.esperaDesde"
    static var haceTresDias: String {
        String(Int(Date().addingTimeInterval(-3 * 24 * 3600).timeIntervalSince1970))
    }
}
