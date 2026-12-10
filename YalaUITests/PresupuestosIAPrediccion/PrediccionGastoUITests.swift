//
//  PrediccionGastoUITests.swift
//  YalaUITests
//
//  Lote 1 de «Presupuestos y avisos con IA» 2.4: la predicción del cierre del mes en la fila y la hoja de una línea del
//  Flujo de caja y en el detalle de un presupuesto. Scheme Yala Dev. La semilla `-uitest-prediccion <escenario>`
//  (`PrediccionGastoSiembra`) la siembra la fila de un presupuesto al aparecer (Planificación, sobre `minimal`): el plan,
//  la línea y el presupuesto «Comida fuera» de S/ 900 y su historia (0, 1 o 3 meses, con un aislado en la de 3). La cifra la
//  fijan los tests de `YalaTests/PresupuestosIAPrediccion/`; aquí, que cada pieza se monta y dice lo que toca.
//
//  Se corren a mano para las capturas con `TEST_RUNNER_CAPTURA_DIR=<carpeta>` (y `TEST_RUNNER_CAPTURA_TEXTO`,
//  `TEST_RUNNER_CAPTURA_OSCURO=1`, `TEST_RUNNER_CAPTURA_TEMA=1` para el tema claro): sin la carpeta, no guardan nada.
//

import XCTest

final class PrediccionGastoUITests: XCTestCase {

