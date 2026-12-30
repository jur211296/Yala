//
//  LoteL28CapturasUITests.swift
//  YalaUITests
//
//  Capturas del lote L28 «Texto grande y VoiceOver», las mismas antes y después. No fija nada (eso lo hace
//  `LoteL28TextoGrandeUITests`). Se corre a mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>` y `TEST_RUNNER_CAPTURA_PREFIJO`;
//  sin la carpeta, se salta.
//
//  Cada pantalla se abre UNA vez y se captura en los dos tamaños: la prueba deja escrito el tamaño que quiere en
//  `<carpeta>/tamano-pedido` y quien la corre lo aplica con `simctl ui <udid> content_size` y borra el fichero. Sin nadie
//  al otro lado, a los 15 s sigue con el tamaño que haya.
//

import XCTest

final class LoteL28CapturasUITests: XCTestCase {

    private var folder = ""
    private var prefijo = "captura"
    private static let tamanos = [("xxl", "extra-extra-large"), ("ax5", "accessibility-extra-extra-extra-large")]

    override func setUpWithError() throws {
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["CAPTURA_DIR"] else { throw XCTSkip("Solo a mano, con TEST_RUNNER_CAPTURA_DIR.") }
        folder = dir
        prefijo = env["CAPTURA_PREFIJO"] ?? "captura"
        pideTamano("extra-extra-large")
    }

    // MARK: - YAL-79

