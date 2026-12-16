//
//  RecordsLote8UITests.swift
//  YalaUITests
//
//  Auditoría UX 2.2 · lote 8 (Registros), lo decidido que se ve en pantalla:
//  - L8-1: Registros en el primer bloque de Más, junto a Panel.
//  - L8-4: Duplicar y Eliminar al pie del detalle; Duplicar abre la copia.
//  - L8-7: borrar pregunta en una alerta que nombra el registro y trae Cancelar, desde el detalle y desde el menú.
//  - L8-8: la copia se titula «Duplicar registro».
//  - L8-9: «Cambiar categoría» (antes «Cambiar subcategoría») marca la actual y, al elegir otra, avisa con Deshacer.
//  - L8-12: «Seleccionar» a la vista, la línea de ayuda y la barra con Eliminar y Editar con texto.
//  Seed `minimal`, idioma fijo de la suite (es-419).
//

import XCTest

final class RecordsLote8UITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launchInRecords(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(deeplink: "records", extraArguments: extraArguments)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(firstRow(app).waitForExistence(timeout: 15), "No hay filas de registro.")
        return app
    }

    private func firstRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(identifier: "record_row").firstMatch
    }

    /// El primer gasto de la lista. La etiqueta empieza por el tipo si el registro no tiene nota («Gasto, S/ 20.00, …») y
    /// lo lleva en segundo lugar si la tiene («Bus, Gasto, …»).
    private func firstExpenseRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND (label BEGINSWITH 'Gasto, ' OR label CONTAINS ', Gasto, ')"))
            .firstMatch
    }

    /// Un botón del pie del detalle. En iPad el registro se abre en la columna de al lado, y el id de esa columna
    /// (`transaction_detail_column`) pisa el de sus botones: ahí se busca por la etiqueta dentro de la columna (medido el
    /// 2026-12-15 en el árbol del iPad Pro 13, iOS 27.2).
    private func detailFooterButton(_ app: XCUIApplication, _ id: String, label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "identifier == %@ OR (identifier == 'transaction_detail_column' AND label == %@)", id, label))
            .firstMatch
    }

    // MARK: - L8-1

    /// L8-1 con la vista Más 2.4 (opción B, 11-dic-2026): Panel y Registros son las dos tarjetas grandes de arriba, en la
    /// misma fila y con Registros a la derecha, y las dos se ven sin desplazar. Antes del rediseño Registros iba debajo
    /// de Panel, y esta prueba lo seguía pidiendo (YAL-413). Con texto de accesibilidad van una por fila: lo fija
    /// `VistaMasUITests.test_pasadaAX5`.
    func test_more_recordsCardSitsRightOfPanelInTheTopRow() throws {
        let app = XCUIApplication()
        // «Arriba, en grande» de fábrica, por argumento: la elección sobrevive a `-uitest-reset`, y otra prueba que la
        // cambie y caiga a medias no puede decidir esta.
        app.launchForUITest(extraArguments: ["-moreTopAccesses", "panel,records"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("El orden de las tarjetas")
        app.selectTabExpandingCompactBar(.more)

        let panel = app.buttons["more_card_panel"].firstMatch
        let records = app.buttons["more_card_records"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 10), "Más no trae la tarjeta de Panel.")
        XCTAssertTrue(records.waitForExistence(timeout: 5), "Más no trae la tarjeta de Registros.")
        _ = app.waitForSettledLayout(of: records)

        let window = app.windows.firstMatch.frame
        XCTAssertTrue(window.contains(panel.frame) && window.contains(records.frame),
                      "Panel (\(panel.frame)) y Registros (\(records.frame)) tienen que verse sin desplazar Más.")
        XCTAssertEqual(records.frame.minY, panel.frame.minY, accuracy: 1, "Registros va en la fila de Panel.")
        XCTAssertGreaterThanOrEqual(records.frame.minX, panel.frame.maxX - 0.5, "Registros va a la derecha de Panel.")
        let groups = app.buttons["more_card_groups"].firstMatch
        if groups.exists {
            XCTAssertGreaterThan(groups.frame.minY, records.frame.maxY, "«Grupos» va en las filas, debajo de las dos tarjetas.")
        }
    }

    // MARK: - L8-4 / L8-7

    func test_detail_deleteAsksNamingTheRecord_cancelKeepsIt_deleteRemovesIt() {
        let app = launchInRecords()
        let label = firstRow(app).label
        firstRow(app).tap()

        let delete = detailFooterButton(app, "transaction_detail_delete", label: "Eliminar")
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "El detalle no ofrece Eliminar al pie.")
        XCTAssertTrue(detailFooterButton(app, "transaction_detail_duplicate", label: "Duplicar").exists,
                      "El detalle no ofrece Duplicar al pie.")
        delete.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Eliminar no preguntó con una alerta.")
        XCTAssertTrue(alert.label.hasPrefix("¿Eliminar «"), "La pregunta no nombra el registro: «\(alert.label)».")
        XCTAssertTrue(alert.buttons["Cancelar"].firstMatch.exists, "La alerta no trae Cancelar.")
        alert.buttons["Cancelar"].firstMatch.tap()
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "Cancelar cerró el detalle.")

        delete.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Eliminar"].firstMatch.tap()
        XCTAssertTrue(delete.waitForNonExistence(timeout: 5), "El detalle no se cerró tras eliminar.")
        // Por su etiqueta y no contando filas: la lista es perezosa y, al salir una, entra la siguiente (desde UX 2.2 ·
        // L15-13 el registro sale de la lista en el acto y se borra al terminar el aviso con «Deshacer»).
        let gone = app.buttons.matching(identifier: "record_row").matching(NSPredicate(format: "label == %@", label))
        let deadline = Date().addingTimeInterval(5)
        while gone.firstMatch.exists, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertFalse(gone.firstMatch.exists, "El registro sigue en la lista.")
    }

    // MARK: - L8-4 / L8-8

    func test_detail_duplicate_opensTheCopyTitledDuplicate() {
        let app = launchInRecords()
        firstRow(app).tap()

        let duplicate = detailFooterButton(app, "transaction_detail_duplicate", label: "Duplicar")
        XCTAssertTrue(duplicate.waitForExistence(timeout: 5), "El detalle no ofrece Duplicar al pie.")
        duplicate.tap()

        XCTAssertTrue(app.buttons["new_transaction_save"].waitForExistence(timeout: 10), "Duplicar no abrió el editor.")
        // Desde la hoja B1 el título dice el tipo: «Duplicar gasto», «Duplicar ingreso»…
        let title = app.descendants(matching: .any)["new_transaction_title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Falta el título de la copia.")
        XCTAssertTrue(title.label.hasPrefix("Duplicar"), "La copia no se titula «Duplicar …» (\(title.label)).")
        XCTAssertTrue(app.openNewTransactionMoreAction("new_transaction_favorite_action").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["new_transaction_delete_action"].exists,
                       "La copia sin guardar no puede ofrecer Eliminar (borraría el original).")
        app.dismissNewTransactionMoreMenu()
    }

    // MARK: - L8-7 desde el menú de la fila

    func test_rowMenuDelete_isACenteredAlertWithCancel() {
        let app = launchInRecords()
        firstRow(app).press(forDuration: 1.2)

        let delete = app.buttons["Eliminar"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "La pulsación larga no abrió el menú del registro.")
        delete.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Eliminar desde el menú no preguntó con una alerta.")
        XCTAssertTrue(alert.label.hasPrefix("¿Eliminar «"), "La pregunta no nombra el registro: «\(alert.label)».")
        XCTAssertTrue(alert.buttons["Cancelar"].firstMatch.exists, "La alerta no trae Cancelar.")
        alert.buttons["Cancelar"].firstMatch.tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
    }

    // MARK: - L8-9

    func test_changeSubcategory_marksTheCurrent_andUndoesFromTheNotice() {
        // El aviso dura 5 s y entre que sale y se toca «Deshacer» se espera a que la hoja se cierre: en un runner frío del
        // CI no cabía (rojo 3 de 3 en las nocturnas del 23, 25 y 26-oct). Molde: `UXAudit22Lote08UITests`.
        let app = launchInRecords(extraArguments: ["-uitest-undo-notice-seconds", "30"])
        // El primer GASTO, no la primera fila: la semilla `minimal` siembra una transferencia los días 10 y 25 y esos días
        // encabeza la lista. A una transferencia el menú no le ofrece «Cambiar categoría» (su subcategoría es de
        // sistema), y el caso caía 3 de 3 esos días (nocturnas del 10 y del 25-nov). Molde: `RecordsLote8BUITests`.
        let expense = firstExpenseRow(app)
        XCTAssertTrue(expense.waitForExistence(timeout: 10), "No hay ningún gasto en Registros.")
        expense.press(forDuration: 1.2)

        let change = app.buttons["Cambiar categoría"].firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: 5), "El menú no ofrece cambiar la categoría.")
        change.tap()

        // La hoja se titula «Cambiar categoría» desde el lote decidido 2.2 · 02 (`records.l8.changeSubcategoryTitle`),
        // igual que la entrada del menú. 10 s y no 5: en el runner frío la hoja tarda en subir tras cerrarse el menú
        // (nocturna del 13-nov, día sin transferencia).
        let sheetTitle = app.navigationBars["Cambiar categoría"]
        let sheet = app.otherElements["record_subcategory_change_sheet"].firstMatch
        XCTAssertTrue(sheetTitle.waitForExistence(timeout: 10), "La hoja no se titula «Cambiar categoría».")
        XCTAssertTrue(app.descendants(matching: .any)["record_subcategory_change_record"].exists || sheet.exists,
                      "La hoja no dice qué registro cambia.")

        let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'record_subcategory_option_'"))
        XCTAssertTrue(options.firstMatch.waitForExistence(timeout: 5), "La hoja no trae opciones.")
        let current = options.matching(NSPredicate(format: "selected == true")).firstMatch
        XCTAssertTrue(current.exists, "La subcategoría actual no va marcada.")

        // Otra que no sea la actual.
        var other: XCUIElement?
        for index in 0..<min(options.count, 12) {
            let candidate = options.element(boundBy: index)
            if !candidate.isSelected, candidate.isHittable { other = candidate; break }
        }
        guard let other else { return XCTFail("No hay otra subcategoría a la vista.") }
        other.tap()

        let undo = app.buttons["record_subcategory_change_undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Tras elegir no salió el aviso con Deshacer.")
        XCTAssertTrue(sheetTitle.waitForNonExistence(timeout: 5), "La hoja no se cerró.")
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "Deshacer no retiró el aviso.")
    }

    // MARK: - L8-12

    func test_selection_visibleButton_hint_thenBarWithLabelledActions() {
        let app = launchInRecords()

        let select = app.buttons["records_select_visible"]
        XCTAssertTrue(select.waitForExistence(timeout: 5), "«Seleccionar» no está a la vista en la barra de arriba.")
        select.tap()

        XCTAssertTrue(app.descendants(matching: .any)["records_selection_hint"].waitForExistence(timeout: 5),
                      "Al entrar no se dice qué hacer.")

        firstRow(app).tap()
        let delete = app.buttons["bulk_delete_button"]
        let edit = app.buttons["bulk_edit_button"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "La barra no trae Eliminar.")
        XCTAssertTrue(edit.exists, "La barra no trae Editar.")
        XCTAssertEqual(delete.label, "Eliminar")
        XCTAssertEqual(edit.label, "Editar")
        XCTAssertTrue(app.staticTexts["1 seleccionado"].exists, "El recuento no dice «1 seleccionado».")

        delete.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Borrar lo elegido no preguntó con una alerta centrada.")
        XCTAssertTrue(alert.label.hasPrefix("¿Eliminar «"), "Con uno elegido, la pregunta lo nombra: «\(alert.label)».")
        XCTAssertTrue(alert.buttons["Cancelar"].firstMatch.exists, "La alerta no trae Cancelar.")
        alert.buttons["Cancelar"].firstMatch.tap()
    }
}
