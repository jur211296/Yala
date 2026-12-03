//
//  ExportSoloGastosNoteUITests.swift
//  YalaUITests
//
//  Lote D de «Solo gastos» (K5, auditoría 2.4). «Solo gastos» esconde los ingresos, pero el archivo de «Llévate tus
//  registros» los lleva: con el modo, la pantalla lo avisa debajo del subtítulo. El archivo no cambia. Sin el modo, la
//  pantalla sale como siempre.
//

import XCTest

final class ExportSoloGastosNoteUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_expensesOnly_warnsThatTheFileAlsoCarriesIncome() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-expenses-only"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        openExport(app)

        XCTAssertTrue(app.buttons["export_period_all"].waitForExistence(timeout: 10), "No se abrió la pantalla de exportar.")
        let note = element(app, "export_expenses_only_note")
        XCTAssertTrue(note.waitForExistence(timeout: 5), "Con «Solo gastos» falta el aviso de que salen también los ingresos.")
        XCTAssertTrue(note.label.contains("ingresos"), "El aviso no habla de los ingresos: «\(note.label)».")
        XCTAssertTrue(note.label.contains("Solo gastos"), "El aviso no nombra el modo: «\(note.label)».")
        attach(app, "exportar-solo-gastos")
    }

    func test_normalMode_hasNoNote() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        openExport(app)

        // Primero la pantalla cargada: si no, la ausencia del aviso no mira nada.
        XCTAssertTrue(app.buttons["export_period_all"].waitForExistence(timeout: 10), "No se abrió la pantalla de exportar.")
        XCTAssertTrue(element(app, "export_count_line").waitForExistence(timeout: 10), "Falta la línea de lo que saldrá.")
        XCTAssertFalse(element(app, "export_expenses_only_note").exists, "Sin el modo, el aviso de «Solo gastos» no sale.")
        attach(app, "exportar-normal")
    }

    // MARK: - Ayudantes

    private func openExport(_ app: XCUIApplication) {
        app.openProfile()
        let exportRow = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Exportar registros")).firstMatch
        XCTAssertTrue(exportRow.waitForExistence(timeout: 10), "No apareció la fila Exportar registros en el Perfil.")
        var swipes = 0
        while !exportRow.isHittable && swipes < 14 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(exportRow.isHittable, "La fila Exportar registros no se puede tocar.")
        XCTAssertTrue(exportRow.isEnabled, "La fila Exportar registros está desactivada: ¿el seed no trajo registros?")
        exportRow.tap()
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
