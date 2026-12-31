//
//  PresupuestoRestaDevolucionesUITests.swift
//  YalaUITests
//
//  El detalle de un presupuesto con una devolución dice lo que de verdad se gastó (YAL-915, 31-dic-2026): con 276 y 100
//  gastados y 85 devueltos, S/ 291 y no S/ 461. Semilla `-uitest-seed-budget-refund`. Scheme Yala Dev.
//

import XCTest

final class PresupuestoRestaDevolucionesUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_elDetalle_restaLoDevuelto() {
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true, seed: "minimal", deeplink: "budgets", extraArguments: ["-uitest-seed-budget-refund"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        // Por la fila y no por `budgetAlertTap`: un argumento de arranque con tilde no llega bien a la app desde XCUITest.
        let fila = app.buttons["budget_row_QA devolución"]
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No se sembró el presupuesto con la devolución.")
        fila.tap()
        XCTAssertTrue(app.descendants(matching: .any)["budget_detail"].waitForExistence(timeout: 15),
                      "No se abrió el detalle del presupuesto.")

        let gastado = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "291.00", "1,000.00")).firstMatch
        XCTAssertTrue(gastado.waitForExistence(timeout: 10), "Lo gastado no es S/ 291.00.")
        XCTAssertFalse(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "461.00")).firstMatch.exists,
                       "La devolución se sigue sumando.")
    }
}
