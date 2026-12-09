//
//  Avisos24AprobarUITests.swift
//  YalaUITests
//
//  Notificaciones 2.4, parte 2: la vista ampliada del aviso del pago automático. XCUITest no puede mantener pulsada una
//  notificación, así que se prueba la MISMA vista sobre la vitrina de DEBUG (`-uitest-avisos24-aprobar-vista <estado>`),
//  con los botones del sistema dibujados debajo. Lo que la vitrina enseña se llama «PRUEBA-…».
//

import XCTest

final class Avisos24AprobarUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func lanzar(_ estado: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-avisos24-aprobar-vista", estado])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_aprobar_cabecera"].waitForExistence(timeout: 10),
                      "La vitrina de la vista ampliada no se montó.")
        return app
    }

    private func estado(_ app: XCUIApplication) -> String {
        app.staticTexts["avisos24_vitrina_estado"].firstMatch.label
    }

    private func boton(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.buttons["avisos24_vitrina_boton_\(id)"].firstMatch
    }

    /// Lo sugerido viene elegido, tocar otro chip lo cambia al instante y «Aprobar» lleva lo elegido.
    func test_listo_tocarOtroChipCambiaLoElegido() {
        let app = lanzar("listo")
        let primera = app.buttons["avisos24_aprobar_cuenta_0"].firstMatch
        let segunda = app.buttons["avisos24_aprobar_cuenta_1"].firstMatch
        XCTAssertTrue(primera.waitForExistence(timeout: 5))
        XCTAssertFalse((primera.value as? String ?? "").isEmpty, "La sugerida tiene que leerse «seleccionada».")
        XCTAssertTrue((segunda.value as? String ?? "").isEmpty)
        XCTAssertTrue(estado(app).contains("cuenta=cuenta-0;sub=sub-0;aprobar=true"), estado(app))

        segunda.tap()
        app.buttons["avisos24_aprobar_subcategoria_2"].firstMatch.tap()

        XCTAssertTrue(estado(app).contains("cuenta=cuenta-1;sub=sub-2"), estado(app))
        XCTAssertFalse((segunda.value as? String ?? "").isEmpty)
        XCTAssertTrue((primera.value as? String ?? "").isEmpty, "Solo un chip elegido por fila.")

        let aprobar = boton(app, "yala.avisos24.aprobar")
        XCTAssertTrue(aprobar.exists)
        XCTAssertTrue(boton(app, "yala.avisos24.recordar").exists)
        XCTAssertTrue(boton(app, "yala.avisos24.cambiar").exists)
        aprobar.tap()
        XCTAssertTrue(estado(app).contains("boton=yala.avisos24.aprobar"), estado(app))
    }

    /// Cada chip, también «Otra…», se toca con 44 pt de alto como mínimo.
    func test_listo_losChipsMidenLoQuePideElDedo() {
        let app = lanzar("listo")
        for id in ["avisos24_aprobar_cuenta_0", "avisos24_aprobar_subcategoria_1", "avisos24_aprobar_otra_cuenta"] {
            let chip = app.buttons[id].firstMatch
            XCTAssertTrue(chip.waitForExistence(timeout: 5), id)
            // Margen de 0,01: un frame de 44 pt en una posición fraccionaria se lee 43,99999.
            XCTAssertGreaterThanOrEqual(chip.frame.height + 0.01, 44, "\(id) mide \(chip.frame.height) pt de alto.")
        }
    }

    /// «Otra…» deja lo elegido y pide abrir Yala.
    func test_listo_otraPideAbrirYala() {
        let app = lanzar("listo")
        let otra = app.buttons["avisos24_aprobar_otra_subcategoria"].firstMatch
        XCTAssertTrue(otra.waitForExistence(timeout: 5))
        otra.tap()
        XCTAssertTrue(estado(app).contains("otra=abrir"), estado(app))
    }

    /// Un borrador sin cuenta no ofrece «Aprobar»: una línea con el motivo y «Completar en Yala».
    func test_incompleto_noOfreceAprobar() {
        let app = lanzar("incompleto")
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_aprobar_motivo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["avisos24_aprobar_cuenta_0"].exists)
        XCTAssertFalse(boton(app, "yala.avisos24.aprobar").exists)
        XCTAssertTrue(boton(app, "yala.avisos24.completar").exists)
    }

    func test_noGuardado_ofreceTerminarEnYala() {
        let app = lanzar("noGuardado")
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_aprobar_no_guardado"].waitForExistence(timeout: 5))
        XCTAssertFalse(boton(app, "yala.avisos24.aprobar").exists)
        XCTAssertTrue(boton(app, "yala.avisos24.abrirParaTerminar").exists)
    }

    func test_resuelto_soloAbreYala() {
        let app = lanzar("resuelto")
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_aprobar_resuelto"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["avisos24_aprobar_cuenta_0"].exists)
        XCTAssertTrue(boton(app, "yala.avisos24.abrirYala").exists)
    }
}
