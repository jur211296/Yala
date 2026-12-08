//
//  LoteAsistentes24AsistenteUITests.swift
//  YalaUITests
//
//  Lote de asistentes y Nuevo registro (2.4, 7-dic-2026), arreglos 1 y 2, en el asistente de «Nuevo favorito»:
//  1. Desde el resumen, pasar de gasto a transferencia pregunta «¿A qué cuenta va?» antes de volver al resumen.
//  2. «Atrás» desde el resumen y «Siguiente» después vuelven al resumen, sin repetir lo ya contestado.
//  La lógica (y sus mutantes) se prueba en `YalaTests/LoteAsistentes24/`; aquí, el recorrido en pantalla.
//

import XCTest

final class LoteAsistentes24AsistenteUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_desdeElResumen_pasarATransferencia_preguntaElDestino() {
        let app = hastaElResumenComoGasto()

        app.buttons["asistente_favorito_resumen_tipo"].tap()
        pregunta(app, es: "¿Qué quieres guardar?")
        app.buttons["asistente_favorito_tipo_transfer"].tap()
        siguiente(app)

        // El nombre se escribió a mano y la cuenta de origen ya está: lo nuevo es el destino.
        pregunta(app, es: "¿A qué cuenta va?")
        XCTAssertTrue(app.buttons["asistente_favorito_destino_Ahorros USD"].isSelected,
                      "El destino sugerido no llega marcado.")
        siguiente(app)

        pregunta(app, es: "¿Lo creamos así?")
        XCTAssertTrue(app.buttons["asistente_favorito_resumen_destino"].label.contains("Ahorros USD"))
    }

    func test_atrasDesdeElResumen_siguienteVuelveAlResumen() {
        let app = hastaElResumenComoGasto()

        app.buttons["asistente_back"].tap()
        pregunta(app, es: "¿Con qué cuenta pagas?")
        app.buttons["asistente_back"].tap()
        pregunta(app, es: "¿Cuánto pagas normalmente?")
        siguiente(app)

        // La cuenta ya estaba contestada: no se repite.
        pregunta(app, es: "¿Lo creamos así?")
    }

    // MARK: - Ayudantes

    private func hastaElResumenComoGasto() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "formulario")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        app.openSettingsSection("profile_favorites")
        let crear = app.buttons["favorites_add_button"]
        XCTAssertTrue(crear.waitForExistence(timeout: 15), "No apareció el «+» de Favoritos.")
        crear.tap()

        pregunta(app, es: "¿Qué quieres guardar?")
        siguiente(app)
        pregunta(app, es: "¿En qué categoría va?")
        siguiente(app)
        pregunta(app, es: "¿Cómo lo llamamos?")
        let nombre = app.textFields["asistente_favorito_nombre"]
        XCTAssertTrue(nombre.waitForExistence(timeout: 5))
        nombre.tap()
        nombre.typeText("QA Lote")
        siguiente(app)
        pregunta(app, es: "¿Cuánto pagas normalmente?")
        siguiente(app)
        pregunta(app, es: "¿Con qué cuenta pagas?")
        app.buttons["asistente_favorito_cuenta_Cuenta Principal"].tap()
        siguiente(app)
        pregunta(app, es: "¿Lo creamos así?")
        return app
    }

    private func pregunta(_ app: XCUIApplication, es texto: String, file: StaticString = #filePath, line: UInt = #line) {
        let titulo = app.staticTexts["asistente_question"]
        let espera = expectation(for: NSPredicate(format: "label == %@", texto), evaluatedWith: titulo)
        let resultado = XCTWaiter.wait(for: [espera], timeout: 5)
        XCTAssertEqual(resultado, .completed, "Se esperaba «\(texto)» y se ve «\(titulo.label)».", file: file, line: line)
    }

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons["asistente_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(boton.isEnabled, "«Siguiente» apagado.", file: file, line: line)
        boton.tap()
    }
}
