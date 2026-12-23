//
//  Build7Lote3PresenciaMascotaUITests.swift
//  YalaUITests
//
//  Build 7 · lote 3 (card YAL-679): la Gota en la hoja «Tu salud financiera», en las tres pestañas de un grupo y en el
//  resumen con IA de Tendencias y Distribución. Con la mascota apagada no sale ninguna.
//
//  Capturas: con `TEST_RUNNER_YALA_CAPTURES=<carpeta>`, en claro y en oscuro. `TEST_RUNNER_YALA_PREFIJO` les pone el
//  prefijo («antes», «despues»); con «antes» no comprueba nada (la app de antes no tiene la Gota ahí).
//  `TEST_RUNNER_YALA_MASCOTA_OFF=1` las saca con la mascota apagada, y `TEST_RUNNER_YALA_TEMA=claro`, solo en claro.
//

import XCTest

final class Build7Lote3PresenciaMascotaUITests: XCTestCase {

    private let env = ProcessInfo.processInfo.environment

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var carpeta: String? { env["YALA_CAPTURES"].flatMap { $0.isEmpty ? nil : $0 } }
    private var prefijo: String { env["YALA_PREFIJO"] ?? "despues" }
    private var comprueba: Bool { prefijo != "antes" }
    private var apagada: Bool { env["YALA_MASCOTA_OFF"] == "1" }
    private var apagado: [String] { apagada ? ["-mascotaVisible", "NO"] : [] }

    /// Sin carpeta de capturas basta un tema.
    private var temas: [(nombre: String, args: [String])] {
        let oscuro = (nombre: "oscuro", args: [String]())
        let claro = (nombre: "claro", args: ["-userTheme", "1"])
        if env["YALA_TEMA"] == "claro" { return [claro] }
        return carpeta == nil ? [oscuro] : [claro, oscuro]
    }

    private func capturar(_ app: XCUIApplication, _ nombre: String) {
        guard let carpeta else { return }
        Thread.sleep(forTimeInterval: 2)
        let archivo = "\(prefijo)-\(nombre)-\(apagada ? "apagada" : "encendida").png"
        do {
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: carpeta).appendingPathComponent(archivo))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func comprobar(_ app: XCUIApplication, _ id: String, _ donde: String) {
        guard comprueba else { return }
        if apagada {
            XCTAssertFalse(elemento(app, id).exists, "Con la mascota apagada habla en \(donde).")
        } else {
            XCTAssertTrue(elemento(app, id).waitForExistence(timeout: 8), "La Gota no habla en \(donde).")
        }
    }

    private func bajar(_ app: XCUIApplication, hasta id: String, max: Int = 8) {
        let e = elemento(app, id)
        let limite = app.frame.height * 0.72
        var n = 0
        while n < max, !(e.exists && e.frame.maxY < limite) {
            app.swipeUp(velocity: .slow)
            n += 1
        }
    }

    // MARK: - Salud financiera

    func test_saludFinanciera() {
        for tema in temas {
            for estado in ["excedido", "sinpres"] {
                let app = XCUIApplication()
                app.launchForUITest(pro: true, seed: "minimal",
                                    extraArguments: ["-uitest-salud-estado", estado] + tema.args + apagado)
                XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
                let tarjeta = app.buttons["panel_health_compact"]
                XCTAssertTrue(tarjeta.waitForExistence(timeout: 30), "La nota de salud no sale en el Panel.")
                tarjeta.tap()
                XCTAssertTrue(elemento(app, "health_sheet_advice").waitForExistence(timeout: 10))
                capturar(app, "salud-\(estado)-1-\(tema.nombre)")
                if estado == "excedido" {
                    bajar(app, hasta: comprueba && !apagada ? "health_improve_ai" : "health_improve_cut")
                    comprobar(app, "health_improve_gota", "«Para mejorar esta parte»")
                    XCTAssertTrue(elemento(app, "health_improve_ai").exists, "La fila de Yala IA no sale.")
                    capturar(app, "salud-\(estado)-2-\(tema.nombre)")
                }
                app.terminate()
            }
        }
    }

