//
//  PrimerRegistroSoloUnaVezUITests.swift
//  YalaUITests
//
//  Barrido de 2.4 antes de la build 3 (card YAL-467): Yala IA recibe el primer registro («Tu primer registro quedó
//  guardado») y en el segundo la pantalla de éxito vuelve a ser la de siempre. La regla la fija
//  `MascotaBienvenidaTests`; aquí se ve con dos gastos guardados de verdad. La Gota es decoración
//  (oculta a la accesibilidad): se mira en las capturas adjuntas y el texto hace de testigo.
//

import XCTest

final class PrimerRegistroSoloUnaVezUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func adjuntar(_ nombre: String) {
        let foto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func guardarGasto(_ app: XCUIApplication, _ monto: String) {
        let campo = app.textFields["new_transaction_amount"]
        XCTAssertTrue(campo.waitForExistence(timeout: 10), "No se abrió «Nuevo registro».")
        campo.tap()
        campo.typeText(monto)
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        let guardar = app.buttons["new_transaction_save"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: guardar)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        guardar.tap()
        XCTAssertTrue(app.buttons["transaction_success_accept"].waitForExistence(timeout: 10), "No salió el éxito.")
    }

    func test_yalaIA_recibeElPrimero_yNoElSegundo() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 10))
        app.openNewRecordFromFAB()

        guardarGasto(app, "25")
        let titulo = app.staticTexts["transaction_success_title"]
        XCTAssertTrue(titulo.waitForExistence(timeout: 5))
        XCTAssertEqual(titulo.label, "Tu primer registro quedó guardado")
        adjuntar("exito-1-primer-registro")

        app.buttons["transaction_success_create_another"].tap()
        guardarGasto(app, "30")
        XCTAssertTrue(titulo.waitForExistence(timeout: 5))
        XCTAssertNotEqual(titulo.label, "Tu primer registro quedó guardado", "El segundo se presenta como el primero.")
        adjuntar("exito-2-segundo-registro")
    }
}
