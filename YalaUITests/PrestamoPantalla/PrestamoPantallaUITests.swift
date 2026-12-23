//
//  PrestamoPantallaUITests.swift
//  YalaUITests
//
//  La pantalla propia del préstamo (YAL-394, opción A): abrir un préstamo del banco enseña «Debes» en grande con su
//  barra, la próxima cuota con «Ya lo pagué / Saltar este mes», tres cifras, el calendario corto con «Ver las 24 cuotas»
//  y, al pie, «Terminar el préstamo», que pregunta, registra el pago final y deja el préstamo terminado.
//  Semilla `minimal`, idioma fijo de la suite (es-419). El préstamo se crea por el asistente (10,000 al 18.5 % en 24),
//  como en `PrestamoAsistenteUITests`. Cada paso deja su captura (las del artifact).
//

import XCTest

final class PrestamoPantallaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_abrirUnPrestamo_ensenaSuPantalla_yTerminarloLoDejaTerminado() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "scheduledPayments")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        crearPorElAsistente(app, nombre: "Préstamo QA")
        abrirElPrestamo(app, nombre: "Préstamo QA")

        // Cabecera: «Debes» con su cifra en la misma etiqueta, y la barra de avance.
        let debes = app.descendants(matching: .any)["prestamo_pantalla_owe"]
        XCTAssertTrue(debes.waitForExistence(timeout: 10), "Abrir el préstamo no enseña su pantalla («Debes»).")
        XCTAssertTrue(debes.label.hasPrefix("Debes"), "La cabecera se lee «\(debes.label)».")
        XCTAssertTrue(debes.label.contains("10,000.00"), "Sin cuotas pagadas se debe todo: «\(debes.label)».")
        let avance = app.descendants(matching: .any)["prestamo_pantalla_progress"]
        XCTAssertTrue(avance.exists, "No está la barra de avance.")
        XCTAssertTrue(avance.label.contains("0 de 24"), "La barra se lee «\(avance.label)».")
        XCTAssertTrue(avance.label.contains("Terminas en"), "La barra no dice cuándo termina: «\(avance.label)».")

        // La próxima cuota con sus acciones de siempre.
        let proxima = app.descendants(matching: .any)["prestamo_pantalla_next"]
        XCTAssertTrue(proxima.exists, "No está la tarjeta de la próxima cuota.")
        XCTAssertTrue(proxima.label.contains("1 de 24"), "La próxima cuota se lee «\(proxima.label)».")
        XCTAssertTrue(proxima.label.contains("494.88"), "La próxima cuota no dice su importe: «\(proxima.label)».")
        XCTAssertTrue(app.buttons["scheduled_detail_paid_button"].exists, "La tarjeta no ofrece «Ya lo pagué».")
        XCTAssertTrue(app.buttons["scheduled_detail_skip_button"].exists, "La tarjeta no ofrece «Saltar este mes».")
        XCTAssertTrue(app.buttons["prestamo_pantalla_pay_now"].exists, "La tarjeta no ofrece «Pagar ahora».")

        // Tres cifras.
        for id in ["paid", "interest_left", "tea"] {
            XCTAssertTrue(app.descendants(matching: .any)["prestamo_pantalla_figure_\(id)"].exists, "Falta la cifra \(id).")
        }
        // «18,5 %» o «18.5 %»: el porcentaje sale con el formateo que ya usaba Cuotas 2.4.
        let tea = app.descendants(matching: .any)["prestamo_pantalla_figure_tea"].label
        XCTAssertTrue(tea.contains("18,5") || tea.contains("18.5"), "La TEA se lee «\(tea)».")
        // El préstamo empieza el mes que viene: el historial no enseña fechas de antes de la primera cuota.
        XCTAssertFalse(app.buttons["scheduled_occurrence"].exists, "El historial enseña fechas antes de la primera cuota.")
        // Ya no es la ficha de un recurrente.
        XCTAssertFalse(app.buttons["scheduled_detail_pause_button"].exists, "Un préstamo enseña «Pausar este pago».")
        adjuntar(app, "1-pantalla")

        // Calendario: «Ver las 24 cuotas» abre la hoja con todas.
        let verTodas = app.buttons["prestamo_pantalla_see_all"]
        desplazarHasta(verTodas, en: app)
        XCTAssertEqual(verTodas.label, "Ver las 24 cuotas")
        adjuntar(app, "2-calendario")
        verTodas.tap()
        let hoja = app.navigationBars["Todas las cuotas"]
        XCTAssertTrue(hoja.waitForExistence(timeout: 10), "«Ver las 24 cuotas» no abre la hoja con todas.")
        XCTAssertTrue(app.descendants(matching: .any)["prestamo_pantalla_row_1"].exists, "La hoja no tiene la cuota 1.")
        adjuntar(app, "3-todas-las-cuotas")
        hoja.buttons.firstMatch.tap()
        XCTAssertTrue(hoja.waitForNonExistence(timeout: 5), "La hoja no se cerró.")

        // Terminar el préstamo: pregunta y, al confirmar, lo deja terminado.
        let terminar = app.buttons["prestamo_pantalla_finish"]
        desplazarHasta(terminar, en: app)
        XCTAssertEqual(terminar.label, "Terminar el préstamo")
        adjuntar(app, "4-pie")
        terminar.tap()
        let pregunta = app.alerts["¿Terminar el préstamo?"]
        XCTAssertTrue(pregunta.waitForExistence(timeout: 5), "«Terminar el préstamo» no pregunta antes.")
        let mensaje = pregunta.staticTexts.element(boundBy: 1).label
        XCTAssertTrue(mensaje.contains("10,000.00"), "La pregunta no dice cuánto se registra: «\(mensaje)».")
        XCTAssertTrue(pregunta.buttons["Cancelar"].exists, "La pregunta no tiene salida.")
        adjuntar(app, "5-pregunta")
        pregunta.buttons["Terminar"].firstMatch.tap()

        let terminado = app.descendants(matching: .any)["prestamo_pantalla_finished"]
        XCTAssertTrue(terminado.waitForExistence(timeout: 10), "Tras confirmar, el préstamo no sale terminado.")
        XCTAssertTrue(terminado.label.contains("Préstamo terminado"), "Se lee «\(terminado.label)».")
        XCTAssertFalse(app.buttons["prestamo_pantalla_finish"].exists, "Terminado, sigue ofreciendo terminarlo.")
        XCTAssertFalse(app.buttons["scheduled_detail_paid_button"].exists, "Terminado, sigue ofreciendo «Ya lo pagué».")
        let pagoFinal = app.buttons["scheduled_occurrence"].firstMatch
        XCTAssertTrue(pagoFinal.waitForExistence(timeout: 5), "El historial no enseña el pago final.")
        XCTAssertTrue(pagoFinal.label.contains("10,000.00"), "El pago final se lee «\(pagoFinal.label)».")
        adjuntar(app, "6-terminado")
    }

    // MARK: - Ayudantes

    /// Crea el préstamo (10,000 al 18.5 % en 24) por el asistente, con lo demás como llega.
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

    /// La primera cuota va el mes que viene, y la lista de Planificados es por mes: el préstamo sale en ese mes.
    private func abrirElPrestamo(_ app: XCUIApplication, nombre: String) {
        let mes = app.descendants(matching: .any)["period_navigation_label"].firstMatch
        XCTAssertTrue(mes.waitForExistence(timeout: 10), "No volvió a la lista de Planificados.")
        let mesAntes = mes.label
        app.buttons["period_navigation_next"].firstMatch.tap()
        let otroMes = expectation(for: NSPredicate(format: "label != %@", mesAntes), evaluatedWith: mes)
        XCTAssertEqual(XCTWaiter.wait(for: [otroMes], timeout: 5), .completed, "La lista no pasó al mes siguiente.")
        let fila = app.buttons.matching(NSPredicate(
            format: "(identifier == 'prestamo_row' OR identifier == 'scheduled_payment_row') AND label CONTAINS %@",
            nombre)).firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "El préstamo creado no sale en Planificados.")
        // La fila nace abajo, bajo la barra de pestañas y el aviso «Listo»: el toque caía en la barra.
        desplazarHasta(fila, en: app)
        fila.tap()
    }

    /// Arrastres cortos hasta dejar el elemento en la franja central (regla de `testing.md`: `isHittable` miente bajo
    /// las barras).
    private func desplazarHasta(_ elemento: XCUIElement, en app: XCUIApplication) {
        let ventana = app.windows.firstMatch.frame
        for _ in 0..<12 {
            if elemento.exists, elemento.frame.midY > ventana.minY + 140, elemento.frame.midY < ventana.maxY - 140 {
                break
            }
            let inicio = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            inicio.press(forDuration: 0.05, thenDragTo: app.windows.firstMatch.coordinate(
                withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        XCTAssertTrue(elemento.exists, "No se llegó al elemento buscado.")
        XCTAssertTrue(app.waitForSettledLayout(of: elemento), "El elemento buscado no dejó de moverse.")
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
