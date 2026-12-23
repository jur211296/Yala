//
//  MascotaVaciosCapturasUITests.swift
//  YalaUITests
//
//  Mascota Yala IA en vacíos, errores, carga lenta y Ajustes (pieza 6, card YAL-452): capturas de los cuatro lugares en
//  claro y en oscuro. Con `YALA_MASCOTA_OFF=1` (`-mascotaEnVacios NO`) salen las del «antes»: con su interruptor apagado
//  las tres pantallas quedan como estaban. Además fija lo que se ve: la Gota y el botón de la tarjeta de Saldo salen sin
//  registros, la cara de error en Registros, y la pantalla de Ajustes con sus tres sitios.
//  Las capturas van a `YALA_CAPTURES` si está puesta.
//

import XCTest

final class MascotaVaciosCapturasUITests: XCTestCase {

    private let variants: [(name: String, args: [String])] = [("oscuro", []), ("claro", ["-userTheme", "1"])]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var mascotaApagada: Bool { ProcessInfo.processInfo.environment["YALA_MASCOTA_OFF"] == "1" }
    private var extra: [String] { mascotaApagada ? ["-mascotaEnVacios", "NO"] : [] }
    private var prefijo: String { mascotaApagada ? "antes" : "despues" }

    private func capture(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1.0)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "\(prefijo)-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURES"], !dir.isEmpty else { return }
        do {
            try app.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: dir).appendingPathComponent("\(prefijo)-\(name).png"))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Punto 15 · la tarjeta de Saldo del Panel sin ningún registro.
    func test_15_vacio() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(seed: nil, extraArguments: variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            let boton = app.buttons["trend_empty_register_expense"]
            if mascotaApagada {
                XCTAssertFalse(boton.waitForExistence(timeout: 8), "Con su interruptor apagado la tarjeta lleva el botón nuevo.")
                app.swipeUp()
            } else {
                for _ in 0..<4 where !boton.isHittable { app.swipeUp() }
                XCTAssertTrue(boton.waitForExistence(timeout: 8), "Sin registros la tarjeta de Saldo no ofrece «Registrar un gasto».")
                XCTAssertTrue(any(app, "empty_state_mascota").exists, "Sin la Gota en el sitio del icono.")
            }
            capture(app, "15-vacio-\(variant.name)")
            if !mascotaApagada, variant.name == "oscuro" {
                boton.tap()
                XCTAssertFalse(boton.waitForExistence(timeout: 1) && boton.isHittable, "«Registrar un gasto» no abrió nada.")
                capture(app, "15-formulario-\(variant.name)")
            }
            app.terminate()
        }
    }

    /// Punto 24 · error al leer los registros.
    func test_24_error() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(seed: "minimal", deeplink: "records",
                                extraArguments: ["-uitest-records-load-fails"] + variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            XCTAssertTrue(app.buttons["records_load_error_retry"].waitForExistence(timeout: 10))
            XCTAssertEqual(any(app, "empty_state_mascota").exists, !mascotaApagada)
            capture(app, "24-error-\(variant.name)")
            app.terminate()
        }
    }

    /// Punto 23 · el esqueleto del Panel pasados 10 s.
    func test_23_cargaLenta() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(seed: "minimal",
                                extraArguments: ["-uitest-skeleton-had-data", "-uitest-panel-skeleton-hold"] + variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            let esqueleto = any(app, "panel_data_shape_skeleton")
            XCTAssertTrue(esqueleto.waitForExistence(timeout: 10))
            capture(app, "23-carga-inicio-\(variant.name)")
            Thread.sleep(forTimeInterval: 11)
            if !mascotaApagada {
                XCTAssertTrue(esqueleto.label.contains("iCloud"), "Pasados 10 s el esqueleto no dice qué pasa: «\(esqueleto.label)».")
            }
            capture(app, "23-carga-10s-\(variant.name)")
            app.terminate()
        }
    }

    /// Punto 25 · Ajustes › Personalización › Yala IA.
    func test_25_ajustes() {
        guard !mascotaApagada else { return } // La pantalla es nueva: no hay «antes».
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(seed: "minimal", extraArguments: variant.args)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            app.openProfile()
            app.openSettingsSection("profile_personalization")
            let fila = app.buttons["personalization_row_yala_ia_mascota"]
            for _ in 0..<4 where !fila.waitForExistence(timeout: 3) { app.swipeUp() }
            XCTAssertTrue(fila.exists, "Personalización no tiene la fila «Mascota de Yala IA».")
            capture(app, "25-personalizacion-\(variant.name)")
            fila.tap()
            let mostrar = any(app, "mascota_ajustes_mostrar")
            XCTAssertTrue(mostrar.waitForExistence(timeout: 8))
            XCTAssertTrue(any(app, "mascota_ajustes_nombre").exists)
            XCTAssertTrue(any(app, "mascota_ajustes_vacios").exists)
            capture(app, "25-ajustes-\(variant.name)")
            if variant.name == "oscuro" {
                mostrar.switches.firstMatch.tap()
                XCTAssertFalse(any(app, "mascota_ajustes_vacios").isEnabled, "Con la maestra apagada los sitios se pueden tocar.")
                capture(app, "25-ajustes-apagada-\(variant.name)")
                mostrar.switches.firstMatch.tap()
            }
            app.terminate()
        }
    }
}
