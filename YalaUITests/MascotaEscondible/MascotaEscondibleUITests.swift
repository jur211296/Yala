//
//  MascotaEscondibleUITests.swift
//  YalaUITests
//
//  La mascota del «+» se esconde empujándola al borde derecho y vuelve al tocarla o al traerla (card YAL-771).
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
            try app.screenshot().pngRepresentation.write(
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
}
