//
//  Tutoriales24UITests.swift
//  YalaUITests
//
//  «Aprende Yala» (tutoriales 2.4, parte 1): la biblioteca (15 filas, estados y la barra «N de 6»), el tutorial del
//  correo con un borrador de correo sembrado (`-uitest-bank-mail-draft`) y a los 2 días sin aviso, «Atrás» y «Siguiente»
//  en los pasos y en la guía de foco encima de la pantalla real, y «Volver a ver las guías». Seed `minimal` (trae
//  registros, cuentas, presupuestos, pagos y categorías propias; ni favoritos, ni grupos, ni correos).
//

import XCTest

final class Tutoriales24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Ayudas

    private func abrirTutoriales(extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        let profile = app.buttons["profile_avatar"]
        XCTAssertTrue(profile.waitForExistence(timeout: 20), "No apareció profile_avatar.")
        profile.tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        let help = bajarHasta(app.buttons["profile_help_tutorials"], en: app)
        help.tap()
        XCTAssertTrue(app.descendants(matching: .any)["tutorial24_essentials_progress"].waitForExistence(timeout: 10),
                      "No se abrió «Aprende Yala».")
        return app
    }

    @discardableResult
    private func bajarHasta(_ elemento: XCUIElement, en app: XCUIApplication, max: Int = 14) -> XCUIElement {
        var n = 0
        while !(elemento.exists && elemento.isHittable) && n < max {
            app.swipeUp()
            n += 1
        }
        XCTAssertTrue(elemento.exists, "No apareció \(elemento).")
        return elemento
    }

    private func fila(_ id: String, en app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    // MARK: - La biblioteca

    func test_biblioteca_quinceFilas_estadosYBarraDeEsenciales() {
        let app = abrirTutoriales()
        let barra = app.descendants(matching: .any)["tutorial24_essentials_progress"]
        // Con la semilla mínima: registros y cuentas, sí; el correo, la Bandeja, los grupos y Yala IA, no.
        XCTAssertTrue(barra.label.contains("2 de 6"), "La barra dice «\(barra.label)».")

        let ids = ["tutorial24_row_registrar", "tutorial24_row_cuentas", "tutorial_row_guia_correos",
                   "tutorial24_row_bandeja", "tutorial24_row_grupos", "tutorial24_row_yalaIA",
                   "tutorial24_row_presupuestos", "tutorial24_row_pagos", "tutorial24_row_importar",
                   "tutorial_row_guia_applePay", "tutorial24_row_inicio", "tutorial24_row_graficas",
                   "tutorial24_row_panel", "tutorial24_row_categorias", "tutorial24_row_favoritos"]
        var vistas = Set<String>()
        for _ in 0..<12 where vistas.count < ids.count {
            for id in ids where fila(id, en: app).exists { vistas.insert(id) }
            app.swipeUp()
        }
        XCTAssertEqual(vistas.count, 15, "Faltan filas: \(Set(ids).subtracting(vistas).sorted())")

        // Los estados salen de los datos.
        app.swipeDown(); app.swipeDown(); app.swipeDown(); app.swipeDown()
        XCTAssertEqual(app.buttons["tutorial24_row_registrar"].value as? String, "Hecho")
        XCTAssertEqual(app.buttons["tutorial24_row_grupos"].value as? String, "Nuevo")
        XCTAssertEqual(app.buttons["tutorial24_row_bandeja"].value as? String, "")
        // Lo que construye la parte 2 dice «Pronto» y no abre nada. Yala IA ya abre su hoja (parte 3): «Nuevo».
        let importar = bajarHasta(fila("tutorial24_row_importar", en: app), en: app)
        XCTAssertTrue(importar.label.contains("Pronto"), "Importar dice «\(importar.label)».")
        XCTAssertFalse(app.buttons["tutorial24_row_importar"].exists, "«Pronto» no es un botón.")
    }

    func test_abrirYSalir_noMarcaHecho() {
        let app = abrirTutoriales()
        let favoritos = bajarHasta(app.buttons["tutorial24_row_favoritos"], en: app)
        XCTAssertEqual(favoritos.value as? String, "")
        favoritos.tap()
        let empezar = app.buttons["tutorial24_story_start"]
        XCTAssertTrue(empezar.waitForExistence(timeout: 10))
        empezar.tap()
        XCTAssertTrue(app.buttons["tutorial24_next"].waitForExistence(timeout: 5))
        app.buttons["tutorial24_exit"].tap()
        let otraVez = bajarHasta(app.buttons["tutorial24_row_favoritos"], en: app)
        XCTAssertEqual(otraVez.value as? String, "", "Abrir y salir marcó el tutorial.")
    }

    // MARK: - Atrás y Siguiente

    func test_pasos_atrasYSiguiente_conXdeN_yRayitas() {
        let app = abrirTutoriales()
        bajarHasta(app.buttons["tutorial24_row_bandeja"], en: app).tap()
        let empezar = app.buttons["tutorial24_story_start"]
        XCTAssertTrue(empezar.waitForExistence(timeout: 10))
        empezar.tap()
        let deN = app.staticTexts["tutorial24_step_of"]
        XCTAssertTrue(deN.waitForExistence(timeout: 5))
        XCTAssertEqual(deN.label, "1 de 4")
        XCTAssertTrue(app.staticTexts["tutorial24_step_title"].label.contains("Bandeja"),
                      "El paso 1 no nombra el botón: «\(app.staticTexts["tutorial24_step_title"].label)».")
        XCTAssertTrue(app.buttons["tutorial24_problems"].exists, "Falta «¿Tienes problemas?».")
        app.buttons["tutorial24_next"].tap()
        XCTAssertEqual(deN.label, "2 de 4")
        XCTAssertFalse(app.buttons["tutorial24_dot_3"].isEnabled, "Una rayita sin ver lleva a su paso.")
        app.buttons["tutorial24_back"].tap()
        XCTAssertEqual(deN.label, "1 de 4")
        app.buttons["tutorial24_dot_1"].tap()
        XCTAssertEqual(deN.label, "2 de 4", "La rayita de un paso visto no lleva a él.")
        app.buttons["tutorial24_next"].tap()
        app.buttons["tutorial24_next"].tap()
        XCTAssertTrue(app.staticTexts["tutorial24_do_title"].waitForExistence(timeout: 5), "Falta «Ahora, hazlo en tu app».")
        XCTAssertFalse(app.staticTexts["tutorial24_done"].exists, "Felicita sin haberlo hecho.")

        // «Salir» guarda el avance: al volver sigue en el último paso.
        app.buttons["tutorial24_exit"].tap()
        bajarHasta(app.buttons["tutorial24_row_bandeja"], en: app).tap()
        XCTAssertTrue(app.staticTexts["tutorial24_do_title"].waitForExistence(timeout: 5), "No siguió donde quedó.")
    }

    /// «Llévame ahí» de Tus gráficas cierra Ajustes y pone encima del Panel la guía de foco, con el nombre del tutorial
    /// y «x de n», y «Atrás» entre los dos momentos del Panel.
    func test_guiaDeFoco_desdeUnTutorial_tieneAtrasYSiguiente() {
        let app = abrirTutoriales()
        bajarHasta(app.buttons["tutorial24_row_graficas"], en: app).tap()
        let empezar = app.buttons["tutorial24_story_start"]
        XCTAssertTrue(empezar.waitForExistence(timeout: 10))
        empezar.tap()
        let ir = app.buttons["tutorial24_do_go"]
        for _ in 0..<4 where !ir.exists {
            app.buttons["tutorial24_next"].tap()
        }
        XCTAssertTrue(ir.waitForExistence(timeout: 5))
        ir.tap()

        let tarjeta = app.descendants(matching: .any)["place_guide_card"]
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 15), "No salió la guía encima del Panel.")
        XCTAssertTrue(app.staticTexts["Tus gráficas y Estadísticas · 1 de 3"].exists, "Falta el nombre y «1 de 3».")
        XCTAssertFalse(app.buttons["place_guide_back"].exists, "«Atrás» en el primer momento.")
        app.buttons["place_guide_advance"].tap()
        XCTAssertTrue(app.staticTexts["Tus gráficas y Estadísticas · 2 de 3"].waitForExistence(timeout: 5))
        let atras = app.buttons["place_guide_back"]
        XCTAssertTrue(atras.exists, "Falta «Atrás» en el segundo momento.")
        atras.tap()
        XCTAssertTrue(app.staticTexts["Tus gráficas y Estadísticas · 1 de 3"].waitForExistence(timeout: 5),
                      "«Atrás» no volvió al primer momento.")
    }

    // MARK: - El correo

    func test_correo_conUnBorradorDeCorreo_quedaHecho() {
        let app = abrirTutoriales(extra: ["-uitest-bank-mail-draft"])
        let barra = app.descendants(matching: .any)["tutorial24_essentials_progress"]
        XCTAssertTrue(barra.label.contains("3 de 6"), "El borrador del correo no cuenta: «\(barra.label)».")
        let correo = bajarHasta(app.buttons["tutorial_row_guia_correos"], en: app)
        XCTAssertEqual(correo.value as? String, "Hecho")
        // Abre la guía de Integraciones del correo, sin pasos nuevos.
        correo.tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_correos"].firstMatch.waitForExistence(timeout: 10),
                      "El tutorial del correo no abrió la guía de Integraciones.")
        XCTAssertTrue(app.buttons["integracion_guia_back"].exists && app.buttons["integracion_guia_next"].exists)
    }

    /// A los 2 días de terminar los pasos sin aviso: «No llega nada» en la fila y, al abrirlo, las tres causas y la
    /// confirmación de Gmail. Sigue sin estar hecho.
    func test_correo_aLosDosDiasSinAviso_ensenaLasTresCausas() {
        let haceTresDias = String(Int(Date().addingTimeInterval(-3 * 24 * 3600).timeIntervalSince1970))
        let app = abrirTutoriales(extra: ["-tutorial24.correo.esperaDesde", haceTresDias])
        let correo = bajarHasta(app.buttons["tutorial_row_guia_correos"], en: app)
        XCTAssertEqual(correo.value as? String, "No llega nada")
        correo.tap()
        XCTAssertTrue(app.staticTexts["tutorial24_mail_nothing"].waitForExistence(timeout: 10))
        for causa in 1...3 {
            XCTAssertTrue(app.descendants(matching: .any)["tutorial24_mail_cause_\(causa)"].exists, "Falta la causa \(causa).")
        }
        XCTAssertTrue(app.buttons["tutorial24_problems"].exists)
        app.buttons["tutorial24_mail_back_to_guide"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["integracion_guia_correos"].firstMatch.waitForExistence(timeout: 10),
                      "«Revisar los pasos» no abrió la guía.")
    }

    // MARK: - Volver a ver las guías

    func test_volverAVerLasGuias_lasDejaParaQueSalganOtraVez() {
        let app = abrirTutoriales()
        let boton = bajarHasta(app.buttons["tutorial24_guides_reset"], en: app)
        XCTAssertFalse(boton.label.contains("Listo"), "Ya decía «Listo» antes de tocarlo.")
        boton.tap()
        let confirmado = NSPredicate(format: "label CONTAINS %@", "Listo")
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: confirmado, evaluatedWith: boton)], timeout: 5), .completed,
                       "No confirmó: «\(boton.label)».")
    }
}
