//
//  LimiteAproximadoUITests.swift
//  YalaUITests
//
//  Presupuestos y avisos con IA 2.4, lote 4. Un presupuesto «según lo que ganas» cuyo ingreso del mes llegó en dólares
//  a una tasa aproximada dice «≈» en su límite: en la fila, en la gráfica y en el Panel. Y «Ajustar a S/ X» del aviso
//  abre el editor del presupuesto con el monto ya puesto, sin guardar nada. Siembra `-uitest-limite-aproximado`
//  (`LimiteAproximadoSiembra`, inventada) sobre `minimal`; `-uitest-limite-aviso-ajustar` hace de toque en el botón del
//  aviso (la misma petición que `NotificationService.noteAction`, que fija la prueba unitaria).
//  `YALA_CAPTURES` (vía `TEST_RUNNER_YALA_CAPTURES`) guarda las capturas. Scheme Yala Dev.
//

import XCTest

final class LimiteAproximadoUITests: XCTestCase {
    private let nombre = "PRUEBA Aproximado"
    /// El tema de fábrica es oscuro aunque el aparato esté en claro: «claro» pide el tema Claro (`AppTheme` 1).
    private static let temaClaro = ["-userTheme", "1"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    func test_claro() throws {
        XCUIDevice.shared.appearance = .light
        try recorrido(sufijo: "claro", extra: Self.temaClaro)
    }

    func test_oscuro() throws {
        XCUIDevice.shared.appearance = .dark
        try recorrido(sufijo: "oscuro")
    }

    /// Solo para las capturas a AX5 (`YALA_CAPTURES`): inestable como red, 1 de 3 vueltas cae al buscar la fila o al
    /// volver al Panel con la barra plegada (medido el 2026-12-10). Claro y oscuro son la regresión.
    func test_ax5() throws {
        try XCTSkipIf((ProcessInfo.processInfo.environment["YALA_CAPTURES"] ?? "").isEmpty,
                      "AX5 solo corre para capturas: inestable como regresión (1 de 3 vueltas, 2026-12-10).")
        XCUIDevice.shared.appearance = .light
        try recorrido(sufijo: "ax5", extra: Self.temaClaro + ["-UIPreferredContentSizeCategoryName",
                                                              "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    private func recorrido(sufijo: String, extra: [String] = []) throws {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", deeplink: "budgets",
                            extraArguments: ["-uitest-limite-aproximado", "-uitest-limite-aviso-ajustar"] + extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        // 1 · La fila: el límite sale con «≈». La fila se lee como un solo elemento con su etiqueta de VoiceOver, que ya
        // marcaba el límite desde el lote 2: la línea gris visible («de ≈ S/ Y») la fijan `LimiteDetallesWiringTests` y la
        // captura, no esta comprobación.
        let fila = app.descendants(matching: .any)["budget_row_\(nombre)"]
        // La siembra se engancha a la primera fila de presupuesto que aparece, y el sembrado entra en «Excedidos», por
        // encima de ella: con texto grande hay que bajar hasta una fila y volver a subir hasta la suya.
        let cualquiera = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "budget_row_")).firstMatch
        let alto = app.windows.firstMatch.frame.height
        var vueltas = 0
        while !(fila.waitForExistence(timeout: 1) && fila.isHittable) && vueltas < 16 {
            if fila.exists {
                if fila.frame.minY < alto * 0.3 { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
            } else if cualquiera.exists {
                app.swipeDown(velocity: .slow)
            } else {
                app.swipeUp(velocity: .slow)
            }
            vueltas += 1
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "La siembra no creó el presupuesto.")
        XCTAssertTrue(contieneMarca(fila), "La fila no marca el límite con «≈»: \(fila.label)")
        traerALaVista(fila, en: app)
        _ = app.waitForSettledLayout(of: fila)
        capture(app, "fila-\(sufijo)")

        // 2 · Desde el aviso: el detalle abre el editor con el monto del aviso, sin guardar.
        fila.tap()
        let monto = app.textFields["budget_amount_field"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10), "«Ajustar a…» del aviso no abrió el editor.")
        if monto.exists {
            let valor = (monto.value as? String) ?? ""
            XCTAssertTrue(valor.filter(\.isNumber).hasPrefix("1350"), "El editor no trae el monto del aviso: \(valor)")
            XCTAssertEqual(app.buttons["budget_limit_rule_fixed"].value as? String, "1",
                           "El ajuste del aviso es un monto fijo.")
            capture(app, "editor-desde-aviso-\(sufijo)")
            app.navigationBars.buttons["Cerrar"].firstMatch.tap()
            let descartar = app.buttons["asistente_discard_confirm"].firstMatch
            XCTAssertTrue(descartar.waitForExistence(timeout: 5), "Cerrar con el monto del aviso no pregunta.")
            descartar.tap()
            XCTAssertTrue(monto.waitForNonExistence(timeout: 5), "El editor no se cerró.")
        } else {
            capture(app, "editor-desde-aviso-\(sufijo)")
        }

        // Nada se guardó solo: el detalle sigue con el límite de la regla, con su «≈».
        let gastado = app.staticTexts["budget_detail_spent"]
        XCTAssertTrue(gastado.waitForExistence(timeout: 5))
        XCTAssertFalse(gastado.label.contains("1,350"), "El aviso guardó el límite sin Guardar: \(gastado.label)")

        // 3 · La gráfica: tarjeta y línea del límite con «≈».
        let graficas = app.buttons["budget_detail_charts_button"]
        XCTAssertTrue(graficas.waitForExistence(timeout: 5))
        graficas.tap()
        let charts = app.descendants(matching: .any)["budget_charts"]
        XCTAssertTrue(charts.waitForExistence(timeout: 10), "No se abrió la gráfica.")
        let marca = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "≈")).firstMatch
        XCTAssertTrue(marca.waitForExistence(timeout: 10), "La gráfica no marca el límite con «≈».")
        traerALaVista(marca, en: app)
        capture(app, "grafica-\(sufijo)")

