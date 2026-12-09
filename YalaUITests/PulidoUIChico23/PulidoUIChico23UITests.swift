//
//  PulidoUIChico23UITests.swift
//  YalaUITests
//
//  Pulido chico de 2.3 (encargo del 29-nov-2026), en el iPhone SE:
//  1. La fila desplegada de la lista de varios borradores lleva «Compartido» y abre la hoja Grupo | Persona.
//  3. El chip de la cuenta de lo leído (medida; el arreglo, si hace falta, va en la tarjeta).
//  4. «Ver menos −» del Sankey no queda bajo el botón flotante de Yala IA.
//  5. La foto de Grupos enseña la nota de quién comió qué sin cortarla.
//
//  Con `TEST_RUNNER_CAPTURA_DIR=<carpeta>` y `TEST_RUNNER_CAPTURA_PREFIJO=antes|despues` guarda además las capturas.
//

import XCTest

final class PulidoUIChico23UITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Capturas (opcionales)

    private func shot(_ app: XCUIApplication, _ name: String) {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["CAPTURA_DIR"] else { return }
        let prefix = env["CAPTURA_PREFIJO"] ?? "despues"
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(prefix)-\(name).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func openPhoto(_ app: XCUIApplication, profile: String, seed: String) {
        app.launchForUITest(
            pro: true, seed: seed, aiConsent: true,
            extraArguments: ["-uitest-image-result", profile, "-cuentaSola.porqueVeces", "0"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.revealPanelFAB().tap()
        let image = app.buttons["fab_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 5))
        image.tap()
        let photos = app.buttons["image_source_photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 15))
        photos.tap()
        XCTAssertTrue(app.staticTexts["image_review_title"].waitForExistence(timeout: 20), "No llegó lo leído.")
        pause(1.5)
    }

    // MARK: - 1. Compartido en la lista de varios

    func test_1_listaDeVarios_laFilaDesplegadaLlevaCompartido() {
        let app = XCUIApplication()
        openPhoto(app, profile: "many", seed: "grupos")
        XCTAssertTrue(element(app, "multi_review_summary").waitForExistence(timeout: 10), "No es la hoja de varios.")
        // Una fila desplegada: la primera incompleta sale sola; si no, se despliega la primera.
        if !app.buttons["esto_lei_ver_todo"].waitForExistence(timeout: 3) {
            app.buttons["voice_draft_row"].firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["esto_lei_ver_todo"].waitForExistence(timeout: 5), "Ninguna fila desplegada.")
        let shared = app.buttons["voice_draft_chip_shared"].firstMatch
        _ = shared.waitForExistence(timeout: 5)
        shot(app, "1-varios-borradores")
        XCTAssertTrue(shared.exists, "La fila desplegada no lleva «Compartido».")
        // El monto de la fila entero: dentro de la ventana y a su ancho.
        let amount = app.staticTexts["esto_lei_amount"].firstMatch
        XCTAssertTrue(amount.exists)
        XCTAssertLessThanOrEqual(amount.frame.maxX, app.windows.firstMatch.frame.maxX)
        shared.tap()
        XCTAssertTrue(element(app, "acceso_compartido_segmentos").waitForExistence(timeout: 5),
                      "«Compartido» no abrió la hoja Grupo | Persona.")
    }

    // MARK: - 3. Chip de la cuenta

    func test_3_chipDeLaCuenta_enteroEnElSE() throws {
        let app = XCUIApplication()
        openPhoto(app, profile: "one", seed: "ficha")
        let chip = app.buttons["voice_draft_chip_account"].firstMatch
        let date = app.buttons["voice_draft_chip_date"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        shot(app, "3-chip-cuenta-se")
        // La etiqueta de VoiceOver va siempre entera: lo que se mide es dónde queda. En el SE «Hoy · Cuenta Principal · #»
        // no cabe en una línea, así que la cuenta tiene que haber bajado a la suya (si no, sale «Cuenta Princi…»).
        try XCTSkipIf(app.windows.firstMatch.frame.width > 380, "Solo se mide en el iPhone SE.")
        XCTAssertGreaterThan(chip.frame.minY, date.frame.maxY,
                             "En el SE la cuenta sigue en la línea de «Hoy» y se corta: \(chip.frame) / \(date.frame).")
        XCTAssertLessThanOrEqual(chip.frame.maxX, app.windows.firstMatch.frame.maxX)
    }

    // MARK: - 4. Ver menos del Sankey

    func test_4_verMenos_noQuedaBajoYalaIA() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "realista", deeplink: "statistics", extraArguments: ["-defaultPeriod", "thisYear"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 120))
        let chip = app.buttons["detail_chip_categorías"]
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "El chip Distribución no apareció.")
        chip.tap()
        // El Sankey vive en «Gráficas».
        let modes = app.buttons.matching(identifier: "distribution_content_mode")
        XCTAssertTrue(modes.element(boundBy: 1).waitForExistence(timeout: 10), "Falta «Gráficas».")
        modes.element(boundBy: 1).tap()
        pause(1)
        let toggle = app.buttons["sankey_subcategories_toggle"]
        var tries = 0
        while !(toggle.exists && toggle.frame.maxY < app.windows.firstMatch.frame.maxY - 40) && tries < 20 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        XCTAssertTrue(toggle.exists, "No apareció «Ver subcategorías».")
        toggle.tap()
        pause(1)
        // Lleva «Ver menos» justo encima del borde de abajo, donde vive el botón de Yala IA.
        let window = app.windows.firstMatch.frame
        let start = toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let target = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: toggle.frame.midX, dy: window.maxY - 120))
        if toggle.frame.midY < window.maxY - 120 {
            start.press(forDuration: 0.05, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        pause(1)
        shot(app, "4-ver-menos")
        let fab = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "fab_")).allElementsBoundByIndex
            .filter { $0.exists && $0.isHittable && $0.frame.minX > window.midX && $0.frame.maxY > window.maxY - 220 }
        for button in fab {
            XCTAssertFalse(button.frame.intersects(toggle.frame),
                           "«Ver menos» queda bajo «\(button.identifier)»: \(toggle.frame) / \(button.frame).")
        }
        XCTAssertTrue(toggle.isHittable, "«Ver menos» no se puede tocar.")
    }

    // MARK: - 5. Foto de Grupos

    func test_5_fotoDeGrupos_enseniaLaNotaEnElSE() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "cusco"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        // Variante B (2-dic-2026): Foto va en el menú del «+» de Grupos.
        XCTAssertTrue(app.tapGroupsFABOption("groups_fab_photo", timeout: 15), "No está Foto en el «+» de Grupos.")
        // Con varios grupos, primero se elige uno.
        let pickerRow = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "group_picker_row_")).firstMatch
        if !app.buttons["group_photo_source_photos"].waitForExistence(timeout: 3), pickerRow.waitForExistence(timeout: 3) {
            pickerRow.tap()
        }
        let phrase = app.textFields["receipt_split_phrase"]
        XCTAssertTrue(phrase.waitForExistence(timeout: 10), "No se abrió la hoja de Foto.")
        pause(1.5)
        shot(app, "5-foto-grupos-se")
        let window = app.windows.firstMatch.frame
        // Debajo del campo va la nota de una o dos líneas: tiene que caber antes del borde de abajo.
        XCTAssertLessThanOrEqual(phrase.frame.maxY + 44, window.maxY, "La nota queda cortada por abajo.")
    }
}
