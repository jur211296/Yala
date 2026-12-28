//
//  IntegracionesGuia24UITests.swift
//  YalaUITests
//
//  Integraciones 2.4 (parte 2): las guías de un paso por pantalla. Se recorre la de Avisos de apps con Atrás y Siguiente
//  y las rayitas (solo a un paso visto); «Salir» guarda y el detalle ofrece «Seguir donde quedaste», que retoma en el
//  mismo paso; y se llega al paso que escucha, donde un aviso sembrado (`-uitest-integracion-guia-llega`,
//  `IntegracionGuiaSemillaUITest`) hace salir la celebración con el gasto en la Bandeja.
//

import XCTest

final class IntegracionesGuia24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-integraciones"] + extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func titulo(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts["integracion_guia_title"].firstMatch
    }

    private func siguiente(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let antes = titulo(app).label
        let boton = app.buttons["integracion_guia_next"]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), "Falta «Siguiente».", file: file, line: line)
        boton.tap()
        let cambio = NSPredicate(format: "label != %@", antes)
        _ = XCTWaiter().wait(for: [expectation(for: cambio, evaluatedWith: titulo(app))], timeout: 3)
    }

    private func abrirGuiaDeAvisos(_ app: XCUIApplication) {
        app.openIntegracion("avisos")
        let empezar = app.buttons["integracion_start"]
        XCTAssertTrue(empezar.waitForExistence(timeout: 5), "Falta «Empezar».")
        empezar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_avisos"].firstMatch.waitForExistence(timeout: 10),
                      "«Empezar» no abrió la guía nueva.")
    }

    func test_avisos_atrasSiguienteYRayitas() {
        let app = launch()
        abrirGuiaDeAvisos(app)
        // El primer paso pide la APP, no el banco, y se hace en Yala.
        XCTAssertTrue(app.buttons["integracion_guia_choice_yape"].waitForExistence(timeout: 5), "Falta elegir la app.")
        XCTAssertTrue(app.buttons["integracion_guia_choice_other"].exists, "Falta «Otra app».")
        XCTAssertFalse(app.buttons["integracion_guia_back"].isEnabled, "En el primer paso no hay atrás.")
        let primero = titulo(app).label

        siguiente(app)
        let segundo = titulo(app).label
        XCTAssertNotEqual(primero, segundo)
        XCTAssertTrue(app.buttons["integracion_guia_back"].isEnabled)
        app.buttons["integracion_guia_back"].tap()
        XCTAssertTrue(titulo(app).waitForLabel(primero), "«Atrás» no volvió al paso 1.")

        siguiente(app)
        siguiente(app)
        siguiente(app)
        // Las rayitas: a un paso visto sí, a uno sin ver no.
        XCTAssertFalse(app.buttons["integracion_guia_dot_6"].isEnabled, "Un paso sin ver no se puede tocar.")
        app.buttons["integracion_guia_dot_1"].tap()
        XCTAssertTrue(titulo(app).waitForLabel(segundo), "La rayita no llevó al paso 2.")
        XCTAssertTrue(app.buttons["integracion_guia_next"].exists && app.buttons["integracion_guia_back"].exists,
                      "Atrás y Siguiente siempre abajo.")
        XCTAssertTrue(app.buttons["integracion_guia_problems"].exists, "Falta «¿Tienes problemas?».")
    }

    func test_salirGuarda_ySeguirDondeQuedasteRetoma() {
        let app = launch()
        app.openIntegracion("avisos")
        let empezar = app.buttons["integracion_start"]
        XCTAssertTrue(empezar.waitForExistence(timeout: 5))
        let textoEmpezar = empezar.label
        empezar.tap()
        siguiente(app)
        siguiente(app)
        let tercero = titulo(app).label
        app.buttons["integracion_guia_exit"].tap()

        let seguir = app.buttons["integracion_start"]
        XCTAssertTrue(seguir.waitForExistence(timeout: 5), "«Salir» no volvió al detalle.")
        XCTAssertNotEqual(seguir.label, textoEmpezar, "Con avance, el detalle dice «Seguir donde quedaste».")
        seguir.tap()
        XCTAssertTrue(titulo(app).waitForLabel(tercero), "«Seguir donde quedaste» no retomó en el paso 3.")
    }

    func test_avisos_hastaElPasoQueEscucha_conUnAvisoDeEjemplo() {
        let app = launch(["-uitest-integracion-guia-llega"])
        abrirGuiaDeAvisos(app)
        let escuchando = app.staticTexts["integracion_guia_listening"]
        let llego = app.staticTexts["integracion_guia_arrived"]
        for _ in 0..<8 where !escuchando.exists && !llego.exists {
            app.buttons["integracion_guia_next"].tap()
            _ = escuchando.waitForExistence(timeout: 1)
        }
        // El aviso sembrado llega 1,5 s después de aparecer el paso: puede haber llegado ya.
        XCTAssertTrue(escuchando.exists || llego.exists, "No se llegó al paso que espera el primer gasto.")
        XCTAssertTrue(app.staticTexts["integracion_guia_arrived"].waitForExistence(timeout: 10),
                      "El aviso sembrado no hizo salir la celebración.")
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_arrived_draft"].firstMatch.exists,
                      "La celebración enseña el gasto de la Bandeja.")
        app.buttons["integracion_guia_finish"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_detail_avisos"].firstMatch.waitForExistence(timeout: 10),
                      "«Terminar» no volvió al detalle.")
        // «Listo, a probar» dejó Yape configurada: el detalle es el de conectada, sin «Empezar».
        XCTAssertTrue(app.buttons["integracion_steps_again"].waitForExistence(timeout: 5),
                      "El detalle no ofrece «Ver los pasos otra vez»: Yape no quedó configurada.")
        XCTAssertFalse(app.buttons["integracion_start"].exists, "Con Yape configurada, el detalle sigue diciendo «Empezar».")
    }
}

private extension XCUIElement {
    func waitForLabel(_ texto: String, timeout: TimeInterval = 5) -> Bool {
        let predicado = NSPredicate(format: "label == %@", texto)
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicado, object: self)], timeout: timeout)
            == .completed
    }
}
