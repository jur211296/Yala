//
//  PrimerosPasosAvisoNegadoUITests.swift
//  YalaUITests
//
//  Bug del QA guiado de la 2.3 (build 13): con las notificaciones de Yala apagadas, elegir que te avisen del presupuesto
//  en Primeros pasos no decía nada y el aviso no iba a llegar. Ahora sale la alerta de los pagos planificados
//  («Activa las notificaciones» con «Ir a Configuración») y, al cerrarla, el flujo sigue en su pregunta siguiente.
//  `-uitest-notifications-denied` da el permiso por negado (el simulador no deja negarlo desde fuera).
//

import XCTest

final class PrimerosPasosAvisoNegadoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func tapWhenSettled(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10,
                                file: StaticString = #filePath, line: UInt = #line) {
        let target = element(app, id)
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "No apareció «\(id)».", file: file, line: line)
        _ = app.waitForSettledLayout(of: target)
        target.tap()
    }

    /// Llega a «¿Te aviso?» del primer presupuesto.
    private func openBudgetAlertQuestion(denied: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var extra = ["-uitest-fresh-install", "-uitest-show-setup-deck"]
        if denied { extra.append("-uitest-notifications-denied") }
        app.launchForUITest(seed: "cuenta-con-movimientos", extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap no completó.")
        tapWhenSettled(app, "setup_deck_current")
        tapWhenSettled(app, "first_budget_start")
        tapWhenSettled(app, "first_budget_scope_all")
        tapWhenSettled(app, "first_budget_period_monthly")
        tapWhenSettled(app, "first_budget_limit")
        element(app, "first_budget_limit").typeText("600")
        tapWhenSettled(app, "first_budget_limit_send")
        tapWhenSettled(app, "first_budget_name_yes")
        XCTAssertTrue(element(app, "first_budget_alert_100").waitForExistence(timeout: 10))
        return app
    }

    func test_budgetReminder_withNotificationsDenied_showsTheSettingsAlert_thenContinues() {
        let app = openBudgetAlertQuestion(denied: true)
        tapWhenSettled(app, "first_budget_alert_100")

        let alert = app.alerts["Activa las notificaciones"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10),
                      "Con las notificaciones negadas, pedir un aviso tiene que decirlo y llevar a Configuración.")
        XCTAssertTrue(alert.buttons.count >= 2, "La alerta lleva «Ir a Configuración» y «Cancelar».")
        attach(app, "aviso-negado-alerta")
        alert.buttons.element(boundBy: alert.buttons.count - 1).tap()

        XCTAssertTrue(element(app, "first_budget_panel_yes").waitForExistence(timeout: 10),
                      "Al cerrar la alerta, el flujo sigue en la pregunta del Panel.")
        attach(app, "aviso-negado-sigue")
    }

    /// Control: con las notificaciones permitidas no sale ninguna alerta y el flujo sigue en el acto.
    func test_budgetReminder_withNotificationsAllowed_continuesWithoutAlert() {
        let app = openBudgetAlertQuestion(denied: false)
        tapWhenSettled(app, "first_budget_alert_100")
        XCTAssertTrue(element(app, "first_budget_panel_yes").waitForExistence(timeout: 10))
        XCTAssertFalse(app.alerts["Activa las notificaciones"].exists)
    }
}
