//
//  ArreglosChicosAppUITests.swift
//  YalaUITests
//
//  Arreglos chicos del 22-dic-2026 (YAL-698): Compartido respeta el ojo de «ocultar montos» del Panel y, en la hoja de la
//  línea de «Dividir una boleta», el nombre se lee con texto muy grande. Con `TEST_RUNNER_CAPTURA_DIR` y
//  `TEST_RUNNER_CAPTURA_PREFIJO=antes|despues` deja además las capturas.
//

import XCTest

final class ArreglosChicosAppUITests: XCTestCase {

    private var carpeta: String? { ProcessInfo.processInfo.environment["CAPTURA_DIR"] }
    private var prefijo: String { ProcessInfo.processInfo.environment["CAPTURA_PREFIJO"] ?? "despues" }
    /// En el «antes» solo interesan las fotos: las comprobaciones caerían todas.
    private var soloFotos: Bool { carpeta != nil && prefijo == "antes" }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func foto(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta else { return }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: 0.8)
        do {
            try FileManager.default.createDirectory(atPath: carpeta, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: carpeta).appendingPathComponent("\(prefijo)-\(nombre).png"))
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func bajarHasta(_ app: XCUIApplication, _ el: XCUIElement) -> Bool {
        for _ in 0..<8 {
            if el.exists && el.isHittable { return true }
            app.swipeUp()
        }
        return el.exists && el.isHittable
    }

    // MARK: - Compartido con el ojo cerrado

    /// Ningún importe («190.00») en lo que se ve ni en lo que lee VoiceOver, y sí «Monto oculto».
    private func compruebaOculto(_ el: XCUIElement, _ que: String) {
        guard !soloFotos else { return }
        XCTAssertTrue(el.waitForExistence(timeout: 10), "Falta \(que).")
        XCTAssertNil(el.label.range(of: #"\d[.,]\d{2}\b"#, options: .regularExpression),
                     "\(que) enseña un monto: \(el.label)")
        XCTAssertTrue(el.label.contains("Monto oculto"), "\(que) no dice que el monto está oculto: \(el.label)")
    }

    func test_compartido_conMontosOcultos_noEnseñaCifras() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups",
                            extraArguments: ["-uitest-seed-group-cross-debts", "-panelAmountsHidden", "YES",
                                             "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady())
        let tarjeta = any(app, "group_card")
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 15))
        foto(app, "compartido-1-grupos")
        compruebaOculto(any(app, "groups_hero_net"), "La cifra grande")
        compruebaOculto(any(app, "groups_hero_iowe"), "«Debes»")
        compruebaOculto(any(app, "groups_hero_owed"), "«Te deben»")
        // La primera tarjeta es la de un grupo sin gastos: la que enseña quién debe es la del viaje.
        let viaje = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'group_card' AND label BEGINSWITH 'Viaje a Cusco'")).firstMatch
        var pasos = 0
        while !(viaje.exists && viaje.frame.maxY < app.frame.maxY - 100) && pasos < 6 {
            app.swipeUp(velocity: .slow)
            pasos += 1
        }
        foto(app, "compartido-2-tarjetas-de-grupo")
        compruebaOculto(viaje, "La tarjeta de grupo")

