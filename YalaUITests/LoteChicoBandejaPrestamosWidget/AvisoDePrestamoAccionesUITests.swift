//
//  AvisoDePrestamoAccionesUITests.swift
//  YalaUITests
//
//  Card YAL-127: el recordatorio de un préstamo en Bandeja › Avisos trae «Mandarle recordatorio» (la imagen para
//  compartir) y «Mover fecha», que al guardar retira el aviso de hoy.
//

import XCTest

final class AvisoDePrestamoAccionesUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_avisoDePrestamo_mandaElRecordatorioYMueveLaFecha() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "grupos", deeplink: "inbox", cloudSession: true, groupsConsent: true,
                            extraArguments: ["-uitest-seed-person-loans", "-uitest-seed-person-loans-flujo",
                                             "-uitest-avisos24", "prestamoAbierto", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        let chip = app.buttons["inbox_filter_avisos"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No sale el chip Avisos en la Bandeja.")
        chip.tap()

        let recordar = app.buttons["avisos24_prestamo_recordar"].firstMatch
        XCTAssertTrue(recordar.waitForExistence(timeout: 8), "La tarjeta no trae «Mandarle recordatorio».")
        recordar.tap()
        let compartir = app.descendants(matching: .any)["prestamo_imagen_compartir"].firstMatch
        XCTAssertTrue(compartir.waitForExistence(timeout: 8), "No se abrió la imagen para compartir.")
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(compartir.waitForNonExistence(timeout: 8), "La hoja de la imagen no se cerró.")

        let mover = app.buttons["avisos24_prestamo_moverFecha"].firstMatch
        XCTAssertTrue(mover.waitForExistence(timeout: 5), "La tarjeta no trae «Mover fecha».")
        mover.tap()
        let guardar = app.buttons["prestamo_fecha_guardar"].firstMatch
        XCTAssertTrue(guardar.waitForExistence(timeout: 8), "No se abrió la hoja de la fecha.")
        app.datePickers.firstMatch.buttons.firstMatch.tap()
        let mesSiguiente = app.buttons["DatePicker.NextMonth"].firstMatch
        XCTAssertTrue(mesSiguiente.waitForExistence(timeout: 5), "La fecha no abrió su calendario.")
        mesSiguiente.tap()
        let quince = app.staticTexts["15"].firstMatch
        XCTAssertTrue(quince.waitForExistence(timeout: 5), "No sale el día 15 del mes siguiente.")
        quince.tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        XCTAssertTrue(guardar.waitForExistence(timeout: 5), "La hoja de la fecha se cerró sin guardar.")
        guardar.tap()

        XCTAssertTrue(mover.waitForNonExistence(timeout: 10), "Con la fecha movida, el aviso de hoy se queda.")
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "La Bandeja no volvió.")
    }
}
