//
//  MascotaEscondibleUITests.swift
//  YalaUITests
//
//  La mascota del «+» se esconde empujándola al borde derecho y vuelve al tocarla o al traerla (card YAL-771).
//  En el Panel cuenta que se puede, y escondida se deja a cualquier altura (card YAL-815).
//  Las capturas van a `YALA_CAPTURES` si está puesta, con el prefijo de `YALA_PREFIJO`.
//

import XCTest

final class MascotaEscondibleUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func gota(_ app: XCUIApplication) -> XCUIElement { app.buttons["fab_chat_gota"] }
    private func pestana(_ app: XCUIApplication) -> XCUIElement { app.buttons["fab_chat_pestana"] }

    private func arrastrar(_ elemento: XCUIElement, x: CGFloat, y: CGFloat = 0) {
        let desde = elemento.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        desde.press(forDuration: 0.05, thenDragTo: desde.withOffset(CGVector(dx: x, dy: y)),
                    withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let entorno = ProcessInfo.processInfo.environment
        guard let dir = entorno["YALA_CAPTURES"], !dir.isEmpty else { return }
        Thread.sleep(forTimeInterval: 1.0)
        do {
            // La pantalla y no la app: girada, la captura de la app sale recortada.
            try XCUIScreen.main.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: dir).appendingPathComponent("\(entorno["YALA_PREFIJO"] ?? "")-\(name).png"))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }

    /// Esconder, que siga escondida al relanzar y en otra pestaña, y que el toque solo la devuelva.
    func test_seEsconde_seRecuerda_yVuelve() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(gota(app).waitForExistence(timeout: 15) && gota(app).waitForHittable(timeout: 10))
        let sitio = gota(app).frame

        // Un arrastre corto, o vertical, no la esconde ni abre Yala IA.
        arrastrar(gota(app), x: 18)
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5))
        arrastrar(gota(app), x: 0, y: -80)
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5))
        XCTAssertFalse(pestana(app).exists)

        arrastrar(gota(app), x: 60)
        XCTAssertTrue(pestana(app).waitForExistence(timeout: 5), "Empujada a la derecha no se escondió.")
        XCTAssertTrue(gota(app).waitForNonExistence(timeout: 5))
        XCTAssertEqual(pestana(app).frame.maxX, app.frame.maxX, accuracy: 1, "La pestaña no está en el borde.")
        XCTAssertEqual(pestana(app).frame.midY, sitio.midY, accuracy: 1, "La pestaña no está a la misma altura.")
        XCTAssertFalse(pestana(app).frame.intersects(app.buttons["fab_new_transaction"].frame))

        app.terminate()
        app.launchForUITest(reset: false, pro: true, seed: nil, deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 15), "Al relanzar no siguió escondida.")

        // El «+» sigue abriendo su hoja con la mascota escondida.
        app.buttons["fab_new_transaction"].tap()
        XCTAssertTrue(app.buttons["fab_chat"].waitForExistence(timeout: 8))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
        XCTAssertTrue(app.buttons["fab_chat"].waitForNonExistence(timeout: 8))

        // Tocar la pestaña solo la devuelve; arrastrarla, también. Y de vuelta, tocarla sale de la página.
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 8))
        pestana(app).tap()
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5), "Tocar la pestaña no la devolvió, o abrió algo encima.")
        XCTAssertEqual(gota(app).frame.midX, sitio.midX, accuracy: 1)
        arrastrar(gota(app), x: 60)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
        arrastrar(pestana(app), x: -60)
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5), "Traerla a la izquierda no la devolvió.")

        gota(app).tap()
        let tapada = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == false"), object: gota(app))
        XCTAssertEqual(XCTWaiter().wait(for: [tapada], timeout: 10), .completed, "Tocarla ya no abre Yala IA.")
        app.terminate()
    }

    /// Solo capturas: escondida en el Panel, sigue escondida en Compartido y con el iPhone girado.
    func test_capturasCompartidoYGirado() throws {
        try XCTSkipIf((ProcessInfo.processInfo.environment["YALA_CAPTURES"] ?? "").isEmpty, "Solo con YALA_CAPTURES.")
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
        arrastrar(gota(app), x: 60)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
        for (nombre, lado) in [("girado-izq", UIDeviceOrientation.landscapeLeft), ("girado-der", .landscapeRight)] {
            XCUIDevice.shared.orientation = lado
            XCTAssertTrue(pestana(app).waitForHittable(timeout: 8))
            capture(app, nombre)
        }
        XCUIDevice.shared.orientation = .portrait
        app.terminate()
        app.launchForUITest(reset: false, pro: true, seed: nil, deeplink: "groups", extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(app.buttons["groups_fab_ai_pestana"].waitForHittable(timeout: 20), "En Compartido no salió escondida.")
        capture(app, "compartido-claro-escondida")
        app.terminate()
    }

    /// Solo capturas: visible y escondida, en claro y en oscuro.
    func test_capturas() throws {
        try XCTSkipIf((ProcessInfo.processInfo.environment["YALA_CAPTURES"] ?? "").isEmpty, "Solo con YALA_CAPTURES.")
        for (tema, args) in [("claro", ["-userTheme", "1"]), ("oscuro", [])] {
            for (pantalla, enlace) in [("panel", nil), ("registros", "records")] as [(String, String?)] {
                let app = XCUIApplication()
                app.launchForUITest(pro: true, seed: "realista", deeplink: enlace, extraArguments: args)
                XCTAssertTrue(app.waitForUITestReady(timeout: 90))
                XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
                capture(app, "\(pantalla)-\(tema)-visible")
                arrastrar(gota(app), x: 60)
                XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
                capture(app, "\(pantalla)-\(tema)-escondida")
                app.terminate()
            }
        }
    }

    // MARK: - El globo del Panel y la altura (card YAL-815)

    private func burbuja(_ app: XCUIApplication) -> XCUIElement { app.buttons["mascota_burbuja"] }

    private func abrir(_ app: XCUIApplication, reset: Bool, dias: Int, deeplink: String? = nil, args: [String] = []) {
        app.launchForUITest(reset: reset, pro: true, seed: reset ? "minimal" : nil, deeplink: deeplink,
                            extraArguments: ["-uitest-mascota-burbuja", "\(dias)"] + args)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
    }

    /// En Registros no sale ni se gasta; en el Panel sale una vez, otra a los 7 días, y ninguna más tras esconderla.
    func test_burbuja_soloEnElPanel_yDosVecesComoMucho() {
        let app = XCUIApplication()
        abrir(app, reset: true, dias: 0, deeplink: "records")
        XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
        XCTAssertFalse(burbuja(app).waitForExistence(timeout: 4), "Salió fuera del Panel.")

        app.terminate()
        abrir(app, reset: false, dias: 0)
        XCTAssertTrue(burbuja(app).waitForHittable(timeout: 20), "No salió la primera vez en el Panel.")
        let primera = burbuja(app).label
        XCTAssertLessThanOrEqual(burbuja(app).frame.maxX, gota(app).frame.minX + 1, "El globo pisa la mascota.")
        XCTAssertFalse(burbuja(app).frame.intersects(app.buttons["fab_new_transaction"].frame))
        burbuja(app).tap()
        XCTAssertTrue(burbuja(app).waitForNonExistence(timeout: 5))
        XCTAssertTrue(gota(app).isHittable, "Cerrarlo abrió algo.")

        app.terminate()
        abrir(app, reset: false, dias: 6)
        XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
        XCTAssertFalse(burbuja(app).waitForExistence(timeout: 4), "Salió antes de los 7 días.")

        app.terminate()
        abrir(app, reset: false, dias: 8)
        XCTAssertTrue(burbuja(app).waitForHittable(timeout: 20), "No salió a los 7 días.")
        XCTAssertNotEqual(burbuja(app).label, primera)
        arrastrar(gota(app), x: 60)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
        XCTAssertFalse(burbuja(app).exists)
        pestana(app).tap()
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5))

        app.terminate()
        abrir(app, reset: false, dias: 60)
        XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
        XCTAssertFalse(burbuja(app).waitForExistence(timeout: 4), "Salió por tercera vez.")
        app.terminate()
    }

    /// Escondida se deja a otra altura, ahí se toca, y la recuerda al relanzar, en otra pantalla y al volver a esconderla.
    func test_altura_sigueAlDedo_yLaRecuerda() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
        let sitio = gota(app).frame
        arrastrar(gota(app), x: 60)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))

        arrastrar(pestana(app), x: 0, y: -220)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5), "El arrastre vertical la devolvió.")
        let altura = pestana(app).frame.midY
        XCTAssertEqual(altura, sitio.midY - 220, accuracy: 14)
        XCTAssertEqual(pestana(app).frame.maxX, app.frame.maxX, accuracy: 1)

        app.terminate()
        app.launchForUITest(reset: false, pro: true, seed: nil, deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 20))
        XCTAssertEqual(pestana(app).frame.midY, altura, accuracy: 2, "No recordó la altura.")

        // Tocarla allí la devuelve encima del «+» sin abrir nada; al volver a esconderla, sigue a su altura.
        pestana(app).tap()
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5))
        XCTAssertEqual(gota(app).frame.midY, sitio.midY, accuracy: 2)
        arrastrar(gota(app), x: 60)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
        XCTAssertEqual(pestana(app).frame.midY, altura, accuracy: 2)

        // Arriba y abajo del todo sigue a la vista y se puede tocar.
        arrastrar(pestana(app), x: 0, y: -(altura - 20))
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
        XCTAssertGreaterThanOrEqual(pestana(app).frame.minY, app.navigationBars.firstMatch.frame.maxY - 2)
        arrastrar(pestana(app), x: 0, y: sitio.midY - pestana(app).frame.midY + 90)
        XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
        XCTAssertEqual(pestana(app).frame.midY, sitio.midY, accuracy: 2)
        XCTAssertFalse(pestana(app).frame.intersects(app.buttons["fab_new_transaction"].frame))
        arrastrar(pestana(app), x: 0, y: -150)
        arrastrar(pestana(app), x: -60)
        XCTAssertTrue(gota(app).waitForHittable(timeout: 5), "Traerla a la izquierda no la devolvió.")
        app.terminate()
    }

    /// Solo capturas: los dos globos y la pestaña a otra altura, en claro y en oscuro; texto grande, girado y de derecha
    /// a izquierda.
    func test_capturasBurbujaYAltura() throws {
        try XCTSkipIf((ProcessInfo.processInfo.environment["YALA_CAPTURES"] ?? "").isEmpty, "Solo con YALA_CAPTURES.")
        defer { XCUIDevice.shared.orientation = .portrait }
        let grande = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let alReves = ["-AppleTextDirection", "YES", "-NSForceRightToLeftWritingDirection", "YES"]
        for (nombre, args) in [("claro", ["-userTheme", "1"]), ("oscuro", []), ("ax5", ["-userTheme", "1"] + grande),
                               ("rtl", ["-userTheme", "1"] + alReves)] {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "realista", extraArguments: ["-uitest-mascota-burbuja", "0"] + args)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            XCTAssertTrue(burbuja(app).waitForExistence(timeout: 20))
            capture(app, "burbuja-1-\(nombre)")
            if nombre == "claro" {
                XCUIDevice.shared.orientation = .landscapeLeft
                capture(app, "burbuja-1-girado")
                XCUIDevice.shared.orientation = .portrait
            }
            burbuja(app).tap()
            app.terminate()
            if nombre == "claro" || nombre == "oscuro" {
                app.launchForUITest(reset: false, pro: true, seed: nil,
                                    extraArguments: ["-uitest-mascota-burbuja", "8"] + args)
                XCTAssertTrue(app.waitForUITestReady(timeout: 90))
                XCTAssertTrue(burbuja(app).waitForExistence(timeout: 20))
                capture(app, "burbuja-2-\(nombre)")
            } else {
                app.launchForUITest(reset: false, pro: true, seed: nil, extraArguments: args)
                XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            }
            XCTAssertTrue(gota(app).waitForHittable(timeout: 20))
            arrastrar(gota(app), x: nombre == "rtl" ? -60 : 60)
            XCTAssertTrue(pestana(app).waitForHittable(timeout: 5))
            arrastrar(pestana(app), x: 0, y: -260)
            capture(app, "altura-\(nombre)")
            if nombre == "claro" {
                XCUIDevice.shared.orientation = .landscapeLeft
                capture(app, "altura-girado")
                XCUIDevice.shared.orientation = .portrait
            }
            app.terminate()
        }
    }
}
