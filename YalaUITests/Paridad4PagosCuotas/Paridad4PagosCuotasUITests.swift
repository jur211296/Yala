//
//  Paridad4PagosCuotasUITests.swift
//  YalaUITests
//
//  Lo que Yala web ya enseñaba en pagos y cuotas (YAL-890): cuánto equivalen al mes las suscripciones, la nota y los
//  avisos en el detalle de un pago, y qué queda por repartir antes de quitar unas cuotas.
//  Idioma fijo de la suite (es-419). Semillas: `minimal` con `-uitest-seed-suscripcion-anual` y `tarjeta-limite`.
//

import XCTest

final class Paridad4PagosCuotasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    private func foto(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    private func cualquiera(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Baja con arrastres cortos hasta que el elemento queda en la mitad de arriba de la pantalla.
    private func bajar(_ app: XCUIApplication, hasta elemento: XCUIElement) {
        let ventana = app.windows.firstMatch
        for _ in 0..<8 where !elemento.exists || elemento.frame.midY > ventana.frame.height * 0.7 {
            let origen = ventana.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            origen.press(forDuration: 0.05, thenDragTo: origen.withOffset(CGVector(dx: 0, dy: -240)))
        }
    }

    /// 45 + 18 + 150 + 10 al mes y S/ 120 al año (S/ 10 al mes): S/ 233 al mes.
    func test_suscripciones_dicenCuantoEquivalenAlMes_yElDetalleEnsenaNotaYAvisos() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "scheduledPayments", extraArguments: [
            "-uitest-seed-suscripcion-anual", "-recurringProposals.isEnabled", "<false/>"
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        let selector = app.segmentedControls["scheduled_tab_picker"].firstMatch
        XCTAssertTrue(selector.waitForExistence(timeout: 15), "No se abrió Pagos planificados.")
        let equivalente = cualquiera(app, "scheduled_hero_monthly_equivalent")
        XCTAssertFalse(equivalente.exists, "Fuera de Suscripciones no va el equivalente al mes.")
        foto(app, "pago43-pagos-planificados")

        selector.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(equivalente.waitForExistence(timeout: 5), "Suscripciones no dice cuánto equivalen al mes.")
        if equivalente.exists {
            XCTAssertTrue(equivalente.label.contains("233"), "El equivalente al mes es «\(equivalente.label)».")
        }
        foto(app, "pago42-suscripciones")

        let fila = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'scheduled_payment_row' AND label CONTAINS 'PRUEBA-Dominio web'")).firstMatch
        bajar(app, hasta: fila)
        XCTAssertTrue(fila.exists, "La suscripción anual no está en la lista.")
        guard fila.exists else { return }
        fila.tap()
        let nota = cualquiera(app, "scheduled_detail_note")
        XCTAssertTrue(nota.waitForExistence(timeout: 5), "El detalle no enseña la nota.")
        foto(app, "pago44-detalle")
        guard nota.exists else { return }
        XCTAssertTrue(nota.label.contains("Se renueva sola"), "La nota dice «\(nota.label)».")
        let avisos = cualquiera(app, "scheduled_detail_reminder")
        XCTAssertTrue(avisos.label.contains("El mismo día") && avisos.label.contains("3 días antes"),
                      "Los avisos dicen «\(avisos.label)».")
    }

    func test_quitarCuotas_diceCuantasQuedanYCuantoSuman() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-limite", deeplink: "scheduledPayments")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        let chip = app.buttons["planning_chip_installments"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip Cuotas.")
        chip.tap()
        let agregar = app.buttons["cuotas_empty_add_button"]
        XCTAssertTrue(agregar.waitForExistence(timeout: 10), "Cuotas vacío no ofrece «Agregar».")
        agregar.tap()
        let descripcion = app.textFields["cuotas_editor_description"]
        XCTAssertTrue(descripcion.waitForExistence(timeout: 10), "No se abrió el formulario de cuotas.")
        app.chooseFirstSelectorRow(chip: "cuotas_editor_category", rowPrefix: "subcategory_selector_row_")
        descripcion.tap()
        descripcion.typeText("PRUEBA-Televisor")
        app.textFields["cuotas_editor_amount"].tap()
        app.textFields["cuotas_editor_amount"].typeText("1200")
        let guardar = app.buttons["cuotas_editor_save"]
        XCTAssertTrue(guardar.waitForExistence(timeout: 5), "No está «Guardar».")
        _ = app.waitForSettledLayout(of: guardar)
        guardar.tap()

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'cuotas_row' AND label CONTAINS 'PRUEBA-Televisor'")).firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "La compra no aparece en Cuotas.")
        foto(app, "pago69-cuotas-lista")
        fila.tap()
        let quitar = app.buttons["cuotas_detail_remove"]
        _ = quitar.waitForExistence(timeout: 10)
        bajar(app, hasta: quitar)
        quitar.tap()
        let alerta = app.alerts.firstMatch
        XCTAssertTrue(alerta.waitForExistence(timeout: 5), "No salió la pregunta de quitar las cuotas.")
        foto(app, "pago74-quitar")
        let textos = alerta.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        XCTAssertTrue(textos.contains("6 cuotas") && textos.contains("1,200"), "La pregunta dice «\(textos)».")
    }
}
