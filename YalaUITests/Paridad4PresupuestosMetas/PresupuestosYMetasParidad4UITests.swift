//
//  PresupuestosYMetasParidad4UITests.swift
//  YalaUITests
//
//  Lo que Presupuestos y Metas ganan de Yala web (YAL-889):
//  - PRE-21: la tarjeta con lo que queda entre todos, encima de la lista.
//  - PRE-34: tocar una barra de «Límite vs. gasto» lleva las gráficas a su período.
//  - PRE-20: «Registros que cuentan», que se filtran con «Por categoría».
//  - PRE-45: «Movimientos» en el detalle de una meta.
//  Semilla `realista`: «Movilidad» tiene gastos en todos los meses.
//

import XCTest

final class PresupuestosYMetasParidad4UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    /// Arrastres cortos hasta dejar `elemento` en la franja central, hacia abajo o hacia arriba.
    private func bajarHasta(_ app: XCUIApplication, _ elemento: XCUIElement, _ mensaje: String) {
        var intentos = 0
        while !(elemento.exists && elemento.frame.midY > app.frame.height * 0.15
                && elemento.frame.midY < app.frame.height * 0.7), intentos < 16 {
            // Si quedó por encima, se vuelve hacia arriba.
            let arriba = elemento.exists && elemento.frame.midY <= app.frame.height * 0.15
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: arriba ? 0.42 : 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(
                    withNormalizedOffset: CGVector(dx: 0.5, dy: arriba ? 0.7 : 0.42)))
            intentos += 1
        }
        XCTAssertTrue(elemento.exists, mensaje)
        _ = app.waitForSettledLayout(of: elemento)
    }

    func test_presupuestos_total_barraYRegistros() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        // PRE-21
        let total = app.descendants(matching: .any)["budgets_total_card"].firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 15), "La lista no enseña lo que queda entre todos.")
        adjuntar(app, "total")

        let fila = app.buttons["budget_row_Movilidad"]
        bajarHasta(app, fila, "No está «Movilidad» en la lista.")
        fila.tap()
        let graficas = app.buttons["budget_detail_charts_button"]
        XCTAssertTrue(graficas.waitForHittable(timeout: 10), "El presupuesto no se abrió.")
        graficas.tap()

        // PRE-34
        let ultima = app.buttons["budget_history_bar_5"]
        let otra = app.buttons["budget_history_bar_3"]
        XCTAssertTrue(ultima.waitForExistence(timeout: 10), "El historial no tiene barras que tocar.")
        XCTAssertTrue(ultima.isSelected, "Al abrir, la barra marcada no es la del período de la lista.")
        XCTAssertTrue(app.waitForSettledLayout(of: otra))
        adjuntar(app, "graficas")
        otra.tap()
        let elegida = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: otra)
        XCTAssertEqual(XCTWaiter().wait(for: [elegida], timeout: 5), .completed, "Tocar la barra no cambió de período.")
        XCTAssertFalse(ultima.isSelected)
        XCTAssertTrue(app.buttons["budget_history_bar_5"].exists, "Las seis barras se movieron.")
        adjuntar(app, "barra-tocada")

        // PRE-20
        let registros = app.descendants(matching: .any).matching(identifier: "budget_record_row")
        let subcategoria = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'budget_subcategory_'")).firstMatch
        bajarHasta(app, subcategoria, "«Por categoría» no tiene subcategorías que tocar.")
        bajarHasta(app, registros.firstMatch, "No salen los registros que cuentan.")
        adjuntar(app, "registros")
        let nombre = subcategoria.identifier.replacingOccurrences(of: "budget_subcategory_", with: "")
        bajarHasta(app, subcategoria, "La subcategoría no vuelve a la vista.")
        subcategoria.tap()
        XCTAssertTrue(app.buttons["budget_subcategory_\(nombre)"].isSelected, "«\(nombre)» no quedó elegida.")
        bajarHasta(app, registros.firstMatch, "Con el filtro no hay registros.")
        let filtradas = registros.allElementsBoundByIndex.map(\.label)
        XCTAssertFalse(filtradas.isEmpty)
        XCTAssertTrue(filtradas.allSatisfy { $0.contains(nombre) }, "Hay registros de otra subcategoría: \(filtradas)")
        XCTAssertFalse(app.buttons["budget_records_toggle_all"].exists, "Con filtro se ven todos de una vez.")
        adjuntar(app, "registros-filtrados")
    }

    func test_meta_ensenaSusMovimientos() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "scheduledPayments")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let chip = app.buttons["planning_chip_goals"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip «Metas».")
        var intentos = 0
        while chip.frame.maxX > app.frame.maxX, intentos < 4 {
            let y = chip.frame.midY
            let origen = app.coordinate(withNormalizedOffset: .zero)
            origen.withOffset(CGVector(dx: app.frame.width * 0.8, dy: y))
                .press(forDuration: 0.05, thenDragTo: origen.withOffset(CGVector(dx: app.frame.width * 0.2, dy: y)))
            intentos += 1
        }
        XCTAssertTrue(app.waitForSettledLayout(of: chip))
        chip.tap()

        let agregar = app.buttons["metas_empty_add_button"]
        XCTAssertTrue(agregar.waitForExistence(timeout: 10), "Metas vacío no ofrece «Agregar meta».")
        XCTAssertTrue(app.waitForSettledLayout(of: agregar))
        agregar.tap()
        let objetivo = app.textFields["metas_editor_target"]
        XCTAssertTrue(objetivo.waitForExistence(timeout: 10), "No se abrió el formulario de la meta.")
        objetivo.tap()
        objetivo.typeText("3000")
        let nombre = app.textFields["metas_editor_name"]
        nombre.tap()
        nombre.typeText("Viaje QA\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
        let cuenta = app.buttons.matching(NSPredicate(
            format: "identifier == 'metas_editor_account' AND label CONTAINS 'Cuenta Principal'")).firstMatch
        bajarHasta(app, cuenta, "No está «Cuenta Principal».")
        cuenta.tap()
        app.buttons["metas_editor_save"].tap()

        let fila = app.buttons.matching(identifier: "metas_row").firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "La meta no aparece en la lista.")
        XCTAssertTrue(app.waitForSettledLayout(of: fila))
        fila.tap()
        let movimientos = app.descendants(matching: .any).matching(identifier: "metas_detail_movement")
        XCTAssertTrue(app.buttons["metas_detail_add"].waitForHittable(timeout: 10), "La meta no se abrió.")
        XCTAssertFalse(movimientos.firstMatch.exists, "Una meta recién creada no tiene movimientos.")

        mover(app, boton: "metas_detail_add", monto: "200")
        mover(app, boton: "metas_detail_withdraw", monto: "50")
        bajarHasta(app, movimientos.firstMatch, "El detalle no enseña los movimientos.")
        let textos = movimientos.allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(textos.count, 2, "\(textos)")
        XCTAssertTrue(textos.contains { $0.contains("200") }, "\(textos)")
        XCTAssertTrue(textos.contains { $0.contains("50") }, "\(textos)")
        XCTAssertTrue(textos.allSatisfy { $0.contains("Cuenta Principal") }, "Falta la cuenta: \(textos)")
        adjuntar(app, "movimientos")
    }

    private func mover(_ app: XCUIApplication, boton: String, monto: String) {
        let accion = app.buttons[boton]
        XCTAssertTrue(accion.waitForHittable(timeout: 10), "No se puede tocar \(boton).")
        accion.tap()
        let campo = app.textFields["metas_move_amount"]
        XCTAssertTrue(campo.waitForExistence(timeout: 10), "No se abrió la hoja de \(boton).")
        campo.tap()
        campo.typeText(monto)
        let guardar = app.buttons["metas_move_save"]
        XCTAssertTrue(guardar.waitForHittable(timeout: 5), "Falta «Guardar».")
        guardar.tap()
        XCTAssertTrue(campo.waitForNonExistence(timeout: 8), "La hoja no se cerró al guardar.")
    }
}
