//
//  VentasEnCuotas24UITests.swift
//  YalaUITests
//
//  Ventas en cuotas 2.4: desde Planificación › Cuotas › Ventas se registra una venta a Diego de S/ 1,800.00 en 6 cuotas,
//  se cobra «Una parte» de S/ 150.00 desde su detalle y la ficha de Diego en Compartido enseña la venta con el mismo
//  saldo que el detalle (S/ 1,650.00 por cobrar).
//
//  Semilla: `grupos` + `-uitest-seed-person-loans` (Diego, persona sin grupo). Idioma fijo de la suite (es-419).
//

import XCTest

final class VentasEnCuotas24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func lanzar(deeplink: String, reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(reset: reset, pro: false, seed: "grupos", deeplink: deeplink,
                            extraArguments: ["-uitest-seed-person-loans"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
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

    func test_ventaConPersona_cobroParcial_mismoSaldoEnLaFicha() {
        let app = lanzar(deeplink: "scheduledPayments")

        // Cuotas › Ventas.
        let chip = app.buttons["planning_chip_installments"]
        esperar(chip, "No está el chip Cuotas de Planificación.", timeout: 15)
        chip.tap()
        let segmento = app.segmentedControls["cuotas_segment"]
        esperar(segmento, "Cuotas no tiene el segmento «Compras · Ventas».")
        segmento.buttons.element(boundBy: 1).tap()
        let agregar = app.buttons["ventas_empty_add_button"]
        esperar(agregar, "El segmento Ventas vacío no ofrece «Agregar venta».")
        adjuntar(app, "ventas-vacio")
        agregar.tap()

        // El alta: la persona se elige antes de escribir (con el teclado el formulario se recoloca bajo el toque).
        let persona = elemento(app, "ventas_editor_person")
        esperar(persona, "No se abrió el alta de la venta.")
        persona.tap()
        let diego = app.buttons["Diego"].firstMatch
        esperar(diego, "Diego no está entre las personas que se pueden elegir.")
        diego.tap()

        let titulo = app.textFields["ventas_editor_title"]
        esperar(titulo, "Falta «¿Qué vendiste?».")
        titulo.tap()
        titulo.typeText("iPhone 13")
        let precio = app.textFields["ventas_editor_price"]
        precio.tap()
        precio.typeText("1800")

        let cuota = elemento(app, "ventas_editor_installment")
        esperar(cuota, "El alta no enseña la cuota calculada.")
        XCTAssertTrue(cuota.label.contains("300.00"), "La cuota de 1,800.00 en 6 no es 300.00: «\(cuota.label)».")
        let guardar = app.buttons["ventas_editor_save"]
        esperar(guardar, "Falta «Guardar».")
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con nombre, precio y cuenta.")
        adjuntar(app, "alta-venta")
        guardar.tap()

        // La fila de la venta, y su detalle.
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'ventas_row' AND label CONTAINS 'iPhone 13'")).firstMatch
        esperar(fila, "La venta no aparece en «Por cobrar».")
        adjuntar(app, "ventas-con-la-venta")
        fila.tap()

        let parte = app.buttons["ventas_detail_partial"]
        esperar(parte, "El detalle no ofrece «Una parte».")
        parte.tap()
        let monto = app.textFields["ventas_cobro_amount"]
        esperar(monto, "La hoja de «Una parte» no pide el monto.")
        monto.tap()
        monto.typeText("150")
        let apuntar = app.buttons["ventas_cobro_save"]
        esperar(apuntar, "Falta el botón de la hoja de cobro.")
        XCTAssertTrue(app.waitForSettledLayout(of: apuntar), "El botón de la hoja de cobro no dejó de moverse.")
        apuntar.tap()
        XCTAssertTrue(monto.waitForNonExistence(timeout: 10), "La hoja de cobro no se cerró.")

        let falta = elemento(app, "ventas_detail_left")
        esperar(falta, "El detalle no dice cuánto falta.")
        XCTAssertTrue(falta.label.contains("1,650.00"), "Tras cobrar 150 no faltan 1,650.00: «\(falta.label)».")
        adjuntar(app, "detalle-tras-una-parte")

        // La ficha de Diego, con la app relanzada sobre los mismos datos.
        app.terminate()
        let otra = lanzar(deeplink: "groups", reset: false)
        let personas = otra.buttons["compartido_chip_personas"]
        esperar(personas, "Faltan los chips de Compartido.", timeout: 15)
        personas.tap()
        let tarjeta = otra.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'compartido_person_card' AND label BEGINSWITH 'Diego,'"))
            .firstMatch
        var intentos = 0
        while !tarjeta.waitForExistence(timeout: intentos == 0 ? 10 : 2), intentos < 6 {
            otra.swipeUp(velocity: .slow)
            intentos += 1
        }
        XCTAssertTrue(tarjeta.exists, "No sale la tarjeta de Diego.")
        tarjeta.tap()
        esperar(elemento(otra, "compartido_person_detail_ready"), "La ficha de Diego no terminó de cargar.", timeout: 15)

        let seccion = elemento(otra, "ventas_ficha_section")
        var bajadas = 0
        while !seccion.waitForExistence(timeout: bajadas == 0 ? 5 : 2), bajadas < 6 {
            otra.swipeUp(velocity: .slow)
            bajadas += 1
        }
        XCTAssertTrue(seccion.exists, "La ficha de Diego no tiene «Ventas en cuotas».")
        let enFicha = elemento(otra, "ventas_ficha_left")
        esperar(enFicha, "La ficha no dice cuánto falta de la venta.")
        XCTAssertTrue(enFicha.label.contains("1,650.00"), "La ficha no da el mismo saldo: «\(enFicha.label)».")
        adjuntar(otra, "ficha-de-diego")
    }
}
