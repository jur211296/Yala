//
//  BoletaIADictadoYDescuentoUITests.swift
//  YalaUITests
//
//  YAL-908 (Jürgen, 30-dic-2026): la IA reconoce los nombres del dictado con la lista de la boleta, y un descuento a toda la
//  cuenta. El caso es el suyo: nueve personas y un dictado que se oyó «Llano» (Gianno) y «Raquel» (Raqs), más Pedro, que no
//  está. La respuesta de la IA se imita sin red: `-uitest-receipt-split boleta-nueve` con lo que contesta al recibir los
//  nombres, y `boleta-nueve-respaldo` sin ese campo (el gateway anterior).
//
//  Las capturas se piden con `CAPTURA_PASOS=1` en el entorno del runner.
//

import XCTest

final class BoletaIADictadoYDescuentoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var capturesSteps: Bool { ProcessInfo.processInfo.environment["CAPTURA_PASOS"] == "1" }

    private func attach(_ app: XCUIApplication, _ name: String) {
        guard capturesSteps else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Hasta «¿Entre quiénes?» con esas personas escritas y la frase del dictado puesta.
    private func openWhoStep(_ app: XCUIApplication, profile: String, people: [String], phrase: String? = nil) {
        app.launchForUITest(pro: true, deeplink: "records", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", profile, "-userName", "Jürgen", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let action = app.buttons["fab_new_transaction"]
        XCTAssertTrue(action.waitForHittable(timeout: 15), "Falta la acción de foto de Registros.")
        app.openImageEntryFromFAB()
        let entry = app.buttons["image_dividir_boleta"]
        XCTAssertTrue(entry.waitForHittable(timeout: 15), "Falta «Dividir una boleta».")
        entry.tap()
        let photos = app.buttons["dividir_boleta_source_photos"]
        XCTAssertTrue(photos.waitForHittable(timeout: 10), "La hoja no abrió en Cámara, Fotos y Archivo.")
        photos.tap()
        let field = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(field.waitForHittable(timeout: 10), "Falta el campo del nombre.")
        field.tap()
        for name in people {
            field.typeText("\(name)\n")
            XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_person_\(name)"].waitForExistence(timeout: 5),
                          "No entró \(name).")
        }
        field.typeText("\n")
        expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: app.keyboards)
        waitForExpectations(timeout: 5)
        guard let phrase else { return }
        let box = app.descendants(matching: .any)["dividir_boleta_phrase"].firstMatch
        for _ in 0..<4 where !box.isHittable { app.swipeUp() }
        XCTAssertTrue(box.waitForHittable(timeout: 5), "Falta «Escribe cómo lo dividimos».")
        box.tap()
        box.typeText(phrase)
        attach(app, "1-dictado")
    }

    private func split(_ app: XCUIApplication) {
        let button = app.buttons["dividir_boleta_split"]
        XCTAssertTrue(button.waitForHittable(timeout: 10), "Falta «Repartir».")
        button.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForExistence(timeout: 20), "No llegó la revisión.")
    }

    /// La revisión es una lista que monta solo lo visible: baja con arrastres cortos hasta que la fila exista.
    private func label(_ app: XCUIApplication, _ id: String) -> String {
        let element = app.descendants(matching: .any)[id].firstMatch
        for _ in 0..<10 where !element.exists {
            let list = app.collectionViews.firstMatch
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            start.press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
        }
        return element.exists ? element.label : "(sin \(id))"
    }

    /// El total de la revisión, al final de la lista.
    private func total(_ app: XCUIApplication) -> String { label(app, "dividir_boleta_total") }

    /// Sube la lista con arrastres cortos hasta que el elemento se pueda tocar. Nunca un deslizamiento largo hacia
    /// abajo: con la lista arriba del todo, cierra la hoja.
    private func revealAbove(_ app: XCUIApplication, _ element: XCUIElement) {
        let list = app.collectionViews.firstMatch
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            start.press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
        }
    }

    /// Escribe un valor nuevo en el campo de la hoja del descuento, borrando lo que había.
    private func replaceValue(_ app: XCUIApplication, with text: String) {
        let field = app.textFields["dividir_boleta_extra_value"]
        XCTAssertTrue(field.waitForHittable(timeout: 5), "Falta el valor del descuento.")
        field.tap()
        let current = (field.value as? String) ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2) + text)
    }

    /// Toca un segmento y espera a que quede elegido (un toque durante el reajuste de la hoja se perdía).
    private func choose(_ app: XCUIApplication, segment id: String, index: Int) {
        let button = app.segmentedControls[id].buttons.element(boundBy: index)
        XCTAssertTrue(button.waitForHittable(timeout: 5), "Falta el segmento \(index) de \(id).")
        for _ in 0..<3 where !button.isSelected {
            button.tap()
            _ = button.wait(for: \.isSelected, toEqual: true, timeout: 2)
        }
        XCTAssertTrue(button.isSelected, "No quedó elegido el segmento \(index) de \(id).")
    }

    private func saveExtra(_ app: XCUIApplication) {
        let save = app.buttons["dividir_boleta_extra_save"]
        XCTAssertTrue(save.waitForHittable(timeout: 5), "Falta guardar el descuento.")
        save.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForHittable(timeout: 5), "La hoja no se cerró.")
    }

    // MARK: - Los nombres

    private static let people = ["Davico", "Diego", "Raqs", "Gianno", "Vale", "Sofo", "Mati", "Sebas"]
    private static let phrase = "Llano el lomo, Raquel el ceviche, los dos el ají, Pedro el arroz, la chicha entre todos"

    /// «Llano» queda en Gianno y «Raquel» en Raqs; solo Pedro, que no está en la boleta, queda para elegir a mano.
    func test_dictatedNames_landOnThePeopleOfTheBill() {
        let app = XCUIApplication()
        openWhoStep(app, profile: "boleta-nueve", people: Self.people, phrase: Self.phrase)
        split(app)
        let notice = label(app, "dividir_boleta_unmatched")
        XCTAssertTrue(notice.contains("Pedro"), "Falta avisar de Pedro: \(notice)")
        XCTAssertFalse(notice.contains("Llano") || notice.contains("Raquel"), "No debe pedir a quien ya reconoció: \(notice)")
        attach(app, "2-nombres-reconocidos")
        checkPayers(app, line: "Lomo saltado", ["Gianno"], capture: "2c-lomo-de-gianno")
        checkPayers(app, line: "Ceviche clásico", ["Raqs"])
        checkPayers(app, line: "Ají de gallina", ["Raqs", "Gianno"])
    }

    /// Abre la hoja de la línea, mira quién quedó marcado y la cierra sin cambiar nada.
    private func checkPayers(_ app: XCUIApplication, line: String, _ expected: [String], capture: String? = nil) {
        let chip = app.buttons["dividir_boleta_people_\(line)"]
        XCTAssertTrue(chip.waitForHittable(timeout: 5), "Falta la cápsula de \(line).")
        chip.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_linea_persona_Gianno"].waitForExistence(timeout: 10), "No abrió la hoja de \(line).")
        for name in ["Davico", "Diego", "Raqs", "Gianno", "Vale"] {
            XCTAssertEqual(app.buttons["dividir_boleta_linea_persona_\(name)"].isSelected, expected.contains(name), "\(line): \(name)")
        }
        if let capture { attach(app, capture) }
        app.buttons["dividir_boleta_linea_cancelar"].tap()
        XCTAssertTrue(chip.waitForHittable(timeout: 5), "La hoja de \(line) no se cerró.")
    }

    /// Sin lo que elige la IA (el gateway anterior) todo sigue como antes: avisa de los que no casó y se eligen a mano.
    func test_withoutTheAssignment_itFallsBackToTheOldMatching() {
        let app = XCUIApplication()
        openWhoStep(app, profile: "boleta-nueve-respaldo", people: Self.people)
        split(app)
        let notice = label(app, "dividir_boleta_unmatched")
        XCTAssertTrue(notice.contains("Llano") && notice.contains("Pedro"), notice)
        attach(app, "2b-respaldo")
    }

    // MARK: - El descuento

    /// Un 20 % a toda la cuenta y después S/ 37: resta con «−» y el total cuadra; mayor que lo consumido, no deja seguir.
    func test_discount_percentThenAmount_subtractsFromTheBill() {
        let app = XCUIApplication()
        openWhoStep(app, profile: "boleta", people: ["Carla", "Martín", "Rocío"])
        split(app)
        XCTAssertTrue(total(app).contains("237.00"), total(app))
        attach(app, "3-revision-anadir-descuento")

        let add = app.buttons["dividir_boleta_add_discount"]
        revealAbove(app, add)
        XCTAssertTrue(add.waitForHittable(timeout: 5), "Falta «Añadir descuento».")
        add.tap()
        XCTAssertTrue(app.textFields["dividir_boleta_extra_value"].waitForExistence(timeout: 5), "No abrió la hoja.")
        XCTAssertFalse(app.segmentedControls["dividir_boleta_extra_kind"].exists, "Un descuento no se cambia a propina.")
        attach(app, "4-hoja-descuento")
        replaceValue(app, with: "20")
        saveExtra(app)
        XCTAssertTrue(total(app).contains("189.60"), "237 − 20 %: \(total(app))")
        attach(app, "5-revision-con-descuento")

        openDiscount(app, named: "Descuento 20 %")
        choose(app, segment: "dividir_boleta_extra_mode", index: 1)
        replaceValue(app, with: "37")
        saveExtra(app)
        XCTAssertTrue(total(app).contains("200.00"), "237 − 37: \(total(app))")

        openDiscount(app, named: "Descuento")
        replaceValue(app, with: "300")
        saveExtra(app)
        XCTAssertFalse(app.buttons["dividir_boleta_review_continue"].isEnabled, "Con más descuento que consumo no se sigue.")
        XCTAssertTrue(app.staticTexts["El descuento es mayor que lo consumido."].exists, "Falta decir por qué no se sigue.")
        attach(app, "6-descuento-mayor-que-la-cuenta")
    }

    private func openDiscount(_ app: XCUIApplication, named name: String) {
        let row = app.buttons["dividir_boleta_edit_extra_\(name)"]
        revealAbove(app, row)
        XCTAssertTrue(row.waitForHittable(timeout: 5), "Falta la fila de \(name).")
        row.tap()
        XCTAssertTrue(app.textFields["dividir_boleta_extra_value"].waitForExistence(timeout: 5), "No abrió la hoja de \(name).")
    }
}
