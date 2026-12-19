//
//  AdelantoParcialUITests.swift
//  YalaUITests
//
//  Adelantar cuotas (card YAL-598): en el detalle de una compra en cuotas, «Adelantar cuotas» abre una hoja con cuántas
//  adelantar, lo que pagas ahora y cómo queda el calendario; al confirmar, las últimas cuotas salen como «Adelantada» y
//  el resumen dice cuánto adelantaste.
//  Semilla `tarjeta-limite` («Visa QA» con corte y pago), idioma fijo de la suite (es-419). La compra se crea desde el
//  chip Cuotas, como en `Cuotas24UITests`.
//

import XCTest

final class AdelantoParcialUITests: XCTestCase {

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

    private func esperar(_ elemento: XCUIElement, _ mensaje: String, timeout: TimeInterval = 10,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(elemento.waitForExistence(timeout: timeout), mensaje, file: file, line: line)
    }

    /// Crea «PRUEBA-Televisor» desde el chip Cuotas y abre su detalle.
    private func abrirCompraEnCuotas() -> XCUIApplication {
        let app = XCUIApplication()
        let tema = ProcessInfo.processInfo.environment["CUOTAS24_TEMA"].map { ["-userTheme", $0] } ?? []
        app.launchForUITest(seed: "tarjeta-limite", deeplink: "scheduledPayments", extraArguments: tema)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let chip = app.buttons["planning_chip_installments"]
        esperar(chip, "No está el chip Cuotas de Planificación.")
        chip.tap()
        let agregar = app.buttons["cuotas_empty_add_button"]
        esperar(agregar, "El chip Cuotas vacío no ofrece «Agregar».")
        agregar.tap()

        let descripcion = app.textFields["cuotas_editor_description"]
        esperar(descripcion, "No se abrió el formulario de cuotas.")
        app.chooseFirstSelectorRow(chip: "cuotas_editor_category", rowPrefix: "subcategory_selector_row_")
        descripcion.tap()
        descripcion.typeText("PRUEBA-Televisor")
        let monto = app.textFields["cuotas_editor_amount"]
        monto.tap()
        monto.typeText("1200")
        let guardar = app.buttons["cuotas_editor_save"]
        esperar(guardar, "No está «Guardar».")
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        esperar(app.descendants(matching: .any)["cuotas_editor_summary_installment"],
                "Con monto y tarjeta, el formulario no enseña la cuota.")
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con todo puesto.")
        guardar.tap()

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'cuotas_row' AND label CONTAINS 'PRUEBA-Televisor'")).firstMatch
        esperar(fila, "La compra en cuotas no aparece en la lista del chip.")
        fila.tap()
        esperar(app.descendants(matching: .any)["cuotas_detail_schedule"], "No se abrió el detalle de la compra.")
        return app
    }

    /// Lleva el botón hasta la franja central de la pantalla, con arrastres cortos, antes de tocarlo.
    private func traerAlCentro(_ app: XCUIApplication, _ elemento: XCUIElement) {
        let ventana = app.windows.firstMatch.frame
        for _ in 0..<8 where !elemento.exists || elemento.frame.midY > ventana.height * 0.7 {
            let origen = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            origen.press(forDuration: 0.05, thenDragTo: origen.withOffset(CGVector(dx: 0, dy: -240)))
        }
    }

    func test_adelantarCuotas_laHojaSimulaYElCalendarioMarcaLasAdelantadas() {
        let app = abrirCompraEnCuotas()
        let adelantadas = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Adelantada'"))
        XCTAssertEqual(adelantadas.count, 0, "Antes de adelantar ya hay cuotas marcadas como adelantadas.")
        adjuntar(app, "antes-detalle")

        let boton = app.buttons["cuotas_detail_prepay"]
        traerAlCentro(app, boton)
        esperar(boton, "Una compra con cuotas por pagar no ofrece «Adelantar cuotas».")
        XCTAssertTrue(app.buttons["cuotas_detail_remove"].exists, "«Quitar las cuotas» desapareció.")
        adjuntar(app, "despues-detalle-con-boton")
        boton.tap()

        let confirmar = app.buttons["cuotas_prepay_confirm"]
        esperar(confirmar, "No se abrió la hoja de adelantar.")
        let pagas = app.descendants(matching: .any)["cuotas_prepay_pay_now"]
        esperar(pagas, "La hoja no dice cuánto pagas ahora.")
        let quedan = app.descendants(matching: .any)["cuotas_prepay_left"]
        esperar(quedan, "La hoja no dice cuántas cuotas quedan.")
        let quedanConUna = quedan.label

        let selector = app.steppers["cuotas_prepay_count"]
        esperar(selector, "La hoja no tiene el selector de cuántas adelantar.")
        let incrementar = selector.buttons["Increment"].exists
            ? selector.buttons["Increment"] : selector.buttons.element(boundBy: 1)
        incrementar.tap()
        let cambio = NSPredicate(format: "label != %@", quedanConUna)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: cambio, evaluatedWith: quedan)], timeout: 5), .completed,
                       "Pasar de 1 a 2 cuotas no cambió lo que queda.")
        // El selector dice cuántas se adelantan («2»), no un número de cuota («Cuota 2 de 6»).
        let textoSelector = selector.label + " " + ((selector.value as? String) ?? "")
            + " " + selector.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        XCTAssertTrue(textoSelector.contains("2"), "El selector no enseña las 2 cuotas: «\(textoSelector)».")
        XCTAssertFalse(textoSelector.contains("de 6"), "El selector se lee como número de cuota: «\(textoSelector)».")
        adjuntar(app, "despues-hoja-dos-cuotas")

        XCTAssertTrue(confirmar.isEnabled, "«Adelantar» apagado.")
        confirmar.tap()
        XCTAssertTrue(confirmar.waitForNonExistence(timeout: 10), "La hoja no se cerró al adelantar.")

        let marcadas = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Adelantada'"))
        let aparecen = NSPredicate(format: "count >= 2")
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: aparecen, evaluatedWith: marcadas)], timeout: 10),
                       .completed, "El calendario no marca las dos últimas cuotas como «Adelantada».")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Ya adelantaste'")).firstMatch.exists,
                      "El resumen no dice cuánto adelantaste.")
        adjuntar(app, "despues-calendario-adelantadas")
    }
}
