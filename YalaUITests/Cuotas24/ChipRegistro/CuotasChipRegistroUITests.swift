//
//  CuotasChipRegistroUITests.swift
//  YalaUITests
//
//  El chip de cuotas junto a «Yo» (3B y 2A de Jürgen, 11-dic-2026):
//  - Nuevo registro: con «Ahorros QA» no está; con la «Visa QA» sí, abre el formulario de cuotas antes de guardar y el
//    gasto se guarda ya con 6 cuotas (el detalle en Registros lo dice).
//  - Editor de la Bandeja: el borrador sobre la Visa tiene el chip, se aprueba con 6 cuotas, y con «Ahorros QA» el chip
//    se va.
//  Semilla `tarjeta-limite` (Visa QA y Ahorros QA) más el borrador de `-uitest-seed-registro-unificado` sobre la Visa.
//

import XCTest

final class CuotasChipRegistroUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func lanzar() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "tarjeta-limite", extraArguments: ["-uitest-seed-registro-unificado"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func esperar(_ elemento: XCUIElement, _ mensaje: String, timeout: TimeInterval = 10,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(elemento.waitForExistence(timeout: timeout), mensaje, file: file, line: line)
    }

    /// Elige una cuenta por su nombre desde el chip de cuenta del formulario.
    private func elegirCuenta(_ app: XCUIApplication, chip: String, _ nombre: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        _ = app.openSelectorFirstRow(chip: chip, rowPrefix: "account_selector_row_", file: file, line: line)
        let fila = app.buttons["account_selector_row_\(nombre)"]
        esperar(fila, "No está «\(nombre)» en el selector de cuentas.", file: file, line: line)
        fila.tap()
        XCTAssertTrue(fila.waitForNonExistence(timeout: 5), "El selector de cuentas no se cerró.", file: file, line: line)
    }

    /// El formulario de cuotas abre con 6: se confirma tal cual.
    private func elegir6Cuotas(_ app: XCUIApplication, chip: XCUIElement,
                               file: StaticString = #filePath, line: UInt = #line) {
        chip.tap()
        let listo = app.buttons["cuotas_editor_save"]
        esperar(listo, "El chip no abrió el formulario de cuotas.", file: file, line: line)
        XCTAssertTrue(app.descendants(matching: .any)["cuotas_editor_count"].exists,
                      "El formulario no trae el número de cuotas.", file: file, line: line)
        XCTAssertTrue(listo.isEnabled, "«Listo» apagado antes de guardar el gasto.", file: file, line: line)
        adjuntar(app, "formulario-de-cuotas-antes-de-guardar")
        listo.tap()
        XCTAssertTrue(listo.waitForNonExistence(timeout: 5), "El formulario de cuotas no se cerró.", file: file, line: line)
        XCTAssertTrue(NSPredicate(format: "value CONTAINS '6'").evaluate(with: chip),
                      "El chip no dice «6 cuotas»: «\(String(describing: chip.value))».", file: file, line: line)
    }

    /// Abre el gasto en Registros y comprueba que va en cuotas.
    private func registroVaEnCuotas(_ app: XCUIApplication, _ nota: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        // «Registros» no está en la barra por defecto: se relanza sin borrar nada y se entra por el enlace interno.
        app.launchForUITest(reset: false, pro: true, seed: nil, deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente al volver a abrir.",
                      file: file, line: line)
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS %@", nota)).firstMatch
        esperar(fila, "No está «\(nota)» en Registros.", timeout: 15, file: file, line: line)
        fila.tap()
        esperar(app.buttons["transaction_detail_installments"], "El gasto guardado no va en cuotas.",
                file: file, line: line)
        XCTAssertFalse(app.buttons["transaction_detail_convert_installments"].exists,
                       "El gasto guardado con cuotas sigue ofreciendo «Pasar a cuotas».", file: file, line: line)
        adjuntar(app, "detalle-en-cuotas")
    }

    // MARK: - Nuevo registro (3B)

    func test_nuevoRegistro_chipSoloConLaVisa_yGuardaCon6Cuotas() {
        let app = lanzar()
        esperar(app.buttons["fab_new_transaction"], "Falta «Nuevo registro» en el Panel.", timeout: 15)
        app.openNewRecordFromFAB()
        let nota = app.textFields["new_transaction_note"]
        esperar(nota, "No se abrió Nuevo registro.")

        // Los selectores antes de escribir: con el teclado puesto el formulario se recoloca bajo el toque.
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        elegirCuenta(app, chip: "new_transaction_account_chip", "Ahorros QA")
        let chip = app.buttons["new_transaction_installments_chip"]
        XCTAssertFalse(chip.waitForExistence(timeout: 2), "Con la cuenta de ahorros sale el chip de cuotas.")
        adjuntar(app, "nuevo-registro-debito-sin-chip")

        elegirCuenta(app, chip: "new_transaction_account_chip", "Visa QA")
        esperar(chip, "Con la Visa no sale el chip de cuotas.")
        XCTAssertEqual(chip.label, "Cuotas", "El chip no se llama «Cuotas» para VoiceOver.")
        adjuntar(app, "nuevo-registro-visa-con-chip")
        elegir6Cuotas(app, chip: chip)

        nota.tap()
        nota.typeText("Lego")
        let monto = app.textFields["new_transaction_amount"]
        XCTAssertTrue(app.waitForSettledLayout(of: monto), "El monto no se quedó quieto.")
        monto.tap()
        monto.typeText("799")
        let guardar = app.buttons["new_transaction_save"]
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no se quedó quieto.")
        guardar.tap()
        app.dismissTransactionSuccess()

        registroVaEnCuotas(app, "Lego")
    }

    // MARK: - Bandeja (2A)

    func test_bandeja_elEditorTieneElChip_yApruebaCon6Cuotas() {
        let app = lanzar()
        let bandeja = app.buttons["panel_inbox_button"]
        esperar(bandeja, "Falta la Bandeja en el Panel.", timeout: 15)
        bandeja.tap()
        let fila = app.buttons["inbox_draft_row_Almuerzo con el equipo"]
        esperar(fila, "No está el borrador sobre la Visa.")
        fila.tap()

        let chip = app.buttons["draft_editor_installments_chip"]
        esperar(chip, "El editor del borrador con la Visa no tiene el chip de cuotas.")
        adjuntar(app, "bandeja-visa-con-chip")
        elegir6Cuotas(app, chip: chip)

        let aprobar = app.buttons["inbox_approve_button"]
        esperar(aprobar, "Falta «Guardar» en el editor del borrador.")
        aprobar.tap()
        let aceptar = app.buttons["inbox_success_accept"]
        esperar(aceptar, "No salió la pantalla de aprobado.")
        aceptar.tap()
        XCTAssertTrue(aceptar.waitForNonExistence(timeout: 10), "La pantalla de aprobado no se cerró.")

        registroVaEnCuotas(app, "Almuerzo con el equipo")
    }

    func test_bandeja_conLaCuentaDeAhorros_elChipSeVa() {
        let app = lanzar()
        let bandeja = app.buttons["panel_inbox_button"]
        esperar(bandeja, "Falta la Bandeja en el Panel.", timeout: 15)
        bandeja.tap()
        let fila = app.buttons["inbox_draft_row_Almuerzo con el equipo"]
        esperar(fila, "No está el borrador sobre la Visa.")
        fila.tap()

        let chip = app.buttons["draft_editor_installments_chip"]
        esperar(chip, "El editor del borrador con la Visa no tiene el chip de cuotas.")
        elegirCuenta(app, chip: "draft_editor_account_chip", "Ahorros QA")
        XCTAssertTrue(chip.waitForNonExistence(timeout: 5), "Con la cuenta de ahorros sigue el chip de cuotas.")
    }
}
