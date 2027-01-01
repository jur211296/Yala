//
//  MontoYFavoritoUITests.swift
//  YalaUITests
//
//  Sumar y restar sobre el teclado del monto, y registrar un favorito deslizando la fila (YAL-940). Semilla
//  `formulario`, que trae «Café» completo y «Transferencia vieja» sin destino. Scheme Yala Dev.
//

import XCTest

final class MontoYFavoritoUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app.launchForUITest(seed: "formulario", extraArguments: [
            "-favorites.swipeHintSeen", "NO", "-uitest-undo-notice-seconds", "30",
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openNewRecordFromFAB()
        XCTAssertTrue(app.textFields["new_transaction_amount"].waitForExistence(timeout: 10), "No se abrió el formulario.")
    }

    private func captura(_ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    func test_sumarYRestar_guardaElResultado() {
        let monto = app.textFields["new_transaction_amount"]
        let mas = app.buttons["new_transaction_sign_plus"]
        let menos = app.buttons["new_transaction_sign_minus"]
        let guardar = app.buttons["new_transaction_save"].firstMatch
        XCTAssertFalse(mas.exists, "Sin el teclado del monto no hay signos.")

        // «Café» pone cuenta y categoría, y deja el monto seleccionado con el teclado abierto.
        app.buttons["new_transaction_favorite_chip_Café"].tap()
        XCTAssertTrue(mas.waitForExistence(timeout: 10), "Con el teclado del monto tiene que salir «+».")
        XCTAssertTrue(app.waitForSettledLayout(of: mas))
        // El monto del favorito llega seleccionado: «+» le suma, no lo sustituye.
        mas.tap()
        app.keyboards.keys["3"].tap()
        XCTAssertEqual(monto.value as? String, "12.00+3")
        monto.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5))
        captura("1-signos")
        XCTAssertLessThanOrEqual(app.buttons["new_transaction_subcategory_chip"].frame.maxY, mas.frame.minY + 1,
                                 "La fila «+ −» tapa la categoría.")
        XCTAssertLessThanOrEqual(mas.frame.maxY, app.buttons["new_transaction_account_chip"].frame.minY + 1)
        XCTAssertLessThanOrEqual(guardar.frame.maxY, app.keyboards.firstMatch.frame.minY + 1)

        mas.tap()
        monto.typeText("8.50")
        let resultado = app.staticTexts["new_transaction_sum_result"]
        XCTAssertTrue(resultado.waitForExistence(timeout: 5), "No se ve el resultado.")
        XCTAssertEqual(monto.value as? String, "12+8.50")
        XCTAssertTrue(resultado.label.contains("20.50"), resultado.label)
        captura("2-suma")

        menos.tap()
        monto.typeText("30")
        XCTAssertTrue(app.staticTexts["new_transaction_sum_problem"].waitForExistence(timeout: 5), "No explica el negativo.")
        XCTAssertFalse(guardar.isEnabled, "Un resultado negativo no se guarda.")
        captura("3-negativo")

        monto.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(resultado.waitForExistence(timeout: 5))
        XCTAssertEqual(monto.value as? String, "12+8.50")
        guardar.tap()
        let guardado = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "20.50")).firstMatch
        XCTAssertTrue(app.descendants(matching: .any)["transaction_success_category"].firstMatch.waitForExistence(timeout: 10),
                      "No se guardó.")
        XCTAssertTrue(guardado.exists, "No se guardó el resultado de la cuenta.")
        captura("4-guardado")
    }

    func test_deslizarUnFavorito_loRegistra_ySePuedeDeshacer() {
        app.buttons["new_transaction_favorites_see_all"].tap()
        let cafe = app.buttons["favorites_row_Café"]
        XCTAssertTrue(cafe.waitForExistence(timeout: 10), "No se abrieron los favoritos.")
        XCTAssertTrue(app.staticTexts["Desliza un favorito hacia la derecha para registrarlo."].exists, "Falta la pista.")
        captura("5-favoritos")

        let registrar = app.buttons["Registrar"].firstMatch
        cafe.swipeRight()
        XCTAssertTrue(registrar.waitForExistence(timeout: 5), "Deslizar no ofreció «Registrar».")
        captura("6-deslizado")
        registrar.tap()
        let deshacer = app.buttons["saved_record_undo"]
        XCTAssertTrue(deshacer.waitForExistence(timeout: 5), "No salió el aviso con «Deshacer».")
        XCTAssertTrue(app.staticTexts["Café, S/ 12.00 registrado"].exists, "El aviso no dice qué se registró.")
        captura("7-registrado")
        deshacer.tap()
        XCTAssertTrue(deshacer.waitForNonExistence(timeout: 5), "«Deshacer» no retiró el aviso.")

        // Sin destino no hay nada que registrar: el gesto hace lo de siempre, abrirla en el formulario.
        app.buttons["favorites_row_Transferencia vieja"].swipeRight()
        XCTAssertFalse(registrar.waitForExistence(timeout: 2), "Una transferencia sin destino no se registra directo.")
    }
}
