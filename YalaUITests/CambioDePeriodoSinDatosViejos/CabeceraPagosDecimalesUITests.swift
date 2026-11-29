//
//  CabeceraPagosDecimalesUITests.swift
//  YalaUITests / CambioDePeriodoSinDatosViejos
//
//  La cabecera de Pagos planificados («Te falta pagar» y «Pagaste X de Y») salió en una corrida de capturas sin
//  decimales y en la siguiente con ellos. Las dos cifras siguen la preferencia «Decimales»: con las mismas preferencias,
//  la cabecera sale igual en cada pintada, en claro y en oscuro, y la cifra grande y la línea de debajo coinciden.
//
//  No fija la preferencia por argumento: mide la que tenga el simulador, que es justo lo que cambió entre corridas.
//

import XCTest

final class CabeceraPagosDecimalesUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    func test_theHeader_keepsOneDecimalsFormat_acrossPaintsAndThemes() {
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication()
        app.launchForUITest(pro: true)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openScheduledPaymentsList()

        let first = header(app)
        // La cifra lleva un importe y la línea, dos: o los tres con decimales o ninguno.
        let marks = Self.decimalMarks(first.pending)
        XCTAssertEqual(Self.decimalMarks(first.paidOf), marks * 2,
                       "La cifra («\(first.pending)») y «\(first.paidOf)» salen con decimales distintos.")

        // Otra pintada: a Presupuestos y de vuelta.
        app.buttons["planning_chip_budgets"].firstMatch.tap()
        app.openScheduledPaymentsList()
        XCTAssertEqual(header(app), first, "La cabecera cambió de formato al volver a pintarse.")

        // En oscuro, la misma cabecera.
        XCUIDevice.shared.appearance = .dark
        app.buttons["planning_chip_budgets"].firstMatch.tap()
        app.openScheduledPaymentsList()
        XCTAssertEqual(header(app), first, "En oscuro la cabecera salió con otro formato.")
    }

    private struct Header: Equatable {
        let pending: String
        let paidOf: String
    }

    private func header(_ app: XCUIApplication) -> Header {
        let pending = app.descendants(matching: .any)["scheduled_hero_pending"]
        let paidOf = app.descendants(matching: .any)["scheduled_hero_paid_of"]
        XCTAssertTrue(pending.waitForExistence(timeout: 10), "Falta la cifra de la cabecera.")
        XCTAssertTrue(paidOf.waitForExistence(timeout: 10), "Falta «Pagaste X de Y».")
        return Header(pending: pending.label, paidOf: paidOf.label)
    }

    /// Cuántos importes del texto terminan en separador + dos dígitos («.00», «,50»). Un separador de miles
    /// («2,793») lleva tres y no cuenta.
    private static func decimalMarks(_ text: String) -> Int {
        do {
            let pattern = try NSRegularExpression(pattern: "[.,]\\d{2}(?!\\d)")
            return pattern.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
        } catch {
            XCTFail("Patrón de decimales inválido: \(error)")
            return -1
        }
    }
}