    // MARK: - Dentro de un grupo

    func test_dentroDeUnGrupo() {
        for tema in temas {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups",
                                extraArguments: ["-uitest-seed-group-cuentas-claras"] + tema.args + apagado)
            XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
            abrirGrupo(app, "Viaje a Cusco")
            comprobar(app, "group_mascota_gastos", "Gastos")
            capturar(app, "grupo-gastos-\(tema.nombre)")
            app.buttons["group_detail_tab_balances"].tap()
            comprobar(app, "group_mascota_saldos", "Saldos")
            capturar(app, "grupo-saldos-\(tema.nombre)")
            app.buttons["group_detail_tab_stats"].tap()
            XCTAssertTrue(elemento(app, "group_stats_hero").waitForExistence(timeout: 10))
            comprobar(app, "group_mascota_stats", "Estadísticas del grupo")
            capturar(app, "grupo-estadisticas-\(tema.nombre)")

            // «Cuentas claras» no se duplica: la primera visita la dice ella y la segunda, la Gota de siempre.
            app.navigationBars.buttons.element(boundBy: 0).tap()
            abrirGrupo(app, "Cena saldada")
            app.buttons["group_detail_tab_balances"].tap()
            if comprueba, !apagada {
                XCTAssertTrue(elemento(app, "group_balances_cuentas_claras").waitForExistence(timeout: 8))
                XCTAssertFalse(elemento(app, "group_mascota_saldos").exists, "Dos Gotas con el grupo en cero.")
            }
            capturar(app, "grupo-saldado-1-\(tema.nombre)")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            abrirGrupo(app, "Cena saldada")
            app.buttons["group_detail_tab_balances"].tap()
            comprobar(app, "group_mascota_saldos", "Saldos en cero, segunda visita")
            if comprueba { XCTAssertFalse(elemento(app, "group_balances_cuentas_claras").exists) }
            capturar(app, "grupo-saldado-2-\(tema.nombre)")
            app.terminate()
        }
    }

    private func abrirGrupo(_ app: XCUIApplication, _ nombre: String) {
        let tarjeta = app.descendants(matching: .any).matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", nombre)).firstMatch
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 15), "No sale el grupo «\(nombre)».")
        var n = 0
        while !tarjeta.isHittable, n < 5 {
            app.swipeUp(velocity: .slow)
            n += 1
        }
        tarjeta.tap()
        XCTAssertTrue(app.buttons["group_detail_tab_balances"].waitForExistence(timeout: 10))
    }

    // MARK: - El resumen con IA de Estadísticas

    func test_resumenConIA() {
        for tema in temas {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "realista", deeplink: "statistics", insightsAIConsent: true,
                                statsAIReply: true, extraArguments: tema.args + apagado)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente.")
            app.buttons["detail_chip_tendencias"].tap()
            let vineta = elemento(app, "trends_insight_ai_bullet")
            XCTAssertTrue(vineta.waitForExistence(timeout: 20), "El resumen con IA no salió en Tendencias.")
            bajar(app, hasta: "trends_insight_ai_bullet", max: 14)
            comprobar(app, "trends_ai_gota", "el resumen con IA de Tendencias")
            capturar(app, "ia-tendencias-\(tema.nombre)")

            app.swipeDown(velocity: .slow)
            app.buttons["detail_chip_categorías"].tap()
            XCTAssertTrue(elemento(app, "stats_tab_categories").waitForExistence(timeout: 10))
            let texto = app.staticTexts["Resumen de prueba de la IA."].firstMatch
            XCTAssertTrue(texto.waitForExistence(timeout: 20), "El resumen con IA no salió en Distribución.")
            var n = 0
            while n < 16, !(texto.exists && texto.frame.maxY < app.frame.height * 0.72) {
                app.swipeUp(velocity: .slow)
                n += 1
            }
            comprobar(app, "distribution_ai_gota", "el resumen con IA de Distribución")
            capturar(app, "ia-distribucion-\(tema.nombre)")
            app.terminate()
        }
    }
}
