//
//  VolverAProUITests.swift
//  YalaUITests
//
//  Lote P15 · «Volver a Pro» (opción A: con el precio y sin prueba). La página de Yala Pro de Ajustes y el momento de la
//  oferta, para quien ya estuvo en Pro y para quien nunca lo tuvo. El historial se finge con `-uitest-pro-history` y los
//  precios con `-uitest-fake-prices trial-used` (en `xcodebuild test` la tienda de pruebas no devuelve precios). Qué
//  historial da «ya estuvo» lo fijan `YalaTests/VolverAPro/` (lógica y sandbox de StoreKit).
//

import XCTest

final class VolverAProUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Las capturas del cierre se sacan también en el tema Claro: `TEST_RUNNER_YALA_THEME=1` (sin ella, el de fábrica).
    private func themeArguments() -> [String] {
        guard let theme = ProcessInfo.processInfo.environment["YALA_THEME"] else { return [] }
        return ["-userTheme", theme]
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openProPage(_ app: XCUIApplication) {
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        let row = app.buttons["profile_yala_pro"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No salió la fila «Yala Pro».")
        row.tap()
        XCTAssertTrue(app.buttons["pro_plan_yearly"].waitForExistence(timeout: 10), "La página de Pro no trae los planes.")
    }

    /// Quien ya estuvo y no tiene prueba: «Vuelve a Yala Pro», los precios y «Volver a Pro», sin la prueba.
    func test_returning_proPage_saysComeBack_withPrice_andNoTrial() {
        let app = XCUIApplication()
        app.launchForUITest(fakePricesTrialUsed: true, extraArguments: ["-uitest-pro-history", "returning"] + themeArguments())
        openProPage(app)
        XCTAssertTrue(app.staticTexts["pro_paywall_title_come_back"].exists, "No dice «Vuelve a Yala Pro».")
        XCTAssertEqual(app.buttons["subscription_cta"].label, "Volver a Pro")
        XCTAssertFalse(app.descendants(matching: .any)["pro_trial_timeline"].exists, "Opción A: sin prueba.")
        XCTAssertTrue(app.buttons["pro_plan_yearly"].label.contains("29.99"), "El plan no enseña su precio.")
        capture(app, "volver-a-pro-pagina")
    }

    /// Control: quien nunca tuvo Pro (y ya no tiene prueba) sigue viendo «Yala Pro» y «Suscribirse».
    func test_never_proPage_saysSubscribe() {
        let app = XCUIApplication()
        app.launchForUITest(fakePricesTrialUsed: true, extraArguments: ["-uitest-pro-history", "never"] + themeArguments())
        openProPage(app)
        XCTAssertTrue(app.staticTexts["pro_paywall_title"].exists, "Quien nunca tuvo Pro no debe ver «Vuelve».")
        XCTAssertFalse(app.staticTexts["pro_paywall_title_come_back"].exists)
        XCTAssertEqual(app.buttons["subscription_cta"].label, "Suscribirse")
        capture(app, "nunca-tuvo-pagina")
    }

    /// Control: un reembolso no es «ya estuvo».
    func test_refunded_proPage_saysSubscribe() {
        let app = XCUIApplication()
        app.launchForUITest(fakePricesTrialUsed: true, extraArguments: ["-uitest-pro-history", "refunded"] + themeArguments())
        openProPage(app)
        XCTAssertEqual(app.buttons["subscription_cta"].label, "Suscribirse")
    }

    /// El momento de la oferta invita a volver en vez de callar.
    func test_returning_offerMoment_invitesToComeBack() {
        let app = XCUIApplication()
        app.launchForUITest(trialOffer: true, fakePricesTrialUsed: true,
                            extraArguments: ["-uitest-pro-history", "returning"] + themeArguments())
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let cta = app.buttons["trial_offer_cta"]
        XCTAssertTrue(cta.waitForExistence(timeout: 15), "No salió la invitación a volver.")
        XCTAssertEqual(cta.label, "Volver a Pro")
        XCTAssertTrue(app.staticTexts["pro_paywall_title_come_back"].exists, "La invitación no dice «Vuelve a Yala Pro».")
        XCTAssertTrue(app.buttons["trial_offer_dismiss"].isHittable, "«Quizás después» tiene que verse sin bajar.")
        capture(app, "volver-a-pro-oferta")
    }
}
