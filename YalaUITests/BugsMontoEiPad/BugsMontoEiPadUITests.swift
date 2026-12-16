//
//  BugsMontoEiPadUITests.swift
//  YalaUITests
//
//  Bugs de 2.4 (16-dic-2026). Lo que se ve de las cuatro cards:
//
//  - YAL-483 · dos ⌫ en la MISMA ráfaga borran dos dígitos, y lo tecleado en ráfaga entra entero. La carrera con la app
//    trabada (SIGSTOP/SIGCONT y `axe`) no se puede montar desde XCUITest: la fija `YalaTests/BugsMontoEiPad/` y la midió
//    el guion del ticket.
//  - YAL-482 · los tutoriales de «Aprende Yala» se abren también en iPad.
//  - YAL-486 · las hojas que seguían a media altura se abren grandes en la ventana ancha, y a media altura en iPhone.
//  - YAL-484 · en iPad, al estrechar la ventana con Registros abierto, el quinto botón se llama «Más».
//
//  Con `TEST_RUNNER_CAPTURA_DIR=<carpeta>` deja capturas (`TEST_RUNNER_CAPTURA_PREFIJO`: `antes` / `despues`).
//

import XCTest

final class BugsMontoEiPadUITests: XCTestCase {

    private var esPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    // MARK: - YAL-483 · El monto

    private func abrirNuevoRegistro() -> (XCUIApplication, XCUIElement) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(app.openNewRecordFromFAB(timeout: 15), "El «+» no abrió Nuevo registro.")
        let monto = app.textFields["new_transaction_amount"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        monto.tap()
        return (app, monto)
    }

    private func texto(_ campo: XCUIElement) -> String { (campo.value as? String) ?? "" }

    /// Dos ⌫ en una sola llamada, sobre montos con coma de miles: cada ráfaga quita dos dígitos del final.
    func test_monto_dosBorradosEnRafaga_quitanDosDigitos() {
        let (_, monto) = abrirNuevoRegistro()
        let borrar = XCUIKeyboardKey.delete.rawValue
        let rafaga = borrar + borrar
        for vuelta in 1...5 {
            monto.typeText(String(repeating: borrar, count: 10))
            for digito in "1049500" { monto.typeText(String(digito)) }
            XCTAssertEqual(texto(monto), "1,049,500", "Vuelta \(vuelta): el monto no salió como se tecleó.")
            monto.typeText(rafaga)
            XCTAssertEqual(texto(monto), "10,495", "Vuelta \(vuelta): la ráfaga de dos ⌫ no quitó dos dígitos.")
            monto.typeText("88")
            XCTAssertEqual(texto(monto), "1,049,588", "Vuelta \(vuelta): tras la ráfaga, lo tecleado no cae al final.")
            monto.typeText(rafaga)
            XCTAssertEqual(texto(monto), "10,495", "Vuelta \(vuelta): la segunda ráfaga no quitó dos dígitos.")
        }
    }

