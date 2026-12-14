//
//  EditarVentaRegionComaUITests.swift
//  YalaUITests
//
//  Barrido QA de 2.4 antes de la build 2 (13-dic-2026). El bloqueante de la build 1: con una región de coma decimal
//  (Brasil, Argentina, España…), editar una venta en cuotas y guardar sin tocar nada dejaba el precio ×100
//  (S/ 1.000,00 → S/ 100.000,00). Lo arregló `MontoEditableLocal` (PR #1441) y lo fijan pruebas unitarias; esta prueba
//  recorre el flujo entero en pantalla: alta de S/ 1.000,00 en 6 cuotas con región pt_BR, «Editar», el campo del
//  precio sale «1000,00», guardar sin tocar y el detalle sigue diciendo 1.000,00 (no 100.000,00).
//
//  Semilla: `grupos` + `-uitest-seed-person-loans` (Diego), como `VentasEnCuotas24UITests`. Idioma y región pt-BR, como
//  la medición de la build 1: con idioma es y región pt_BR la app rellena «1000.00» y no hay riesgo (medido el 13-dic).
//

import XCTest

final class EditarVentaRegionComaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func esperar(_ elemento: XCUIElement, _ mensaje: String, timeout: TimeInterval = 10,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(elemento.waitForExistence(timeout: timeout), mensaje, file: file, line: line)
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func test_editarUnaVenta_conRegionDeComaDecimal_noMultiplicaElPrecio() {
        let app = XCUIApplication()
        app.launchForUITest(reset: true, pro: false, seed: "grupos", deeplink: "scheduledPayments",
                            appleLanguages: "(pt-BR)", appleLocale: "pt_BR", extraArguments: ["-uitest-seed-person-loans"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let chip = app.buttons["planning_chip_installments"]
        esperar(chip, "No está el chip Cuotas de Planificación.", timeout: 15)
        chip.tap()
        let segmento = app.segmentedControls["cuotas_segment"]
        esperar(segmento, "Cuotas no tiene el segmento «Compras · Ventas».")
        segmento.buttons.element(boundBy: 1).tap()
        let agregar = app.buttons["ventas_empty_add_button"]
        esperar(agregar, "El segmento Ventas vacío no ofrece «Agregar venta».")
        agregar.tap()

        let persona = elemento(app, "ventas_editor_person")
        esperar(persona, "No se abrió el alta de la venta.")
        persona.tap()
        let diego = app.buttons["Diego"].firstMatch
        esperar(diego, "Diego no está entre las personas que se pueden elegir.")
        diego.tap()

        let titulo = app.textFields["ventas_editor_title"]
        esperar(titulo, "Falta «¿Qué vendiste?».")
        titulo.tap()
        titulo.typeText("PRUEBA-bici")
        let precio = app.textFields["ventas_editor_price"]
        precio.tap()
        precio.typeText("1000")
        let guardar = app.buttons["ventas_editor_save"]
        esperar(guardar, "Falta «Guardar».")
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        guardar.tap()

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'ventas_row' AND label CONTAINS 'PRUEBA-bici'")).firstMatch
        esperar(fila, "La venta no aparece en «Por cobrar».")
        fila.tap()
        let falta = elemento(app, "ventas_detail_left")
        esperar(falta, "El detalle no dice cuánto falta.")
        XCTAssertTrue(falta.label.contains("1.000,00"), "Recién creada no faltan 1.000,00: «\(falta.label)».")
        adjuntar(app, "detalle-antes-de-editar")

        // «Editar», sin tocar nada: el campo del precio tiene que salir en el formato de la región.
        let editar = app.buttons["ventas_detail_edit"]
        esperar(editar, "El detalle no ofrece «Editar».")
        editar.tap()
        let precioEditado = app.textFields["ventas_editor_price"]
        esperar(precioEditado, "No se abrió el editor de la venta.")
        let valor = precioEditado.value as? String ?? ""
        XCTAssertEqual(valor, "1000,00", "El precio se rellena «\(valor)»: con coma decimal tenía que ser «1000,00».")
        adjuntar(app, "editor-con-el-precio")
        let guardarEdicion = app.buttons["ventas_editor_save"]
        esperar(guardarEdicion, "Falta «Guardar» al editar.")
        XCTAssertTrue(app.waitForSettledLayout(of: guardarEdicion), "«Guardar» no dejó de moverse.")
        guardarEdicion.tap()

        let faltaTrasEditar = elemento(app, "ventas_detail_left")
        esperar(faltaTrasEditar, "Tras guardar no se ve cuánto falta.")
        XCTAssertTrue(faltaTrasEditar.label.contains("1.000,00"),
                      "Tras editar sin tocar nada no faltan 1.000,00: «\(faltaTrasEditar.label)».")
        XCTAssertFalse(faltaTrasEditar.label.contains("100.000"), "El precio quedó ×100: «\(faltaTrasEditar.label)».")
        adjuntar(app, "detalle-tras-editar")
    }
}
