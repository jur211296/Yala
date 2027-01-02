//
//  Paridad4RegistrosUITests.swift
//  YalaUITests
//
//  YAL-887: filtrar Registros por «Transferencia», lo archivado e inactivo a la vista en Filtros, y el detalle con la hora,
//  el nombre del pago planificado, la meta y «Sin categoría». Semilla `-uitest-seed-paridad4-registros`.
//

import XCTest

final class Paridad4RegistrosUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "records", extraArguments: ["-uitest-seed-paridad4-registros"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["records_quick_more"].firstMatch.waitForHittable(timeout: 15), "No se montó Registros.")
        return app
    }

    private func row(_ app: XCUIApplication, _ note: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'record_row' AND label CONTAINS %@", note)).firstMatch
    }

    /// Abre el detalle de una fila: en un iPhone 17 Pro las de la semilla quedan bajo el borde de la pantalla.
    private func open(_ app: XCUIApplication, _ note: String) {
        let record = row(app, note)
        for _ in 0..<4 where !record.isHittable { app.swipeUp() }
        XCTAssertTrue(record.waitForHittable(timeout: 5), "Falta el registro «\(note)» de la semilla.")
        record.tap()
        XCTAssertTrue(app.buttons["transaction_detail_edit"].waitForExistence(timeout: 5), "No se abrió el detalle.")
    }

    func test_transferType_leavesOnlyTransfers_andItsChipRemovesIt() {
        let app = launch()
        XCTAssertTrue(row(app, "Gimnasio").waitForExistence(timeout: 10), "Falta el gasto de la semilla.")
        app.buttons["records_quick_more"].firstMatch.tap()

        let transfer = app.buttons["filters_type_transfer"]
        XCTAssertTrue(transfer.waitForHittable(timeout: 5), "Filtros no ofrece «Transferencia».")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tarjeta vieja'")).firstMatch.exists,
                      "Filtros no ofrece la cuenta archivada.")
        transfer.tap()
        app.buttons["filters_apply_button"].tap()
        XCTAssertTrue(app.buttons["filters_apply_button"].waitForNonExistence(timeout: 5), "«Aplicar» no cerró Filtros.")

        XCTAssertTrue(row(app, "Gimnasio").waitForNonExistence(timeout: 5), "Con «Transferencia» sigue saliendo un gasto.")
        XCTAssertTrue(row(app, "Paso a la otra cuenta").exists, "La transferencia no sale.")
        let chip = app.buttons.matching(identifier: "applied_filter_chip").firstMatch
        XCTAssertTrue(chip.exists && chip.label.contains("Transferencia"), "La banda no dice «Transferencia».")
    }

    func test_detail_showsTimePaymentGoalAndMissingCategory() {
        let app = launch()
        open(app, "Gimnasio")
        let payment = app.descendants(matching: .any)["transaction_detail_scheduled_payment"].firstMatch
        let goals = app.descendants(matching: .any)["transaction_detail_goals"].firstMatch
        XCTAssertTrue(payment.waitForExistence(timeout: 5), "El detalle no nombra el pago planificado.")
        XCTAssertTrue(goals.exists, "El detalle no dice la meta.")
        app.buttons["transaction_detail_close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["transaction_detail_edit"].waitForNonExistence(timeout: 5), "El detalle no se cerró.")

        open(app, "Cajero")
        let missing = app.staticTexts.matching(NSPredicate(format: "label == 'Sin categoría'")).firstMatch
        XCTAssertTrue(missing.waitForExistence(timeout: 5), "El detalle no dice que falta la categoría.")
    }
}
