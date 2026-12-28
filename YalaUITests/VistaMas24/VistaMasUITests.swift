//
//  VistaMasUITests.swift
//  YalaUITests
//
//  Vista Más 2.4 (opción B): dos accesos grandes arriba y cada sección como bloque de filas. Fija que cada fila y cada
//  tarjeta abren su destino, que la última fila queda por encima de la barra de pestañas (se corre en el SE y el 17 Pro),
//  que «Arriba, en grande» sobrevive a relanzar, y una pasada en claro, en oscuro y con AX5.
//
//  Capturas (opcional, a mano): con `TEST_RUNNER_CAPTURA_DIR=<carpeta>` las pasadas de apariencia guardan sus PNG ahí.
//

import XCTest

final class VistaMasUITests: XCTestCase {

    private static let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    /// `-uitest-reset` borra «Arriba, en grande» después de que la app la leyó: cada caso arranca con Panel y Registros
    /// arriba. Solo sirve para casos que no la cambian (con el argumento puesto, la preferencia se relee y pisa lo elegido).
    private static let arribaDeFabrica = ["-moreTopAccesses", "panel,records"]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    // MARK: - Destinos

    /// Cada acceso, con el identificador (o su prefijo) que demuestra que llegó a su pantalla. Cuotas y Metas van por
    /// prefijo: su botón de añadir cambia de identificador con la lista vacía.
    private let destinos: [(id: String, destino: String)] = [
        ("panel", "panel_inbox_button"),
        ("records", "records_summary_balance"),
        ("insights", "detail_chip_insights"),
        ("trends", "detail_chip_tendencias"),
        ("categories", "detail_chip_categorías"),
        ("budgets", "budgets_create_button"),
        ("scheduledPayments", "scheduled_payments_create_button"),
        ("installments", "cuotas_"),
        ("goals", "metas_"),
        ("comparativa", "report_chip_comparativa"),
        ("flujoDeCaja", "report_chip_flujoDeCaja"),
        ("groups", "groups_global_settings_button"),
        ("profile", "profile_accounts"),
    ]

    func test_cadaFilaYCadaTarjetaAbreSuDestino() throws {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: Self.arribaDeFabrica)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("Las tarjetas de Más")

