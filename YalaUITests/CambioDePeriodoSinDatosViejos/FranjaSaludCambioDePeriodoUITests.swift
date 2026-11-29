//
//  FranjaSaludCambioDePeriodoUITests.swift
//  YalaUITests / CambioDePeriodoSinDatosViejos
//
//  Al cambiar de período en Estadísticas › Resumen, la franja de salud enseñaba un momento la nota del período de antes
//  bajo el rótulo nuevo. Ahora, mientras se calcula el período elegido, sale en esqueleto («cargando» para VoiceOver) y
//  la nota de antes no está en pantalla.
//
//  `-uitest-stats-calculation-delay-seconds` alarga la espera antes de cada pasada: con los datos de una prueba la pasada
//  dura décimas y la ventana con la nota vieja no llegaría a verse. Solo cambia CUÁNTO se espera.
//
//  Discrimina: sin el arreglo, tras tocar la flecha la franja sigue con su nota (`insights_health_strip`) y no aparece
//  `insights_health_strip_pending`.
//

import XCTest

final class FranjaSaludCambioDePeriodoUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_changingThePeriod_theHealthStripWaitsForItsNote() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: [
            "-uitest-stats-calculation-delay-seconds", "3",
            "-defaultPeriod", "thisMonth",
        ])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")

        app.selectTab(.statistics)
        let resumen = app.buttons["detail_chip_insights"]
        XCTAssertTrue(resumen.waitForExistence(timeout: 10), "Falta el chip de Resumen.")
        resumen.tap()

        let strip = app.descendants(matching: .any)["insights_health_strip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 20), "La franja de salud no salió con este mes.")
        let pending = app.descendants(matching: .any)["insights_health_strip_pending"]
        XCTAssertFalse(pending.exists, "Con la nota del período a la vista, la franja no está pendiente.")

        // Otro período: hasta que su pasada (retrasada 3 s) termine, la nota de este mes no puede verse.
        let previous = app.buttons["stats_period_previous"]
        XCTAssertTrue(previous.waitForExistence(timeout: 5), "Falta la flecha del período anterior.")
        previous.tap()
        XCTAssertTrue(pending.waitForExistence(timeout: 2), "Tras cambiar de período, la franja no salió en espera.")
        XCTAssertFalse(strip.exists, "Bajo el período nuevo seguía la nota del período de antes.")

        // Y de vuelta a este mes: espera otra vez y después llega su nota.
        let next = app.buttons["stats_period_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "Falta la flecha del período siguiente.")
        next.tap()
        XCTAssertTrue(strip.waitForExistence(timeout: 20), "La nota de este mes no volvió tras su pasada.")
        XCTAssertFalse(pending.exists, "La franja se quedó en espera con su nota ya calculada.")
    }
}
