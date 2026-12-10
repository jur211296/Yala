//
//  LogoTarjetaResumenAsistenteUITests.swift
//  YalaUITests
//
//  La tarjeta de arriba del resumen del asistente de pago planificado («¿Lo creamos así?») pinta el logo que se va a
//  guardar (opción B de Jürgen, 2026-12-09). El logo es decorativo —VoiceOver ya lee el nombre— y no está en el árbol de
//  accesibilidad, así que el caso compara la captura de la tarjeta: cambia al elegir un logo en la hoja y vuelve a ser la
//  de antes con «Ninguno». Pensado para el iPhone SE; deja capturas para el informe (logo elegido, automático, «Ninguno»,
//  XXXL y Primeros pasos, que no cambia). Qué logo recibe la tarjeta lo fija `YalaTests/LogoTarjetaResumenAsistente/`,
//  también la foto propia: elegirla en la galería del sistema por coordenadas no salió en el iPhone SE (2 de 2, 9-dic-2026).
//
//  Seed `minimal`, scheme Yala Dev.
//

import XCTest

final class LogoTarjetaResumenAsistenteUITests: XCTestCase {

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

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(boton.isEnabled, "«Siguiente» apagado en «\(app.staticTexts["asistente_question"].label)».",
                      file: file, line: line)
        boton.tap()
    }

    /// El asistente hasta «¿Lo creamos así?» con un pago personal de 89 y el nombre dado.
    private func asistenteHastaElResumen(nombre: String, argumentos: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "scheduledPayments", extraArguments: argumentos)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let crear = app.buttons["scheduled_payments_create_button"]
        XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció «Nuevo pago planificado».")
        crear.tap()
        let pregunta = app.staticTexts["asistente_question"]
        XCTAssertTrue(pregunta.waitForExistence(timeout: 5), "No se abrió el asistente.")

        app.buttons["asistente_pago_tipo_utilities"].tap()
        siguiente(app)
        let campoNombre = app.textFields["asistente_pago_nombre"]
        XCTAssertTrue(campoNombre.waitForExistence(timeout: 5))
        campoNombre.tap()
        let actual = campoNombre.value as? String ?? ""
        campoNombre.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: actual.count) + nombre)
        siguiente(app)

        // El resto de pasos con lo que proponen; el monto se escribe cuando sale.
        // Entre paso y paso se espera a que cambie la pregunta: si no, el campo del monto aún no está montado.
        // El campo vacío enseña «0.00» de ayuda: el monto se escribe una sola vez, la primera que sale.
        var montoEscrito = false
        for _ in 0..<12 {
            let actualPregunta = pregunta.label
            if actualPregunta == "¿Lo creamos así?" { break }
            let monto = app.textFields["asistente_pago_monto"]
            if !montoEscrito, monto.waitForExistence(timeout: 1) {
                monto.tap()
                monto.typeText("89")
                montoEscrito = true
            }
            siguiente(app)
            let cambio = expectation(for: NSPredicate(format: "label != %@", actualPregunta), evaluatedWith: pregunta)
            _ = XCTWaiter.wait(for: [cambio], timeout: 5)
        }
        let resumen = expectation(for: NSPredicate(format: "label == %@", "¿Lo creamos así?"), evaluatedWith: pregunta)
        XCTAssertEqual(XCTWaiter.wait(for: [resumen], timeout: 10), .completed, "No llegó al resumen: «\(pregunta.label)».")
        return app
    }

    private func tarjeta(_ app: XCUIApplication) -> XCUIElement {
        let tarjeta = app.descendants(matching: .any)["first_payment_card"].firstMatch
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 5), "No está la tarjeta del resumen.")
        _ = app.waitForSettledLayout(of: tarjeta)
        return tarjeta
    }

    /// La captura de la tarjeta, con la pantalla ya quieta tras cerrar la hoja.
    private func pixelesDeLaTarjeta(_ app: XCUIApplication) -> Data {
        tarjeta(app).screenshot().pngRepresentation
    }

    private func abrirLaHojaDelLogo(_ app: XCUIApplication) -> XCUIElement {
        let fila = app.buttons["asistente_pago_resumen_logo"]
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "El resumen no tiene la fila «Logo».")
        _ = app.waitForSettledLayout(of: fila)
        fila.tap()
        return fila
    }

    private func elegirMovistar(_ app: XCUIApplication) {
        let buscador = app.searchFields.firstMatch
        XCTAssertTrue(buscador.waitForExistence(timeout: 5), "No se abrió el selector de logos.")
        buscador.tap()
        buscador.typeText("Movistar")
        let movistar = app.buttons["scheduled_logo_option_movistar"]
        XCTAssertTrue(movistar.waitForExistence(timeout: 5), "El buscador no ofrece «Movistar».")
        movistar.tap()
    }

    private func esperarFila(_ fila: XCUIElement, contiene texto: String) {
        let espera = expectation(for: NSPredicate(format: "label CONTAINS %@", texto), evaluatedWith: fila)
        XCTAssertEqual(XCTWaiter.wait(for: [espera], timeout: 10), .completed, "La fila «Logo» dice «\(fila.label)».")
    }

    // MARK: - Casos

    /// Elegir un logo en la hoja pinta la tarjeta con ese logo; «Ninguno» la devuelve al icono de la categoría.
    func test_logoElegido_pintaLaTarjeta_yNingunoDevuelveElIcono() {
        let app = asistenteHastaElResumen(nombre: "Internet")
        let conIcono = pixelesDeLaTarjeta(app)
        adjuntar(app, "1-resumen-icono-de-categoria")

        let fila = abrirLaHojaDelLogo(app)
        elegirMovistar(app)
        esperarFila(fila, contiene: "Movistar")
        let conLogo = pixelesDeLaTarjeta(app)
        adjuntar(app, "2-resumen-logo-elegido")
        XCTAssertNotEqual(conIcono, conLogo, "La tarjeta sigue igual tras elegir «Movistar».")

        _ = abrirLaHojaDelLogo(app)
        let ninguno = app.buttons["scheduled_logo_option_none"]
        XCTAssertTrue(ninguno.waitForExistence(timeout: 5))
        ninguno.tap()
        esperarFila(fila, contiene: "Sin logo")
        let otraVezIcono = pixelesDeLaTarjeta(app)
        adjuntar(app, "3-resumen-ninguno")
        XCTAssertEqual(conIcono, otraVezIcono, "Con «Ninguno» la tarjeta no vuelve al icono de la categoría.")
    }

    /// Sin elegir nada, la tarjeta ya pinta el logo que propone el nombre («Automático: Netflix»); «Ninguno» lo quita.
    func test_logoAutomatico_pintaLaTarjeta() {
        let app = asistenteHastaElResumen(nombre: "Netflix")
        let fila = app.buttons["asistente_pago_resumen_logo"]
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        esperarFila(fila, contiene: "Netflix")
        let conAutomatico = pixelesDeLaTarjeta(app)
        adjuntar(app, "4-resumen-logo-automatico")

        _ = abrirLaHojaDelLogo(app)
        let ninguno = app.buttons["scheduled_logo_option_none"]
        XCTAssertTrue(ninguno.waitForExistence(timeout: 5))
        ninguno.tap()
        esperarFila(fila, contiene: "Sin logo")
        XCTAssertNotEqual(conAutomatico, pixelesDeLaTarjeta(app), "«Ninguno» no quitó el logo automático de la tarjeta.")
    }

    /// Con letra XXXL (el mayor tamaño que no es de accesibilidad), la tarjeta con logo cabe entera a lo ancho.
    func test_letraXXXL_tarjetaConLogoNoSeCorta() {
        let app = asistenteHastaElResumen(
            nombre: "Internet", argumentos: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        let fila = abrirLaHojaDelLogo(app)
        elegirMovistar(app)
        esperarFila(fila, contiene: "Movistar")
        let marco = tarjeta(app).frame
        let ventana = app.windows.firstMatch.frame
        adjuntar(app, "5-resumen-logo-xxxl")
        XCTAssertGreaterThanOrEqual(marco.minX, ventana.minX)
        XCTAssertLessThanOrEqual(marco.maxX, ventana.maxX, "La tarjeta se sale por la derecha con XXXL.")
    }

    /// Primeros pasos, paso 4: la misma tarjeta sin logo, como siempre (captura para el antes y el después).
    func test_primerosPasos_tarjetaSinCambios() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta", extraArguments: [
            "-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-setup-deck-at", "4"])
        XCTAssertTrue(app.waitForUITestReady())
        let paso = app.descendants(matching: .any)["setup_deck_current"].firstMatch
        XCTAssertTrue(paso.waitForExistence(timeout: 10))
        _ = app.waitForSettledLayout(of: paso)
        paso.tap()
        let empezar = app.descendants(matching: .any)["first_payment_start"].firstMatch
        XCTAssertTrue(empezar.waitForExistence(timeout: 10))
        _ = app.waitForSettledLayout(of: empezar)
        empezar.tap()
        // La intro es una historia que se anima al entrar: si el primer toque llega antes, se repite.
        let tipo = app.descendants(matching: .any)["first_payment_kind_utilities"].firstMatch
        if !tipo.waitForExistence(timeout: 5), empezar.exists { empezar.tap() }
        XCTAssertTrue(tipo.waitForExistence(timeout: 10), "No se abrió la primera pregunta del pago.")
        _ = app.waitForSettledLayout(of: tipo)
        tipo.tap()
        app.descendants(matching: .any)["first_payment_kind_continue"].firstMatch.tap()
        XCTAssertTrue(tarjeta(app).exists)
        adjuntar(app, "6-primeros-pasos-tarjeta")
    }
}