    /// El monto entero en una sola ráfaga, con decimales.
    func test_monto_enUnaRafaga_entraEntero() {
        let (_, monto) = abrirNuevoRegistro()
        for vuelta in 1...5 {
            monto.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10))
            monto.typeText("1249.5")
            XCTAssertEqual(texto(monto), "1,249.5", "Vuelta \(vuelta): se perdió una tecla.")
        }
    }

    // MARK: - YAL-482 · Los tutoriales

    private func abrirTutoriales() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true)
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        app.openProfile()
        bajarHasta(app.buttons["profile_help_tutorials"], en: app).tap()
        XCTAssertTrue(elemento(app, "tutorial24_essentials_progress").waitForExistence(timeout: 10),
                      "No se abrió «Aprende Yala».")
        return app
    }

    /// Cada fila que es un botón abre lo suyo y «Atrás» / cerrar devuelve a la biblioteca. «Importar» dice «Pronto» y no
    /// es un botón en ningún aparato (`Tutoriales24UITests`), así que aquí van las otras catorce.
    func test_tutoriales_todosSeAbren() {
        let app = abrirTutoriales()
        let filas = ["tutorial24_row_registrar", "tutorial24_row_cuentas", "tutorial_row_guia_correos",
                     "tutorial24_row_bandeja", "tutorial24_row_grupos", "tutorial24_row_yalaIA",
                     "tutorial24_row_presupuestos", "tutorial24_row_pagos", "tutorial_row_guia_applePay",
                     "tutorial24_row_inicio", "tutorial24_row_graficas", "tutorial24_row_panel",
                     "tutorial24_row_categorias", "tutorial24_row_favoritos"]
        for id in filas {
            let fila = app.buttons[id]
            bajarHasta(fila, en: app).tap()
            if id == "tutorial24_row_yalaIA" {
                XCTAssertTrue(app.buttons["comoPedir24_done"].waitForExistence(timeout: 10), "«\(id)» no abrió su hoja.")
                app.buttons["comoPedir24_done"].tap()
            } else {
                // La biblioteca se va de la columna: es lo común a los tutoriales y a las dos guías de Integraciones.
                let abierto = app.buttons["tutorial24_story_start"]
                if id.hasPrefix("tutorial24_") {
                    XCTAssertTrue(abierto.waitForExistence(timeout: 10), "«\(id)» no abrió su historia.")
                } else {
                    XCTAssertTrue(fila.waitForNonExistence(timeout: 10), "«\(id)» no abrió su guía.")
                }
                if id == "tutorial24_row_registrar" { capturar("482-tutorial") }
                volver(app)
            }
            XCTAssertTrue(fila.waitForExistence(timeout: 10), "De «\(id)» no se vuelve a la biblioteca.")
        }
    }

    private func volver(_ app: XCUIApplication) {
        for id in ["tutorial24_exit", "integracion_guia_exit", "tutorial24_story_back"] where app.buttons[id].exists {
            app.buttons[id].tap()
            return
        }
        let atras = app.buttons.matching(NSPredicate(format: "label IN %@", ["Atrás", "Salir", "Cerrar"]))
            .allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(atras, "No hay salida del tutorial.")
        atras?.tap()
    }

    // MARK: - YAL-486 · Las hojas

    /// Dónde empieza la hoja, en proporción al alto de la ventana, medido por algo que va en su borde de arriba.
    private func arriba(_ borde: XCUIElement, en app: XCUIApplication) -> CGFloat {
        _ = app.waitForSettledLayout(of: borde)
        return borde.frame.minY / app.windows.firstMatch.frame.height
    }

    /// Grande en la ventana ancha del iPad; en iPhone, a media altura como siempre (o grande, si ya se abría grande).
    private func comprobarHoja(_ borde: XCUIElement, en app: XCUIApplication, nombre: String, grandeEnIPhone: Bool = false,
                               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(borde.waitForExistence(timeout: 10), "No se abrió la hoja «\(nombre)».", file: file, line: line)
        let fraccion = arriba(borde, en: app)
        print("YAL-486 «\(nombre)»: empieza al \(Int(fraccion * 100)) % del alto")
        capturar("486-\(nombre)")
        // Las capturas del «antes» se sacan sobre una app sin el arreglo: ahí la altura no se comprueba.
        guard ProcessInfo.processInfo.environment["CAPTURA_PREFIJO"] != "antes" else { return }
        if esPad || grandeEnIPhone {
            XCTAssertLessThan(fraccion, 0.35, "«\(nombre)» se abre a media altura.", file: file, line: line)
        } else {
            XCTAssertGreaterThan(fraccion, 0.35, "«\(nombre)» cambió de tamaño en iPhone.", file: file, line: line)
        }
    }

    func test_hojas_integraciones_yComoPedir() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-integraciones"])
        XCTAssertTrue(app.waitForUITestReady())
        app.openIntegraciones()
        app.buttons["integraciones_help"].tap()
        let listo = app.buttons["integraciones_help_done"]
        comprobarHoja(listo, en: app, nombre: "ayuda-integraciones", grandeEnIPhone: true)
        listo.tap()
        XCTAssertTrue(listo.waitForNonExistence(timeout: 5))

        bajarHasta(app.buttons["integraciones_row_siri"], en: app).tap()
        bajarHasta(app.buttons["integracion_problems"], en: app).tap()
        comprobarHoja(app.buttons["integracion_problems_close"], en: app, nombre: "problemas-integracion")
    }

    func test_hojas_comoPedir_yProblemasDelTutorial() {
        let app = abrirTutoriales()
        bajarHasta(app.buttons["tutorial24_row_yalaIA"], en: app).tap()
        comprobarHoja(app.buttons["comoPedir24_done"], en: app, nombre: "como-pedir", grandeEnIPhone: true)
        bajarHasta(app.buttons["tutorial24_problems"], en: app).tap()
        comprobarHoja(app.buttons["tutorial24_problems_close"], en: app, nombre: "problemas-tutorial")
    }

    func test_hojas_importar() {
        let app = XCUIApplication()
        app.launchForUITest(seed: nil, aiConsent: true,
                            extraArguments: ["-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-importar24"])
        XCTAssertTrue(app.staticTexts["importar24_root"].waitForExistence(timeout: 20), "Importar no se abrió.")
        app.buttons["importar24_not_at_hand"].tap()
        let titulo = app.staticTexts["importar24_notathand_title"]
        comprobarHoja(titulo, en: app, nombre: "importar-no-lo-tengo")
        titulo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(titulo.waitForNonExistence(timeout: 5), "La hoja no se cerró.")
        let problemas = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "¿Tienes problemas")).firstMatch
        XCTAssertTrue(problemas.waitForExistence(timeout: 5), "Falta «¿Tienes problemas?».")
        problemas.tap()
        comprobarHoja(app.buttons["importar24_problems_close"], en: app, nombre: "importar-problemas")
    }

    func test_hoja_elegirMiembro() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups")
        XCTAssertTrue(app.waitForUITestReady())
        let grupo = app.buttons.matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Viaje a Cusco")).firstMatch
        XCTAssertTrue(grupo.waitForExistence(timeout: 15))
        grupo.tap()
        let saldos = app.buttons["group_detail_tab_balances"]
        XCTAssertTrue(saldos.waitForExistence(timeout: 10))
        saldos.tap()
        bajarHasta(elemento(app, "balances_opening_balance_add"), en: app).tap()
        let debe = app.buttons["opening_balance_debtor"]
        XCTAssertTrue(debe.waitForExistence(timeout: 10))
        debe.tap()
        comprobarHoja(app.navigationBars["Quién debe"], en: app, nombre: "elegir-miembro")
    }

    func test_hoja_fechaDelPrestamo() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, seed: "grupos", deeplink: "groups", extraArguments: ["-uitest-seed-person-loans"])
        XCTAssertTrue(app.waitForUITestReady())
        let personas = app.buttons["compartido_chip_personas"]
        XCTAssertTrue(personas.waitForExistence(timeout: 15))
        personas.tap()
        let diego = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'compartido_person_card' AND label BEGINSWITH 'Diego,'")).firstMatch
        bajarHasta(diego, en: app).tap()
        let lePreste = app.buttons["prestamos_le_preste"]
        XCTAssertTrue(lePreste.waitForExistence(timeout: 15))
        lePreste.tap()
        let monto = app.textFields["prestamo_alta_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10))
        monto.tap()
        monto.typeText("500")
        let guardar = elemento(app, "prestamo_alta_guardar")
        _ = app.waitForSettledLayout(of: guardar)
        guardar.tap()
        XCTAssertTrue(monto.waitForNonExistence(timeout: 10))
        bajarHasta(app.buttons["prestamos_fecha"], en: app).tap()
        comprobarHoja(elemento(app, "prestamo_fecha_guardar"), en: app, nombre: "fecha-del-prestamo")
    }

    func test_hoja_botonMas() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady())
        let mas = app.buttons.matching(identifier: "fab_new_transaction").allElementsBoundByIndex.first { $0.isHittable }
        guard let mas else { return XCTFail("No está el «+» en Registros.") }
        mas.tap()
        // La opción «Manual», primera fila bajo el título de la hoja.
        comprobarHoja(elemento(app, "fab_manual"), en: app, nombre: "boton-mas")
    }

    func test_hoja_limpiezaDePrimerosPasos() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "una-cuenta", extraArguments: [
            "-uitest-fresh-install", "-uitest-show-setup-deck", "-uitest-fake-prices", "eligible"])
        XCTAssertTrue(app.waitForUITestReady())
        tocarQuieto(app, "setup_deck_current")
        tocarQuieto(app, "record_tutorial_start_manual")
        XCTAssertTrue(elemento(app, "coach_mark_progress").waitForExistence(timeout: 10))
        tocarQuieto(app, "new_transaction_amount")
        elemento(app, "new_transaction_amount").typeText("25")
        tocarQuieto(app, "new_transaction_amount_question")
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        tocarQuieto(app, "coach_mark_primary")
        tocarQuieto(app, "coach_mark_primary")
        tocarQuieto(app, "new_transaction_save")
        tocarQuieto(app, "transaction_success_accept")
        XCTAssertTrue(elemento(app, "record_tutorial_headline").waitForExistence(timeout: 10))
        for _ in 0..<3 { tocarQuieto(app, "record_tutorial_skip") }
        tocarQuieto(app, "record_tutorial_finish")
        comprobarHoja(elemento(app, "practice_cleanup_title"), en: app, nombre: "limpieza-primeros-pasos")
    }

    // MARK: - YAL-484 · «Más» con la ventana estrecha

    /// Con cada página abierta al estrechar, la barra de abajo tiene un BOTÓN «Más», y «Buscar» solo si se pinta.
    func test_ventanaEstrecha_elQuintoBotonEsMas() throws {
        guard esPad else { throw XCTSkip("Solo en iPad: en iPhone la ventana no se redimensiona.") }
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        guard app.hasResizableWindow else { throw XCTSkip("El iPad no tiene «Apps en ventanas».") }
        app.maximizeWindow()
        addTeardownBlock {
            guard app.state == .runningForeground else { return }
            app.maximizeWindow()
        }
        // Panel en medio a propósito: con Panel, Buscar ocupa el quinto sitio, y era su botón el que se reciclaba.
        for pagina in [XCUIApplication.RootTab.records, .panel, .reports, .panel, .records] {
            app.selectTab(pagina)
            app.narrowWindow()
            XCTAssertTrue(app.compactTabBar.buttons[pagina.rawValue].waitForExistence(timeout: 10))
            _ = app.compactTabBar.buttons["Más"].waitForExistence(timeout: 5)
            let botones = app.compactTabBar.buttons.allElementsBoundByIndex.map { "\($0.label) [\($0.identifier)]" }
            print("YAL-484 «\(pagina.rawValue)»: \(botones)")
            if pagina == .records { capturar("484-estrecha-registros") }
            XCTAssertTrue(app.compactTabBar.buttons["Más"].waitForExistence(timeout: 5),
                          "Con «\(pagina.rawValue)», ningún botón se llama «Más»: \(botones)")
            // El quinto sitio es de «Más» cuando la página abierta no está en la barra y Buscar se retira.
            if pagina == .panel {
                XCTAssertTrue(app.compactTabBar.buttons["Buscar"].exists, "Con Panel falta «Buscar»: \(botones)")
            } else {
                XCTAssertFalse(app.compactTabBar.buttons["Buscar"].exists,
                               "Con «\(pagina.rawValue)» sigue un botón «Buscar» que no se pinta: \(botones)")
            }
            app.maximizeWindow()
            XCTAssertTrue(app.compactTabBar.waitForNonExistence(timeout: 10))
        }
    }

    // MARK: - Ayudas

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tocarQuieto(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let destino = elemento(app, id)
        XCTAssertTrue(destino.waitForExistence(timeout: 10), "No apareció «\(id)».", file: file, line: line)
        _ = app.waitForSettledLayout(of: destino)
        destino.tap()
    }

    @discardableResult
    private func bajarHasta(_ destino: XCUIElement, en app: XCUIApplication, max: Int = 14,
                            file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        _ = destino.waitForExistence(timeout: 3)
        var n = 0
        while !(destino.exists && destino.isHittable) && n < max {
            app.swipeUp()
            n += 1
        }
        XCTAssertTrue(destino.exists, "No apareció \(destino).", file: file, line: line)
        return destino
    }

    private func capturar(_ nombre: String) {
        let env = ProcessInfo.processInfo.environment
        guard let carpeta = env["CAPTURA_DIR"], !carpeta.isEmpty else { return }
        let prefijo = env["CAPTURA_PREFIJO"] ?? "despues"
        let url = URL(fileURLWithPath: carpeta).appendingPathComponent("\(prefijo)-\(nombre)-\(esPad ? "ipad" : "iphone").png")
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}
