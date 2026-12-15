//
//  MascotaGruposCapturasUITests.swift
//  YalaUITests
//
//  Mascota Yala IA en Grupos (pieza 3, card YAL-449): capturas de los cuatro lugares (presentación de Grupos, grupo
//  creado, total de Compartido con deudas y grupo saldado), en claro y en oscuro, con datos sembrados. Con
//  `-mascotaVisible NO` salen las del «antes» (la mascota apagada deja la pantalla de siempre). Además fija lo que se
//  ve: la frase del total sale con deudas y respeta «Ocultar montos», y «Cuentas claras» sale una sola vez por saldo.
//  Las capturas van a `YALA_CAPTURES` si está puesta.
//

import XCTest

final class MascotaGruposCapturasUITests: XCTestCase {

    private let variants: [(name: String, args: [String])] = [("oscuro", []), ("claro", ["-userTheme", "1"])]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var mascotaApagada: Bool { ProcessInfo.processInfo.environment["YALA_MASCOTA_OFF"] == "1" }
    private var extra: [String] { mascotaApagada ? ["-mascotaVisible", "NO"] : [] }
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

    /// Punto 19 · presentación de Grupos.
    func test_19_presentacion() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(deeplink: "groups", groupsEducativo: true, extraArguments: variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady(timeout: 90))
            XCTAssertTrue(app.buttons["groups_onboarding_close"].waitForExistence(timeout: 15))
            XCTAssertEqual(any(app, "groups_onboarding_mascota").waitForExistence(timeout: 3), !mascotaApagada)
            capture(app, "19-presentacion-\(variant.name)")
            app.terminate()
        }
    }

    /// Punto 20 · grupo creado e invitar.
    func test_20_grupoCreado() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", groupCreatedSheet: true,
                                extraArguments: variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady())
            XCTAssertTrue(any(app, "group_created_title").waitForExistence(timeout: 15))
            capture(app, "20-grupo-creado-\(variant.name)")
            app.terminate()
        }
    }

    /// Punto 21 · el total de Compartido con deudas, y con «Ocultar montos».
    func test_21_totalDeCompartido() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups",
                                extraArguments: ["-uitest-seed-group-cross-debts"] + variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady())
            XCTAssertTrue(any(app, "group_card").waitForExistence(timeout: 15))
            let frase = any(app, "groups_mascota_frase")
            XCTAssertEqual(frase.waitForExistence(timeout: 5), !mascotaApagada)
            capture(app, "21-total-compartido-\(variant.name)")
            app.terminate()
        }
        guard !mascotaApagada else { return }
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups",
                            extraArguments: ["-uitest-seed-group-cross-debts", "-panelAmountsHidden", "YES"])
        XCTAssertTrue(app.waitForUITestReady())
        let frase = any(app, "groups_mascota_frase")
        XCTAssertTrue(frase.waitForExistence(timeout: 15))
        XCTAssertNil(frase.label.rangeOfCharacter(from: .decimalDigits), "Con «Ocultar montos» la frase dijo una cifra: \(frase.label)")
        capture(app, "21-total-compartido-montos-ocultos")
        app.terminate()
    }

    /// Punto 22 · grupo saldado («Cena saldada», `-uitest-seed-group-cuentas-claras`): «Cuentas claras» la primera vez, y no la segunda.
    func test_22_cuentasClaras() {
        for (n, variant) in variants.enumerated() {
            let app = XCUIApplication()
            app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups",
                                extraArguments: ["-uitest-seed-group-cuentas-claras"] + variant.args + extra)
            XCTAssertTrue(app.waitForUITestReady())
            let card = app.descendants(matching: .any).matching(identifier: "group_card")
                .matching(NSPredicate(format: "label BEGINSWITH %@", "Cena saldada")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 15))
            card.tap()
            let saldos = app.buttons["group_detail_tab_balances"]
            XCTAssertTrue(saldos.waitForExistence(timeout: 10))
            saldos.tap()
            let linea = any(app, "group_balances_cuentas_claras")
            let salio = linea.waitForExistence(timeout: 8)
            capture(app, "22-cuentas-claras-\(variant.name)")
            XCTAssertEqual(salio, !mascotaApagada)
            if n == 0, !mascotaApagada {
                // Segunda visita al mismo saldo: ya no lo dice.
                app.navigationBars.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(card.waitForExistence(timeout: 10))
                card.tap()
                XCTAssertTrue(saldos.waitForExistence(timeout: 10))
                saldos.tap()
                XCTAssertFalse(linea.waitForExistence(timeout: 4), "«Cuentas claras» salió dos veces para el mismo saldo.")
                capture(app, "22-cuentas-claras-segunda-visita")
            }
            app.terminate()
        }
    }
}
