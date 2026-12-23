//
//  Build7Lote2CapturasUITests.swift
//  YalaUITests
//
//  Build 7 · Lote 2 (card YAL-678): la Gota separada del «+», el botón de Yala IA sin fondo amarillo, la jerarquía del
//  globo de la nota de salud, la frase de Compartido y la sección «Yala IA» de Personalización, en claro y en oscuro.
//  Además fija lo que se toca: la Gota no pisa la zona del «+» (los dos marcos no se cruzan) y cada uno abre lo suyo.
//  Las capturas van a `YALA_CAPTURES` si está puesta, con el prefijo de `YALA_PREFIJO` («despues» por defecto).
//

import XCTest

final class Build7Lote2CapturasUITests: XCTestCase {

    private let variants: [(name: String, args: [String])] = [("oscuro", []), ("claro", ["-userTheme", "1"])]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var prefijo: String { ProcessInfo.processInfo.environment["YALA_PREFIJO"] ?? "despues" }
    /// Solo capturas: con la app de antes del lote los asertos nuevos no se cumplen.
    private var esAntes: Bool { prefijo == "antes" }

    private func capture(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1.0)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "\(prefijo)-\(name)"
        shot.lifetime = .deleteOnSuccess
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

    /// El Panel (la Gota sobre el «+» y el globo de la nota) y la hoja «Nuevo registro».
    func test_1_panelYHoja() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "realista", extraArguments: variant.args)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            let mas = app.buttons["fab_new_transaction"]
            XCTAssertTrue(mas.waitForExistence(timeout: 15))
            let gota = app.buttons["fab_chat_gota"]
            XCTAssertTrue(gota.waitForExistence(timeout: 5), "Sin la Gota sobre el «+».")
            if !esAntes {
                XCTAssertFalse(gota.frame.intersects(mas.frame),
                               "La Gota pisa la zona del «+»: \(gota.frame) y \(mas.frame).")
            }
            _ = any(app, "health_compact_message").waitForExistence(timeout: 15)
            capture(app, "panel-\(variant.name)")
            // El borde de arriba del «+», donde antes caía la Gota, abre la hoja.
            mas.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: esAntes ? 0.5 : 0.14)).tap()
            XCTAssertTrue(app.buttons["fab_chat"].waitForExistence(timeout: 8), "El «+» no abrió su hoja.")
            capture(app, "hoja-\(variant.name)")
            app.terminate()
        }
    }

    /// Compartido: la frase bajo el total, y las tarjetas con la Gota encima del «+» al final del scroll.
    func test_2_compartido() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups",
                                extraArguments: ["-uitest-seed-group-cross-debts"] + variant.args)
            XCTAssertTrue(app.waitForUITestReady())
            XCTAssertTrue(any(app, "group_card").waitForExistence(timeout: 15))
            let frase = any(app, "groups_mascota_frase")
            XCTAssertTrue(frase.waitForExistence(timeout: 5))
            print("FRASE-COMPARTIDO \(frase.label)")
            capture(app, "compartido-\(variant.name)")
            for _ in 0..<4 { app.swipeUp(velocity: .fast) }
            capture(app, "compartido-final-\(variant.name)")
            if !esAntes {
                let gota = app.buttons["groups_fab_ai_gota"]
                XCTAssertTrue(gota.exists)
                for tarjeta in app.descendants(matching: .any).matching(identifier: "group_card").allElementsBoundByIndex {
                    XCTAssertFalse(gota.frame.intersects(tarjeta.frame),
                                   "Al final de la lista la Gota tapa una tarjeta: \(gota.frame) y \(tarjeta.frame).")
                }
            }
            app.terminate()
        }
    }

    /// Personalización: todo lo de Yala IA junto y sin nombres repetidos.
    func test_3_personalizacion() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(seed: "minimal", extraArguments: variant.args)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            app.openProfile()
            app.openSettingsSection("profile_personalization")
            XCTAssertTrue(app.buttons["personalization_row_app_language"].waitForExistence(timeout: 10))
            capture(app, "personalizacion-1-\(variant.name)")
            let fila = app.buttons["personalization_row_yala_ia_mascota"]
            for _ in 0..<4 where !(fila.exists && fila.isHittable) { app.swipeUp() }
            XCTAssertTrue(fila.isHittable)
            if !esAntes {
                let boton = any(app, "personalization_row_chat_fab")
                let tono = app.buttons["personalization_row_ai_tone"]
                let resumen = app.buttons["personalization_row_ai_summary"]
                for f in [boton, tono, resumen] { XCTAssertTrue(f.isHittable, "Falta \(f) junto a la mascota.") }
                XCTAssertNotEqual(fila.label, boton.label)
            }
            capture(app, "personalizacion-2-\(variant.name)")
            fila.tap()
            XCTAssertTrue(any(app, "mascota_ajustes_mostrar").waitForExistence(timeout: 8))
            capture(app, "mascota-\(variant.name)")
            app.terminate()
        }
    }

    /// El abanico, con el dedo puesto. La captura la saca el host mientras dura la pulsación.
    func test_4_abanico() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "minimal", extraArguments: variant.args)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            let mas = app.buttons["fab_new_transaction"]
            XCTAssertTrue(mas.waitForExistence(timeout: 15) && mas.waitForHittable(timeout: 10))
            print("ABANICO-\(variant.name)")
            mas.press(forDuration: 4)
            app.terminate()
        }
    }
}
