//
//  CuentaLargaTextoGrandeUITests.swift
//  YalaUITests
//
//  Arreglos chicos (29-nov-2026), punto 3. A AX5 (el texto más grande) en el iPhone SE, «Cuenta Principal» se cortaba en
//  el chip de cuenta (`RecordValueChip`, el mismo de Nuevo registro y de «Esto leí»): el chip no pasaba nunca de una
//  línea. Con texto de accesibilidad el nombre ahora parte en dos líneas antes de cortarse; con el texto normal el chip
//  sigue en una.
//
//  Cómo se sabe que no se corta: «Cuenta Principal» no cabe en una línea a AX5 en el ancho del SE, así que, si se lee
//  entero, el chip mide dos líneas; cortado, mide lo mismo que el de la fecha («Hoy», una línea). Cada caso adjunta su
//  captura (`keepAlways`): son el antes y el después de la entrega. Correr en el iPhone SE (3.ª generación).
//

import XCTest

final class CuentaLargaTextoGrandeUITests: XCTestCase {

    private static let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - «Esto leí»

    private func openEstoLei(largeText: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var extra = ["-uitest-image-result", "single", "-uitest-image-autoclose-seconds", "60"]
        if largeText { extra += Self.ax5 }
        app.launchForUITest(pro: true, seed: "minimal", aiConsent: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.revealPanelFAB().tap()
        let image = app.buttons["fab_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 5), "El menú del FAB no ofreció imagen (fab_image).")
        image.tap()
        let photos = app.buttons["image_source_photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 15), "La hoja no abrió eligiendo (image_source_photos).")
        photos.tap()
        let card = app.descendants(matching: .any)["voice_draft_card"]
        XCTAssertTrue(card.waitForExistence(timeout: 20), "No apareció la tarjeta de «Esto leí».")
        return app
    }

    func test_estoLei_ax5_cuentaLargaSeLeeEntera() {
        let app = openEstoLei(largeText: true)
        let account = app.descendants(matching: .any)["voice_draft_chip_account"]
        let date = app.descendants(matching: .any)["voice_draft_chip_date"]
        XCTAssertTrue(account.waitForExistence(timeout: 5), "No está el chip de cuenta de «Esto leí».")
        // Los chips van al final de la tarjeta: se sube la hoja hasta verlos.
        app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        _ = app.waitForSettledLayout(of: account)
        capture(app, "esto-lei-ax5-cuenta")

        XCTAssertEqual(account.label, "Cuenta Principal", "La semilla no dejó «Cuenta Principal» elegida en el borrador.")
        let card = app.descendants(matching: .any)["voice_draft_card"].frame
        XCTAssertTrue(card.insetBy(dx: -0.5, dy: -0.5).contains(account.frame),
                      "El chip de cuenta \(account.frame) se sale de la tarjeta \(card).")
        XCTAssertGreaterThanOrEqual(account.frame.height, date.frame.height * 1.5,
                                    "El chip de cuenta (\(account.frame.height) pt) mide una línea, como el de la fecha "
                                        + "(\(date.frame.height) pt): «Cuenta Principal» se corta.")
    }

    func test_estoLei_textoNormal_chipDeCuentaEnUnaLinea() {
        let app = openEstoLei(largeText: false)
        let account = app.descendants(matching: .any)["voice_draft_chip_account"]
        let date = app.descendants(matching: .any)["voice_draft_chip_date"]
        XCTAssertTrue(account.waitForExistence(timeout: 5), "No está el chip de cuenta de «Esto leí».")
        _ = app.waitForSettledLayout(of: account)
        capture(app, "esto-lei-normal-cuenta")
        XCTAssertEqual(account.frame.height, date.frame.height, accuracy: 1,
                       "Con el texto normal el chip de cuenta tiene que medir una línea, como el de la fecha.")
        XCTAssertEqual(account.frame.midY, date.frame.midY, accuracy: 2, "Con el texto normal fecha y cuenta van en una fila.")
    }

    // MARK: - Nuevo registro

    private func openNewRecord(largeText: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta", extraArguments: largeText ? Self.ax5 : [])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let new = app.buttons["fab_new_transaction"]
        XCTAssertTrue(new.waitForExistence(timeout: 10), "No apareció «Nuevo» en el Panel.")
        XCTAssertTrue(new.waitForHittable(timeout: 10), "«Nuevo» existe pero no se puede tocar.")
        app.openNewRecordFromFAB()
        XCTAssertTrue(app.textFields["new_transaction_amount"].waitForExistence(timeout: 5), "No se abrió el formulario.")
        if app.keyboards.count > 0 {
            app.staticTexts["new_transaction_amount_question"].tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
        }
        return app
    }

    func test_nuevoRegistro_ax5_cuentaLargaSeLeeEntera() {
        let app = openNewRecord(largeText: true)
        let account = app.buttons["new_transaction_account_chip"]
        let date = app.buttons["new_transaction_date_chip"]
        XCTAssertTrue(account.waitForExistence(timeout: 5), "No está el chip de cuenta de Nuevo registro.")
        // A AX5 la fila de chips queda bajo la barra de «Guardar»: se sube el formulario, arrastrando desde la pregunta
        // del monto, para verla en la captura.
        let question = app.staticTexts["new_transaction_amount_question"]
        if question.exists { question.swipeUp(velocity: .slow) }
        _ = app.waitForSettledLayout(of: account)
        capture(app, "nuevo-registro-ax5-cuenta")

        XCTAssertEqual(account.label, "Cuenta Principal", "La semilla no dejó «Cuenta Principal» elegida en el formulario.")
        let window = app.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(account.frame.maxX, window.maxX + 0.5, "El chip de cuenta se sale de la pantalla.")
        XCTAssertGreaterThanOrEqual(account.frame.height, date.frame.height * 1.5,
                                    "El chip de cuenta (\(account.frame.height) pt) mide una línea, como el de la fecha "
                                        + "(\(date.frame.height) pt): «Cuenta Principal» se corta.")
    }

    func test_nuevoRegistro_textoNormal_chipDeCuentaEnUnaLinea() {
        let app = openNewRecord(largeText: false)
        let account = app.buttons["new_transaction_account_chip"]
        let date = app.buttons["new_transaction_date_chip"]
        XCTAssertTrue(account.waitForExistence(timeout: 5), "No está el chip de cuenta de Nuevo registro.")
        _ = app.waitForSettledLayout(of: account)
        capture(app, "nuevo-registro-normal-cuenta")
        XCTAssertEqual(account.frame.height, date.frame.height, accuracy: 1,
                       "Con el texto normal el chip de cuenta tiene que medir una línea, como el de la fecha.")
        XCTAssertEqual(account.frame.midY, date.frame.midY, accuracy: 2, "Con el texto normal la fila de chips es una.")
    }

    // MARK: - Ajustes › Cuentas

    func test_ajustesCuentas_ax5_nombreLargoSeLeeEntero() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta", extraArguments: Self.ax5)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_accounts")
        let row = app.buttons["accounts_row_Cuenta Principal"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No está la fila de «Cuenta Principal» en Ajustes › Cuentas.")
        _ = app.waitForSettledLayout(of: row)
        capture(app, "ajustes-cuentas-ax5")
        let window = app.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(row.frame.maxX, window.maxX + 0.5, "La fila de la cuenta se sale de la pantalla.")

        // El nombre mide dos líneas de su texto, no una: a AX5 en el SE no cabe en una. La moneda («Sol Peruano»), que
        // sí cabe, mide una línea de su propio tamaño de letra; el nombre va en `headline`, más grande, así que se
        // compara con margen.
        let name = row.staticTexts["Cuenta Principal"]
        // Cuentas 2.4: la fila ya no enseña «Sol Peruano» (ahora «tipo · PEN», que a AX5 también puede partir). Se compara
        // con el importe, que va en la misma letra que el nombre y siempre en una línea.
        let currency = row.staticTexts["accounts_row_amount_Cuenta Principal"]
        let tree = XCTAttachment(string: row.debugDescription)
        tree.name = "ajustes-cuentas-ax5-arbol"
        tree.lifetime = .keepAlways
        add(tree)
        XCTAssertTrue(name.exists && currency.exists, "La fila no expone el nombre y la moneda como textos: \(row.debugDescription)")
        XCTAssertGreaterThanOrEqual(name.frame.height, currency.frame.height * 1.6,
                                    "El nombre (\(name.frame.height) pt) mide una línea frente a la moneda "
                                        + "(\(currency.frame.height) pt): «Cuenta Principal» se corta.")
    }
}
