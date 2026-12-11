//
//  PresupuestosIACapturasUITests.swift
//  YalaUITests
//
//  Solo capturas para el informe del lote 3 (no afirma nada nuevo): corre únicamente con
//  `TEST_RUNNER_YALA_CAPTURAS=1`, y guarda cada pantalla como adjunto del `.xcresult`. Datos inventados por la semilla.
//

import XCTest

final class PresupuestosIACapturasUITests: XCTestCase {

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["YALA_CAPTURAS"] != nil, "Solo para capturas.")
        continueAfterFailure = true
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    private func lanzar(_ escenario: String, pro: Bool = true, deeplink: String = "budgets", oscuro: Bool = false,
                        ax5: Bool = false) -> XCUIApplication {
        XCUIDevice.shared.appearance = oscuro ? .dark : .light
        let app = XCUIApplication()
        var extra = ["-uitest-presupuestos-ia", escenario, "-uitest-insights-ai-consent"]
        if ax5 { extra += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launchForUITest(pro: pro, seed: nil, deeplink: deeplink, extraArguments: extra)
        _ = app.waitForUITestReady()
        return app
    }

    private func foto(_ nombre: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = nombre
        a.lifetime = .keepAlways
        add(a)
    }

    private func detalle(_ app: XCUIApplication, esperar id: String) {
        let fila = app.buttons["budget_row_Comida fuera"].firstMatch
        _ = fila.waitForExistence(timeout: 15)
        fila.tap()
        _ = app.descendants(matching: .any)[id].firstMatch.waitForExistence(timeout: 15)
        sleep(1)
    }

    private func paraTi(_ app: XCUIApplication, esperar id: String) {
        let e = app.buttons["presupuestosIA_paraTi_entrada"].firstMatch
        _ = e.waitForExistence(timeout: 15)
        e.tap()
        _ = app.descendants(matching: .any)[id].firstMatch.waitForExistence(timeout: 15)
        sleep(1)
    }

    func test_capturas() {
        var app = lanzar("sugerencia")
        _ = app.buttons["presupuestosIA_paraTi_entrada"].firstMatch.waitForExistence(timeout: 15)
        sleep(1)
        foto("01-lista-con-entrada")
        detalle(app, esperar: "presupuestosIA_sugerencia")
        foto("02-tarjeta-sugerencia")

        app = lanzar("sugerencia", oscuro: true)
        detalle(app, esperar: "presupuestosIA_sugerencia")
        foto("03-tarjeta-sugerencia-oscuro")

        app = lanzar("sugerencia", ax5: true)
        detalle(app, esperar: "presupuestosIA_sugerencia")
        foto("04-tarjeta-sugerencia-ax5")

        app = lanzar("error-ia")
        detalle(app, esperar: "presupuestosIA_noDisponible")
        foto("05-tarjeta-error-ia")

        app = lanzar("sin-pro", pro: false)
        detalle(app, esperar: "presupuestosIA_calculo")
        foto("06-tarjeta-sin-pro")

        app = lanzar("para-ti")
        paraTi(app, esperar: "presupuestosIA_paraTi_aplicar")
        foto("07-para-ti-datos")

        app = lanzar("para-ti", oscuro: true)
        paraTi(app, esperar: "presupuestosIA_paraTi_aplicar")
        foto("08-para-ti-oscuro")

        app = lanzar("un-mes")
        paraTi(app, esperar: "presupuestosIA_paraTi_unMes")
        foto("09-para-ti-un-mes")

        app = lanzar("vacio")
        paraTi(app, esperar: "presupuestosIA_paraTi_vacio")
        foto("10-para-ti-vacio")

        app = lanzar("sin-pro", pro: false)
        paraTi(app, esperar: "presupuestosIA_paraTi_pro")
        foto("11-para-ti-sin-pro")

        app = lanzar("sugerencia", deeplink: "inbox")
        _ = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Comida fuera'")).firstMatch
            .waitForExistence(timeout: 15)
        sleep(1)
        foto("12-bandeja-aviso")

        app = lanzar("sugerencia")
        _ = app.openProfile()
        app.openSettingsSection("profile_notifications")
        let t = app.switches["presupuestosIA_avisosInteligentes"].firstMatch
        for _ in 0..<8 where !(t.exists && t.isHittable) { app.swipeUp() }
        sleep(1)
        foto("13-ajustes-avisos-inteligentes")
    }
}