        // 4 · El Panel: el presupuesto favorito dice «≈» en su límite.
        // Con texto grande, desplazar la gráfica pliega la barra de pestañas a la de la pestaña elegida: tocarla la
        // despliega (volver arriba arrastrando no siempre lo hacía: 1 de 2 vueltas a AX5).
        let panelTab = app.tabEntry(.panel)
        if !panelTab.waitForExistence(timeout: 2) {
            app.tabBars.buttons.firstMatch.tap()
        }
        XCTAssertTrue(panelTab.waitForExistence(timeout: 5), "La barra de pestañas no se desplegó.")
        panelTab.tap()
        let tarjeta = app.descendants(matching: .any)["panel_budgets_card"]
        vueltas = 0
        while !(tarjeta.exists && tarjeta.isHittable) && vueltas < 14 {
            app.swipeUp(velocity: .slow)
            vueltas += 1
        }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 10), "Sin la tarjeta de Presupuestos en el Panel.")
        let enPanel = tarjeta.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "≈")).firstMatch
        XCTAssertTrue(enPanel.waitForExistence(timeout: 15) || tarjeta.label.contains("≈"),
                      "El Panel no marca el límite con «≈»: \(tarjeta.label)")
        _ = app.waitForSettledLayout(of: tarjeta)
        capture(app, "panel-\(sufijo)")
    }

    /// Para la captura: con texto grande lo que se mira queda bajo la barra de pestañas. Arrastres cortos hasta dejarlo en
    /// la mitad de arriba de la ventana.
    private func traerALaVista(_ elemento: XCUIElement, en app: XCUIApplication) {
        let alto = app.windows.firstMatch.frame.height
        var vueltas = 0
        while elemento.exists, elemento.frame.minY > alto * 0.55, vueltas < 12 {
            app.swipeUp(velocity: .slow)
            vueltas += 1
        }
    }

    private func contieneMarca(_ elemento: XCUIElement) -> Bool {
        if elemento.label.contains("≈") { return true }
        return elemento.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "≈")).firstMatch.exists
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURES"], !dir.isEmpty else { return }
        let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
        do {
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            #if DEBUG
            print("LimiteAproximadoUITests: Error: \(error)")
            #endif
        }
    }
}
