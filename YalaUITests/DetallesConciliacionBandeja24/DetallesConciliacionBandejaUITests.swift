//
//  DetallesConciliacionBandejaUITests.swift
//  YalaUITests
//
//  Los detalles de la conciliación y de la Bandeja (cards YAL-747 y YAL-759), con las semillas de siempre
//  (`ConciliadorSemillaUITest`, `Importar24SemillaUITest`): estados de cuenta INVENTADOS y sin IA.
//
//  Con `TEST_RUNNER_CAPTURA_DIR` cada caso deja además sus capturas (opcionales `TEST_RUNNER_CAPTURA_PREFIJO`,
//  `TEST_RUNNER_CAPTURA_TEXTO`, categoría de texto, y `TEST_RUNNER_CAPTURA_IDIOMA`, p. ej. `pt-BR`). Con
//  `TEST_RUNNER_CAPTURA_SOLO=1` no comprueba nada: sirve para el «antes».
//

import XCTest

final class DetallesConciliacionBandejaUITests: XCTestCase {

    private let entorno = ProcessInfo.processInfo.environment
    private var idioma: String { entorno["CAPTURA_IDIOMA"] ?? "es" }
    private var comprueba: Bool { entorno["CAPTURA_SOLO"] == nil }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Una tarjeta: las fechas del ciclo en la cabecera y, con nada marcado, un botón que no promete registrar uno.
    func test_tarjeta_cicloEnteroYBotonSinMarcar() {
        let app = conciliar("tarjeta", cuenta: "PRUEBA Visa.")
        captura(app, "1-tarjeta-resultado")
        if comprueba {
            let ciclo = app.staticTexts["conciliador_result_cycle"]
            XCTAssertTrue(ciclo.exists && ciclo.frame.width > 0, "Las fechas del ciclo van enteras en la cabecera.")
        }
        desmarcarTodo(app)
        captura(app, "2-tarjeta-nada-marcado")
        let registrar = app.buttons["conciliador_register"]
        XCTAssertTrue(registrar.exists)
        if comprueba {
            XCTAssertFalse(registrar.isEnabled)
            XCTAssertNil(registrar.label.rangeOfCharacter(from: .decimalDigits), "Con nada marcado dice «\(registrar.label)».")
        }
    }

    /// Con una categoría por elegir, el aviso no infla la barra de abajo por encima de un tercio de la pantalla.
    func test_avisoDeCategoria_laBarraNoSeComeLaLista() {
        let app = conciliar("datos", cuenta: "PRUEBA Sueldo.")
        captura(app, "3-aviso-categoria")
        // Con letra grande el mes va entero en la cabecera: junto a «Desmarcar todos» se cortaba (YAL-773).
        if comprueba, entorno["CAPTURA_TEXTO"] != nil {
            let mes = app.staticTexts["conciliador_result_cycle"]
            XCTAssertTrue(mes.exists && !mes.label.isEmpty, "El mes va entero en la cabecera.")
        }
        let aviso = app.staticTexts["conciliador_need_category"]
        let registrar = app.buttons["conciliador_register"]
        XCTAssertTrue(aviso.waitForExistence(timeout: 5), "La semilla trae un ingreso sin categoría.")
        XCTAssertTrue(registrar.exists)
        let barra = app.descendants(matching: .any)["conciliador_balance_bar"].firstMatch
        if comprueba, barra.exists {
            let alto = app.frame.maxY - min(barra.frame.minY, aviso.frame.minY)
            XCTAssertLessThanOrEqual(alto, app.frame.height / 3, "La barra ocupa \(alto) de \(app.frame.height).")
        }
    }

