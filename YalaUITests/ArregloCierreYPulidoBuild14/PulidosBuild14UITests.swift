//
//  PulidosBuild14UITests.swift
//  YalaUITests
//
//  Pulidos 1 y 2 de la build 14, en Nuevo registro con la configuración del iPhone de Jürgen (idioma español de España,
//  región Perú: `es_ES@rg=pezzzz`, medido en Sentry), donde el formateador del idioma no agrupa 4 cifras:
//  - el botón «Guardar» enseña el monto con el separador del campo («1,049» en el campo, «1,049.00» en el botón);
//  - la hoja «Categoría» se captura para ver «Supermercados y tiendas» sin partir con guion (se mira en la captura: el
//    árbol de accesibilidad da el mismo nombre con guion y sin él).
//  Se escribió antes de tocar las vistas y se corrió sobre la base para el «antes».
//

import XCTest

final class PulidosBuild14UITests: XCTestCase {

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

    func test_guardarYCategoria_enEspanol() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-AppleLanguages", "(es-ES)", "-AppleLocale", "es_ES@rg=pezzzz"])
        XCTAssertTrue(app.waitForUITestReady())

        let nuevo = app.buttons["fab_new_transaction"]
        XCTAssertTrue(nuevo.waitForExistence(timeout: 10))
        app.openNewRecordFromFAB()
        let amount = app.textFields["new_transaction_amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.tap()
        // Sin decimales: el punto del teclado numérico no siempre entra por `typeText` en el simulador (medido: «104,950»).
        amount.typeText("1049")
        let save = app.buttons["new_transaction_save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        _ = app.waitForSettledLayout(of: save)
        Thread.sleep(forTimeInterval: 0.8)
        attach(app, "pulido1-guardar")

        let campo = (amount.value as? String) ?? ""
        let botonGuardar = save.label

        // Pulido 2: la hoja de categoría, antes de afirmar nada, para que la captura salga también en el «antes».
        // Con el teclado puesto, el chip se mueve al tocarlo: `openSelectorFirstRow` espera teclado y chip quietos y
        // afirma que la hoja abrió (regla de testing.md, «tocar justo después de typeText»).
        _ = app.openSelectorFirstRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        // Sale dos veces si está en Recientes y en su categoría (medido en el 17 Pro): la primera basta.
        let supermercados = app.buttons["subcategory_selector_row_Supermercados y tiendas"].firstMatch
        XCTAssertTrue(supermercados.waitForExistence(timeout: 10), "La hoja de categoría no enseñó «Supermercados y tiendas».")
        _ = app.waitForSettledLayout(of: supermercados)
        Thread.sleep(forTimeInterval: 0.8)
        attach(app, "pulido2-categoria")

        XCTAssertEqual(campo, "1,049", "El campo agrupa siempre.")
        // Con la regla del idioma, el botón decía «Guardar S/ 1049.00».
        XCTAssertTrue(botonGuardar.contains("1,049.00"), "El botón dice «\(botonGuardar)» y el campo «\(campo)».")
    }
}
