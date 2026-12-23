//
//  PrestamoAsistenteUITests.swift
//  YalaUITests
//
//  El préstamo del banco en «Nuevo pago planificado» (YAL-393):
//  - el asistente con «Préstamo del banco» pregunta lo de un préstamo y crea uno con la cuota del método francés
//    (S/ 10,000 al 18.5 % en 24 cuotas = 494.88);
//  - en el formulario, «Es un préstamo» esconde el monto y la frecuencia y enseña el préstamo con su cuota viva.
//  Semilla `minimal`, idioma fijo de la suite (es-419). Cada caso deja sus capturas (las del artifact).
//

import XCTest

final class PrestamoAsistenteUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Asistente

    func test_asistente_prestamoDelBanco_creaConLaCuotaFrancesa() {
        let app = lanzar()
        let crear = app.buttons["scheduled_payments_create_button"]
        XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció «Nuevo pago planificado».")
        crear.tap()

        let tarjeta = app.buttons["asistente_pago_tipo_prestamo"]
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 10), "El primer paso no tiene «Préstamo del banco».")
        XCTAssertTrue(tarjeta.label.contains("Préstamo del banco"), "La tarjeta se lee «\(tarjeta.label)».")
        tarjeta.tap()
        XCTAssertFalse(app.switches["asistente_pago_suscripcion"].exists, "Un préstamo no ofrece «Es una suscripción».")
        adjuntar(app, "1-tipo")
        siguiente(app)

        pregunta(app, es: "¿Cómo lo llamamos?")
        let nombre = app.textFields["asistente_pago_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        XCTAssertEqual(nombre.value as? String, "Préstamo personal", "El nombre no llega propuesto.")
        nombre.tap()
        nombre.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20) + "Préstamo QA")
        siguiente(app)

        pregunta(app, es: "¿De qué cuenta sale?")
        siguiente(app)

        pregunta(app, es: "¿Cuánto te prestaron?")
        XCTAssertFalse(app.switches["asistente_pago_variable"].exists, "Un préstamo no ofrece «Cambia cada vez».")
        let monto = app.textFields["asistente_pago_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 5))
        monto.tap()
        monto.typeText("10000")
        siguiente(app)

        pregunta(app, es: "¿Qué tasa te cobran?")
        XCTAssertFalse(app.buttons["asistente_next"].isEnabled, "Sin TEA ni «Sin intereses», «Siguiente» va apagado.")
        let tea = app.textFields["asistente_prestamo_tea"]
        XCTAssertTrue(tea.waitForExistence(timeout: 5))
        tea.tap()
        tea.typeText("18.5")
        let calculada = app.staticTexts["asistente_prestamo_calculada"]
        XCTAssertTrue(calculada.waitForExistence(timeout: 5), "No se ve la cuota calculada al escribir la tasa.")
        XCTAssertTrue(calculada.label.contains("494.88"), "La cuota calculada dice «\(calculada.label)».")
        cerrarTeclado(app)
        adjuntar(app, "2-tasa")
        siguiente(app)

        pregunta(app, es: "¿En cuántas cuotas lo pagas?")
        XCTAssertTrue(app.buttons["asistente_prestamo_cuotas_24"].isSelected, "24 cuotas no llega marcado.")
        adjuntar(app, "3-cuotas")
        siguiente(app)

        pregunta(app, es: "¿Qué día del mes pagas?")
        app.buttons["asistente_prestamo_dia_15"].tap()
        adjuntar(app, "4-dia")
        siguiente(app)

        pregunta(app, es: "¿Cuándo vence la primera cuota?")
        adjuntar(app, "5-primera")
        siguiente(app)

        // La primera cuota es del mes que viene: no se pregunta cuántas van pagadas.
        pregunta(app, es: "¿Tu banco te cobra otra cuota?")
        siguiente(app)

        pregunta(app, es: "¿Registramos el dinero que recibiste?")
        XCTAssertTrue(app.buttons["asistente_prestamo_desembolso_no"].isSelected, "«No registrar nada» no llega marcado.")
        adjuntar(app, "6-desembolso")
        siguiente(app)

        pregunta(app, es: "¿Lo creamos así?")
        let cuota = app.descendants(matching: .any)["prestamo_resumen_vivo"]
        XCTAssertTrue(cuota.waitForExistence(timeout: 5), "El resumen no tiene la cuota.")
        XCTAssertTrue(cuota.label.contains("494.88"), "El resumen dice «\(cuota.label)».")
        XCTAssertTrue(app.buttons["asistente_pago_resumen_prestamoDia"].label.contains("15"))
        adjuntar(app, "7-resumen")

        let boton = app.buttons["asistente_next"]
        XCTAssertEqual(boton.label, "Crear pago")
        boton.tap()
        app.esperarCierreDelAsistente()

        // La primera cuota va el mes que viene, y la lista de Planificados es por mes (desde que el préstamo es una fila
        // de la lista, YAL-392): el préstamo sale en ese mes, no en este.
        let mes = app.descendants(matching: .any)["period_navigation_label"].firstMatch
        XCTAssertTrue(mes.waitForExistence(timeout: 10), "No volvió a la lista de Planificados.")
        let mesAntes = mes.label
        app.buttons["period_navigation_next"].firstMatch.tap()
        let otroMes = expectation(for: NSPredicate(format: "label != %@", mesAntes), evaluatedWith: mes)
        XCTAssertEqual(XCTWaiter.wait(for: [otroMes], timeout: 5), .completed, "La lista no pasó al mes siguiente.")

        let fila = app.buttons.matching(NSPredicate(
            format: "(identifier == 'prestamo_row' OR identifier == 'scheduled_payment_row') AND label CONTAINS 'Préstamo QA'"))
            .firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El préstamo creado no sale en Planificados.")
        XCTAssertTrue(fila.label.contains("494.88"), "La fila no dice la cuota: «\(fila.label)».")
        adjuntar(app, "8-planificados")
    }

    // MARK: - Formulario

    func test_formulario_esUnPrestamo_escondeLaFrecuenciaYEnsenaLaCuota() {
        let app = lanzar()
        app.abrirFormularioDeNuevoPago()

        let fila = app.switches["scheduled_is_loan_toggle"]
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El formulario no tiene «Es un préstamo».")
        XCTAssertEqual(fila.value as? String, "0", "«Es un préstamo» llega encendida en un pago nuevo.")
        XCTAssertTrue(app.textFields["scheduled_amount_field"].exists, "Apagada, el monto de siempre no está.")
        adjuntar(app, "formulario-1-apagado")
        fila.switches.firstMatch.tap()

        let principal = app.textFields["prestamo_editor_principal"]
        XCTAssertTrue(principal.waitForExistence(timeout: 5), "Encendida, no aparece el monto financiado.")
        XCTAssertFalse(app.textFields["scheduled_amount_field"].exists, "Encendida, sigue el monto de siempre.")
        XCTAssertFalse(app.descendants(matching: .any)["scheduled_recurrence_picker"].exists,
                       "Encendida, sigue la frecuencia.")
        let vacio = app.descendants(matching: .any)["prestamo_resumen_vivo"]
        XCTAssertTrue(vacio.exists, "No está el resumen de la cuota.")

        let nombre = app.textFields["prestamo_editor_name"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.typeText("Préstamo QA")
        principal.tap()
        principal.typeText("10000")
        let tea = app.textFields["prestamo_editor_rate"]
        tea.tap()
        tea.typeText("18.5")
        let cuota = app.descendants(matching: .any)["prestamo_resumen_vivo"]
        let espera = expectation(for: NSPredicate(format: "label CONTAINS '494.88'"), evaluatedWith: cuota)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 5), .completed,
                       "El resumen vivo no dice 494.88: «\(cuota.label)».")
        adjuntar(app, "formulario-2-prestamo")
    }

    // MARK: - Editar

    func test_editarUnPrestamo_abreConLaFilaEncendida_yApagarlaPregunta() {
        let app = lanzar()
        crearPorElAsistente(app, nombre: "Préstamo QA")

        let fila = app.buttons.matching(NSPredicate(
            format: "(identifier == 'prestamo_row' OR identifier == 'scheduled_payment_row') AND label CONTAINS 'Préstamo QA'"))
            .firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El préstamo creado no sale en Planificados.")
        fila.tap()
        let editar = app.buttons["Editar"].firstMatch
        XCTAssertTrue(editar.waitForExistence(timeout: 10), "El detalle del préstamo no tiene «Editar».")
        editar.tap()

        let interruptor = app.switches["scheduled_is_loan_toggle"]
        XCTAssertTrue(interruptor.waitForExistence(timeout: 10), "Editar un préstamo no abre el formulario de pagos.")
        XCTAssertEqual(interruptor.value as? String, "1", "Editar un préstamo abre con «Es un préstamo» apagada.")
        let principal = app.textFields["prestamo_editor_principal"]
        XCTAssertTrue(principal.waitForExistence(timeout: 5))
        XCTAssertTrue((principal.value as? String ?? "").contains("10"), "El monto financiado no llega: \(principal.value ?? "")")
        adjuntar(app, "editar-1-encendida")
        app.swipeUp()
        adjuntar(app, "editar-2-cuando-y-banco")
        app.swipeDown()
        app.swipeDown()

        interruptor.switches.firstMatch.tap()
        let confirmar = app.buttons["scheduled_loan_off_confirm"].firstMatch
        XCTAssertTrue(confirmar.waitForExistence(timeout: 5), "Apagar «Es un préstamo» no pregunta.")
        XCTAssertTrue(app.staticTexts["¿Dejarlo como pago recurrente?"].firstMatch.exists)
        adjuntar(app, "editar-3-pregunta")
        confirmar.tap()

        let monto = app.textFields["scheduled_amount_field"]
        XCTAssertTrue(monto.waitForExistence(timeout: 5), "Tras confirmar, no vuelve el monto de un pago recurrente.")
        XCTAssertTrue((monto.value as? String ?? "").contains("494.88"), "El pago no se queda con su cuota: \(monto.value ?? "")")
        XCTAssertEqual(interruptor.value as? String, "0")
        adjuntar(app, "editar-4-recurrente")
    }

    // MARK: - Ayudantes

    /// Crea «Préstamo QA» (10,000 al 18.5 % en 24) por el asistente, con lo demás como llega.
    private func crearPorElAsistente(_ app: XCUIApplication, nombre: String) {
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
        // Como en el caso del asistente: la cuota calculada confirma lo escrito y el teclado se cierra antes de tocar
        // «Siguiente», que sube con él en la barra de abajo.
        XCTAssertTrue(app.staticTexts["asistente_prestamo_calculada"].waitForExistence(timeout: 5))
        cerrarTeclado(app)
        siguiente(app)
        for texto in ["¿En cuántas cuotas lo pagas?", "¿Qué día del mes pagas?", "¿Cuándo vence la primera cuota?",
                      "¿Tu banco te cobra otra cuota?", "¿Registramos el dinero que recibiste?"] {
            pregunta(app, es: texto)
            siguiente(app)
        }
        pregunta(app, es: "¿Lo creamos así?")
        siguiente(app)
        app.esperarCierreDelAsistente()
    }

    private func lanzar() -> XCUIApplication {
        let app = XCUIApplication()
        let tema = ProcessInfo.processInfo.environment["PRESTAMO_TEMA"].map { ["-userTheme", $0] } ?? []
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