        for (id, destino) in destinos {
            app.selectTabExpandingCompactBar(.more)
            let acceso = app.buttons["more_card_\(id)"].firstMatch
            XCTAssertTrue(acceso.waitForExistence(timeout: 10), "Más no trae «\(id)».")
            bringIntoView(acceso, in: app)
            acceso.tap()
            XCTAssertTrue(
                app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", destino))
                    .firstMatch.waitForExistence(timeout: 10),
                "«\(id)» no abrió su pantalla (falta \(destino)).")
            if id == "profile" {
                app.swipeDown(velocity: .fast)  // Ajustes es una hoja: se baja para volver a la barra.
                XCTAssertTrue(app.buttons["profile_accounts"].waitForNonExistence(timeout: 5), "Ajustes no se cerró.")
            }
        }
    }

    // MARK: - El final no queda bajo la barra

    func test_ultimaFilaQuedaEnteraSobreLaBarra() throws {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: Self.arribaDeFabrica)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("El final de Más")
        app.selectTabExpandingCompactBar(.more)

        // Con el orden por defecto, la última fila es Ajustes, en «Más herramientas».
        let ultima = app.buttons["more_card_profile"].firstMatch
        XCTAssertTrue(ultima.waitForExistence(timeout: 10), "Más no trae la última fila.")
        for _ in 0..<4 { app.swipeUp() }
        _ = app.waitForSettledLayout(of: ultima)

        let barra = app.compactTabBar
        XCTAssertTrue(barra.waitForExistence(timeout: 5), "No hay barra de pestañas.")
        let fila = ultima.frame
        XCTAssertGreaterThan(fila.height, 0)
        XCTAssertLessThanOrEqual(
            fila.maxY, barra.frame.minY + 0.5,
            "La última fila (maxY \(fila.maxY)) queda bajo la barra (minY \(barra.frame.minY)).")
    }

    // MARK: - «Arriba, en grande»

    func test_elegirOtrosDosArriba_seVenArribaTrasRelanzar() throws {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("Personalizar Más")
        app.selectTabExpandingCompactBar(.more)

        let editor = app.buttons["more_editor_button"]
        XCTAssertTrue(editor.waitForExistence(timeout: 10), "No está el botón de Personalizar.")
        editor.tap()
        // Sin argumento de lanzamiento (con él, la preferencia se relee y pisa lo elegido): primero Panel y Registros,
        // que deja la elección de fábrica sea cual sea la de antes, y luego los dos nuevos.
        for id in ["panel", "records", "budgets", "insights"] {
            let opcion = app.buttons["more_editor_top_\(id)"].firstMatch
            XCTAssertTrue(opcion.waitForExistence(timeout: 5), "Personalizar no ofrece «\(id)» para arriba.")
            opcion.tap()
        }
        XCTAssertTrue(app.buttons["more_editor_top_budgets"].isSelected, "Presupuestos no quedó elegido.")
        XCTAssertTrue(app.buttons["more_editor_top_insights"].isSelected, "Insights no quedó elegido.")
        XCTAssertFalse(app.buttons["more_editor_top_panel"].isSelected, "Panel sigue elegido: debían quedar dos.")
        let cerrar = app.buttons["toolbar_save_button"]
        XCTAssertTrue(cerrar.waitForExistence(timeout: 5))
        cerrar.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))

        assertArriba(app, ["budgets", "insights"], debajo: "panel")

        app.terminate()
        app.launchForUITest(reset: false, seed: nil)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente tras relanzar.")
        app.selectTabExpandingCompactBar(.more)
        assertArriba(app, ["budgets", "insights"], debajo: "panel")

        // Deja Panel y Registros arriba otra vez: la elección sobrevive a `-uitest-reset` y la verían otras pruebas.
        editor.tap()
        for id in ["panel", "records"] {
            let opcion = app.buttons["more_editor_top_\(id)"].firstMatch
            XCTAssertTrue(opcion.waitForExistence(timeout: 5))
            opcion.tap()
        }
        XCTAssertTrue(app.buttons["more_editor_top_panel"].isSelected)
        XCTAssertTrue(app.buttons["more_editor_top_records"].isSelected)
        cerrar.tap()
    }

    /// Cuotas y Metas elegidas arriba: van en grande, con su frase, y abren su pestaña de Planificación.
    func test_cuotasYMetasArriba_abrenSuPestana() throws {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-moreTopAccesses", "installments,goals"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("Las tarjetas de Más")
        app.selectTabExpandingCompactBar(.more)
        assertArriba(app, ["installments", "goals"], debajo: "budgets")
        shot(app, "despues-cuotas-y-metas-arriba")
        for (id, prefijo) in [("installments", "cuotas_"), ("goals", "metas_")] {
            app.selectTabExpandingCompactBar(.more)
            app.buttons["more_card_\(id)"].firstMatch.tap()
            XCTAssertTrue(
                app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefijo))
                    .firstMatch.waitForExistence(timeout: 10),
                "«\(id)» no abrió su pestaña.")
        }
    }

    // MARK: - Claro, oscuro y AX5

    func test_pasadaClaro() throws { try pasada(oscuro: false, ax5: false, nombre: "despues-claro") }
    func test_pasadaOscuro() throws { try pasada(oscuro: true, ax5: false, nombre: "despues-oscuro") }
    func test_pasadaAX5() throws { try pasada(oscuro: false, ax5: true, nombre: "despues-ax5") }

    private func pasada(oscuro: Bool, ax5: Bool, nombre: String) throws {
        XCUIDevice.shared.appearance = oscuro ? .dark : .light
        // `-userTheme 1` es el tema Claro de Yala, que no sigue al sistema: en oscuro se deja el de fábrica.
        var extra: [String] = Self.arribaDeFabrica + (oscuro ? [] : ["-userTheme", "1"])
        if ax5 { extra += Self.ax5 }
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("La vista Más")
        app.selectTabExpandingCompactBar(.more)

        let panel = app.buttons["more_card_panel"].firstMatch
        let registros = app.buttons["more_card_records"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 10))
        XCTAssertTrue(registros.waitForExistence(timeout: 5))
        _ = app.waitForSettledLayout(of: registros)
        if ax5 {
            XCTAssertLessThanOrEqual(panel.frame.maxY, registros.frame.minY + 0.5, "Con AX5 las tarjetas van una por fila.")
        } else {
            XCTAssertEqual(panel.frame.minY, registros.frame.minY, accuracy: 1, "Las dos tarjetas van lado a lado.")
            XCTAssertEqual(panel.frame.height, registros.frame.height, accuracy: 1, "Las dos tarjetas miden lo mismo.")
        }
        shot(app, "\(nombre)-arriba")
        let ultima = app.buttons["more_card_profile"].firstMatch
        for _ in 0..<(ax5 ? 10 : 4) { app.swipeUp() }
        _ = app.waitForSettledLayout(of: ultima)
        XCTAssertTrue(ultima.exists)
        XCTAssertLessThanOrEqual(ultima.frame.maxY, app.compactTabBar.frame.minY + 0.5, "La última fila queda bajo la barra.")
        shot(app, "\(nombre)-final")
    }

    // MARK: - Ayudas

    private func assertArriba(_ app: XCUIApplication, _ ids: [String], debajo fila: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        let primera = app.buttons["more_card_\(ids[0])"].firstMatch
        let segunda = app.buttons["more_card_\(ids[1])"].firstMatch
        XCTAssertTrue(primera.waitForExistence(timeout: 10), file: file, line: line)
        XCTAssertTrue(segunda.waitForExistence(timeout: 5), file: file, line: line)
        _ = app.waitForSettledLayout(of: primera)
        XCTAssertEqual(primera.frame.minY, segunda.frame.minY, accuracy: 1, "No van lado a lado arriba.", file: file, line: line)
        XCTAssertLessThan(primera.frame.minX, segunda.frame.minX, "No van en el orden elegido.", file: file, line: line)
        let abajo = app.buttons["more_card_\(fila)"].firstMatch
        XCTAssertTrue(abajo.waitForExistence(timeout: 5), "«\(fila)» desapareció de Más.", file: file, line: line)
        XCTAssertGreaterThan(abajo.frame.minY, primera.frame.maxY, "«\(fila)» no bajó a las filas.", file: file, line: line)
        XCTAssertEqual(app.buttons.matching(identifier: "more_card_\(ids[0])").count, 1, "Sale dos veces.", file: file, line: line)
    }

    /// Desplaza hasta dejar el acceso entero entre la barra de arriba y la de pestañas.
    private func bringIntoView(_ element: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        let limite = app.compactTabBar.exists ? app.compactTabBar.frame.minY : window.maxY
        var tries = 0
        while element.frame.maxY > limite - 8, tries < 8 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        tries = 0
        while element.frame.minY < window.minY + 120, tries < 8 {
            app.swipeDown(velocity: .slow)
            tries += 1
        }
        _ = app.waitForSettledLayout(of: element)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir = ProcessInfo.processInfo.environment["CAPTURA_DIR"] else { return }
        let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"].map { "-" + $0.replacingOccurrences(of: " ", with: "") } ?? ""
        do {
            try screenshot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name)\(device).png"))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }
}
