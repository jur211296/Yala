//
//  TemasSistemaEnClaroUITests.swift
//  YalaUITests
//
//  Card «Temas: al elegir «Sistema» con el iPhone en claro, Ajustes queda con el texto en blanco y no se lee hasta
//  cerrarla» (barrido de la 2.3 en el iPhone 14, 1-dic-2026). `TemasRepintadoUITests` ya pasaba por «Sistema», pero
//  siempre con la hoja ABIERTA en Claro. El fallo sale con la hoja abierta en un tema oscuro —Liquid Glass es el de
//  fábrica— y el aparato en claro: aquí el aparato se pone en CLARO antes de lanzar, la hoja se abre en Liquid Glass o en
//  Oscuro y se elige «Sistema» (y Claro y otra vez «Sistema»), como en el barrido.
//
//  Mide la pintura como su hermana: en la captura del título de Temas, el texto tiene que separarse del fondo
//  (`legibility`, del píxel sin color más oscuro al más claro). Blanco sobre fondo claro da ≈0,05; legible, ≈0,9.
//

import XCTest

final class TemasSistemaEnClaroUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
    }

    func test_hojaAbiertaEnLiquidGlass_sistemaSeLee() {
        recorrido(abiertaEn: 8, nombre: "liquid-glass")
    }

    func test_hojaAbiertaEnOscuro_sistemaSeLee() {
        recorrido(abiertaEn: 2, nombre: "oscuro")
    }

    /// Abre Temas con el tema `abiertaEn` puesto y elige «Sistema», luego Claro y otra vez «Sistema».
    private func recorrido(abiertaEn theme: Int, nombre: String) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: ["-userTheme", "\(theme)"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        let themeRow = scrollTo(app, "profile_theme")
        XCTAssertTrue(themeRow.exists, "No apareció la fila «Temas» en Ajustes.")
        themeRow.tap()
        let title = app.staticTexts["theme_settings_title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "No se abrió Ajustes › Temas.")
        XCTAssertTrue(waitForLegible(title), "Abierta en \(nombre), el título no se lee (\(legibility(of: title))).")

        let system = app.buttons["theme_card_0"]
        let light = app.buttons["theme_card_1"]
        XCTAssertTrue(system.waitForExistence(timeout: 5), "No apareció el tema Sistema.")
        system.tap()
        let legibleTrasSistema = waitForLegible(title)
        capture(app, "abierta-en-\(nombre)-a-sistema")
        XCTAssertTrue(legibleTrasSistema,
                      "Abierta en \(nombre) → Sistema con el aparato en claro: el título no se lee (\(legibility(of: title))).")
        light.tap()
        XCTAssertTrue(waitForLegible(title), "→ Claro: el título no se lee (\(legibility(of: title))).")
        system.tap()
        XCTAssertTrue(waitForLegible(title),
                      "Abierta en \(nombre) → Claro → Sistema: el título no se lee (\(legibility(of: title))).")
        capture(app, "abierta-en-\(nombre)-claro-a-sistema")
    }

    func test_hojaAbiertaEnClaro_sistemaSeLeeDesdeCadaTema() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: ["-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        let themeRow = scrollTo(app, "profile_theme")
        XCTAssertTrue(themeRow.exists, "No apareció la fila «Temas» en Ajustes.")
        themeRow.tap()
        let title = app.staticTexts["theme_settings_title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10), "No se abrió Ajustes › Temas.")

        let system = app.buttons["theme_card_0"]
        let steps: [(card: Int, name: String)] = [(1, "claro"), (2, "oscuro"), (8, "liquid-glass")]
        for step in steps {
            let card = app.buttons["theme_card_\(step.card)"]
            XCTAssertTrue(card.waitForExistence(timeout: 5), "No apareció el tema \(step.name).")
            card.tap()
            XCTAssertTrue(waitForLegible(title), "En \(step.name), el título no se lee (\(legibility(of: title))).")
            XCTAssertTrue(system.waitForExistence(timeout: 5), "No apareció el tema Sistema.")
            system.tap()
            XCTAssertTrue(waitForLegible(title),
                          "\(step.name) → Sistema con el aparato en claro: el título no se lee (\(legibility(of: title))).")
            capture(app, "sistema-desde-\(step.name)")
        }
    }

    // MARK: - Medida (la de `TemasRepintadoUITests`)

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURE_DIR"], !dir.isEmpty else { return }
        do {
            try shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("TemasSistemaEnClaroUITests: no se pudo guardar la captura \(name): \(error)")
        }
    }

    private func scrollTo(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let element = app.buttons[identifier]
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 14 {
            app.swipeUp()
            tries += 1
        }
        return element
    }

    /// Espera a que el texto se lea: el cambio de tema se pinta en la vuelta siguiente, no en el toque.
    private func waitForLegible(_ element: XCUIElement) -> Bool {
        let deadline = Date().addingTimeInterval(4)
        repeat {
            if legibility(of: element) > 0.5 { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return false
    }

    private func legibility(of element: XCUIElement) -> Double {
        guard let source = element.screenshot().image.cgImage else { return -1 }
        let width = source.width, height = source.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return -1 }
        var darkest: UInt8 = 255, brightest: UInt8 = 0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let value = min(pixels[index], pixels[index + 1], pixels[index + 2])
            darkest = min(darkest, value)
            brightest = max(brightest, value)
        }
        return Double(brightest - darkest) / 255
    }
}
