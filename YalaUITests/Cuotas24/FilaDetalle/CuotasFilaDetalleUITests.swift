//
//  CuotasFilaDetalleUITests.swift
//  YalaUITests
//
//  Decisiones 1A y 4A de Jürgen (11-dic-2026, card YAL-385):
//  - 1A: «Pasar a cuotas» es una fila de la tarjeta de detalles, bajo Cuenta. Se ve y se toca al abrir el detalle, a
//    media altura, sin arrastrar la hoja (antes era una tarjeta suelta que el pie tapaba).
//  - 4A: bajo «Primera cuota», la frase del corte sale siempre, también con «Con intereses»; el pie de la TEA va en su
//    fila.
//  Semilla `tarjeta-limite` («Visa QA» con corte y pago; «Supermercado QA» es de antes del último corte), idioma fijo de
//  la suite (es-419).
//

import XCTest

final class CuotasFilaDetalleUITests: XCTestCase {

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

    private func abrirSupermercado(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-limite", deeplink: "records", extraArguments: extraArguments)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Supermercado QA'")).firstMatch
        // Con texto de accesibilidad la lista solo monta las primeras filas: se baja hasta la suya.
        if !fila.waitForExistence(timeout: 5) {
            for _ in 0..<8 where !fila.exists || !fila.isHittable { app.swipeUp(velocity: .slow) }
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No está «Supermercado QA» en Registros.")
        fila.tap()
        return app
    }

    /// La fila Cuotas está a la vista al abrir: por encima del pie (Duplicar · Recurrente · Eliminar) y justo debajo de
    /// la cuenta. Se toca sin desplazar nada y abre «Pasar a cuotas».
    func test_filaCuotas_seTocaSinDesplazarLaHoja_yAbreElFormulario() {
        let app = abrirSupermercado()
        let pie = app.buttons["transaction_detail_duplicate"]
        XCTAssertTrue(pie.waitForExistence(timeout: 10), "No se abrió el detalle del registro.")
        let cuotas = app.buttons["transaction_detail_convert_installments"]
        XCTAssertTrue(cuotas.waitForExistence(timeout: 10), "El detalle de un gasto con tarjeta no tiene la fila Cuotas.")
        XCTAssertTrue(app.waitForSettledLayout(of: cuotas), "La fila Cuotas no dejó de moverse.")

        adjuntar(app, "detalle-fila-cuotas")
        // El toque cae en el centro de la fila: tiene que estar por encima del pie. En el iPhone SE, a media altura,
        // los últimos ~6 pt de la fila quedan bajo el cristal del pie (medido el 11-dic-2026) y se toca igual.
        XCTAssertLessThan(cuotas.frame.midY, pie.frame.minY,
                          "El centro de la fila Cuotas queda bajo el pie del detalle: hay que arrastrar la hoja para tocarla.")
        XCTAssertTrue(cuotas.isHittable, "La fila Cuotas no se puede tocar sin desplazar la hoja.")
        XCTAssertEqual(cuotas.label, "Cuotas", "La fila no se llama «Cuotas»: «\(cuotas.label)».")
        XCTAssertEqual(cuotas.value as? String, "Pasar a cuotas", "La fila no ofrece «Pasar a cuotas».")

        cuotas.tap()
        XCTAssertTrue(app.buttons["cuotas_editor_save"].waitForExistence(timeout: 10),
                      "Tocar la fila Cuotas no abrió el formulario.")
        XCTAssertTrue(app.navigationBars["Pasar a cuotas"].exists, "El formulario no es el de «Pasar a cuotas».")
    }

    /// Con el texto de accesibilidad al máximo, el pie fijo ocupaba casi toda la media altura y tapaba la fila (YAL-412).
    /// Ahora el pie va al final del contenido: la fila se toca desplazando, y el pie nunca queda encima de otra.
    func test_filaCuotas_conTextoMaximo_elPieNoLaTapa() {
        let app = abrirSupermercado(extraArguments: ["-UIPreferredContentSizeCategoryName",
                                                     "UICTContentSizeCategoryAccessibilityXXXL"])
        let cuotas = app.buttons["transaction_detail_convert_installments"]
        XCTAssertTrue(cuotas.waitForExistence(timeout: 10), "El detalle no tiene la fila Cuotas.")
        XCTAssertTrue(app.waitForSettledLayout(of: cuotas), "La fila Cuotas no dejó de moverse.")
        adjuntar(app, "detalle-texto-maximo-al-abrir")

        let pie = app.buttons["transaction_detail_duplicate"]
        XCTAssertTrue(pie.exists, "El detalle no tiene Duplicar.")
        let recurrente = app.buttons["transaction_detail_make_recurring"]
        let topeDelPie = recurrente.exists ? min(recurrente.frame.minY, pie.frame.minY) : pie.frame.minY
        XCTAssertLessThanOrEqual(cuotas.frame.maxY, topeDelPie, "El pie queda encima de la fila Cuotas.")

        let hoja = app.scrollViews.containing(.button, identifier: "transaction_detail_convert_installments").firstMatch
        for _ in 0..<6 where !cuotas.isHittable { hoja.swipeUp(velocity: .slow) }
        adjuntar(app, "detalle-texto-maximo-fila-cuotas")
        cuotas.tap()
        XCTAssertTrue(app.buttons["cuotas_editor_save"].waitForExistence(timeout: 10),
                      "Tocar la fila Cuotas no abrió el formulario.")
    }

    /// La frase del corte se queda al encender «Con intereses», y el pie de la TEA sale en su fila.
    func test_primeraCuota_laFraseDelCorteSigueConIntereses() {
        let app = abrirSupermercado()
        let cuotas = app.buttons["transaction_detail_convert_installments"]
        XCTAssertTrue(cuotas.waitForExistence(timeout: 10), "El detalle no tiene la fila Cuotas.")
        cuotas.tap()
        XCTAssertTrue(app.buttons["cuotas_editor_save"].waitForExistence(timeout: 10), "No se abrió el formulario.")

        let frase = app.staticTexts["cuotas_editor_first_payment_footer"]
        XCTAssertTrue(frase.waitForExistence(timeout: 5), "Bajo «Primera cuota» no está la frase del corte.")
        XCTAssertTrue(frase.label.contains("corte del"), "La frase no nombra el corte: «\(frase.label)».")
        XCTAssertTrue(frase.label.contains("la pagas el"), "La frase no nombra el día de pago: «\(frase.label)».")
        let selector = app.descendants(matching: .any)["cuotas_editor_first_payment"]
        XCTAssertTrue(selector.exists, "No está el selector de la primera cuota.")
        adjuntar(app, "editor-frase-del-corte")

        let intereses = app.switches["cuotas_editor_with_interest"]
        XCTAssertTrue(intereses.waitForExistence(timeout: 5), "No está «Con intereses».")
        intereses.switches.firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["cuotas_editor_rate_footer"].waitForExistence(timeout: 5),
                      "Con intereses, el pie de la TEA no sale en su fila.")
        XCTAssertTrue(frase.exists, "Con intereses, la frase del corte desaparece.")
        adjuntar(app, "editor-con-intereses")
    }
}
