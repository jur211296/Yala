//
//  BancoLogoUITests.swift
//  YalaUITests
//
//  El logo del banco de un préstamo (YAL-395): el resumen del asistente tiene «Logo del banco», el selector agrupa los
//  bancos por país con Perú delante y busca, el banco elegido sale en la fila de Planificados, y el formulario de un
//  préstamo abre el mismo selector. Semilla `minimal`, idioma fijo de la suite (es-419). Cada caso deja sus capturas
//  (las del artifact).
//

import XCTest

final class BancoLogoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_asistente_eligeElBanco_yLaFilaLoPinta() {
        let app = lanzar()
        llegarAlResumen(app, nombre: "Préstamo QA")

        let fila = app.buttons["asistente_pago_resumen_banco"]
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "El resumen del préstamo no tiene «Logo del banco».")
        XCTAssertTrue(fila.label.contains("Logo del banco"), "La fila se lee «\(fila.label)».")
        XCTAssertTrue(fila.label.contains("Elegir"), "Sin banco, la fila no invita a elegir: «\(fila.label)».")
        adjuntar(app, "1-resumen-sin-banco")
        fila.tap()

        let banbif = app.buttons["banco_logo_option_banbif"].firstMatch
        XCTAssertTrue(banbif.waitForExistence(timeout: 5), "El selector no enseña los bancos de Perú.")
        XCTAssertFalse(app.buttons["banco_logo_option_none"].isSelected, "Sin banco elegido, «Sin logo» sale marcado.")
        XCTAssertTrue(app.staticTexts["Perú"].firstMatch.exists, "No está la sección «Perú».")
        adjuntar(app, "2-selector")

        let buscador = app.searchFields.firstMatch
        XCTAssertTrue(buscador.waitForExistence(timeout: 5))
        buscador.tap()
        buscador.typeText("interbank")
        let interbank = app.buttons["banco_logo_option_interbank"].firstMatch
        XCTAssertTrue(interbank.waitForExistence(timeout: 5), "El buscador no encuentra Interbank.")
        adjuntar(app, "3-buscador")
        interbank.tap()

        let espera = expectation(for: NSPredicate(format: "label CONTAINS 'Interbank'"), evaluatedWith: fila)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 5), .completed,
                       "La fila no dice el banco elegido: «\(fila.label)».")
        adjuntar(app, "4-resumen-con-banco")

        app.buttons["asistente_next"].tap()
        app.esperarCierreDelAsistente()

        // La primera cuota va el mes que viene: el préstamo sale en ese mes de la lista.
        let mes = app.descendants(matching: .any)["period_navigation_label"].firstMatch
        XCTAssertTrue(mes.waitForExistence(timeout: 10), "No volvió a la lista de Planificados.")
        let mesAntes = mes.label
        app.buttons["period_navigation_next"].firstMatch.tap()
        let otroMes = expectation(for: NSPredicate(format: "label != %@", mesAntes), evaluatedWith: mes)
        XCTAssertEqual(XCTWaiter.wait(for: [otroMes], timeout: 5), .completed)
        let prestamo = app.buttons.matching(NSPredicate(
            format: "(identifier == 'prestamo_row' OR identifier == 'scheduled_payment_row') AND label CONTAINS 'Préstamo QA'"))
            .firstMatch
        XCTAssertTrue(prestamo.waitForExistence(timeout: 10), "El préstamo creado no sale en Planificados.")
        // Queda bajo la barra de pestañas: se sube para verlo y tocarlo.
        let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        desde.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        XCTAssertTrue(prestamo.isHittable, "La fila del préstamo no se puede tocar.")
        adjuntar(app, "5-planificados")

        // El logo de la fila es decorativo (VoiceOver lee el nombre): que se guardó lo dice el formulario al editarlo.
        prestamo.tap()
        let editar = app.buttons["Editar"].firstMatch
        XCTAssertTrue(editar.waitForExistence(timeout: 10), "El detalle del préstamo no tiene «Editar».")
        adjuntar(app, "6-detalle")
        editar.tap()
        let insignia = app.descendants(matching: .any)["scheduled_editor_brand_badge_interbank"].firstMatch
        XCTAssertTrue(insignia.waitForExistence(timeout: 10), "El préstamo no guardó el logo de Interbank.")
        let filaFormulario = app.buttons["scheduled_logo_row"]
        XCTAssertTrue(filaFormulario.label.contains("Interbank"), "La fila del formulario dice «\(filaFormulario.label)».")
        adjuntar(app, "7-editar")
    }

    func test_formulario_prestamo_abreElSelectorDeBancos() {
        let app = lanzar()
        app.abrirFormularioDeNuevoPago()
        let interruptor = app.switches["scheduled_is_loan_toggle"]
        XCTAssertTrue(interruptor.waitForExistence(timeout: 10))
        let fila = app.buttons["scheduled_logo_row"]
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        XCTAssertFalse(fila.label.contains("Logo del banco"), "Sin préstamo, la fila ya es la del banco.")
        interruptor.switches.firstMatch.tap()

        let espera = expectation(for: NSPredicate(format: "label CONTAINS 'Logo del banco'"), evaluatedWith: fila)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 5), .completed,
                       "Con «Es un préstamo», la fila no es «Logo del banco»: «\(fila.label)».")
        adjuntar(app, "formulario-1-fila")
        fila.tap()

        let chase = app.buttons["banco_logo_option_chase"].firstMatch
        let buscador = app.searchFields.firstMatch
        XCTAssertTrue(buscador.waitForExistence(timeout: 5), "No abrió el selector de bancos.")
        buscador.tap()
        buscador.typeText("chase")
        XCTAssertTrue(chase.waitForExistence(timeout: 5), "El buscador no encuentra Chase.")
        chase.tap()
        let elegido = expectation(for: NSPredicate(format: "label CONTAINS 'Chase'"), evaluatedWith: fila)
        XCTAssertEqual(XCTWaiter.wait(for: [elegido], timeout: 5), .completed, "La fila dice «\(fila.label)».")
        adjuntar(app, "formulario-2-elegido")
    }

    // MARK: - Ayudantes

    /// El asistente de «Préstamo del banco» hasta el resumen: 10,000 al 18.5 % en 24, lo demás como llega.
    private func llegarAlResumen(_ app: XCUIApplication, nombre: String) {
        let crear = app.buttons["scheduled_payments_create_button"]
        XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció «Nuevo pago planificado».")
        crear.tap()
        let tarjeta = app.buttons["asistente_pago_tipo_prestamo"]
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 10))
        tarjeta.tap()
        siguiente(app)
        let campo = app.textFields["asistente_pago_nombre"]
        XCTAssertTrue(campo.waitForExistence(timeout: 5))
        campo.tap()
        campo.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20) + nombre)
        siguiente(app)
        pregunta(app, es: "¿De qué cuenta sale?")
        siguiente(app)
        let monto = app.textFields["asistente_pago_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 5))
        monto.tap()
        monto.typeText("10000")
        siguiente(app)
        pregunta(app, es: "¿Qué tasa te cobran?")
        let tea = app.textFields["asistente_prestamo_tea"]
        XCTAssertTrue(tea.waitForExistence(timeout: 5))
        tea.tap()
        tea.typeText("18.5")
        XCTAssertTrue(app.staticTexts["asistente_prestamo_calculada"].waitForExistence(timeout: 5))
        cerrarTeclado(app)
        siguiente(app)
        for texto in ["¿En cuántas cuotas lo pagas?", "¿Qué día del mes pagas?", "¿Cuándo vence la primera cuota?",
                      "¿Tu banco te cobra otra cuota?", "¿Registramos el dinero que recibiste?"] {
            pregunta(app, es: texto)
            siguiente(app)
        }
        pregunta(app, es: "¿Lo creamos así?")
    }

    private func lanzar() -> XCUIApplication {
        let app = XCUIApplication()
        let tema = ProcessInfo.processInfo.environment["BANCOLOGO_TEMA"].map { ["-userTheme", $0] } ?? []
        app.launchForUITest(seed: "minimal", deeplink: "scheduledPayments", extraArguments: tema)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func pregunta(_ app: XCUIApplication, es texto: String, file: StaticString = #filePath, line: UInt = #line) {
        let titulo = app.staticTexts["asistente_question"]
        let espera = expectation(for: NSPredicate(format: "label == %@", texto), evaluatedWith: titulo)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 5), .completed,
                       "Se esperaba «\(texto)» y se ve «\(titulo.label)».", file: file, line: line)
    }

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(boton.isEnabled, "«Siguiente» apagado.", file: file, line: line)
        boton.tap()
    }

    private func cerrarTeclado(_ app: XCUIApplication) {
        guard app.keyboards.count > 0 else { return }
        app.staticTexts["asistente_question"].tap()
        _ = app.keyboards.firstMatch.waitForNonExistence(timeout: 3)
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        Thread.sleep(forTimeInterval: 0.45)
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }
}
