//
//  DividirBoletaPersonalizadoYVozUITests.swift
//  YalaUITests
//
//  «Dividir una boleta» más clara (encargo del 29-nov-2026): «Personalizado», la propina en % que se edita y cuadra con
//  el total, y el scroll de la revisión sin rehacer cada fila. `-uitest-receipt-split boleta` hace que Fotos «elija» el
//  recibo de ejemplo y que la lectura conteste sin red la boleta de la maqueta: Cevichería El Muelle, 7 líneas para Yo,
//  Carla, Martín y Rocío (237,00) y la propina impresa del 10 % sin incluir.
//
//  Las capturas de antes y después se piden con `CAPTURA_PASOS=1` en el entorno del runner.
//

import XCTest

final class DividirBoletaPersonalizadoYVozUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Hasta «¿Entre quiénes?» con Carla, Martín y Rocío escritos. `profile`: `boleta` (la propina impresa, sin
    /// incluir) o `boleta-propina` (la propina que la persona dijo en el texto).
    private func openWhoStep(_ app: XCUIApplication, profile: String = "boleta") {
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
        for name in ["Carla", "Martín", "Rocío"] {
            field.typeText("\(name)\n")
            XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_person_\(name)"].waitForExistence(timeout: 5),
                          "No entró \(name).")
        }
        // Intro con el campo vacío baja el teclado, que tapaba «Escribe cómo lo dividimos».
        field.typeText("\n")
        let noKeyboard = NSPredicate(format: "count == 0")
        expectation(for: noKeyboard, evaluatedWith: app.keyboards)
        waitForExpectations(timeout: 5)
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

    /// Escribe un valor nuevo en el campo de la hoja de propina, borrando lo que había.
    private func replaceValue(_ app: XCUIApplication, with text: String) {
        let field = app.textFields["dividir_boleta_extra_value"]
        XCTAssertTrue(field.waitForHittable(timeout: 5), "Falta el valor de la propina.")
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
        XCTAssertTrue(save.waitForHittable(timeout: 5), "Falta guardar la propina.")
        save.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForHittable(timeout: 5), "La hoja no se cerró.")
    }

    /// Abre la hoja de una propina o servicio que ya está, por su nombre (`index` si hay dos con el mismo).
    private func openExtra(_ app: XCUIApplication, named name: String, index: Int = 0) {
        let row = app.buttons.matching(identifier: "dividir_boleta_edit_extra_\(name)").element(boundBy: index)
        revealAbove(app, row)
        XCTAssertTrue(row.waitForHittable(timeout: 5), "Falta la fila de \(name).")
        row.tap()
        XCTAssertTrue(app.textFields["dividir_boleta_extra_value"].waitForExistence(timeout: 5), "No abrió la hoja de \(name).")
    }

    private var capturesSteps: Bool { ProcessInfo.processInfo.environment["CAPTURA_PASOS"] == "1" }

    // MARK: - Personalizado y propinas

    /// «Personalizado» en la entrada y en la revisión, el aviso de que es opcional, y una propina del 10 % que se edita
    /// a 15 % y un servicio de S/ 5 a partes iguales: el total y «A cada uno» cuadran en cada paso.
    func test_personalizado_percentTipAndFixedService_addUp() {
        let app = XCUIApplication()
        openWhoStep(app)
        let mode = app.segmentedControls["dividir_boleta_mode"]
        XCTAssertTrue(mode.buttons["Personalizado"].exists, "El modo se llama «Personalizado».")
        XCTAssertFalse(mode.buttons["Por líneas"].exists)
        XCTAssertTrue(app.buttons["dividir_boleta_dictate"].exists, "Falta «O dinos cómo lo dividimos».")
        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_phrase_notice"].exists, "Falta el aviso de que es opcional.")
        split(app)
        XCTAssertTrue(app.segmentedControls["dividir_boleta_mode"].buttons["Personalizado"].exists)
        XCTAssertTrue(total(app).contains("237.00"), "Sin propina incluida: \(total(app))")

        // Propina nueva: 10 % del subtotal, en proporción.
        app.buttons["dividir_boleta_add_surcharge"].tap()
        XCTAssertTrue(app.textFields["dividir_boleta_extra_value"].waitForExistence(timeout: 5), "No abrió la hoja.")
        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_extra_equivalent"].waitForExistence(timeout: 5),
                      "Con % se ve a cuánto equivale.")
        if capturesSteps { attach(app, "3-propina-porcentaje") }
        saveExtra(app)
        XCTAssertTrue(total(app).contains("260.70"), "237 + 10 %: \(total(app))")

        // Editarla a 15 % (la segunda «Propina 10 %»: la primera es la impresa, sin incluir).
        openExtra(app, named: "Propina 10 %", index: 1)
        replaceValue(app, with: "15")
        saveExtra(app)
        XCTAssertTrue(total(app).contains("272.55"), "237 + 15 %: \(total(app))")

        // Un servicio fijo de S/ 5 a partes iguales.
        let add = app.buttons["dividir_boleta_add_surcharge"]
        revealAbove(app, add)
        add.tap()
        XCTAssertTrue(app.segmentedControls["dividir_boleta_extra_kind"].waitForExistence(timeout: 5))
        choose(app, segment: "dividir_boleta_extra_kind", index: 1)
        choose(app, segment: "dividir_boleta_extra_mode", index: 1)
        let equal = app.buttons["dividir_boleta_extra_share_equal"]
        XCTAssertTrue(equal.waitForHittable(timeout: 5), "Falta «A partes iguales» en la hoja.")
        equal.tap()
        replaceValue(app, with: "5")
        // «Listo» sobre el teclado lo baja y deja ver el reparto elegido.
        let keyboardDone = app.buttons["dividir_boleta_extra_keyboard_done"]
        XCTAssertTrue(keyboardDone.waitForHittable(timeout: 5), "Falta «Listo» sobre el teclado.")
        keyboardDone.tap()
        if capturesSteps { attach(app, "3b-servicio-fijo") }
        saveExtra(app)
        XCTAssertTrue(total(app).contains("277.55"), "237 + 35,55 + 5: \(total(app))")
        // Yo: 62 de lo mío, 9,30 de la propina en proporción y 1,25 del servicio.
        XCTAssertTrue(label(app, "dividir_boleta_share_me").contains("72.55"), label(app, "dividir_boleta_share_me"))
    }

    /// La propina que la persona dijo en el texto entra sola, se edita como una añadida a mano y se borra.
    func test_tipSaidInTheText_isIncludedEditableAndDeletable() {
        let app = XCUIApplication()
        openWhoStep(app, profile: "boleta-propina")
        split(app)
        XCTAssertTrue(total(app).contains("260.70"), "La propina dicha entra: \(total(app))")
        if capturesSteps {
            _ = label(app, "dividir_boleta_extra_Propina 10 %")
            attach(app, "4-propina-dicha")
        }

        openExtra(app, named: "Propina 10 %")
        choose(app, segment: "dividir_boleta_extra_mode", index: 1)
        replaceValue(app, with: "30")
        saveExtra(app)
        XCTAssertTrue(total(app).contains("267.00"), "Propina de S/ 30: \(total(app))")

        openExtra(app, named: "Propina 10 %")
        let delete = app.buttons["dividir_boleta_extra_delete"]
        for _ in 0..<3 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForHittable(timeout: 5))
        XCTAssertTrue(total(app).contains("237.00"), "Sin propina: \(total(app))")
    }

    // MARK: - Dictado

    /// «O dinos cómo lo dividimos» abre el micrófono y lo dicho se suma al texto, que se puede corregir.
    func test_dictation_appendsWhatWasSaidToTheText() {
        let app = XCUIApplication()
        openWhoStep(app)
        let dictate = app.buttons["dividir_boleta_dictate"]
        XCTAssertTrue(dictate.waitForHittable(timeout: 5), "Falta «O dinos cómo lo dividimos».")
        dictate.tap()
        let done = app.buttons["dividir_boleta_dictation_done"]
        XCTAssertTrue(done.waitForHittable(timeout: 10), "El micrófono no se abrió.")
        if capturesSteps { attach(app, "5-microfono") }
        done.tap()
        let phrase = app.textViews["dividir_boleta_phrase"].exists
            ? app.textViews["dividir_boleta_phrase"] : app.textFields["dividir_boleta_phrase"]
        let predicate = NSPredicate(format: "value CONTAINS %@", "Martín pagó el lomo")
        expectation(for: predicate, evaluatedWith: phrase)
        waitForExpectations(timeout: 10)
    }

    /// Lo que cuenta la sonda (`DividirBoletaRenderProbeView`, solo en DEBUG con `-uitest-receipt-split`), que se relee
    /// sola cada medio segundo.
    private func probeCounts(_ app: XCUIApplication) -> [String: Int] {
        let probe = app.descendants(matching: .any)["dividir_boleta_probe"]
        XCTAssertTrue(probe.waitForExistence(timeout: 5), "Falta la sonda de la revisión.")
        let text = (probe.value as? String) ?? ""
        return Dictionary(uniqueKeysWithValues: text.split(separator: " ").compactMap { pair -> (String, Int)? in
            let parts = pair.split(separator: "=")
            guard parts.count == 2, let value = Int(parts[1]) else { return nil }
            return (String(parts[0]), value)
        })
    }

    /// Espera a que la sonda se relea (cada 0,5 s) sin dormir a ciegas: hasta que dos lecturas seguidas coincidan.
    private func settledProbe(_ app: XCUIApplication) -> [String: Int] {
        var last = probeCounts(app)
        for _ in 0..<10 {
            let pause = expectation(description: "relectura de la sonda")
            pause.isInverted = true
            wait(for: [pause], timeout: 0.6)
            let now = probeCounts(app)
            if now == last { return now }
            last = now
        }
        return last
    }

    // MARK: - Scroll de la revisión

    /// Desplazarse por la revisión no rehace el reparto ni el cuerpo de la pantalla: solo pinta las filas que entran.
    func test_reviewScroll_doesNotRecomputeTheSplitPerRow() {
        let app = XCUIApplication()
        openWhoStep(app)
        if capturesSteps { attach(app, "1-entrada") }
        split(app)
        if capturesSteps { attach(app, "2-revision") }

        let before = settledProbe(app)
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5), "Falta la lista de la revisión.")
        for _ in 0..<3 {
            list.swipeUp(velocity: .slow)
            list.swipeDown(velocity: .slow)
        }
        let after = settledProbe(app)
        let delta = ["body", "rows", "shares"].map { "\($0)=\((after[$0] ?? 0) - (before[$0] ?? 0))" }.joined(separator: " ")
        let note = XCTAttachment(string: "antes del scroll: \(before) · después: \(after) · diferencia: \(delta)")
        note.name = "sonda-scroll"
        note.lifetime = .keepAlways
        add(note)
        // Al desplazarse entran y salen filas: eso se pinta. La pantalla entera y el reparto, no.
        XCTAssertLessThanOrEqual((after["body"] ?? .max) - (before["body"] ?? 0), 1, "El scroll rehízo la revisión: \(delta)")
        XCTAssertLessThanOrEqual((after["shares"] ?? .max) - (before["shares"] ?? 0), 1, "El scroll recalculó el reparto: \(delta)")
    }
}
