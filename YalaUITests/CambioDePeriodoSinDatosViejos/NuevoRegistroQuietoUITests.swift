//
//  NuevoRegistroQuietoUITests.swift
//  YalaUITests / CambioDePeriodoSinDatosViejos
//
//  Con la hoja de Nuevo registro abierta y un importe escrito, la app tiene que quedarse quieta para XCTest: antes de
//  cada gesto, XCTest espera a que la app deje de animar, y con un importe escrito no dejaba nunca (60 s por gesto,
//  medido el 27-nov-2026 al grabar los vídeos de tutoriales; la prueba de dividir una boleta tardaba ~16 min).
//
//  Discrimina: con la animación que no termina, el gesto de después del importe tarda ~60 s y el caso cae por tiempo.
//  No quita la espera de quietud de XCTest (eso es lo que hacen los casos de grabación): la mide.
//

import XCTest

final class NuevoRegistroQuietoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_withAnAmountWritten_theNextGestureDoesNotWaitForQuiet() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let newRecord = app.buttons["fab_new_transaction"]
        XCTAssertTrue(newRecord.waitForExistence(timeout: 15), "Falta «Nuevo registro» en el Panel.")
        app.openNewRecordFromFAB()

        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "La hoja de Nuevo registro no abrió.")
        amount.tap()
        amount.typeText("45.90")

        // El gesto siguiente: abrir el título-menú del tipo y elegir otro. Cada toque espera la quietud de la app.
        let start = Date()
        app.chooseNewTransactionType("income", timeout: 70)
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 20, "Con un importe escrito, el gesto siguiente tardó \(Int(elapsed)) s: la app no queda quieta.")

        // Y otro más, con la hoja ya asentada.
        let second = Date()
        app.chooseNewTransactionType("expense", timeout: 70)
        let secondElapsed = Date().timeIntervalSince(second)
        XCTAssertLessThan(secondElapsed, 20, "El segundo gesto tardó \(Int(secondElapsed)) s.")
    }

    /// En otra moneda sale «≈ S/» junto al monto, una cifra que se anima al cambiar: con el importe ya escrito, esa
    /// animación termina y el gesto siguiente no espera.
    func test_foreignAmount_theEstimateStopsAnimating() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let newRecord = app.buttons["fab_new_transaction"]
        XCTAssertTrue(newRecord.waitForExistence(timeout: 15), "Falta «Nuevo registro» en el Panel.")
        app.openNewRecordFromFAB()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "La hoja de Nuevo registro no abrió.")

        let capsule = app.buttons["new_transaction_currency_capsule"]
        XCTAssertTrue(capsule.waitForExistence(timeout: 5), "Falta la cápsula de moneda.")
        capsule.tap()
        let usd = app.buttons["new_transaction_currency_option_USD"].firstMatch
        XCTAssertTrue(usd.waitForExistence(timeout: 5), "La cápsula no ofreció USD.")
        usd.tap()

        amount.tap()
        amount.typeText("1249.5")
        XCTAssertTrue(app.descendants(matching: .any)["new_transaction_equivalence"].waitForExistence(timeout: 8),
                      "Sin el «≈» del monto en dólares.")

        let start = Date()
        app.chooseNewTransactionType("income", timeout: 70)
        let elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 20, "En dólares, el gesto tras el importe tardó \(Int(elapsed)) s.")
    }

    /// El recorrido del clip que midió los 60 s por gesto: importe, cuenta, categoría y «Guardar».
    func test_amountThenSelectors_eachGestureIsQuick() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let newRecord = app.buttons["fab_new_transaction"]
        XCTAssertTrue(newRecord.waitForExistence(timeout: 15), "Falta «Nuevo registro» en el Panel.")
        app.openNewRecordFromFAB()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 10), "La hoja de Nuevo registro no abrió.")
        amount.tap()
        amount.typeText("45.90")

        var start = Date()
        app.chooseFirstSelectorRow(chip: "new_transaction_account_chip", rowPrefix: "account_selector_row_")
        var elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 25, "Elegir la cuenta tras el importe tardó \(Int(elapsed)) s.")

        start = Date()
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 25, "Elegir la categoría tras el importe tardó \(Int(elapsed)) s.")

        let save = app.buttons["new_transaction_save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "Falta «Guardar».")
        start = Date()
        save.tap()
        elapsed = Date().timeIntervalSince(start)
        XCTAssertLessThan(elapsed, 20, "Tocar «Guardar» tardó \(Int(elapsed)) s.")
    }
}
