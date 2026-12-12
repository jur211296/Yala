//
//  SaldoInicialEnCuotasUITests.swift
//  YalaUITests
//
//  Pasar a cuotas una parte del saldo inicial de una tarjeta (card YAL-399). Semilla `tarjeta-saldo-inicial` («Visa QA»
//  con corte y pago y S/ 4,000 de deuda como saldo inicial), idioma fijo de la suite (es-419). Desde el detalle del
//  saldo inicial se pasan S/ 3,600 a 6 cuotas: «Así queda» dice saldo inicial S/ 400, en cuotas S/ 3,600 y lo que
//  debes S/ 4,000; al guardar, el saldo inicial baja a S/ 400 y la parte sale en Registros con sus cuotas.
//

import XCTest

final class SaldoInicialEnCuotasUITests: XCTestCase {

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

    /// Baja por Registros hasta la fila cuyo texto empieza por `inicio`.
    private func fila(_ app: XCUIApplication, empiezaPor inicio: String) -> XCUIElement {
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label BEGINSWITH %@", inicio)).firstMatch
        var intentos = 0
        while !fila.waitForExistence(timeout: intentos == 0 ? 15 : 2), intentos < 8 {
            app.swipeUp()
            intentos += 1
        }
        XCTAssertTrue(fila.exists, "No está «\(inicio)» en Registros.")
        // Que no quede bajo la barra de pestañas.
        if fila.frame.maxY > app.windows.firstMatch.frame.maxY - 140 { app.swipeUp() }
        return fila
    }

    private func texto(_ app: XCUIApplication, _ id: String) -> String {
        let elemento = app.descendants(matching: .any)[id]
        XCTAssertTrue(elemento.waitForExistence(timeout: 5), "No está «\(id)».")
        return elemento.label
    }

    func test_pasarUnaParteDelSaldoInicial_aCuotas() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-saldo-inicial", deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        fila(app, empiezaPor: "Saldo inicial, ").tap()
        let pasar = app.buttons["transaction_detail_initial_balance_installments"]
        XCTAssertTrue(pasar.waitForExistence(timeout: 10), "El detalle del saldo inicial no ofrece pasar a cuotas.")
        XCTAssertTrue(pasar.label.contains("Cuotas"), "«\(pasar.label)»")
        adjuntar(app, "despues-1-detalle-saldo-inicial")
        pasar.tap()

        let monto = app.textFields["saldo_cuotas_amount"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10), "No se abrió el formulario.")
        XCTAssertTrue(app.staticTexts["saldo_cuotas_intro"].label.contains("4,000"),
                      "La introducción no dice el saldo inicial.")
        // Sin monto no se guarda.
        XCTAssertFalse(app.buttons["saldo_cuotas_save"].isEnabled, "Se puede guardar sin monto.")

        monto.tap()
        monto.typeText("3600")
        // Cierra el teclado con «Listo»: dentro de un `Form`, tocar un texto no lo cierra.
        let listo = app.buttons["saldo_cuotas_keyboard_done"]
        XCTAssertTrue(listo.waitForHittable(timeout: 5), "Falta «Listo» sobre el teclado.")
        listo.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")

        // 3,600 en las 6 cuotas por defecto: 600 cada una, calculado solo.
        let cuota = app.textFields["saldo_cuotas_installment"]
        XCTAssertTrue(((cuota.value as? String) ?? "").hasPrefix("600"), "La cuota no se calculó: «\(cuota.value ?? "")».")
        XCTAssertTrue(texto(app, "saldo_cuotas_result_initial").contains("400.00"), "Saldo inicial que queda.")
        XCTAssertTrue(texto(app, "saldo_cuotas_result_installments").contains("3,600.00"), "Lo que va en cuotas.")
        XCTAssertTrue(texto(app, "saldo_cuotas_result_total").contains("4,000.00"), "Lo que debes cambió.")
        // La última sección de un `Form` solo está en el árbol si se ve: se baja antes de afirmar que no está.
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["saldo_cuotas_result_total"].exists)
        XCTAssertFalse(app.buttons["saldo_cuotas_undo"].exists, "«Devolver» no va al pasar una parte nueva.")
        adjuntar(app, "despues-2-formulario")

        let guardar = app.buttons["saldo_cuotas_save"]
        XCTAssertTrue(guardar.isEnabled)
        guardar.tap()
        XCTAssertTrue(monto.waitForNonExistence(timeout: 10), "El formulario no se cerró al guardar.")

        // El detalle del saldo inicial ya dice S/ -400.
        let cifra = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '400'")).firstMatch
        XCTAssertTrue(cifra.waitForExistence(timeout: 10), "El saldo inicial no bajó a 400.")
        adjuntar(app, "despues-3-saldo-inicial-baja")

        // La parte sale en Registros con sus cuotas, y su detalle la edita (sin «Devolver» desde aquí).
        let cerrar = app.buttons["transaction_detail_close"]
        XCTAssertTrue(cerrar.waitForExistence(timeout: 5), "El detalle no tiene X.")
        cerrar.tap()
        XCTAssertTrue(cerrar.waitForNonExistence(timeout: 5), "El detalle no se cerró.")
        fila(app, empiezaPor: "Saldo inicial en cuotas").tap()
        let filaCuotas = app.buttons["transaction_detail_initial_balance_installments"]
        XCTAssertTrue(filaCuotas.waitForExistence(timeout: 10), "El detalle de la parte no ofrece sus cuotas.")
        XCTAssertTrue(filaCuotas.label.contains("Cuotas") && (filaCuotas.value as? String ?? "").contains("6"),
                      "La fila no dice las cuotas: «\(filaCuotas.label)» · «\(filaCuotas.value ?? "")».")
        adjuntar(app, "despues-4-detalle-parte")
        filaCuotas.tap()
        XCTAssertTrue(app.textFields["saldo_cuotas_amount"].waitForExistence(timeout: 10))
        XCTAssertTrue(((app.textFields["saldo_cuotas_amount"].value as? String) ?? "").contains("3,600"),
                      "La edición no cargó el monto guardado.")
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["saldo_cuotas_result_total"].exists)
        XCTAssertFalse(app.buttons["saldo_cuotas_undo"].exists, "Desde Registros no se devuelve la parte.")
        adjuntar(app, "despues-5-editar-parte")
    }
}
