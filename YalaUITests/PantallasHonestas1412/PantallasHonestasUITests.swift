//
//  PantallasHonestasUITests.swift
//  YalaUITests
//
//  Lote del 14-dic-2026, la parte que se ve:
//  - YAL-440: con la lectura de los movimientos fallida (`-uitest-records-load-fails`, datos sembrados), Resumen,
//    Tendencias y Distribución enseñan el error con «Reintentar» de Registros, no S/ 0.00 ni «Sin datos aún».
//  - YAL-130: con la lectura de las metas fallida (`-uitest-metas-load-fails`), Metas enseña el error con «Reintentar»,
//    no «Sin metas».
//  - YAL-444: en Flujo de caja › «Gastos no considerados», tocar una fila abre sus registros del mes con el mismo total;
//    el + sigue agregándola al plan.
//  Las capturas se adjuntan al `.xcresult` (evidencia del PR).
//

import XCTest

final class PantallasHonestasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func adjuntar(_ nombre: String) {
        let foto = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func pausa(_ segundos: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(segundos))
    }

    // MARK: - YAL-440 · Estadísticas

    func test_estadisticas_conLaLecturaFallida_ensenanElErrorEnTodasLasPaginas() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "statistics", extraArguments: ["-uitest-records-load-fails"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let retry = app.buttons["records_load_error_retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 15), "Resumen no enseña el error con «Reintentar».")
        adjuntar("despues-1-resumen")

        for (chip, nombre) in [("detail_chip_tendencias", "tendencias"), ("detail_chip_categorías", "distribucion")] {
            let boton = app.buttons[chip]
            XCTAssertTrue(boton.waitForExistence(timeout: 10), "No está el chip \(chip).")
            boton.tap()
            XCTAssertTrue(app.buttons["records_load_error_retry"].waitForExistence(timeout: 10),
                          "\(nombre) no enseña el error con «Reintentar».")
            pausa(0.8)
            adjuntar("despues-\(nombre)")
        }

        // Reintentar vuelve a leer; con la lectura aún fallando, el error se queda (no pasa a «Sin datos aún»).
        app.buttons["records_load_error_retry"].tap()
        XCTAssertTrue(app.buttons["records_load_error_retry"].waitForExistence(timeout: 5))
    }

    /// Control: sin el fallo fingido, Resumen no enseña el error.
    func test_estadisticas_sinFallo_noEnsenaElError() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", deeplink: "statistics")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["detail_chip_tendencias"].waitForExistence(timeout: 10))
        pausa(2)
        XCTAssertFalse(app.buttons["records_load_error_retry"].exists, "Sin fallo sale el error.")
    }

    // MARK: - YAL-130 · Metas

    func test_metas_conLaLecturaFallida_ensenaElError() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", deeplink: "scheduledPayments",
                            extraArguments: ["-uitest-metas-load-fails"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        abrirMetas(app)
        XCTAssertTrue(app.buttons["metas_load_error_retry"].waitForExistence(timeout: 10),
                      "Metas no enseña el error con «Reintentar».")
        XCTAssertFalse(app.buttons["metas_empty_add_button"].exists, "Con la lectura fallida sale «Sin metas».")
        adjuntar("despues-metas")
        app.buttons["metas_load_error_retry"].tap()
        XCTAssertTrue(app.buttons["metas_load_error_retry"].waitForExistence(timeout: 5))
    }

    private func abrirMetas(_ app: XCUIApplication) {
        let chip = app.buttons["planning_chip_goals"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip «Metas» de Planificación.")
        var intentos = 0
        while chip.frame.maxX > app.frame.maxX, intentos < 4 {
            let fila = chip.frame.midY
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * 0.8, dy: fila))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: app.frame.width * 0.2, dy: fila)))
            intentos += 1
        }
        XCTAssertTrue(app.waitForSettledLayout(of: chip), "El chip «Metas» no dejó de moverse.")
        chip.tap()
    }

    // MARK: - YAL-444 · Gastos no considerados

    func test_flujo_tocarUnaFilaDeNoConsiderados_abreSusRegistrosConElMismoTotal() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: [
            "-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#,
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 120), "uitest_ready ausente.")
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No está el chip de Flujo de caja.")
        chip.tap()
        saltarGuia(app)
        let crear = app.buttons["primary_button"]
        if crear.waitForExistence(timeout: 10) { crear.tap() }
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 20), "El plan no se creó.")
        saltarGuia(app)

        let otros = app.buttons["cashflow_others_expense_row"].firstMatch
        var desliza = 0
        while !(otros.exists && otros.isHittable) && desliza < 16 {
            app.swipeUp(velocity: .slow)
            desliza += 1
        }
        XCTAssertTrue(otros.exists, "No está la fila de gastos no considerados.")
        otros.tap()

        let fila = app.buttons.matching(identifier: "cashflow_others_item").firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "La hoja no tiene filas que tocar.")
        let monto = fila.descendants(matching: .any)["cashflow_others_item_amount"].firstMatch
        let montoFila = Self.digitos(monto.exists ? monto.label : fila.label)
        adjuntar("despues-flujo-1-hoja")
        fila.tap()

        let titulo = app.staticTexts["cashflow_line_records_title"]
        XCTAssertTrue(titulo.waitForExistence(timeout: 10), "Tocar la fila no abrió sus registros.")
        let total = app.staticTexts["cashflow_line_records_total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5), "La lista no dice su total.")
        XCTAssertFalse(montoFila.isEmpty)
        XCTAssertTrue(Self.digitos(total.label).hasSuffix(montoFila) || montoFila.hasSuffix(Self.digitos(total.label)),
                      "El total de la lista (\(total.label)) no es el de la fila.")
        XCTAssertTrue(app.buttons.matching(identifier: "record_row").firstMatch.exists
                      || app.descendants(matching: .any)["cashflow_line_records_day"].firstMatch.exists,
                      "La lista no enseña registros.")
        pausa(0.8)
        adjuntar("despues-flujo-2-registros")

        // Volver y tocar el +: la fila entra al plan y la hoja se cierra, como antes.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let mas = app.buttons.matching(identifier: "cashflow_others_add").firstMatch
        XCTAssertTrue(mas.waitForExistence(timeout: 10), "No está el + de la fila.")
        mas.tap()
        XCTAssertTrue(fila.waitForNonExistence(timeout: 10), "El + no agregó la fila ni cerró la hoja.")
        adjuntar("despues-flujo-3-agregada")
    }

    private func saltarGuia(_ app: XCUIApplication) {
        let saltar = app.buttons["coach_mark_skip"]
        if saltar.waitForExistence(timeout: 4) {
            saltar.tap()
            pausa(0.5)
        }
    }

    private static func digitos(_ texto: String) -> String {
        texto.filter(\.isNumber)
    }
}
