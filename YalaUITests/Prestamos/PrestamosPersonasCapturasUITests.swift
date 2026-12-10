//
//  PrestamosPersonasCapturasUITests.swift
//  YalaUITests
//
//  Capturas de préstamos con personas (2.4) para el informe: la ficha de Diego con sus botones, el alta «Le presté» y
//  «Me prestó», el desglose, el abono parcial y el total, la marca de la tarjeta de Personas, la imagen para WhatsApp y
//  el Flujo de caja con lo que Diego devuelve. No afirma nada del diseño: las aserciones viven en
//  `PrestamosPersonasUITests`. Solo a mano, con `TEST_RUNNER_CAPTURA_DIR`; tema con `TEST_RUNNER_CAPTURA_TEMA=claro`
//  y tamaño de texto con `TEST_RUNNER_CAPTURA_TEXTO=<categoría>`.
//

import XCTest

final class PrestamosPersonasCapturasUITests: XCTestCase {

    private var folder: String?
    private var sufijo = "oscuro"

    override func setUpWithError() throws {
        continueAfterFailure = true
        folder = ProcessInfo.processInfo.environment["CAPTURA_DIR"]
        try XCTSkipIf(folder == nil, "Solo a mano, con TEST_RUNNER_CAPTURA_DIR.")
    }

