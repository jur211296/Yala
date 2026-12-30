//
//  CompartidoGratisSinProUITests.swift
//  YalaUITests
//
//  Barrido de QA de 2.3 antes de la build 13 (29-nov-2026). Decisión de Jürgen del mismo día: nada de Compartido va
//  detrás de Pro, «Dividir una boleta» incluido con foto, voz y texto. Todas las pruebas de Compartido y de Dividir una
//  boleta corrían como Pro (`pro: true`), así que ninguna miraba la decisión. Aquí van como cuenta gratis.
//
//  Para que el «gratis» no se dé por bueno sin medirlo, un caso de control comprueba que en esta misma cuenta la foto
//  personal de Registros SÍ pide Pro: si la app corriera como Pro por error, ese caso caería.
//
//  Capturas del recorrido con `TEST_RUNNER_CAPTURA_BARRIDO=1` (se adjuntan al resultado). Sin `-userTheme` la app va
//  en su tema por defecto, el oscuro.
//

import XCTest

final class CompartidoGratisSinProUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var capturesSteps: Bool { ProcessInfo.processInfo.environment["CAPTURA_BARRIDO"] == "1" }

    /// `TEST_RUNNER_TEXTO_GRANDE=1`: el mismo recorrido con texto de accesibilidad (AX3), para las capturas de lo nuevo.
    private var sizeArguments: [String] {
        ProcessInfo.processInfo.environment["TEXTO_GRANDE"] == "1"
            ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"] : []
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        guard capturesSteps else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// La oferta de Pro no está en pantalla.
    private func assertNoProOffer(_ app: XCUIApplication, _ step: String,
                                  file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(app.descendants(matching: .any)["upgrade_prompt_title"].exists,
                       "\(step): salió la oferta de Pro en una cuenta gratis.", file: file, line: line)
        XCTAssertFalse(app.buttons["receipt_split_see_pro"].exists,
                       "\(step): salió «Ver Pro» en una cuenta gratis.", file: file, line: line)
    }

    // MARK: - Control: la cuenta es gratis de verdad

    /// En la misma cuenta, con las fotos de prueba ya usadas (YAL-860), la foto personal de Registros pide Pro. Sin esto, los otros casos podrían pasar con la app
    /// corriendo como Pro.
    func test_control_laFotoPersonalDeRegistrosPidePro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, deeplink: "records", aiConsent: true, extraArguments: ["-uitest-free-trial-used"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let action = app.buttons["fab_new_transaction"]
        XCTAssertTrue(action.waitForHittable(timeout: 15), "Falta la acción de foto de Registros.")
        app.openImageEntryFromFAB()
        XCTAssertTrue(app.descendants(matching: .any)["upgrade_prompt_title"].waitForExistence(timeout: 10),
                      "En una cuenta gratis la foto personal debería pedir Pro: la cuenta de la prueba no es gratis.")
        attach(app, "00-control-foto-personal-pide-pro")
    }

    // MARK: - Dividir una boleta desde Compartido

    /// Compartido › «Dividir una boleta»: foto, nombres, dictado, reparto y resultado sin ninguna oferta de Pro.
    func test_dividirBoleta_desdeCompartido_fotoDictadoYReparto_sinPro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, seed: "grupos", deeplink: "groups", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "boleta", "-userName", "Jürgen"] + sizeArguments)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let entry = app.buttons["groups_dividir_boleta"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "Falta «Dividir una boleta» en Compartido.")
        // Con texto grande en el SE queda bajo el pliegue: arrastres cortos hasta la franja central.
        let window = app.windows.firstMatch
        for _ in 0..<6 where entry.frame.midY > window.frame.height * 0.6 {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
        }
        XCTAssertTrue(entry.waitForHittable(timeout: 10), "«Dividir una boleta» no se deja tocar en Compartido.")
        attach(app, "01-compartido-entrada")
        entry.tap()
        assertNoProOffer(app, "Al abrir Dividir una boleta")

        let photos = app.buttons["dividir_boleta_source_photos"]
        XCTAssertTrue(photos.waitForHittable(timeout: 10), "La hoja no abrió en Cámara, Fotos y Archivo.")
        photos.tap()
        assertNoProOffer(app, "Al elegir la foto")

        let field = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(field.waitForHittable(timeout: 10), "Falta el campo del nombre.")
        field.tap()
        for name in ["Carla", "Martín"] {
            field.typeText("\(name)\n")
            XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_person_\(name)"].waitForExistence(timeout: 5),
                          "No entró \(name).")
        }
        // Intro con el campo vacío baja el teclado.
        field.typeText("\n")
        expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: app.keyboards)
        waitForExpectations(timeout: 5)
        attach(app, "02-quienes")

        let dictate = app.buttons["dividir_boleta_dictate"]
        XCTAssertTrue(dictate.waitForHittable(timeout: 5), "Falta «O dinos cómo lo dividimos».")
        dictate.tap()
        let done = app.buttons["dividir_boleta_dictation_done"]
        XCTAssertTrue(done.waitForHittable(timeout: 10), "El micrófono no se abrió en una cuenta gratis.")
        assertNoProOffer(app, "Al abrir el dictado")
        attach(app, "03-dictado")
        done.tap()
        let phrase = app.textViews["dividir_boleta_phrase"].exists
            ? app.textViews["dividir_boleta_phrase"] : app.textFields["dividir_boleta_phrase"]
        expectation(for: NSPredicate(format: "value CONTAINS %@", "Martín pagó el lomo"), evaluatedWith: phrase)
        waitForExpectations(timeout: 10)
        assertNoProOffer(app, "Tras dictar")

        let split = app.buttons["dividir_boleta_split"]
        XCTAssertTrue(split.waitForHittable(timeout: 10), "Falta «Repartir».")
        split.tap()
        let next = app.buttons["dividir_boleta_review_continue"]
        XCTAssertTrue(next.waitForExistence(timeout: 20), "No llegó la revisión en una cuenta gratis.")
        assertNoProOffer(app, "En la revisión")
        attach(app, "04-revision")
        next.tap()

        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_hero_amount"].waitForExistence(timeout: 10),
                      "No llegó el resultado.")
        assertNoProOffer(app, "En el resultado")
        attach(app, "05-resultado")
    }

    // MARK: - El botón «Compartido» de Nuevo registro

    /// Nuevo registro › «Compartido» › Persona › Marta: la hoja y el formulario compartido abren sin pedir Pro.
    func test_nuevoRegistro_botonCompartido_hojaYFormulario_sinPro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, seed: "grupos", deeplink: "groups", cloudSession: true, groupsConsent: true,
                            extraArguments: ["-uitest-seed-compartido-persona"] + sizeArguments)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        // Marta se siembra al abrir Compartido: se entra por ahí y se vuelve al Panel.
        XCTAssertTrue(app.buttons["groups_fab_new"].waitForExistence(timeout: 15), "No abrió Compartido.")
        app.selectTab(.panel)
        app.revealPanelFAB().tap()
        let manual = app.buttons["fab_manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5), "El botón + no abrió su menú.")
        manual.tap()

        let note = app.textFields["new_transaction_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 8), "No abrió Nuevo registro.")
        note.tap()
        note.typeText("Cena")
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(app.waitForSettledLayout(of: amount), "El importe no se quedó quieto.")
        amount.tap()
        amount.typeText("84")

        let boton = app.buttons["new_transaction_shared_button"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), "Nuevo registro no tiene el botón «Compartido».")
        XCTAssertTrue(app.waitForSettledLayout(of: boton), "El botón no se quedó quieto.")
        boton.tap()
        XCTAssertTrue(app.descendants(matching: .any)["acceso_compartido_segmento_persona"].waitForExistence(timeout: 8),
                      "El botón no abrió la hoja Grupo | Persona en una cuenta gratis.")
        assertNoProOffer(app, "Al abrir la hoja Grupo | Persona")
        attach(app, "06-hoja-grupo-persona")

        app.descendants(matching: .any)["acceso_compartido_segmento_persona"].tap()
        let marta = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'group_picker_row_' AND label == %@", "Marta")).firstMatch
        XCTAssertTrue(marta.waitForExistence(timeout: 5), "Persona no enseña a Marta.")
        marta.tap()
        XCTAssertTrue(app.textFields["group_expense_amount"].waitForExistence(timeout: 8),
                      "Elegir a Marta no llevó al formulario compartido en una cuenta gratis.")
        assertNoProOffer(app, "En el formulario compartido")
        attach(app, "07-formulario-compartido")
    }
}
