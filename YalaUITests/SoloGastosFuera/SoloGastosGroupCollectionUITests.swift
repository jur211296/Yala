//
//  SoloGastosGroupCollectionUITests.swift
//  YalaUITests
//
//  Lote D de «Solo gastos» (C7, auditoría 2.4): qué ve la persona con el modo después de cobrar una deuda en Grupos.
//  Ana apunta que me pagó S/ 50 en «Viaje a Cusco» (`-uitest-seed-pending-settlement`); lo confirmo, relanzo y abro la
//  Bandeja, donde el cobro espera la cuenta a la que llegó. Se mide la fila y la hoja que abre.
//
//  Medido el 2026-12-03: con el modo y sin él, la fila y la hoja son las mismas y no hablan de ingresos ni de saldos
//  («Pago de Ana · Viaje a Cusco», «Liquidación recibida», «Cuenta de destino»). No se cambió nada: el cobro es dinero
//  que vuelve a la cuenta, Yala lo apunta como ingreso y «Solo gastos» lo esconde como a los demás. La pestaña
//  «Saldos» del grupo es quién le debe a quién, no el saldo de una cuenta.
//
//  Capturas: con `TEST_RUNNER_YALA_CAPTURE_DIR` deja `c7-<modo>-bandeja.png` y `c7-<modo>-hoja.png`, y el texto de las dos
//  pantallas en un adjunto.
//

import XCTest

final class SoloGastosGroupCollectionUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func test_expensesOnly_collectingADebt() {
        measureCollection(expensesOnly: true)
    }

    func test_normalMode_collectingADebt() {
        measureCollection(expensesOnly: false)
    }

    private func measureCollection(expensesOnly: Bool) {
        let mode = expensesOnly ? "solo-gastos" : "normal"
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", pendingSettlement: true,
                            extraArguments: expensesOnly ? ["-uitest-expenses-only"] : [])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let card = app.buttons.matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Viaje a Cusco")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "No apareció la tarjeta de «Viaje a Cusco».")
        card.tap()
        let tab = app.buttons["group_detail_tab_balances"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "No apareció la pestaña de saldos.")
        tab.tap()
        let yes = app.buttons["group_pending_confirm_yes"]
        XCTAssertTrue(yes.waitForExistence(timeout: 10), "No apareció el pago de Ana por confirmar.")
        yes.tap()
        XCTAssertTrue(yes.waitForNonExistence(timeout: 8), "Confirmar no retiró la tarjeta.")
        capture(app, "c7-\(mode)-grupo")

        app.terminate()
        app.launchForUITest(reset: false, pro: true, seed: nil)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente tras relanzar.")
        let inbox = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inbox.waitForExistence(timeout: 10), "No apareció el botón de la Bandeja.")
        inbox.tap()
        let payment = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ana' AND label CONTAINS 'Viaje a Cusco'"))
            .firstMatch
        XCTAssertTrue(payment.waitForExistence(timeout: 8), "No apareció el pago de Ana en la Bandeja.")
        capture(app, "c7-\(mode)-bandeja")
        let rowLabel = payment.label
        payment.tap()
        XCTAssertTrue(app.descendants(matching: .any)["group_draft_banner"].waitForExistence(timeout: 8),
                      "No abrió la hoja del pago.")
        capture(app, "c7-\(mode)-hoja")
        let texts = app.staticTexts.allElementsBoundByIndex.map(\.label).filter { !$0.isEmpty }
        let report = XCTAttachment(string: "fila: \(rowLabel)\nhoja:\n" + texts.joined(separator: "\n"))
        report.name = "c7-\(mode)-textos"
        report.lifetime = .keepAlways
        add(report)
        print("C7[\(mode)] fila: \(rowLabel)")
        texts.forEach { print("C7[\(mode)] hoja: \($0)") }

        // Lo medido el 2026-12-03: la fila y la hoja hablan del pago («Pago de Ana», «Liquidación recibida», «Cuenta
        // de destino») y no de ingresos ni de saldos. Con el modo se mira todo lo que hay en pantalla, también el Panel
        // de debajo; sin él, solo la fila, porque el Panel dice «Tu saldo hoy» y eso es lo de siempre.
        let checked = expensesOnly ? [rowLabel] + texts : [rowLabel]
        for text in checked {
            let lower = text.lowercased()
            XCTAssertFalse(lower.contains("ingreso"), "[\(mode)] el cobro habla de ingresos: «\(text)».")
            XCTAssertFalse(lower.contains("saldo"), "[\(mode)] el cobro habla de saldos: «\(text)».")
        }
        XCTAssertTrue(texts.contains("Liquidación recibida"), "[\(mode)] la hoja dejó de nombrar el cobro.")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURE_DIR"] else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        do {
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            print("SoloGastosGroupCollectionUITests: captura no guardada: \(error)")
        }
    }
}
