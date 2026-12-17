//
//  MascotaBandejaUITests.swift
//  YalaUITests
//
//  Pieza 11 de la mascota Yala IA (card YAL-457): el encabezado compacto de la Bandeja. El (i) del título existe para
//  VoiceOver con «Mostrar ayudas» apagado y abre su globo; «Seleccionar» va con texto; «Guardar los N listos» sale abajo
//  solo con listos; con la Bandeja al día, Yala IA en reposo y sin barra.
//

import XCTest

final class MascotaBandejaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func abrirBandeja(_ app: XCUIApplication) {
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["inbox_filter_pending"].waitForExistence(timeout: 15), "No se abrió la Bandeja.")
    }

    func test_elInfoDelTitulo_existeSinAyudas_yAbreSuGlobo() {
        let app = XCUIApplication()
        // «Mostrar ayudas» apagado: el (i) del título no puede depender de esa preferencia.
        app.launchForUITest(deeplink: "inbox", extraArguments: ["-showWidgetHints", "NO"])
        abrirBandeja(app)

        let info = app.buttons["inbox_title_info"].firstMatch
        XCTAssertTrue(info.waitForExistence(timeout: 5), "Sin el (i) junto al título (o no llega a VoiceOver).")
        XCTAssertEqual(info.label, "Qué es la Bandeja")
        info.tap()
        XCTAssertTrue(app.descendants(matching: .any)["inbox_title_info_popover"].firstMatch.waitForExistence(timeout: 5),
                      "El (i) no abre su globo.")
    }

    func test_conListos_seleccionarConTexto_yGuardarAbajo() {
        let app = XCUIApplication()
        app.launchForUITest(deeplink: "inbox")
        abrirBandeja(app)

        XCTAssertTrue(app.buttons["inbox_select"].waitForExistence(timeout: 5), "Sin «Seleccionar».")
        XCTAssertEqual(app.buttons["inbox_select"].label, "Seleccionar")
        let guardar = app.buttons["inbox_save_ready"].firstMatch
        XCTAssertTrue(guardar.waitForExistence(timeout: 5), "Con dos listos falta «Guardar los N listos».")
        let fila = app.buttons["inbox_draft_row_Almuerzo equipo"].firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(guardar.frame.minY, fila.frame.maxY, "«Guardar los N listos» tiene que ir abajo, no arriba.")

        app.buttons["inbox_select"].tap()
        XCTAssertTrue(app.buttons["inbox_save_ready"].waitForNonExistence(timeout: 5), "En selección manda su propia barra.")
    }

    func test_alDia_yalaIAEnReposo_ySinBarra() {
        let app = XCUIApplication()
        app.launchForUITest(deeplink: "inbox", extraArguments: ["-uitest-inbox-empty"])
        abrirBandeja(app)

        XCTAssertTrue(app.descendants(matching: .any)["inbox_empty_mascota"].firstMatch.waitForExistence(timeout: 5),
                      "La Bandeja al día no enseña a Yala IA.")
        XCTAssertFalse(app.buttons["inbox_save_ready"].exists, "Al día no hay barra de guardar.")
    }
}