        app.swipeDown(velocity: .fast)
        let chipPersonas = app.buttons["compartido_chip_personas"]
        XCTAssertTrue(chipPersonas.waitForHittable(timeout: 5))
        chipPersonas.tap()
        let persona = any(app, "compartido_person_card")
        XCTAssertTrue(persona.waitForExistence(timeout: 10))
        compruebaOculto(persona, "La tarjeta de persona")
        app.swipeUp(velocity: .slow)
        foto(app, "compartido-3-personas")
    }

    // MARK: - La línea de la boleta con texto muy grande

    /// AX3: en Porciones, % y Monto el nombre y el importe ocupan la fila, y el control va debajo.
    func test_boleta_conTextoMuyGrande_elNombreSeLee() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, deeplink: "records", aiConsent: true,
                            appleLanguages: "(es)", appleLocale: "es_PE",
                            extraArguments: ["-uitest-receipt-split", "boleta", "-userTheme", "1",
                                             "-UIPreferredContentSizeCategoryName",
                                             "UICTContentSizeCategoryAccessibilityXL"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 15), "Falta el + de Registros.")
        app.openImageEntryFromFAB()
        let entrada = app.buttons["image_dividir_boleta"]
        XCTAssertTrue(bajarHasta(app, entrada), "Falta «Dividir una boleta».")
        entrada.tap()
        let fotos = app.buttons["dividir_boleta_source_photos"]
        XCTAssertTrue(bajarHasta(app, fotos))
        fotos.tap()
        let campo = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(bajarHasta(app, campo), "Falta el campo del nombre.")
        campo.tap()
        for persona in ["Carla", "Rocío"] { campo.typeText(persona + "\n") }
        let repartir = app.buttons["dividir_boleta_split"]
        XCTAssertTrue(repartir.waitForHittable(timeout: 10))
        repartir.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForExistence(timeout: 20), "No llegó la revisión.")
        let chip = app.buttons["dividir_boleta_people_Chicha morada 1 L"]
        XCTAssertTrue(bajarHasta(app, chip), "Falta la cápsula de la chicha.")
        chip.tap()
        XCTAssertTrue(any(app, "dividir_boleta_linea_sheet").waitForExistence(timeout: 10))
        let todos = app.buttons["dividir_boleta_linea_todos"]
        XCTAssertTrue(todos.waitForHittable(timeout: 5), "Falta «Todos».")
        todos.tap()

        let modo = app.segmentedControls["dividir_boleta_linea_modo"]
        for (indice, control, nombre) in [(2, "dividir_boleta_linea_pct_Carla", "porcentaje"),
                                          (3, "dividir_boleta_linea_monto_Carla", "monto"),
                                          (1, "dividir_boleta_linea_mas_Carla", "porciones")] {
            XCTAssertTrue(modo.waitForHittable(timeout: 5), "El selector de modo quedó fuera de la pantalla.")
            modo.buttons.element(boundBy: indice).tap()
            let abajo = any(app, control)
            var pasos = 0
            while !(abajo.exists && abajo.frame.maxY < app.frame.maxY - 60) && pasos < 6 {
                app.swipeUp(velocity: .slow)
                pasos += 1
            }
            XCTAssertTrue(abajo.exists, "Falta el control de Carla en \(nombre).")
            foto(app, "boleta-\(nombre)")
            if !soloFotos {
                let fila = app.buttons["dividir_boleta_linea_persona_Carla"]
                XCTAssertGreaterThan(fila.frame.width, app.frame.width * 0.7,
                                     "En \(nombre), el nombre no tiene el ancho de la fila.")
                XCTAssertGreaterThanOrEqual(abajo.frame.minY, fila.frame.maxY - 1,
                                            "En \(nombre), el control sigue al lado del nombre.")
            }
            pasos = 0
            while !(modo.exists && modo.isHittable) && pasos < 6 {
                app.swipeDown(velocity: .slow)
                pasos += 1
            }
        }
    }

    // MARK: - El aviso de presupuesto (solo a mano)

    /// Bandeja › Avisos con el aviso de un presupuesto cuyo límite sale de una tasa aproximada.
    func test_captura_avisoDePresupuestoAproximado() throws {
        try XCTSkipIf(carpeta == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR: el texto lo fija AvisoPresupuestoAproximadoTests.")
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", deeplink: "budgets",
                            extraArguments: ["-uitest-limite-aproximado", "-uitest-limite-aproximado-avisar",
                                             "-budgetAlertsEnabled", "YES", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let cualquiera = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "budget_row_")).firstMatch
        var pasos = 0
        while !cualquiera.waitForExistence(timeout: 1) && pasos < 8 { app.swipeUp(velocity: .slow); pasos += 1 }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "el aviso sale solo")], timeout: 3)
        app.tabBars.buttons.element(boundBy: 0).tap()
        let bandeja = any(app, "panel_inbox_button")
        XCTAssertTrue(bandeja.waitForExistence(timeout: 10))
        bandeja.tap()
        let chip = app.buttons["inbox_filter_avisos"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        let aviso = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'avisos24_fila_' AND label CONTAINS 'PRUEBA Aproximado'"))
            .firstMatch
        XCTAssertTrue(aviso.waitForExistence(timeout: 10), "No llegó el aviso.")
        foto(app, "aviso-presupuesto")
        if !soloFotos { XCTAssertTrue(aviso.label.contains("≈"), aviso.label) }
    }
}
