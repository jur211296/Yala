//
//  ArreglosChicos24UITests.swift
//  YalaUITests
//
//  Lote de arreglos chicos de 2.4 (8-dic-2026). Dos cosas que se ven:
//  - Un pago planificado COMPARTIDO tiene logo: la fila «Logo» sale en el formulario y en el resumen del asistente, y lo
//    elegido se guarda (antes el formulario la escondía en todo pago de grupo y el asistente no la tenía).
//  - El plan de Flujo de caja con letra XXXL (el mayor tamaño que no es de accesibilidad) en el iPhone SE: se adjuntan
//    capturas para mirar que los importes de cuatro cifras se leen enteros (XCUITest lee la etiqueta completa aunque el
//    texto salga cortado, así que el criterio lo fija `FlujoCajaFilasApiladasTests`).
//  Semilla `minimal` + `-uitest-seed-reusar-grupo` («Jurpi», con dos miembros) para lo compartido.
//

import XCTest

final class ArreglosChicos24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Ayudantes

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func pregunta(_ app: XCUIApplication, es texto: String, file: StaticString = #filePath, line: UInt = #line) {
        let titulo = app.staticTexts["asistente_question"]
        let espera = expectation(for: NSPredicate(format: "label == %@", texto), evaluatedWith: titulo)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 10), .completed,
                       "Se esperaba «\(texto)» y se ve «\(titulo.label)».", file: file, line: line)
    }

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(boton.isEnabled, "«Siguiente» apagado.", file: file, line: line)
        boton.tap()
    }

    /// El asistente hasta «¿Lo creamos así?» con «Internet», 89 y compartido con «Jurpi» (el caso que vio Jürgen).
    private func asistenteHastaElResumen() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "scheduledPayments",
                            extraArguments: ["-uitest-seed-reusar-grupo"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let crear = app.buttons["scheduled_payments_create_button"]
        XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció «Nuevo pago planificado».")
        crear.tap()
        XCTAssertTrue(app.staticTexts["asistente_question"].waitForExistence(timeout: 5), "No se abrió el asistente.")

        app.buttons["asistente_pago_tipo_utilities"].tap()
        siguiente(app)
        let nombre = app.textFields["asistente_pago_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        let actual = nombre.value as? String ?? ""
        nombre.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: actual.count) + "Internet")
        siguiente(app)
        pregunta(app, es: "¿De qué cuenta sale?")
        siguiente(app)
        let monto = app.textFields["asistente_pago_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 5))
        monto.tap()
        monto.typeText("89")
        siguiente(app)
        pregunta(app, es: "¿Es un gasto compartido?")
        let jurpi = app.buttons.matching(identifier: "asistente_pago_compartido_grupo").firstMatch
        XCTAssertTrue(jurpi.waitForExistence(timeout: 5), "No se ofrece «Jurpi».")
        jurpi.tap()
        siguiente(app)
        pregunta(app, es: "¿Cómo lo dividen?")
        siguiente(app)
        pregunta(app, es: "¿Cada cuánto toca pagar?")
        siguiente(app)
        siguiente(app)   // ¿Qué día?
        siguiente(app)   // ¿Te avisamos?
        pregunta(app, es: "¿Algo más?")
        siguiente(app)
        pregunta(app, es: "¿Lo creamos así?")
        return app
    }

    /// Lleva un elemento del resumen por encima de la barra de abajo («Crear pago»).
    private func aLaVista(_ elemento: XCUIElement, en app: XCUIApplication) {
        let barra = app.buttons["asistente_next"]
        var intentos = 0
        while elemento.exists && elemento.frame.maxY > barra.frame.minY - 8 && intentos < 4 {
            app.swipeUp(); intentos += 1
        }
    }

    /// En el selector de logos, busca «Movistar» y lo elige.
    private func elegirMovistar(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let buscador = app.searchFields.firstMatch
        XCTAssertTrue(buscador.waitForExistence(timeout: 5), "No se abrió el selector de logos.", file: file, line: line)
        buscador.tap()
        buscador.typeText("Movistar")
        let movistar = app.buttons["scheduled_logo_option_movistar"]
        XCTAssertTrue(movistar.waitForExistence(timeout: 5), "El buscador no ofrece «Movistar».", file: file, line: line)
        movistar.tap()
    }

    /// Crea el pago desde el resumen y abre su formulario (detalle → lápiz).
    private func crearYAbrirFormulario(_ app: XCUIApplication) {
        app.buttons["asistente_next"].tap()
        let pago = app.buttons.matching(NSPredicate(format: "identifier == 'scheduled_payment_row' AND label BEGINSWITH 'Internet'")).firstMatch
        XCTAssertTrue(pago.waitForExistence(timeout: 10), "El pago compartido no aparece en la lista.")
        adjuntar(app, "lista-pagos-planificados")
        pago.tap()
        let editar = app.buttons["pencil"].firstMatch
        if editar.waitForExistence(timeout: 5) { editar.tap() }
        XCTAssertTrue(app.buttons["scheduled_group_row"].waitForExistence(timeout: 10), "El pago no quedó compartido.")
    }

    // MARK: - Logo en el pago compartido

    /// El formulario de un pago compartido enseña «Logo» y guarda el elegido.
    func test_formularioDePagoCompartido_tieneLogo_yLoGuarda() {
        let app = asistenteHastaElResumen()
        crearYAbrirFormulario(app)
        adjuntar(app, "formulario-internet-compartido")
        let logo = app.buttons["scheduled_logo_row"]
        XCTAssertTrue(logo.waitForExistence(timeout: 5), "El formulario de un pago compartido no tiene la fila «Logo».")
        logo.tap()
        elegirMovistar(app)
        XCTAssertTrue(logo.waitForExistence(timeout: 5))
        XCTAssertTrue(logo.label.contains("Movistar"), "La fila «Logo» no dice lo elegido: «\(logo.label)».")
        adjuntar(app, "formulario-internet-compartido-con-logo")
        app.buttons["toolbar_save_button"].tap()

        // Se guardó: al volver a abrirlo sigue «Movistar».
        let pago = app.buttons.matching(NSPredicate(format: "identifier == 'scheduled_payment_row' AND label BEGINSWITH 'Internet'")).firstMatch
        if !pago.waitForExistence(timeout: 5) { app.navigationBars.buttons.element(boundBy: 0).tap() }
        XCTAssertTrue(pago.waitForExistence(timeout: 10), "No volvió a la lista.")
        adjuntar(app, "lista-con-logo")
        pago.tap()
        let editar = app.buttons["pencil"].firstMatch
        if editar.waitForExistence(timeout: 5) { editar.tap() }
        let otraVez = app.buttons["scheduled_logo_row"]
        XCTAssertTrue(otraVez.waitForExistence(timeout: 10))
        XCTAssertTrue(otraVez.label.contains("Movistar"), "El logo no se guardó en el pago compartido: «\(otraVez.label)».")
    }

    /// El resumen del asistente ofrece «Logo» en un pago compartido, y lo elegido llega al pago.
    func test_asistente_resumenDeUnPagoCompartido_pideLogo() {
        let app = asistenteHastaElResumen()
        adjuntar(app, "asistente-resumen")
        let fila = app.buttons["asistente_pago_resumen_logo"]
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "El resumen del asistente no tiene la fila «Logo».")
        aLaVista(fila, en: app)
        fila.tap()
        elegirMovistar(app)
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        XCTAssertTrue(fila.label.contains("Movistar"), "La fila del resumen no dice lo elegido: «\(fila.label)».")
        adjuntar(app, "asistente-resumen-con-logo")
        crearYAbrirFormulario(app)
        let logo = app.buttons["scheduled_logo_row"]
        XCTAssertTrue(logo.waitForExistence(timeout: 5))
        XCTAssertTrue(logo.label.contains("Movistar"), "El logo del asistente no llegó al pago: «\(logo.label)».")
    }

    // MARK: - Flujo de caja con letra XXXL

    /// Capturas del plan de Flujo de caja con XXXL. Se corre en el iPhone SE.
    func test_flujoDeCaja_conLetraXXXL_capturasDelPlan() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista",
                            extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL",
                                             // Reportes en la barra: con XXXL la tarjeta de Más no llega a la pantalla.
                                             "-tabBarConfiguration",
                                             #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#])
        XCTAssertTrue(app.waitForUITestReady(timeout: 120), "uitest_ready ausente.")
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip de Flujo de caja.")
        chip.tap()
        let saltar = app.buttons["coach_mark_skip"]
        if saltar.waitForExistence(timeout: 4) { saltar.tap() }
        let linea = app.descendants(matching: .any).matching(identifier: "cashflow_setup_line").firstMatch
        var intentos = 0
        while !(linea.exists && linea.frame.maxY < app.frame.height * 0.8) && intentos < 6 {
            app.swipeUp(velocity: .slow); intentos += 1
        }
        XCTAssertTrue(linea.waitForExistence(timeout: 15), "No hay líneas en el plan.")
        adjuntar(app, "flujo-xxxl-1")
        app.swipeUp(velocity: .slow)
        adjuntar(app, "flujo-xxxl-2")
        app.swipeUp(velocity: .slow)
        adjuntar(app, "flujo-xxxl-3")
    }
}
