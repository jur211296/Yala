//
//  CompartidoEstandarCapturasUITests.swift
//  YalaUITests
//
//  Capturas del antes y el después del encargo «Compartido estándar» (29-nov-2026): los cuatro accesos (Bandeja, Nuevo
//  registro, Editar gasto, gasto dentro de Compartido), «Esto leí» y la hoja de grupo o persona. No fija nada. Se corre a
//  mano con `TEST_RUNNER_CAPTURA_DIR=<carpeta>`; opcionales `TEST_RUNNER_CAPTURA_PREFIJO` («antes»/«despues») y
//  `TEST_RUNNER_CAPTURA_TEXTO` (categoría de texto). Sin la carpeta, se salta. Datos de prueba, nunca reales.
//

import XCTest

final class CompartidoEstandarCapturasUITests: XCTestCase {

    private var folder: String?
    private var prefijo = "despues"
    private var extra: [String] = []
    private var sufijo = ""

    override func setUpWithError() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        folder = env["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
        prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
        if let size = env["CAPTURA_TEXTO"] {
            extra += ["-UIPreferredContentSizeCategoryName", size]
            sufijo = "-texto-grande"
        }
    }

    // MARK: - Bandeja

    func test_1_bandeja() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos-invitado", cloudSession: true, groupsConsent: true,
                            extraArguments: extra + ["-uitest-seed-compartido-persona"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        let inbox = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inbox.waitForExistence(timeout: 15))
        inbox.tap()
        let row = app.buttons["inbox_draft_row_Almuerzo equipo"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        row.tap()
        XCTAssertTrue(app.buttons["inbox_approve_button"].waitForExistence(timeout: 8))
        pause(1)
        shot(app, "bandeja")
        let chip = app.buttons["draft_editor_group_chip"]
        if chip.waitForExistence(timeout: 5) {
            chip.tap()
            pause(1.2)
            chooseGroupSide(app)
            shot(app, "bandeja-al-tocar")
        }
    }

    // MARK: - Nuevo registro

    func test_2_nuevoRegistro() {
        // Marta se siembra al abrir Compartido: se entra por ahí y se vuelve al Panel.
        let app = launchGrupos(deeplink: "groups")
        _ = app.buttons["groups_fab_new"].waitForExistence(timeout: 15)
        app.selectTab(.panel)
        app.revealPanelFAB().tap()
        let manual = app.buttons["fab_manual"]
        if manual.waitForExistence(timeout: 3) { manual.tap() }
        XCTAssertTrue(app.buttons["new_transaction_save"].waitForExistence(timeout: 8), "No abrió Nuevo registro.")
        pause(1)
        dismissKeyboardIfAny(app)
        shot(app, "nuevo-registro")
        let boton = app.buttons["new_transaction_shared_button"]
        if boton.waitForExistence(timeout: 3) {
            boton.tap()
            pause(1.2)
            chooseGroupSide(app)
            shot(app, "nuevo-registro-hoja")
        }
    }

    // MARK: - Editar gasto

    func test_3_editarGasto() {
        let app = launchGrupos()
        openBusEditor(app)
        pause(1)
        shot(app, "editar-gasto")
        let convert = app.buttons["new_transaction_convert_to_group"]
        if convert.waitForExistence(timeout: 3) {
            convert.tap()
            pause(1.5)
            chooseGroupSide(app)
            shot(app, "editar-gasto-al-tocar")
        }
    }

    // MARK: - Gasto dentro de Compartido y la hoja

