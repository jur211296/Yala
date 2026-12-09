//
//  ArreglosFinde23TextosCapturasUITests.swift
//  YalaUITests
//
//  Capturas del antes y el después del lote «Arreglos 2.3 (3 de 3)». Solo guardan imágenes y no afirman nada del arreglo,
//  para poder correr igual sobre la base (el antes) y sobre la rama (el después). Sin `YALA_CAPTURE_DIR` se saltan.
//  El prefijo del nombre va en `YALA_CAPTURE_PREFIX` («antes» o «despues»).
//

import XCTest

final class ArreglosFinde23TextosCapturasUITests: XCTestCase {
    private var dir: String? { ProcessInfo.processInfo.environment["YALA_CAPTURE_DIR"].flatMap { $0.isEmpty ? nil : $0 } }
    private var prefix: String { ProcessInfo.processInfo.environment["YALA_CAPTURE_PREFIX"] ?? "despues" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard dir != nil else { throw XCTSkip("Solo con YALA_CAPTURE_DIR.") }
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = app.screenshot()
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

    private func scrollTo(_ app: XCUIApplication, _ element: XCUIElement, max: Int = 10) {
        var n = 0
        while !(element.exists && element.isHittable) && n < max { app.swipeUp(); n += 1 }
    }

    func test_1_ajustesYBarraConYalaEnIngles() {
        let app = XCUIApplication()
        app.launchForUITest()
        _ = app.waitForUITestReady()
        app.openProfile()
        app.openSettingsSection("profile_personalization")
        let row = app.buttons["personalization_row_app_language"]
        guard row.waitForExistence(timeout: 10) else { return }
        row.tap()
        let english = app.buttons["app_language_option_en"]
        guard english.waitForExistence(timeout: 10) else { return }
        english.tap()
        _ = english.waitForNonExistence(timeout: 10)
        let back = app.buttons.matching(NSPredicate(format: "label IN %@", ["Back", "Atrás"])).firstMatch
        if back.waitForExistence(timeout: 15) { back.tap() }
        let siri = app.buttons["profile_integraciones"]  // Integraciones 2.4: la fila de Siri pasó a Integraciones.
        scrollTo(app, siri)
        sleep(1)
        capture(app, "1-ajustes-ingles")
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Close", "Cerrar"])).firstMatch
        for _ in 0..<10 where !close.exists { app.swipeDown() }
        if close.waitForExistence(timeout: 5) { close.tap() }
        sleep(2)
        capture(app, "2-barra-ingles")
    }

    func test_2_bienvenidaConICloudYSesionVieja() {
        let app = XCUIApplication()
        app.launchForUITest(reset: true, skipOnboarding: false, seed: nil, extraArguments: ["-uitest-fake-cloud-session"])
        let iCloud = app.buttons["welcome_access_icloud"]
        guard iCloud.waitForExistence(timeout: 60) else { return }
        iCloud.tap()
        let field = app.textFields["welcome_chat_name_field"]
        let proposed = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "welcome_chat_name")).firstMatch
        _ = field.waitForExistence(timeout: 20) || proposed.waitForExistence(timeout: 5)
        sleep(2)
        capture(app, "3-bienvenida-icloud")
    }

    func test_3_tutoriales() {
        let app = XCUIApplication()
        app.launchForUITest()
        _ = app.waitForUITestReady()
        app.openProfile()
        let help = app.buttons["profile_help_tutorials"]
        scrollTo(app, help)
        guard help.waitForExistence(timeout: 5) else { return }
        help.tap()
        let inbox = app.buttons["tutorial_row_inboxApproval"]
        scrollTo(app, inbox)
        sleep(1)
        capture(app, "4-tutoriales-lista")
        for (row, name) in [("tutorial_row_createFavorites", "5-tutorial-favoritos"),
                            ("tutorial_row_createScheduledPayments", "6-tutorial-pagos")] {
            let element = app.buttons[row]
            for _ in 0..<10 where !(element.exists && element.isHittable) { app.swipeDown() }
            scrollTo(app, element)
            guard element.waitForExistence(timeout: 5) else { continue }
            element.tap()
            // Intro → pasos: «Empezar» y luego los «Siguiente» hasta el paso que cambió.
            let start = app.buttons.matching(NSPredicate(format: "label IN %@", ["Empezar", "Siguiente"])).firstMatch
            let taps = row.contains("Favorites") ? 1 : 4
            for _ in 0..<taps where start.waitForExistence(timeout: 5) { start.tap(); sleep(1) }
            capture(app, name)
            let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cerrar", "Atrás"])).firstMatch
            if close.waitForExistence(timeout: 3) { close.tap() }
            sleep(1)
        }
    }

    func test_4_permisoDeYalaIAConCuentaEnLaNube() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-ai-cloud-explore", "-uitest-fake-cloud-session", "-uitest-pro"])
        _ = app.waitForUITestReady()
        guard app.openYalaAIFromFAB() else { return }  // Yala IA, en la hoja del «+»
        let next = app.buttons["yala_ai_onboarding_continue"]
        for _ in 0..<3 where next.waitForExistence(timeout: 5) { next.tap(); sleep(1) }
        _ = app.buttons["yala_ai_onboarding_accept"].waitForExistence(timeout: 5)
        capture(app, "7-yala-ia-antes-de-empezar")
        app.swipeUp()
        sleep(1)
        capture(app, "8-yala-ia-antes-de-empezar-abajo")
    }

    func test_5_gmailPasosDosYTres() {
        // Integraciones 2.4 (parte 2): la guía de un paso por pantalla; agregar la dirección es el paso 5 (índice 4) y
        // confirmar, el 6 (índice 5).
        for (progress, name) in [("4", "9-gmail-paso-2"), ("5", "10-gmail-paso-3")] {
            let app = XCUIApplication()
            app.launchForUITest(extraArguments: ["-uitest-bank-email", "-stepGuide.progress.bankEmailGmail", progress])
            _ = app.waitForUITestReady()
            app.openIntegracionGuide("correos")
            guard app.descendants(matching: .any)["integracion_guia_correos"].firstMatch.waitForExistence(timeout: 10)
            else { return }
            sleep(2)
            let action = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "integracion_guia_fac_")).firstMatch
            scrollTo(app, action, max: 4)
            capture(app, name)
            app.swipeUp()
            sleep(1)
            capture(app, name + "-abajo")
            app.terminate()
        }
    }

    func test_6_esqueletoDelPanel() {
        for (args, name) in [(["-uitest-skeleton-had-data", "-uitest-panel-skeleton-hold"], "11-esqueleto-con-datos"),
                             (["-uitest-panel-skeleton-hold"], "12-esqueleto-sin-datos")] {
            let app = XCUIApplication()
            app.launchForUITest(seed: nil, extraArguments: args)
            _ = app.buttons["profile_avatar"].waitForExistence(timeout: 30)
            sleep(2)
            capture(app, name)
            app.terminate()
        }
    }
}
