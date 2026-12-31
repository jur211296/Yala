//
//  PanelYReportesParidad4UITests.swift
//  YalaUITests
//
//  YAL-891, lo que Yala web tenía y el iPhone no:
//  - PANEL-45: las flechas a los lados del período del Panel; dos toques desde «Este mes» llevan dos meses atrás.
//  - PANEL-33: la hoja del «?» dice cuánto pone cada cuenta en «Tu saldo hoy» y cuáles no cuentan como dinero.
//  - EST-58: la Comparativa se comparte en CSV.
//

import XCTest

final class PanelYReportesParidad4UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    func test_panel_flechasDelPeriodo_yCuentasQueSuman() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-dos-lineas", extraArguments: ["-defaultPeriod", "thisMonth"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        let anterior = app.buttons["panel_period_previous"].firstMatch
        let siguiente = app.buttons["panel_period_next"].firstMatch
        let menu = app.buttons["period_menu"].firstMatch
        XCTAssertTrue(anterior.waitForHittable(timeout: 10), "El Panel no tiene la flecha al período anterior.")
        XCTAssertFalse(siguiente.isEnabled, "Con «Este mes» no hay siguiente.")
        captura(app, "despues-panel")
        // El hero entero abre Estadísticas: un toque en la flecha apagada no puede colarse hasta él.
        siguiente.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(anterior.waitForHittable(timeout: 3), "La flecha apagada abrió otra pantalla.")
        XCTAssertFalse(app.buttons["detail_chip_insights"].firstMatch.waitForHittable(timeout: 2), "La flecha apagada abrió Estadísticas.")

        let esteMes = menu.label
        anterior.tap()
        XCTAssertTrue(espera { menu.label != esteMes }, "La flecha no cambió el período.")
        let pasado = menu.label
        anterior.tap()
        XCTAssertTrue(espera { menu.label != pasado && menu.label != esteMes }, "El segundo toque no pasó a otro mes.")
        captura(app, "despues-panel-dos-meses-atras")
        siguiente.tap()
        XCTAssertTrue(espera { menu.label == pasado }, "La flecha siguiente no volvió un mes.")
        siguiente.tap()
        XCTAssertTrue(espera { menu.label == esteMes }, "No volvió a «Este mes».")

        app.buttons["panel_hero_saldo_info"].firstMatch.tap()
        let total = app.descendants(matching: .any)["panel_saldo_info_total"].firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 10), "La hoja no enseña qué cuentas suman.")
        var arrastres = 0
        while !total.isHittable, arrastres < 6 { app.swipeUp(); arrastres += 1 }
        captura(app, "despues-hoja-cuentas")
        let filas = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'panel_saldo_info_account_'"))
        XCTAssertGreaterThanOrEqual(filas.count, 3, "Faltan cuentas en el desglose.")
        let visa = app.descendants(matching: .any)["panel_saldo_info_account_Visa QA"].firstMatch
        XCTAssertTrue(visa.label.contains("Tu dinero hoy"), "La tarjeta no dice que no cuenta como dinero: «\(visa.label)».")
    }

    func test_comparativa_seComparteEnCSV() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: ["-defaultPeriod", "lastMonth"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openReport("comparativa")
        XCTAssertTrue(app.descendants(matching: .any)["pivot_header_row"].firstMatch.waitForExistence(timeout: 10))

        let compartir = app.buttons["report_share_csv"].firstMatch
        XCTAssertTrue(compartir.waitForHittable(timeout: 5), "La Comparativa no tiene botón para compartir.")
        captura(app, "despues-comparativa")
        compartir.tap()
        // La hoja del sistema nombra el archivo.
        let archivo = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Yala_'")).firstMatch
        XCTAssertTrue(archivo.waitForExistence(timeout: 15), "No salió la hoja de compartir con el archivo.")
        captura(app, "despues-compartir")
    }

    private func espera(_ condicion: @escaping () -> Bool) -> Bool {
        let e = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condicion() }, object: nil)
        return XCTWaiter().wait(for: [e], timeout: 5) == .completed
    }
}