    func test_4_gastoCompartido_yHoja() {
        let app = launchGrupos(deeplink: "groups")
        // Variante B (2-dic-2026): con grupos, «Nuevo gasto» va en el menú del «+».
        XCTAssertTrue(app.tapGroupsFABOption("groups_fab_new_expense", timeout: 15), "No apareció «Nuevo gasto» en Compartido.")
        XCTAssertTrue(app.textFields["group_expense_amount"].waitForExistence(timeout: 8))
        pause(1)
        dismissKeyboardIfAny(app)
        shot(app, "gasto-compartido")
        let chip = app.descendants(matching: .any).matching(identifier: "group_expense_group_chip").firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        pause(1.2)
        let grupo = app.descendants(matching: .any)["acceso_compartido_segmento_grupo"]
        if grupo.waitForExistence(timeout: 3) { grupo.tap(); pause(0.8) }
        shot(app, "hoja-grupo")
        let persona = app.buttons["acceso_compartido_segmento_persona"]
        if persona.waitForExistence(timeout: 3) {
            persona.tap()
            pause(1)
            shot(app, "hoja-persona")
        }
    }

    // MARK: - Esto leí

    func test_5_estoLei() {
        let app = XCUIApplication()
        app.launchForUITest(
            pro: true, seed: "grupos", aiConsent: true, cloudSession: true, groupsConsent: true,
            extraArguments: extra + ["-uitest-image-result", "one", "-uitest-image-autoclose-seconds", "60",
                                     "-cuentaSola.porqueVeces", "0"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.revealPanelFAB().tap()
        let image = app.buttons["fab_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 8))
        image.tap()
        let photos = app.buttons["image_source_photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 15))
        photos.tap()
        XCTAssertTrue(app.staticTexts["image_review_title"].waitForExistence(timeout: 20))
        pause(1.5)
        shot(app, "esto-lei")
        let boton = app.buttons["voice_draft_chip_shared"]
        if boton.waitForExistence(timeout: 3) {
            boton.tap()
            pause(1.2)
            chooseGroupSide(app)
            shot(app, "esto-lei-hoja")
        }
    }

    // MARK: - Ayudantes

    private func launchGrupos(deeplink: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: deeplink, cloudSession: true, groupsConsent: true,
                            extraArguments: extra + ["-uitest-seed-today-record", "-uitest-seed-compartido-persona"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        return app
    }

    /// El «Bus» de hoy desde Estadísticas › Registros (molde de `PersonalToGroupConversionUITests`).
    private func openBusEditor(_ app: XCUIApplication) {
        app.selectTab(.statistics)
        let recordsChip = app.buttons["detail_chip_registros"]
        XCTAssertTrue(recordsChip.waitForExistence(timeout: 10))
        let chipsBar = app.scrollViews.containing(.button, identifier: "detail_chip_insights").firstMatch
        if chipsBar.exists { chipsBar.swipeLeft() }
        recordsChip.tap()
        let row = app.buttons.matching(identifier: "record_row")
            .matching(NSPredicate(format: "label CONTAINS 'Bus'")).firstMatch
        var swipes = 0
        while !(row.exists && row.isHittable), swipes < 8 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        let edit = app.buttons["transaction_detail_edit"]
        for _ in 0..<2 where !edit.exists {
            _ = app.waitForSettledLayout(of: row, timeout: 5)
            guard row.exists, row.isHittable else { break }
            row.tap()
            if edit.waitForExistence(timeout: 8) { break }
        }
        XCTAssertTrue(edit.waitForExistence(timeout: 2), "El detalle no ofrece «Editar».")
        edit.tap()
        XCTAssertTrue(app.buttons["new_transaction_save"].waitForExistence(timeout: 8), "No abrió el editor.")
    }

    private func dismissKeyboardIfAny(_ app: XCUIApplication) {
        guard app.keyboards.count > 0 else { return }
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)))
        pause(0.8)
    }

    /// La hoja recuerda el último lado usado: para la captura, Grupo.
    private func chooseGroupSide(_ app: XCUIApplication) {
        let grupo = app.descendants(matching: .any)["acceso_compartido_segmento_grupo"]
        if grupo.waitForExistence(timeout: 3) { grupo.tap(); pause(0.8) }
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: seconds)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(prefijo)-\(name)\(sufijo).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }
}
