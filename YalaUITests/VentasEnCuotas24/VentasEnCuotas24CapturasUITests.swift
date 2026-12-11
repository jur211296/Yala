//
//  VentasEnCuotas24CapturasUITests.swift
//  YalaUITests
//
//  Capturas de Ventas en cuotas 2.4 para el cierre, junto a la maqueta C2. Guardan imágenes y afirman que cada toque
//  llegó: un toque perdido falla en vez de capturar otra pantalla. Sin `YALA_CAPTURE_DIR` se saltan.
//  `YALA_CAPTURE_PREFIX` nombra la tanda (claro, oscuro, ax5); con `YALA_CAPTURE_LIGHT=1` lanza con el tema Claro de Yala
//  y el aparato en claro, y si no, el de fábrica en oscuro. `YALA_CAPTURE_TEXT` fija el tamaño del texto.
//

import XCTest

final class VentasEnCuotas24CapturasUITests: XCTestCase {
    private var env: [String: String] { ProcessInfo.processInfo.environment }
    private var dir: String? { env["YALA_CAPTURE_DIR"].flatMap { $0.isEmpty ? nil : $0 } }
    private var prefix: String { env["YALA_CAPTURE_PREFIX"] ?? "despues" }

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard dir != nil else { throw XCTSkip("Solo con YALA_CAPTURE_DIR.") }
        XCUIDevice.shared.appearance = env["YALA_CAPTURE_LIGHT"] == "1" ? .light : .dark
    }

    private func launch(deeplink: String, reset: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-uitest-seed-person-loans"]
        if env["YALA_CAPTURE_LIGHT"] == "1" { args += ["-userTheme", "1"] }
        if let size = env["YALA_CAPTURE_TEXT"] { args += ["-UIPreferredContentSizeCategoryName", size] }
        app.launchForUITest(reset: reset, pro: false, seed: "grupos", deeplink: deeplink, extraArguments: args)
        _ = app.waitForUITestReady(timeout: 90)
        return app
    }

    private func capture(_ name: String) {
        sleep(1)
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir else { return }
        do {
            try shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(prefix)-\(name).png"))
        } catch {
            XCTFail("No se pudo guardar \(name): \(error)")
        }
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func bajarHasta(_ app: XCUIApplication, _ el: XCUIElement) {
        var swipes = 0
        while !(el.exists && el.isHittable) && swipes < 8 { app.swipeUp(velocity: .slow); swipes += 1 }
    }

    private func cerrarTeclado(_ app: XCUIApplication) {
        guard app.keyboards.firstMatch.exists else { return }
        let titulo = app.navigationBars.firstMatch
        if titulo.exists { titulo.tap() }
        _ = app.keyboards.firstMatch.waitForNonExistence(timeout: 5)
    }

    func test_capturas() {
        let app = launch(deeplink: "scheduledPayments", reset: true)
        let chip = app.buttons["planning_chip_installments"]
        guard chip.waitForExistence(timeout: 15) else { XCTFail("No llegó: chip.waitForExistence(timeout: 15)"); return }
        // A AX5 la barra de chips se desplaza a lo ancho y «Cuotas» queda fuera por la derecha.
        let barra = app.scrollViews.containing(.button, identifier: "planning_chip_installments").firstMatch
        var desplazamientos = 0
        while chip.frame.maxX > app.frame.maxX && desplazamientos < 4 {
            barra.swipeLeft(velocity: .slow)
            desplazamientos += 1
        }
        chip.tap()
        let segmento = app.segmentedControls["cuotas_segment"]
        guard segmento.waitForExistence(timeout: 10) else { XCTFail("No llegó: segmento.waitForExistence(timeout: 10)"); return }
        capture("compras")
        segmento.buttons.element(boundBy: 1).tap()
        let agregar = app.buttons["ventas_empty_add_button"]
        guard agregar.waitForExistence(timeout: 10) else { XCTFail("No llegó: agregar.waitForExistence(timeout: 10)"); return }
        capture("ventas-vacio")

        bajarHasta(app, agregar)
        agregar.tap()
        let titulo = app.textFields["ventas_editor_title"]
        guard titulo.waitForExistence(timeout: 10) else { XCTFail("No llegó: titulo.waitForExistence(timeout: 10)"); return }
        // A AX5 «¿A quién?» queda bajo el pliegue y no existe hasta desplazar: se baja, se elige y se vuelve arriba.
        let persona = elemento(app, "ventas_editor_person")
        bajarHasta(app, persona)
        guard persona.exists else { XCTFail("No llegó: persona.exists"); return }
        persona.tap()
        let diego = app.buttons["Diego"].firstMatch
        if diego.waitForExistence(timeout: 5) { diego.tap() }
        var subidas = 0
        while !(titulo.exists && titulo.isHittable) && subidas < 8 { app.swipeDown(velocity: .slow); subidas += 1 }
        guard titulo.exists else { XCTFail("No llegó: titulo.exists"); return }
        titulo.tap()
        titulo.typeText("iPhone 13")
        let precio = app.textFields["ventas_editor_price"]
        _ = app.waitForSettledLayout(of: precio)
        precio.tap()
        precio.typeText("1800")
        cerrarTeclado(app)
        XCTAssertEqual(titulo.value as? String, "iPhone 13", "el toque sobre el precio se perdió y el título se comió el número")
        XCTAssertTrue((precio.value as? String ?? "").contains("1800"), "el precio no se escribió")
        capture("alta")
        let guardar = app.buttons["ventas_editor_save"]
        bajarHasta(app, guardar)
        capture("alta-abajo")
        _ = app.waitForSettledLayout(of: guardar)
        guardar.tap()

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'ventas_row' AND label CONTAINS 'iPhone 13'")).firstMatch
        guard fila.waitForExistence(timeout: 10) else { XCTFail("No llegó: fila.waitForExistence(timeout: 10)"); return }
        capture("ventas-con-la-venta")
        fila.tap()
        let parte = app.buttons["ventas_detail_partial"]
        guard parte.waitForExistence(timeout: 10) else { XCTFail("No llegó: parte.waitForExistence(timeout: 10)"); return }
        capture("detalle")
        parte.tap()
        let monto = app.textFields["ventas_cobro_amount"]
        guard monto.waitForExistence(timeout: 10) else { XCTFail("No llegó: monto.waitForExistence(timeout: 10)"); return }
        monto.tap()
        monto.typeText("150")
        capture("cobro-una-parte")
        let apuntar = app.buttons["ventas_cobro_save"]
        _ = app.waitForSettledLayout(of: apuntar)
        apuntar.tap()
        XCTAssertTrue(monto.waitForNonExistence(timeout: 10), "la hoja del cobro no se cerró: el toque en «Apuntar» se perdió")
        capture("detalle-tras-una-parte")

        app.terminate()
        let otra = launch(deeplink: "groups", reset: false)
        let personas = otra.buttons["compartido_chip_personas"]
        guard personas.waitForExistence(timeout: 15) else { XCTFail("No llegó: personas.waitForExistence(timeout: 15)"); return }
        personas.tap()
        let tarjeta = otra.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'compartido_person_card' AND label BEGINSWITH 'Diego,'"))
            .firstMatch
        bajarHasta(otra, tarjeta)
        guard tarjeta.exists else { XCTFail("No llegó: tarjeta.exists"); return }
        tarjeta.tap()
        XCTAssertTrue(elemento(otra, "compartido_person_detail_ready").waitForExistence(timeout: 15), "la ficha de Diego no abrió")
        capture("ficha-arriba")
        let seccion = elemento(otra, "ventas_ficha_section")
        bajarHasta(otra, seccion)
        capture("ficha-ventas")
    }
}