    func test_capturas() {
        let env = ProcessInfo.processInfo.environment
        var extra = ["-uitest-seed-person-loans", "-uitest-seed-today-record"]
        // Reportes en la barra, para llegar al Flujo de caja sin pasar por «Más».
        extra += ["-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"groups\",\"reports\"]}""#]
        if env["CAPTURA_TEMA"] == "claro" { extra += ["-userTheme", "1"]; sufijo = "claro" }
        if let size = env["CAPTURA_TEXTO"] { extra += ["-UIPreferredContentSizeCategoryName", size]; sufijo += "-ax5" }

        let app = XCUIApplication()
        app.launchForUITest(pro: false, seed: "grupos", deeplink: "groups", cloudSession: true, groupsConsent: true,
                            extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady())

        let peopleChip = app.buttons["compartido_chip_personas"]
        XCTAssertTrue(peopleChip.waitForExistence(timeout: 15))
        peopleChip.tap()
        let diego = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'compartido_person_card' AND label BEGINSWITH 'Diego,'"))
            .firstMatch
        var tries = 0
        while !diego.waitForExistence(timeout: tries == 0 ? 10 : 2), tries < 6 { app.swipeUp(velocity: .slow); tries += 1 }
        shot(app, "01-personas-antes")
        diego.tap()
        XCTAssertTrue(app.descendants(matching: .any)["compartido_person_detail_ready"].waitForExistence(timeout: 15))
        reveal(app, "prestamos_le_preste")
        shot(app, "02-ficha-botones")

        // «Me prestó»: solo la hoja, y se cancela.
        app.buttons["prestamos_me_presto"].tap()
        XCTAssertTrue(app.textFields["prestamo_alta_monto"].waitForExistence(timeout: 10))
        app.textFields["prestamo_alta_monto"].typeText("200")
        shot(app, "03-alta-me-presto")
        app.navigationBars.buttons.firstMatch.tap()
        _ = app.textFields["prestamo_alta_monto"].waitForNonExistence(timeout: 5)

        // «Le presté» 500, con fecha para devolver.
        reveal(app, "prestamos_le_preste")
        app.buttons["prestamos_le_preste"].tap()
        let monto = app.textFields["prestamo_alta_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10))
        monto.typeText("500")
        let paraCuando = app.switches["prestamo_alta_para_cuando"].firstMatch
        XCTAssertTrue(paraCuando.waitForExistence(timeout: 3), "Falta «¿Para cuándo?».")
        XCTAssertTrue(app.waitForSettledLayout(of: paraCuando), "«¿Para cuándo?» no dejó de moverse.")
        paraCuando.switches.firstMatch.tap()
        // La fecha es lo que lleva el préstamo al Flujo de caja: si el toque se pierde, la captura no vale.
        XCTAssertEqual(paraCuando.switches.firstMatch.value as? String, "1", "El interruptor no quedó encendido.")
        shot(app, "04-alta-le-preste")
        let guardar = app.descendants(matching: .any)["prestamo_alta_guardar"].firstMatch
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        guardar.tap()
        _ = monto.waitForNonExistence(timeout: 10)
        reveal(app, "prestamos_desglose")
        shot(app, "05-desglose")

        // Abono parcial de 150.
        reveal(app, "prestamos_abono")
        app.buttons["prestamos_abono"].tap()
        let alcance = app.descendants(matching: .any)["prestamo_abono_alcance"].firstMatch
        XCTAssertTrue(alcance.waitForExistence(timeout: 10))
        shot(app, "06-abono-todo")
        alcance.buttons.element(boundBy: 1).tap()
        let parte = app.textFields["prestamo_abono_monto"]
        if parte.waitForExistence(timeout: 5) { parte.tap(); parte.typeText("150") }
        shot(app, "07-abono-parcial")
        let apuntar = app.descendants(matching: .any)["prestamo_abono_apuntar"].firstMatch
        XCTAssertTrue(app.waitForSettledLayout(of: apuntar), "«Apuntar abono» no dejó de moverse.")
        apuntar.tap()
        _ = alcance.waitForNonExistence(timeout: 10)
        reveal(app, "prestamos_barra")
        shot(app, "08-ficha-tras-abono")

        // La imagen para WhatsApp.
        reveal(app, "prestamos_recordarle")
        app.buttons["prestamos_recordarle"].tap()
        if app.descendants(matching: .any)["prestamo_imagen_tarjeta"].firstMatch.waitForExistence(timeout: 10) {
            shot(app, "09-imagen-whatsapp")
            app.navigationBars.buttons.firstMatch.tap()
        }

        // La marca en la tarjeta de Personas.
        let back = app.buttons["compartido_person_detail_back"]
        if back.waitForExistence(timeout: 5) { back.tap() }
        _ = diego.waitForExistence(timeout: 10)
        shot(app, "10-personas-marca")

        // El Flujo de caja con lo que Diego devuelve (la fecha por defecto: dentro de 14 días).
        // La barra de pestañas se encoge al desplazar: se vuelve arriba para desplegarla.
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        app.selectTab(.reports)
        let chip = app.buttons["report_chip_flujoDeCaja"]
        if chip.waitForExistence(timeout: 10) {
            chip.tap()
            skipCoachMark(app)
            // La semilla no trae ingresos: el armado pregunta cuánto recibes, y «Crear mi plan» va al final del scroll.
            let noSe = app.buttons["cashflow_setup_income_unknown"]
            if noSe.waitForExistence(timeout: 5) { noSe.tap() }
            let create = app.buttons["primary_button"]
            var vueltas = 0
            while !(create.exists && create.frame.maxY < app.frame.height * 0.85 && create.frame.minY > 0),
                  vueltas < 10 {
                app.swipeUp(velocity: .slow)
                vueltas += 1
            }
            create.tap()
            XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 15), "El plan no se creó.")
            skipCoachMark(app)
            shot(app, "11-flujo-mes")
            app.swipeUp(velocity: .slow)
            shot(app, "12-flujo-mes-abajo")
        }

        // El Panel: lo prestado cuenta dentro del saldo («Incluir grupos en saldo total»).
        app.swipeDown(velocity: .fast)
        app.swipeDown(velocity: .fast)
        app.selectTab(.panel)
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "panel")], timeout: 3)
        shot(app, "13-panel")
    }

    private func reveal(_ app: XCUIApplication, _ id: String) {
        let element = app.descendants(matching: .any)[id].firstMatch
        _ = element.waitForExistence(timeout: 5)
        var tries = 0
        while element.exists, element.frame.maxY > app.frame.height * 0.8, tries < 6 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        // Con texto grande puede quedar bajo la barra de chips de arriba: se baja un poco.
        tries = 0
        while element.exists, element.frame.minY < app.frame.height * 0.3, tries < 4 {
            app.swipeDown(velocity: .slow)
            tries += 1
        }
    }

    private func skipCoachMark(_ app: XCUIApplication) {
        let skip = app.buttons["coach_mark_skip"]
        if skip.waitForExistence(timeout: 4) {
            skip.tap()
            _ = skip.waitForNonExistence(timeout: 5)
        }
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        guard let folder else { return }
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "pausa")], timeout: 1.0)
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name)-\(sufijo).png")
        do {
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try app.screenshot().pngRepresentation.write(to: url)
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }
}