    func test_yal79_datosViejosEnICloud() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", fakeAttestSupport: true, pendingICloudWipe: true)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        LoteL28Navegacion.abreDatosViejos(app)
        captura(app, "yal79-datos-viejos")
    }

    // MARK: - YAL-103

    func test_yal103_hojaDeVoz() {
        let app = XCUIApplication()
        LoteL28Navegacion.abreVoz(app)
        captura(app, "yal103-voz")
    }

    // MARK: - YAL-83

    /// Con el tamaño puesto al lanzar: cambiarlo con la guía abierta aparta el foco de la pantalla y la tarjeta se va.
    func test_yal83_guia() {
        for (corto, tamano) in Self.tamanos {
            pideTamano(tamano)
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "realista")
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            LoteL28Navegacion.abreGuiaDelFlujo(app)
            for paso in 1...3 {
                pausa(1.5)
                guarda("yal83-guia-\(paso)-\(corto)")
                let siguiente = app.buttons["coach_mark_primary"]
                guard paso < 3, siguiente.isHittable else { break }
                siguiente.tap()
            }
            app.terminate()
        }
    }

    func test_yal83_exitoSuscripcion() {
        let app = XCUIApplication()
        LoteL28Navegacion.compraDesdeLaVoz(app)
        captura(app, "yal83-exito-pro")
    }

    func test_yal83_exitoVarios() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.buttons["panel_inbox_button"].tap()
        let guardar = app.buttons["inbox_save_ready"]
        XCTAssertTrue(guardar.waitForExistence(timeout: 10))
        guardar.tap()
        let confirma = app.alerts.firstMatch.buttons["inbox_save_ready_confirm"].firstMatch
        XCTAssertTrue(confirma.waitForExistence(timeout: 5))
        confirma.tap()
        XCTAssertTrue(app.buttons["inbox_bulk_success_back"].waitForExistence(timeout: 10))
        captura(app, "yal83-exito-varios")
    }

    // MARK: - YAL-66

    func test_yal66_detallePago() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, scheduledSeedDay: 1)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.openScheduledPaymentsList()
        let fila = app.buttons["scheduled_payment_row"].firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10))
        fila.tap()
        let pausar = app.buttons["scheduled_detail_pause_button"]
        XCTAssertTrue(pausar.waitForExistence(timeout: 10))
        captura(app, "yal66-pago-ficha", a: pausar)
    }

    func test_yal66_detalleGastoDeGrupo() {
        let app = XCUIApplication()
        LoteL28Navegacion.abreGastoDeGrupo(app)
        let reparto = app.descendants(matching: .any)["group_expense_detail_breakdown"].firstMatch
        captura(app, "yal66-grupo-gasto", a: reparto)
    }

    func test_yal66_nuevoRegistro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        captura(app, "yal66-panel")
        pideTamano("extra-extra-large")
        app.openNewRecordFromFAB()
        XCTAssertTrue(app.textFields["new_transaction_amount"].waitForExistence(timeout: 10))
        captura(app, "yal66-nuevo-registro")
    }

    func test_yal66_exitoRegistro() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta", extraArguments: ["-uitest-transactions-saved", "5"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.openNewRecordFromFAB()
        let monto = app.textFields["new_transaction_amount"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10))
        monto.tap()
        monto.typeText("1249.5")
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        app.buttons["new_transaction_save"].tap()
        XCTAssertTrue(app.buttons["transaction_success_accept"].waitForExistence(timeout: 10))
        captura(app, "yal66-exito-registro")
    }

    func test_yal66_planificacion() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, deeplink: "budgets", budgetStates: true)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        pausa(2)
        captura(app, "yal66-planificacion")
    }

    // MARK: - Ayudas

    private func pausa(_ segundos: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: segundos)
    }

    private func pideTamano(_ tamano: String) {
        let url = URL(fileURLWithPath: folder).appendingPathComponent("tamano-pedido")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try tamano.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            return XCTFail("No se pudo pedir el tamaño: \(error)")
        }
        let limite = Date().addingTimeInterval(15)
        while FileManager.default.fileExists(atPath: url.path), Date() < limite { pausa(0.3) }
        pausa(1.5)
    }

    /// Captura en los dos tamaños. `a`: lo que debe quedar a la vista; se desplaza hasta ello.
    private func captura(_ app: XCUIApplication, _ nombre: String, a objetivo: XCUIElement? = nil) {
        for (corto, tamano) in Self.tamanos {
            pideTamano(tamano)
            if let objetivo {
                var arrastres = 0
                let alto = app.frame.height
                while arrastres < 10, !(objetivo.exists && objetivo.frame.minY > 0 && objetivo.frame.minY < alto * 0.75) {
                    let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                    desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                                withVelocity: .slow, thenHoldForDuration: 0.3)
                    arrastres += 1
                }
                pausa(0.5)
            }
            guarda("\(nombre)-\(corto)")
        }
    }

    private func guarda(_ nombre: String) {
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(prefijo)-\(nombre).png")
        do {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}

/// Los caminos del lote, compartidos por las capturas y las pruebas.
enum LoteL28Navegacion {

    /// La hoja que termina el borrado de los datos viejos de iCloud, en su «¿seguro?» (`LateICloudMirrorNoticeView`).
    static func abreDatosViejos(_ app: XCUIApplication) {
        app.openProfile()
        let fila = app.descendants(matching: .any)["storage_settings_row"].firstMatch
        desplaza(app, hasta: fila)
        fila.tap()
        let activar = app.descendants(matching: .any)["storage_migrate_button"].firstMatch
        XCTAssertTrue(activar.waitForExistence(timeout: 10), "No salió la tarjeta de la nube.")
        desplaza(app, hasta: activar)
        activar.tap()
        let terminar = app.buttons["storage_pending_icloud_wipe_finish"].firstMatch
        XCTAssertTrue(terminar.waitForExistence(timeout: 10), "No salió la hoja del borrado pendiente.")
        desplaza(app, hasta: terminar)
        terminar.tap()
        XCTAssertTrue(app.buttons["late_icloud_armed_finish_confirm_primary"].waitForExistence(timeout: 10),
                      "No se abrió la hoja de los datos viejos.")
    }

    /// La hoja de voz escuchando, con la onda y la frase de mentira.
    static func abreVoz(_ app: XCUIApplication, extra: [String] = []) {
        app.launchForUITest(pro: true, aiConsent: true,
                            extraArguments: ["-uitest-voice-result", "one", "-uitest-voice-live"] + extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.openVoiceEntryFromFAB()
        XCTAssertTrue(app.buttons["voice_done"].waitForExistence(timeout: 15), "La voz no abrió escuchando.")
    }

    /// La guía de tres pasos que sale justo después de crear el plan del Flujo de caja.
    static func abreGuiaDelFlujo(_ app: XCUIApplication) {
        app.openReport("flujoDeCaja")
        XCTAssertTrue(app.descendants(matching: .any)["cashflow_setup_view"].firstMatch.waitForExistence(timeout: 15))
        let crear = app.buttons["primary_button"]
        _ = crear.waitForExistence(timeout: 10)
        desplaza(app, hasta: crear)
        crear.tap()
        XCTAssertTrue(app.buttons["coach_mark_primary"].waitForExistence(timeout: 20), "La guía no salió tras crear el plan.")
    }

    static func compraDesdeLaVoz(_ app: XCUIApplication, extra: [String] = []) {
        app.launchForUITest(aiConsent: true, fakePrices: true, fakePurchase: true,
                            extraArguments: ["-uitest-voice-result", "one", "-uitest-free-trial-used"] + extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.openVoiceEntryFromFAB()
        let comprar = app.buttons["upgrade_prompt_cta"]
        XCTAssertTrue(comprar.waitForExistence(timeout: 10), "No salió «Función Pro».")
        desplaza(app, hasta: comprar)
        comprar.tap()
        XCTAssertTrue(app.buttons["subscription_success_continue"].waitForExistence(timeout: 15), "No salió la bienvenida a Pro.")
    }

    static func abreGastoDeGrupo(_ app: XCUIApplication, extra: [String] = []) {
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let lima = app.buttons.matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH 'Viaje a Lima'")).firstMatch
        _ = lima.waitForExistence(timeout: 10)
        desplaza(app, hasta: lima)
        XCTAssertTrue(lima.exists, "No apareció «Viaje a Lima».")
        lima.tap()
        let gasto = app.buttons["group_expense_row_Ceviche"]
        _ = gasto.waitForExistence(timeout: 10)
        desplaza(app, hasta: gasto)
        XCTAssertTrue(gasto.exists, "No apareció «Ceviche».")
        gasto.tap()
        XCTAssertTrue(app.buttons["group_expense_detail_edit"].waitForExistence(timeout: 10))
    }

    /// Arrastres cortos hasta dejar el elemento dentro de la franja central.
    static func desplaza(_ app: XCUIApplication, hasta elemento: XCUIElement) {
        var arrastres = 0
        while arrastres < 16 {
            if elemento.exists, elemento.frame.midY > app.frame.height * 0.12, elemento.frame.midY < app.frame.height * 0.85 { return }
            let sube = !elemento.exists || elemento.frame.midY >= app.frame.height * 0.85
            let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: sube ? 0.75 : 0.35))
            desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: sube ? 0.35 : 0.75)),
                        withVelocity: .slow, thenHoldForDuration: 0.2)
            arrastres += 1
        }
    }
}
