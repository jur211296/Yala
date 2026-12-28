//
//  OfertasProUITests.swift
//  YalaUITests
//
//  Ofertas de Yala Pro (YAL-42): la banda y el aviso salen para quien corresponde y no para quien nunca tuvo Pro. Precios y
//  campaña de mentira (`-uitest-fake-prices`, `-uitest-pro-campaign`): ni App Store ni gateway.
//

import XCTest

final class OfertasProUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func abrirPagina(_ app: XCUIApplication) {
        app.openProfile()
        let fila = app.buttons["profile_yala_pro"]
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "No salió la fila «Yala Pro».")
        fila.tap()
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    /// Ya estuvo: aviso en el Panel con su fecha, que lleva a la página con la banda, el mismo botón y el enlace del código.
    func test_yaEstuvo_avisoYBanda() {
        let app = XCUIApplication()
        app.launchForUITest(fakePricesTrialUsed: true, extraArguments: [
            "-uitest-pro-history", "returning", "-uitest-pro-campaign", "anual"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente")
        let aviso = app.buttons["pro_banner_cta"]
        XCTAssertTrue(aviso.waitForExistence(timeout: 10), "No salió el aviso del Panel.")
        XCTAssertEqual(aviso.label, "Ver la oferta")
        XCTAssertTrue(app.staticTexts["Vuelve a Pro: primer año a $19.99"].exists, "El aviso no dice el precio.")
        aviso.tap()

        let banda = elemento(app, "pro_offer_band")
        XCTAssertTrue(banda.waitForExistence(timeout: 10), "La página no lleva la banda.")
        XCTAssertTrue(banda.label.contains("Oferta de Año Nuevo · hasta el"), banda.label)
        XCTAssertTrue(app.staticTexts["pro_paywall_title_come_back"].exists, "El título tiene que seguir siendo «Vuelve a Yala Pro».")
        XCTAssertEqual(app.buttons["subscription_cta"].label, "Volver a Pro")
        XCTAssertTrue(elemento(app, "paywall_hoy_pagas").label.contains("$19.99"), "«Hoy pagas» no lleva la oferta.")
        XCTAssertTrue(app.buttons["subscription_redeem_code"].exists, "Falta «¿Tienes un código?».")
    }

    /// Nunca tuvo Pro, con la misma campaña vigente: ni aviso ni banda, y su mes gratis de siempre.
    func test_nuncaTuvo_soloElMesGratis() {
        let app = XCUIApplication()
        app.launchForUITest(fakePrices: true, extraArguments: ["-uitest-pro-campaign", "anual"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente")
        XCTAssertFalse(elemento(app, "pro_banner_offer_chip").waitForExistence(timeout: 3), "El aviso de campaña no es para esta persona.")
        abrirPagina(app)
        XCTAssertTrue(app.buttons["subscription_cta"].waitForExistence(timeout: 10), "No salió la página de Pro.")
        XCTAssertFalse(elemento(app, "pro_offer_band").exists, "La banda no es para quien nunca tuvo Pro.")
        XCTAssertEqual(app.buttons["subscription_cta"].label, "Empezar mi mes gratis")
        XCTAssertTrue(app.buttons["subscription_redeem_code"].exists, "Falta «¿Tienes un código?».")
    }

    /// Pro hoy: con el mensual, pasar al anual; con el anual, nada.
    func test_proHoy_soloElMensualVeLaOferta() {
        for (plan, sale) in [("monthly", true), ("yearly", false)] {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, fakePricesTrialUsed: true, proPlan: plan,
                                extraArguments: ["-uitest-pro-campaign", "anual"])
            XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente")
            abrirPagina(app)
            XCTAssertTrue(elemento(app, "subscription_plan_card").waitForExistence(timeout: 10), "No salió el plan (\(plan)).")
            XCTAssertEqual(app.buttons["pro_offer_yearly_cta"].exists, sale, "Oferta del anual con el plan \(plan).")
        }
    }
}
