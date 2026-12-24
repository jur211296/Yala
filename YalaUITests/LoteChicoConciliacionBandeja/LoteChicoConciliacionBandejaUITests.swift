//
//  LoteChicoConciliacionBandejaUITests.swift
//  YalaUITests
//
//  Card YAL-732. El aviso de signos al revés al conciliar una tarjeta (semilla `-uitest-conciliador signos`) y las capturas
//  de antes y después del lote: la conciliación, el gesto final de la Gota, «Empieza con tu último mes» sin tiempo y la
//  Bandeja vacía con la letra más grande. Las capturas salen con `TEST_RUNNER_CAPTURA_DIR` (y opcional
//  `TEST_RUNNER_CAPTURA_PREFIJO`); sin la carpeta se saltan.
//

import XCTest

final class LoteChicoConciliacionBandejaUITests: XCTestCase {

    private var carpeta: String?
    private var prefijo = "despues"
    private static let letraMasGrande = "UICTContentSizeCategoryAccessibilityXXXL"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        carpeta = env["CAPTURA_DIR"]
        prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    // MARK: - Andamio

    private func apariencia(oscuro: Bool) -> [String] {
        XCUIDevice.shared.appearance = oscuro ? .dark : .light
        return ["-userTheme", oscuro ? "2" : "1"]
    }

    private func modo(_ oscuro: Bool) -> String { oscuro ? "oscuro" : "claro" }

    private func guardar(_ captura: XCUIScreenshot, _ nombre: String) throws {
        guard let carpeta else { return }
        let url = URL(fileURLWithPath: carpeta)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try captura.pngRepresentation.write(to: url.appendingPathComponent("\(prefijo)-\(nombre).png"))
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Abre la hoja de «PRUEBA Visa» y su conciliador, y elige el PDF inventado.
    private func conciliarTarjeta(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", aiConsent: true,
                            extraArguments: ["-uitest-conciliador", "signos"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 10) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let tarjeta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "PRUEBA Visa.")).firstMatch
        var vueltas = 0
        while !tarjeta.exists && vueltas < 8 {
            primera.swipeLeft()
            vueltas += 1
        }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No hay tarjeta de «PRUEBA Visa».")
        tarjeta.tap()
        XCTAssertTrue(elemento(app, "account_detail_sheet").waitForExistence(timeout: 8))
        let fila = app.buttons["account_detail_reconcile"]
        vueltas = 0
        while !(fila.exists && fila.isHittable) && vueltas < 5 {
            app.swipeUp()
            vueltas += 1
        }
        fila.tap()
        XCTAssertTrue(elemento(app, "conciliador_setup_title").waitForExistence(timeout: 8))
        app.buttons["conciliador_pick_pdf"].tap()
        return app
    }

    private func abrirUltimoMes(_ perfil: String, extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, aiConsent: true,
                            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-importar24",
                                             "-uitest-importar24-lectura", perfil] + extra)
        XCTAssertTrue(app.staticTexts["importar24_root"].waitForExistence(timeout: 20))
        let seguir = app.buttons["importar24_next"]
        XCTAssertTrue(seguir.waitForExistence(timeout: 10))
        seguir.tap()
        XCTAssertTrue(app.staticTexts["importar24_read_note"].waitForExistence(timeout: 20), "La lectura no terminó.")
        return app
    }

    // MARK: - Casos

    /// Todo lo leído en la tarjeta entra como ingreso: el aviso sale antes de guardar y la fila sin nombre es «Transferencia».
    func test_tarjetaConLosSignosAlReves_avisa() {
        let app = conciliarTarjeta(extra: apariencia(oscuro: false))
        XCTAssertTrue(elemento(app, "conciliador_result_title").waitForExistence(timeout: 20))
        XCTAssertTrue(elemento(app, "conciliador_signos_aviso").waitForExistence(timeout: 3), "Falta el aviso de los signos.")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Transferencia"))
            .firstMatch.waitForExistence(timeout: 3), "La fila sin nombre no dice «Transferencia».")
    }

    // MARK: - Capturas

    func test_capturas_conciliar() throws {
        try XCTSkipIf(carpeta == nil, "Sin TEST_RUNNER_CAPTURA_DIR")
        for oscuro in [false, true] {
            let app = conciliarTarjeta(extra: apariencia(oscuro: oscuro))
            // El gesto final dura menos de un segundo: una ráfaga, y se elige a mano.
            var cuadro = 0
            while !elemento(app, "conciliador_result_title").exists && cuadro < 40 {
                if !oscuro { try guardar(XCUIScreen.main.screenshot(), String(format: "rafaga-%02d", cuadro)) }
                cuadro += 1
            }
            XCTAssertTrue(elemento(app, "conciliador_result_title").waitForExistence(timeout: 20))
            Thread.sleep(forTimeInterval: 1)
            try guardar(XCUIScreen.main.screenshot(), "conciliar-signos-\(modo(oscuro))")
        }
    }

    func test_capturas_ultimoMes() throws {
        try XCTSkipIf(carpeta == nil, "Sin TEST_RUNNER_CAPTURA_DIR")
        for (perfil, oscuro) in [("tiempo", false), ("tiempo", true), ("tiempoTodas", false)] {
            let app = abrirUltimoMes(perfil, extra: apariencia(oscuro: oscuro))
            Thread.sleep(forTimeInterval: 1.5)
            try guardar(app.screenshot(), "ultimo-mes-\(perfil)-\(modo(oscuro))")
        }
    }

    func test_capturas_bandeja() throws {
        try XCTSkipIf(carpeta == nil, "Sin TEST_RUNNER_CAPTURA_DIR")
        for (letra, conMascota, oscuro) in [(false, true, false), (false, true, true), (true, true, false), (true, true, true),
                                            (true, false, false), (true, false, true)] {
            var args = ["-uitest-inbox-empty"] + apariencia(oscuro: oscuro)
            if letra { args += ["-UIPreferredContentSizeCategoryName", Self.letraMasGrande] }
            if !conMascota { args += ["-mascotaVisible", "NO"] }
            let app = XCUIApplication()
            app.launchForUITest(deeplink: "inbox", extraArguments: args)
            XCTAssertTrue(app.buttons["inbox_filter_pending"].waitForExistence(timeout: 15), "No se abrió la Bandeja.")
            Thread.sleep(forTimeInterval: 8)
            let nombre = "bandeja-\(letra ? "letra-grande" : "normal")-\(conMascota ? "gota" : "sin-gota")-\(modo(oscuro))"
            try guardar(app.screenshot(), nombre)
            if letra {
                for vuelta in 1...3 {
                    app.swipeUp()
                    Thread.sleep(forTimeInterval: 0.6)
                    try guardar(app.screenshot(), "\(nombre)-\(vuelta)")
                }
            }
        }
    }
}
