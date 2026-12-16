//
//  BandejaIAAvisoUITests.swift
//  YalaUITests
//
//  Aviso de la Bandeja para aceptar el permiso de IA (opción A de Jürgen del 4-dic-2026). Con la capa de IA liviana
//  encendida (`-uitest-bandeja-ia`) y sin el permiso, sale arriba de la Bandeja; la X lo cierra y no vuelve al relanzar
//  (30 días); con el permiso (`-uitest-ai-consent`) no sale. Deja capturas.
//

import XCTest

final class BandejaIAAvisoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// `0` deja el cierre de fábrica (la fecha del cierre sobrevive a `-uitest-reset`).
    private let freshNotice = ["-uitest-bandeja-ia", "-bandejaIAAviso.dismissedAt", "0"]

    private func attachScreenshot(_ name: String, of app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func openInbox(_ app: XCUIApplication) {
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let inboxButton = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inboxButton.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja en el Panel.")
        inboxButton.tap()
        XCTAssertTrue(app.buttons["inbox_filter_pending"].waitForExistence(timeout: 10), "No se abrió la Bandeja.")
    }

    private func notice(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["inbox_ai_notice"].firstMatch
    }

    func test_sinPermiso_saleElAviso_seCierra_yNoVuelveAlRelanzar() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: freshNotice)
        openInbox(app)
        XCTAssertTrue(notice(app).waitForExistence(timeout: 5), "Con la capa encendida y sin permiso, falta el aviso.")
        XCTAssertTrue(app.buttons["inbox_ai_notice_activate"].exists, "El aviso no ofrece activar la IA.")
        attachScreenshot("aviso-ia-visible", of: app)

        app.buttons["inbox_ai_notice_dismiss"].tap()
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 5), "La X no cerró el aviso.")
        attachScreenshot("aviso-ia-cerrado", of: app)

        // Relanzar sin borrar nada y sin el argumento que lo deja de fábrica: el cierre manda durante 30 días.
        app.terminate()
        app.launchForUITest(reset: false, extraArguments: ["-uitest-bandeja-ia"])
        openInbox(app)
        XCTAssertTrue(app.buttons["inbox_filter_pending"].exists, "control: la Bandeja está a la vista")
        XCTAssertFalse(notice(app).waitForExistence(timeout: 3), "El aviso volvió antes de 30 días.")
    }

    func test_activar_abreElPermisoDeSiempre() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: freshNotice)
        openInbox(app)
        XCTAssertTrue(notice(app).waitForExistence(timeout: 5), "Falta el aviso.")
        app.buttons["inbox_ai_notice_activate"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "«Activar la IA» no abrió el permiso de IA.")
        attachScreenshot("aviso-ia-permiso", of: app)
        alert.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(notice(app).waitForNonExistence(timeout: 5), "Con el permiso aceptado, el aviso sigue.")
    }

    func test_conPermiso_noSaleElAviso() {
        let app = XCUIApplication()
        app.launchForUITest(aiConsent: true, extraArguments: freshNotice)
        openInbox(app)
        XCTAssertTrue(app.buttons["inbox_filter_pending"].exists, "control: la Bandeja está a la vista")
        XCTAssertFalse(notice(app).waitForExistence(timeout: 3), "Con el permiso vigente no debe salir el aviso.")
        attachScreenshot("aviso-ia-con-permiso", of: app)
    }
}
