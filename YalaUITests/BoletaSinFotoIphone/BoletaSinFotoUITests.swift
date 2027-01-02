//
//  BoletaSinFotoUITests.swift
//  YalaUITests
//
//  Dividir una boleta sin foto (YAL-942): al entrar se elige entre foto, dictar o escribir. `-uitest-receipt-split boleta`
//  imita sin red lo que se oye y lo que se lee. Las capturas se piden con `CAPTURA_PASOS=1` en el entorno del runner; en oscuro, con
//  `CAPTURA_OSCURO=1`, y con otro tamaño de texto, con `CAPTURA_TEXTO=<categoría>`.
//

import XCTest

final class BoletaSinFotoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        guard ProcessInfo.processInfo.environment["CAPTURA_PASOS"] == "1" else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Abre «Dividir una boleta» desde la hoja de foto y comprueba las tres opciones.
    private func openEntry(_ app: XCUIApplication) {
        let environment = ProcessInfo.processInfo.environment
        let theme = environment["CAPTURA_OSCURO"] == "1" ? "2" : "1"
        let text = environment["CAPTURA_TEXTO"].map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
        app.launchForUITest(pro: true, deeplink: "records", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "boleta", "-userName", "Jürgen"]
                                + ["-userTheme", theme] + text)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 15), "Falta el + de Registros.")
        app.openImageEntryFromFAB()
        let entry = app.buttons["image_dividir_boleta"]
        XCTAssertTrue(entry.waitForHittable(timeout: 15), "Falta «Dividir una boleta».")
        entry.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_source_photos"].waitForHittable(timeout: 10), "Falta Foto.")
        XCTAssertTrue(any(app, "dividir_boleta_origin_photo").exists, "Falta el título de Foto.")
        attach(app, "1-entrada")
        reach(app.buttons["dividir_boleta_origin_dictate"], in: app)
        reach(app.buttons["dividir_boleta_origin_write"], in: app)
    }

    /// Con texto muy grande hay que bajar hasta el botón.
    private func reach(_ button: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<5 where !button.isHittable { app.swipeUp() }
        XCTAssertTrue(button.isHittable, "Falta \(button.identifier).")
    }

    private func addPeople(_ names: [String], in app: XCUIApplication) {
        let field = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(field.waitForHittable(timeout: 10), "Falta el campo del nombre.")
        field.tap()
        for name in names {
            field.typeText("\(name)\n")
            XCTAssertTrue(any(app, "dividir_boleta_person_\(name)").waitForExistence(timeout: 5), "No entró \(name).")
        }
        field.typeText("\n")
    }

    /// La lista monta solo lo visible: baja con arrastres cortos hasta que la fila exista.
    private func label(_ app: XCUIApplication, _ id: String) -> String {
        let element = any(app, id)
        let list = app.collectionViews.firstMatch
        for _ in 0..<10 where !element.exists {
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
        }
        return element.exists ? element.label : "(sin \(id))"
    }

    private func writeLine(_ app: XCUIApplication, _ name: String, _ price: String) {
        let nameField = app.textFields["dividir_boleta_linea_nombre"]
        XCTAssertTrue(nameField.waitForHittable(timeout: 5), "Falta el nombre de la línea.")
        nameField.tap()
        nameField.typeText(name)
        let priceField = app.textFields["dividir_boleta_linea_precio"]
        priceField.tap()
        priceField.typeText(price)
    }

    func test_write_twoLines_fixOne_andSplit() {
        let app = XCUIApplication()
        openEntry(app)
        app.buttons["dividir_boleta_origin_write"].tap()
        addPeople(["Carla"], in: app)
        attach(app, "2-escribir-entre-quienes")
        app.buttons["dividir_boleta_split"].tap()

        let add = app.buttons["dividir_boleta_add_line"]
        XCTAssertTrue(add.waitForHittable(timeout: 10), "La lista no abrió vacía con «Agregar línea».")
        XCTAssertFalse(app.buttons["dividir_boleta_review_continue"].isEnabled, "Sin líneas no hay nada que repartir.")
        attach(app, "3-lista-vacia")
        add.tap()
        writeLine(app, "Pizza", "40.50")
        attach(app, "4-nueva-linea")
        app.buttons["dividir_boleta_linea_otra"].tap()
        writeLine(app, "Agua", "9")
        app.buttons["dividir_boleta_linea_listo"].tap()

        // Corregir la segunda: 9 pasa a 9.50.
        let water = app.buttons["dividir_boleta_edit_line_Agua"]
        XCTAssertTrue(water.waitForHittable(timeout: 5), "No se guardaron las dos líneas.")
        XCTAssertTrue(app.buttons["dividir_boleta_edit_line_Pizza"].exists)
        attach(app, "5-lista-escrita")
        water.tap()
        let price = app.textFields["dividir_boleta_linea_precio"]
        XCTAssertTrue(price.waitForHittable(timeout: 5))
        // Al final del campo: un toque en el centro deja el cursor delante del monto.
        price.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        price.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "9.50")
        app.buttons["dividir_boleta_linea_listo"].tap()

        // La moneda se elige en la lista.
        let currency = any(app, "dividir_boleta_currency")
        XCTAssertTrue(currency.waitForHittable(timeout: 5), "Falta la moneda.")
        currency.tap()
        let euro = app.buttons["currency_row_EUR"]
        XCTAssertTrue(euro.waitForHittable(timeout: 5), "No abrió la lista de monedas.")
        euro.tap()
        XCTAssertTrue(currency.waitForHittable(timeout: 5))
        XCTAssertTrue(currency.label.contains("EUR"), currency.label)

        XCTAssertTrue(label(app, "dividir_boleta_share_Carla").contains("25.00"), label(app, "dividir_boleta_share_Carla"))
        XCTAssertTrue(label(app, "dividir_boleta_total").contains("50.00"), label(app, "dividir_boleta_total"))
        attach(app, "6-total")
        app.buttons["dividir_boleta_review_continue"].tap()
        let hero = any(app, "dividir_boleta_hero_amount")
        XCTAssertTrue(hero.waitForExistence(timeout: 10), "No llegó al reparto.")
        XCTAssertTrue(hero.label.contains("25.00"), hero.label)
        attach(app, "7-reparto")
    }

    func test_dictate_wholeBill_landsOnTheSameList_andDeletesALine() {
        let app = XCUIApplication()
        openEntry(app)
        app.buttons["dividir_boleta_origin_dictate"].tap()
        let done = app.buttons["dividir_boleta_dictation_done"]
        XCTAssertTrue(done.waitForHittable(timeout: 10), "No abrió el dictado.")
        attach(app, "8-dictando")
        done.tap()
        XCTAssertTrue(any(app, "dividir_boleta_note").waitForExistence(timeout: 10), "Lo dictado no quedó para corregir.")
        addPeople(["Carla", "Martín", "Rocío"], in: app)
        attach(app, "9-dictado-entre-quienes")
        app.buttons["dividir_boleta_split"].tap()

        let line = app.buttons["dividir_boleta_edit_line_Ceviche clásico"]
        XCTAssertTrue(line.waitForHittable(timeout: 20), "Lo dictado no llegó a la lista.")
        attach(app, "10-lista-dictada")
        line.tap()
        let delete = app.buttons["dividir_boleta_linea_borrar"]
        for _ in 0..<4 where !delete.isHittable { app.swipeUp() }
        XCTAssertTrue(delete.waitForHittable(timeout: 5), "Falta borrar la línea.")
        delete.tap()
        XCTAssertTrue(line.waitForNonExistence(timeout: 5), "La línea no se borró.")
        XCTAssertTrue(label(app, "dividir_boleta_total").contains("195.00"), "237 − 42: \(label(app, "dividir_boleta_total"))")
    }

    /// Solo capturas: la entrada, la lista vacía y la línea nueva con otro texto o en oscuro.
    func test_capture_variant() throws {
        let environment = ProcessInfo.processInfo.environment
        try XCTSkipUnless(environment["CAPTURA_OSCURO"] == "1" || environment["CAPTURA_TEXTO"] != nil, "Solo para capturas.")
        let app = XCUIApplication()
        openEntry(app)
        attach(app, "2-entrada-abajo")
        app.buttons["dividir_boleta_origin_write"].tap()
        addPeople(["Carla"], in: app)
        attach(app, "3-personas")
        app.buttons["dividir_boleta_split"].tap()
        reach(app.buttons["dividir_boleta_add_line"], in: app)
        attach(app, "4-lista-vacia")
        app.buttons["dividir_boleta_add_line"].tap()
        writeLine(app, "Pizza familiar", "40.50")
        attach(app, "5-nueva-linea")
        app.buttons["dividir_boleta_linea_listo"].tap()
        XCTAssertTrue(app.buttons["dividir_boleta_edit_line_Pizza familiar"].waitForExistence(timeout: 5))
        attach(app, "6-lista")
    }
}
