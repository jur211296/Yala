//
//  CompartidoEstandarUITests.swift
//  YalaUITests
//
//  Compartido estándar (encargo del 29-nov-2026): el mismo botón «Compartido» abre la misma hoja «Grupo | Persona» desde
//  Nuevo registro, Editar gasto, la Bandeja y el gasto dentro de Compartido, y elegir lleva al formulario compartido con lo
//  ya escrito. Datos de prueba: seed `grupos` («Viaje a Cusco», «Viaje a Lima») y la persona sembrada «Marta».
//

import XCTest

final class CompartidoEstandarUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(seed: String = "grupos", deeplink: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: seed, deeplink: deeplink, cloudSession: true, groupsConsent: true,
                            extraArguments: ["-uitest-seed-today-record", "-uitest-seed-compartido-persona"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    /// La hoja abierta: el selector «Grupo | Persona» con sus dos lados.
    private func assertSheetOpen(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.descendants(matching: .any)["acceso_compartido_segmento_grupo"].waitForExistence(timeout: 8),
                      "El botón no abrió la hoja Grupo | Persona.", file: file, line: line)
        XCTAssertTrue(app.descendants(matching: .any)["acceso_compartido_segmento_persona"].exists,
                      "Falta el lado Persona.", file: file, line: line)
    }

    /// Elige un lado de la hoja. La hoja recuerda el último usado entre aperturas (y `-uitest-reset` no lo borra), así
    /// que cada caso elige el suyo en vez de suponer el inicial.
    private func chooseSide(_ app: XCUIApplication, _ side: String) {
        let segment = app.descendants(matching: .any)["acceso_compartido_segmento_\(side)"]
        XCTAssertTrue(segment.waitForExistence(timeout: 5), "Falta el lado \(side).")
        segment.tap()
    }

    private func bubble(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'group_picker_row_' AND label == %@", name)).firstMatch
    }

    // MARK: - Nuevo registro

    /// Monto y descripción escritos, «Compartido» → Persona → Marta: el formulario compartido abre con lo escrito.
    func test_nuevoRegistro_compartido_persona_llegaAlFormularioConLoEscrito() {
        // Marta se siembra al abrir Compartido (`CompartidoUITestSeed`): se entra por ahí y se vuelve al Panel.
        let app = launch(deeplink: "groups")
        XCTAssertTrue(app.buttons["groups_fab_new"].waitForExistence(timeout: 15), "No abrió Compartido.")
        app.selectTab(.panel)
        app.revealPanelFAB().tap()
        let manual = app.buttons["fab_manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5), "El botón + no abrió su menú.")
        // Desde el 29-nov-2026 el menú del + ya no ofrece «Grupo»: lo compartido va por el botón «Compartido».
        XCTAssertFalse(app.buttons["panel_fab_group"].exists, "El menú del + volvió a ofrecer «Grupo».")
        manual.tap()
        // Primero la descripción y después el importe (molde de `TransactionFormDecided02UITests`): tocar la descripción
        // justo después de escribir el importe caía donde el formulario aún se estaba colocando.
        let note = app.textFields["new_transaction_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 8), "No abrió Nuevo registro.")
        note.tap()
        note.typeText("Cena")
        XCTAssertTrue((note.value as? String ?? "").contains("Cena"), "La descripción no llegó al campo.")
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(app.waitForSettledLayout(of: amount), "El importe no se quedó quieto.")
        amount.tap()
        amount.typeText("84")

        // El botón va arriba de la descripción, fuera del alcance del teclado: se toca con el formulario quieto, y él
        // mismo baja el teclado.
        let boton = app.buttons["new_transaction_shared_button"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), "Nuevo registro no tiene el botón «Compartido».")
        XCTAssertEqual(boton.value as? String, "Yo", "Sin nada elegido, el botón dice «Yo».")
        XCTAssertLessThan(boton.frame.maxY, note.frame.minY, "El botón va arriba de la descripción (opción B).")
        XCTAssertTrue(app.waitForSettledLayout(of: boton), "El botón no se quedó quieto.")
        boton.tap()
        assertSheetOpen(app)

        // En Grupo: los grupos sí, Marta no.
        chooseSide(app, "grupo")
        XCTAssertTrue(bubble(app, "Viaje a Cusco").waitForExistence(timeout: 5), "Grupo no enseña los grupos.")
        XCTAssertFalse(bubble(app, "Marta").exists, "Marta es una persona: no va en Grupo.")
        XCTAssertTrue(app.buttons["acceso_compartido_crear_grupo"].exists, "Falta «Crear grupo» arriba en Grupo.")

        chooseSide(app, "persona")
        let marta = bubble(app, "Marta")
        XCTAssertTrue(marta.waitForExistence(timeout: 5), "Persona no enseña a Marta.")
        XCTAssertTrue(app.buttons["compartido_write_name"].exists, "Falta «Escribir un nombre» arriba en Persona.")
        marta.tap()

        let groupAmount = app.textFields["group_expense_amount"]
        XCTAssertTrue(groupAmount.waitForExistence(timeout: 8), "Elegir no llevó al formulario compartido.")
        XCTAssertTrue((groupAmount.value as? String ?? "").contains("84"),
                      "El monto escrito no viajó: \(groupAmount.value as? String ?? "")")
    }

    // MARK: - Editar gasto

    /// El registro guardado: «Compartido» abre la hoja y elegir el grupo lleva a su revisión (la conversión de siempre).
    func test_editarGasto_compartido_grupo_llegaALaRevision() {
        let app = launch()
        app.openTodayBusEditorForSharing()
        let boton = app.buttons["new_transaction_convert_to_group"]
        XCTAssertTrue(boton.waitForExistence(timeout: 8), "Editar gasto no tiene el botón «Compartido».")
        boton.tap()
        assertSheetOpen(app)
        chooseSide(app, "grupo")
        let cusco = bubble(app, "Viaje a Cusco")
        XCTAssertTrue(cusco.waitForExistence(timeout: 5))
        cusco.tap()
        XCTAssertTrue(app.buttons["group_expense_save"].waitForExistence(timeout: 8),
                      "Elegir el grupo no abrió la revisión del gasto compartido.")
    }

    // MARK: - Gasto dentro de Compartido

    /// El grupo elegido va arriba, en el botón; abre la misma hoja y cambiar a una persona cambia el formulario.
    func test_gastoCompartido_botonArriba_cambiaAPersona() {
        let app = launch(deeplink: "groups")
        // Variante B (2-dic-2026): con grupos, «Nuevo gasto» va en el menú del «+».
        XCTAssertTrue(app.tapGroupsFABOption("groups_fab_new_expense", timeout: 15))
        let amount = app.textFields["group_expense_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 8))

        let chip = app.descendants(matching: .any).matching(identifier: "group_expense_group_chip").firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "Falta el botón del grupo.")
        XCTAssertLessThan(chip.frame.maxY, amount.frame.minY, "El grupo va arriba, sobre la descripción (opción B).")
        chip.tap()
        assertSheetOpen(app)
        chooseSide(app, "persona")
        let marta = bubble(app, "Marta")
        XCTAssertTrue(marta.waitForExistence(timeout: 5))
        marta.tap()
        let switched = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'Marta'"), object: chip)
        XCTAssertEqual(XCTWaiter().wait(for: [switched], timeout: 8), .completed, "El botón no pasó a Marta.")
    }

    // MARK: - Bandeja

    /// En la Bandeja el botón reemplaza al chip «Grupo»: elegir marca el grupo y «Guardar» sigue al formulario.
    func test_bandeja_compartido_eligeYGuardaVaAlFormulario() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos-invitado", cloudSession: true, groupsConsent: true)
        XCTAssertTrue(app.waitForUITestReady())
        let inbox = app.buttons["panel_inbox_button"]
        XCTAssertTrue(inbox.waitForExistence(timeout: 15))
        inbox.tap()
        let row = app.buttons["inbox_draft_row_Almuerzo equipo"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        row.tap()
        let chip = app.buttons["draft_editor_group_chip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 8), "La Bandeja no tiene el botón «Compartido».")
        chip.tap()
        assertSheetOpen(app)
        chooseSide(app, "grupo")
        let cusco = bubble(app, "Viaje a Cusco")
        XCTAssertTrue(cusco.waitForExistence(timeout: 5))
        cusco.tap()
        let chose = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'Viaje a Cusco'"), object: chip)
        XCTAssertEqual(XCTWaiter().wait(for: [chose], timeout: 8), .completed, "El botón no enseña el grupo elegido.")
        app.buttons["inbox_approve_button"].tap()
        XCTAssertTrue(app.textFields["group_expense_amount"].waitForExistence(timeout: 8),
                      "«Guardar» con el grupo no siguió al formulario compartido.")
    }
}