    private var carpeta: String?

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        carpeta = ProcessInfo.processInfo.environment["CAPTURA_DIR"]
    }

    // MARK: - Flujo de caja

    /// 3 meses de historia con un aislado: la fila dice cómo cierra, sin «poca certeza»; la hoja trae la tarjeta y ya no
    /// la frase del ritmo.
    func test_flujo_tresMeses_laFilaYLaHojaDicenComoCierra() {
        let app = lanzar("tres")
        let fila = abrirFlujoYBuscarLaLinea(app)
        XCTAssertTrue(fila.label.contains("Cierras en"), "La fila no dice cómo cierra: \(fila.label)")
        XCTAssertFalse(fila.label.contains("Poca certeza"), "Con 3 meses no es poca certeza: \(fila.label)")
        captura(app, "flujo-tres")

        fila.tap()
        let tarjeta = app.descendants(matching: .any)["prediccion_tarjeta"]
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 8), "La hoja no trae la predicción.")
        XCTAssertTrue(tarjeta.label.contains("De dónde sale"), "La tarjeta no explica de dónde sale: \(tarjeta.label)")
        XCTAssertFalse(app.descendants(matching: .any)["cashflow_detail_pace"].exists, "Sigue la frase del ritmo.")
        captura(app, "hoja-tres")
    }

    /// Con un solo mes de historia: el rango y «poca certeza».
    func test_flujo_unMes_diceElRango_yPocaCerteza() {
        let app = lanzar("uno")
        let fila = abrirFlujoYBuscarLaLinea(app)
        XCTAssertTrue(fila.label.contains("Cierras entre"), "La fila no da el rango: \(fila.label)")
        XCTAssertTrue(fila.label.contains("Poca certeza"), "La fila no dice «poca certeza»: \(fila.label)")
        captura(app, "flujo-uno")
    }

    /// Sin un mes completo de historia: ninguna predicción y el aviso «Desde el 1 de…».
    func test_flujo_sinHistoria_avisaDesdeCuando() throws {
        try XCTSkipIf(Calendar.current.component(.day, from: .now) <= 7,
                      "La semilla `minimal` cubre 7 días: hoy cae en el mes pasado y ya hay un mes de historia.")
        let app = lanzar("cero")
        let fila = abrirFlujoYBuscarLaLinea(app)
        XCTAssertFalse(fila.label.contains("Cierras"), "Sin historia no se predice: \(fila.label)")
        let aviso = app.descendants(matching: .any)["prediccion_sin_historia"]
        XCTAssertTrue(aviso.waitForExistence(timeout: 5), "No sale el aviso «Desde el 1 de…».")
        XCTAssertTrue(aviso.label.contains("Desde el 1"), "El aviso no dice desde cuándo: \(aviso.label)")
        captura(app, "flujo-cero")
    }

    // MARK: - Presupuestos

    /// El presupuesto pasado: la predicción, en ámbar, y «Para llegar, unos S/ X por día de aquí al…».
    func test_presupuesto_pasado_diceComoCierra_yCuantoPorDia() throws {
        try XCTSkipIf(Calendar.current.component(.day, from: .now) < 6,
                      "Antes del día 6 no hay cena de S/ 186.00 y el escenario puede cerrar por debajo.")
        let app = lanzar("tres")
        abrirElPresupuesto(app)
        let frase = app.descendants(matching: .any)["prediccion_frase"]
        XCTAssertTrue(frase.waitForExistence(timeout: 8), "El detalle no trae la predicción.")
        XCTAssertTrue(frase.label.contains("sobre lo planeado"), "No dice que se pasa: \(frase.label)")
        XCTAssertTrue(app.descendants(matching: .any)["prediccion_para_llegar"].exists, "Falta «Para llegar…».")
        captura(app, "presupuesto-pasado")
    }

    /// El presupuesto que no se pasa: la predicción, en verde, y sin «Para llegar…».
    func test_presupuesto_noPasado_diceComoCierra_sinCuantoPorDia() throws {
        // El día 1 (y a veces el 2) casi todo el mes está por delante y la historia sola ya ronda los S/ 900.
        try XCTSkipIf(Calendar.current.component(.day, from: .now) < 3,
                      "Los primeros días del mes el escenario «bajo» puede cerrar justo sobre lo planeado.")
        let app = lanzar("bajo")
        abrirElPresupuesto(app)
        let frase = app.descendants(matching: .any)["prediccion_frase"]
        XCTAssertTrue(frase.waitForExistence(timeout: 8), "El detalle no trae la predicción.")
        XCTAssertTrue(frase.label.contains("por debajo"), "No dice que queda por debajo: \(frase.label)")
        XCTAssertFalse(app.descendants(matching: .any)["prediccion_para_llegar"].exists, "Sobra «Para llegar…».")
        captura(app, "presupuesto-no-pasado")
    }

    // MARK: - Pasos

    private func lanzar(_ escenario: String) -> XCUIApplication {
        let env = ProcessInfo.processInfo.environment
        var extra = ["-uitest-prediccion", escenario,
                     "-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"reports\",\"planning\"]}""#]
        if let size = env["CAPTURA_TEXTO"] { extra += ["-UIPreferredContentSizeCategoryName", size] }
        XCUIDevice.shared.appearance = env["CAPTURA_OSCURO"] == "1" ? .dark : .light
        if let tema = env["CAPTURA_TEMA"] { extra += ["-userTheme", tema] }
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", deeplink: "budgets", extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
        // La primera fila de presupuesto que aparece siembra el escenario; el presupuesto sembrado sale después.
        XCTAssertTrue(app.buttons["budget_row_Comida fuera"].waitForExistence(timeout: 20),
                      "No apareció el presupuesto sembrado «Comida fuera».")
        return app
    }

    /// Abre el Flujo de caja (el plan lo creó la semilla) y devuelve la fila de «Comida fuera» en la franja central.
    private func abrirFlujoYBuscarLaLinea(_ app: XCUIApplication) -> XCUIElement {
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip de Flujo de caja.")
        chip.tap()
        saltarGuia(app)
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 15),
                      "El Flujo de caja no abrió el mes con el plan sembrado.")
        saltarGuia(app)

        let fila = app.buttons.matching(identifier: "cashflow_detail_line")
            .matching(NSPredicate(format: "label CONTAINS[c] 'Comida fuera'")).firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No aparece la línea sembrada «Comida fuera».")
        let ventana = app.windows.firstMatch.frame
        for _ in 0..<12 where !(fila.frame.minY > ventana.minY + 140 && fila.frame.maxY < ventana.maxY - 140) {
            if fila.frame.midY > ventana.midY { app.swipeUp(velocity: .slow) } else { app.swipeDown(velocity: .slow) }
        }
        // La predicción se calcula una vuelta después de sembrar: se espera a que la fila cambie.
        let conPrediccion = NSPredicate(format: "label CONTAINS[c] 'Cierra' OR label CONTAINS[c] 'Desde'")
        _ = XCTWaiter.wait(for: [expectation(for: conPrediccion, evaluatedWith: fila)], timeout: 6)
        return fila
    }

    /// La app ya abre en Presupuestos (deeplink `budgets`), donde se sembró el escenario.
    private func abrirElPresupuesto(_ app: XCUIApplication) {
        let fila = app.buttons["budget_row_Comida fuera"]
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No está la fila de «Comida fuera».")
        let ventana = app.windows.firstMatch.frame
        for _ in 0..<12 where !(fila.frame.minY > ventana.minY + 160 && fila.frame.maxY < ventana.maxY - 160) {
            if fila.frame.midY > ventana.midY { app.swipeUp(velocity: .slow) } else { app.swipeDown(velocity: .slow) }
        }
        captura(app, "presupuestos-lista")
        fila.tap()
        XCTAssertTrue(app.descendants(matching: .any)["budget_detail"].waitForExistence(timeout: 10),
                      "No se abrió el detalle del presupuesto.")
    }

    private func saltarGuia(_ app: XCUIApplication) {
        let saltar = app.buttons["coach_mark_skip"]
        if saltar.waitForExistence(timeout: 3) { saltar.tap() }
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta else { return }
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        let prefijo = ProcessInfo.processInfo.environment["CAPTURA_PREFIJO"] ?? "despues"
        let url = URL(fileURLWithPath: carpeta).appendingPathComponent("\(prefijo)-\(nombre).png")
        do {
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(nombre): \(error)")
        }
    }
}
