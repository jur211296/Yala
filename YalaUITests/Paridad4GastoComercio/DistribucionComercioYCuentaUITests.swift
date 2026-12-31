//
//  DistribucionComercioYCuentaUITests.swift
//  YalaUITests
//
//  EST-43 (YAL-886): Distribución › Detalle reparte también por comercio y por cuenta. Tocar esas filas no hace nada: qué
//  hace el toque en Estadísticas espera decisión de Jürgen. Seed `realista`.
//

import XCTest

final class DistribucionComercioYCuentaUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func test_porComercioYPorCuenta_seVen_yTocarUnaFilaNoHaceNada() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplinkURL: "yaladev://statistics/categories")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        for (lista, titulo, fila) in [
            ("merchants", "Comercios principales", "distribution_merchant_row"),
            ("accounts", "Cuentas principales", "distribution_account_row"),
        ] {
            let chip = app.buttons["distribution_list_chip_\(lista)"].firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 20), "No está el chip «\(lista)».")
            chip.tap()
            XCTAssertTrue(app.staticTexts[titulo].waitForExistence(timeout: 5), "Falta el título «\(titulo)».")
            XCTAssertTrue(chip.isSelected, "El chip «\(lista)» no queda elegido.")

            let primera = app.descendants(matching: .any).matching(identifier: fila).firstMatch
            XCTAssertTrue(primera.waitForExistence(timeout: 5), "La lista «\(lista)» no tiene filas.")
            XCTAssertNotEqual(primera.elementType, .button, "Una fila de «\(lista)» se anuncia como botón.")
            attachScreenshot("lista-\(lista)")

            primera.tap()
            XCTAssertFalse(app.descendants(matching: .any)["stats_category_detail"].waitForExistence(timeout: 2))
            XCTAssertEqual(app.buttons.matching(identifier: "applied_filter_chip").count, 0, "Tocar la fila puso un filtro.")
            XCTAssertTrue(app.staticTexts[titulo].exists, "Tocar la fila sacó de la lista.")
        }
    }
}