    /// Una compra en cuotas que la conciliación manda a la Bandeja se anuncia en su fila.
    func test_bandeja_laFilaDiceLasCuotas() {
        let app = conciliar("cuotas", cuenta: "PRUEBA Visa.")
        let bandeja = app.buttons["conciliador_to_inbox"]
        for _ in 0..<10 where !(bandeja.exists && bandeja.isHittable) { app.swipeUp() }
        bandeja.tap()
        let listo = app.buttons["conciliador_done"]
        XCTAssertTrue(listo.waitForExistence(timeout: 10))
        for _ in 0..<5 where !listo.isHittable { app.swipeUp() }
        listo.tap()
        let hoja = app.descendants(matching: .any)["account_detail_sheet"].firstMatch
        XCTAssertTrue(hoja.waitForExistence(timeout: 8))
        let entrada = app.buttons["panel_inbox_button"]
        for _ in 0..<4 where hoja.exists {
            app.swipeDown(velocity: .fast)
            _ = hoja.waitForNonExistence(timeout: 2)
        }
        XCTAssertTrue(entrada.waitForExistence(timeout: 8))
        entrada.tap()
        let fila = app.buttons["inbox_draft_row_Electro Andina"].firstMatch
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'inbox_draft_row_'"))
            .firstMatch.waitForExistence(timeout: 10))
        // La compra es de hace más de un mes: va al final de una lista que solo monta lo que se ve.
        for _ in 0..<10 where !fila.exists { app.swipeUp() }
        XCTAssertTrue(fila.exists, "La compra en cuotas no llegó a la Bandeja.")
        for _ in 0..<6 where fila.frame.maxY > app.frame.height * 0.85 { app.swipeUp(velocity: .slow) }
        captura(app, "4-bandeja-cuotas")
        if comprueba { XCTAssertTrue(fila.label.contains("12"), "La fila no dice las cuotas: «\(fila.label)».") }
    }

    /// «Empieza con tu último mes» con una página que no se lee: el paso hecho no sigue «Leyendo».
    func test_ultimoMes_elPasoHechoNoSigueLeyendo() {
        let app = lanzar(semilla: nil, extra: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-importar24",
                                                "-uitest-importar24-lectura", "parcial"])
        XCTAssertTrue(app.staticTexts["importar24_root"].waitForExistence(timeout: 20))
        let seguir = app.buttons["importar24_next"]
        XCTAssertTrue(seguir.waitForExistence(timeout: 10))
        seguir.tap()
        XCTAssertTrue(app.descendants(matching: .any)["importar24_progress_result"].waitForExistence(timeout: 20))
        captura(app, "5-ultimo-mes-parcial")
        let paginas = app.descendants(matching: .any)["importar24_progress_pages"].firstMatch
        XCTAssertTrue(paginas.exists)
        if comprueba { XCTAssertTrue(paginas.label.contains("2"), "Tenía que decir 2 de 3: «\(paginas.label)».") }
    }

    /// Las 'despesas' del grupo en portugués. Solo captura: el texto lo fija `DetallesConciliacionBandeja24Tests`.
    func test_capturas_mascotaDelGrupo() throws {
        try XCTSkipIf(entorno["CAPTURA_DIR"] == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        let app = lanzar(semilla: "grupos", deeplink: "groups")
        let tarjeta = app.descendants(matching: .any).matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Viaje a Cusco")).firstMatch
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 15))
        for _ in 0..<5 where !tarjeta.isHittable { app.swipeUp(velocity: .slow) }
        tarjeta.tap()
        XCTAssertTrue(app.descendants(matching: .any)["group_mascota_gastos"].firstMatch.waitForExistence(timeout: 10))
        captura(app, "6-mascota-grupo")
    }

    // MARK: - Andamio

    private func lanzar(semilla: String?, deeplink: String? = nil, extra: [String]) -> XCUIApplication {
        var args = extra + ["-userTheme", "1"]
        if let texto = entorno["CAPTURA_TEXTO"] { args += ["-UIPreferredContentSizeCategoryName", texto] }
        let app = XCUIApplication()
        app.launchForUITest(pro: semilla != nil, seed: semilla, deeplink: deeplink, aiConsent: true,
                            appleLanguages: "(\(idioma))", appleLocale: idioma == "es" ? "es_PE" : "pt_BR",
                            extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        return app
    }

    private func lanzar(semilla: String?, deeplink: String? = nil) -> XCUIApplication {
        lanzar(semilla: semilla, deeplink: deeplink, extra: [])
    }

    private func conciliar(_ perfil: String, cuenta: String) -> XCUIApplication {
        let app = lanzar(semilla: "minimal", extra: ["-uitest-conciliador", perfil])
        let primera = app.buttons["panel_account_card_0"]
        if !primera.waitForExistence(timeout: 15) { app.buttons["panel_panorama_header"].tap() }
        XCTAssertTrue(primera.waitForExistence(timeout: 5), "No apareció la primera tarjeta.")
        let tarjeta = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", cuenta)).firstMatch
        for _ in 0..<8 where !tarjeta.exists { primera.swipeLeft() }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No hay tarjeta de «\(cuenta)».")
        tarjeta.tap()
        let fila = app.buttons["account_detail_reconcile"]
        XCTAssertTrue(fila.waitForExistence(timeout: 8))
        for _ in 0..<5 where !fila.isHittable { app.swipeUp() }
        fila.tap()
        let pdf = app.buttons["conciliador_pick_pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 8))
        for _ in 0..<5 where !pdf.isHittable { app.swipeUp() }
        pdf.tap()
        XCTAssertTrue(app.staticTexts["conciliador_result_title"].waitForExistence(timeout: 25))
        return app
    }

    /// «Marcar todos» y «Quitar todos» son el mismo botón: se toca hasta que no queda nada marcado.
    private func desmarcarTodo(_ app: XCUIApplication) {
        let todos = app.buttons["conciliador_toggle_all"]
        let bandeja = app.buttons["conciliador_to_inbox"]
        for _ in 0..<2 where bandeja.isEnabled { todos.tap() }
        XCTAssertFalse(bandeja.isEnabled, "Quedó algo marcado.")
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
