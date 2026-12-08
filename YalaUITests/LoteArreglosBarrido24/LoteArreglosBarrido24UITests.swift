//
//  LoteArreglosBarrido24UITests.swift
//  YalaUITests
//
//  Lote de arreglos pequeños del barrido final de 2.3.1, para 2.4 (7-dic-2026).
//   - H3 (determinista): sin nombre propio, el título del Panel al bajar no dice «Usuario» en inglés.
//   - H2 y H3 (capturas): conductor que deja PNG en `CAPTURAS_OUT` para el antes y el después. Sin esa variable se salta
//     (molde de `FlujoPartidaMotivoCapturasUITests`): las capturas no son una prueba.
//

import XCTest

final class LoteArreglosBarrido24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Sin nombre propio («Usuario», el de la semilla), en inglés el título del Panel al bajar es «Panel», no
    /// «Usuario's Panel».
    func test_panelSinNombre_enIngles_elTituloNoDiceUsuario() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", appleLanguages: "(en)", appleLocale: "en_US")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap no completó.")
        XCTAssertTrue(app.waitForRootNavigation(timeout: 15))
        for _ in 0..<3 { app.swipeUp(velocity: .fast) }
        let barra = app.navigationBars.firstMatch
        XCTAssertTrue(barra.waitForExistence(timeout: 5))
        let conUsuario = barra.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Usuario")).firstMatch
        let titulo = barra.staticTexts["Panel"]
        XCTAssertTrue(titulo.waitForExistence(timeout: 5),
                      "Al bajar, el título del Panel no es «Panel»: \(barra.staticTexts.allElementsBoundByIndex.map(\.label))")
        XCTAssertFalse(conUsuario.exists, "El título del Panel sigue diciendo «Usuario»: «\(conUsuario.label)».")
    }
}

/// Conductor de capturas: no afirma nada de producto. Variables (con prefijo `TEST_RUNNER_` en xcodebuild):
/// `CAPTURAS_OUT` (carpeta), `CAPTURAS_PREFIJO` (p. ej. «despues-se»).
final class LoteArreglosBarrido24CapturasUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard let out = env["CAPTURAS_OUT"], !out.isEmpty else { throw XCTSkip("sin CAPTURAS_OUT: solo capturas") }
        try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        XCUIDevice.shared.appearance = .light
    }

    private func foto(_ nombre: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let prefijo = env["CAPTURAS_PREFIJO"] ?? "despues"
        let url = URL(fileURLWithPath: env["CAPTURAS_OUT"] ?? NSTemporaryDirectory())
            .appendingPathComponent("\(prefijo)-\(nombre).png")
        do {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar la captura \(nombre): \(error)")
        }
    }

    private func lanzar(seed: String, idioma: String = "(es)", locale: String = XCUIApplication.uiTestLocaleIdentifier,
                        texto: String? = nil) {
        app = XCUIApplication()
        var extra: [String] = []
        if let texto { extra += ["-UIPreferredContentSizeCategoryName", texto] }
        app.launchForUITest(seed: seed, appleLanguages: idioma, appleLocale: locale, extraArguments: extra)
        _ = app.waitForUITestReady(timeout: 120)
        _ = app.waitForRootNavigation(timeout: 15)
    }

    private let maximo = "UICTContentSizeCategoryAccessibilityXXXL"

    /// Con la semilla `realista` Reportes está en la barra y no en «Más»: por la pestaña y su chip.
    private func abrirFlujoDeCaja() {
        let pestana = app.tabEntry(.reports)
        if pestana.waitForExistence(timeout: 8) { pestana.tap() }
        let chip = app.buttons["report_chip_flujoDeCaja"]
        // Ya elegido puede quedar fuera de la pantalla con la letra máxima (y entonces no se puede tocar).
        if chip.waitForExistence(timeout: 5), !chip.isSelected { chip.tap() }
    }

    func test_c1_flujoDeCaja_textoMaximo() {
        lanzar(seed: "realista", texto: maximo)
        abrirFlujoDeCaja()
        foto("flujo-ax-max-1")
        for _ in 0..<2 { app.swipeUp() }
        foto("flujo-ax-max-2")
        for _ in 0..<3 { app.swipeUp() }
        foto("flujo-ax-max-3")
    }

    func test_c2_flujoDeCaja_textoNormal() {
        lanzar(seed: "realista")
        abrirFlujoDeCaja()
        foto("flujo-normal-1")
        for _ in 0..<2 { app.swipeUp() }
        foto("flujo-normal-2")
    }

    func test_c3_flujoDeCaja_textoXXL() {
        lanzar(seed: "realista", texto: "UICTContentSizeCategoryXXXL")
        abrirFlujoDeCaja()
        for _ in 0..<1 { app.swipeUp() }
        foto("flujo-xxl")
    }

    func test_c4_presupuestos_textoMaximo() {
        lanzar(seed: "realista", texto: maximo)
        app.selectTab(.planning)
        let chip = app.buttons["planning_chip_budgets"]
        if chip.waitForExistence(timeout: 8) { chip.tap() }
        foto("presupuestos-ax-max")
        app.swipeUp()
        foto("presupuestos-ax-max-2")
    }

    func test_c5_presupuestos_textoNormal() {
        lanzar(seed: "realista")
        app.selectTab(.planning)
        let chip = app.buttons["planning_chip_budgets"]
        if chip.waitForExistence(timeout: 8) { chip.tap() }
        foto("presupuestos-normal")
    }

    func test_c6_panel_titulo_en_ja_ptBR() {
        for (idioma, locale, nombre) in [("(en)", "en_US", "en"), ("(ja)", "ja_JP", "ja"), ("(pt-BR)", "pt_BR", "pt-br")] {
            lanzar(seed: "minimal", idioma: idioma, locale: locale)
            for _ in 0..<3 { app.swipeUp(velocity: .fast) }
            foto("panel-titulo-\(nombre)")
            app.terminate()
        }
    }
}
