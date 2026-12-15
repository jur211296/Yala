//
//  PresupuestosIAAvisosUITests.swift
//  YalaUITests
//
//  Presupuestos y avisos con IA 2.4, lote 3: la tarjeta de la IA con «Usar» y «Ahora no», «Presupuestos para ti» con
//  «Crear 2 y ajustar 1» (y con un mes, vacío, error y sin Pro), el interruptor de avisos inteligentes y el aviso en
//  Bandeja › Avisos. Datos inventados por `PresupuestosIASiembra` (`-uitest-presupuestos-ia <escenario>`), IA simulada.
//

import XCTest

final class PresupuestosIAAvisosUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func lanzar(_ escenario: String, pro: Bool = true, deeplink: String = "budgets") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: pro, seed: nil, deeplink: deeplink,
                            extraArguments: ["-uitest-presupuestos-ia", escenario, "-uitest-insights-ai-consent"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        return app
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func abrirParaTi(_ app: XCUIApplication) {
        let entrada = app.buttons["presupuestosIA_paraTi_entrada"].firstMatch
        XCTAssertTrue(entrada.waitForExistence(timeout: 15), "No sale la entrada «Presupuestos para ti».")
        entrada.tap()
    }

    private func abrirPresupuesto(_ app: XCUIApplication) {
        let fila = app.buttons["budget_row_Comida fuera"].firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 15), "No sale el presupuesto sembrado.")
        fila.tap()
        XCTAssertTrue(elemento(app, "budget_detail").waitForExistence(timeout: 10), "No abrió el detalle.")
    }

    // MARK: - Tarjeta del detalle

    /// Pro: «Te propongo S/ 1,050.00» con su porqué; «Usar» cambia el límite y lo dice.
    func test_tarjeta_usar() {
        let app = lanzar("sugerencia")
        abrirPresupuesto(app)
        let usar = app.buttons["presupuestosIA_usar"].firstMatch
        XCTAssertTrue(usar.waitForExistence(timeout: 15), "No sale la sugerencia de la IA.")
        XCTAssertTrue(usar.label.contains("1,050.00"), "«Usar» no dice la cifra: \(usar.label)")
        XCTAssertTrue(app.buttons["presupuestosIA_ahoraNo"].exists)
        usar.tap()
        XCTAssertTrue(elemento(app, "presupuestosIA_resultado").waitForExistence(timeout: 5), "«Usar» no dijo nada.")
        XCTAssertFalse(app.buttons["presupuestosIA_usar"].exists, "La sugerencia sigue tras usarla.")
    }

    /// «Ahora no»: la tarjeta se va y dice hasta cuándo; el límite no cambia.
    func test_tarjeta_ahoraNo() {
        let app = lanzar("sugerencia")
        abrirPresupuesto(app)
        let ahoraNo = app.buttons["presupuestosIA_ahoraNo"].firstMatch
        XCTAssertTrue(ahoraNo.waitForExistence(timeout: 15), "No sale «Ahora no».")
        ahoraNo.tap()
        let resultado = elemento(app, "presupuestosIA_resultado")
        XCTAssertTrue(resultado.waitForExistence(timeout: 5), "«Ahora no» no dijo hasta cuándo.")
        XCTAssertFalse(app.buttons["presupuestosIA_usar"].exists)
    }

    /// Sin Pro: «Ajusta el límite a lo real» calculado y la línea hacia Pro, sin la tarjeta de la IA.
    func test_tarjeta_sinPro() {
        let app = lanzar("sin-pro", pro: false)
        abrirPresupuesto(app)
        XCTAssertTrue(elemento(app, "presupuestosIA_calculo").waitForExistence(timeout: 15), "Sin Pro no sale el cálculo.")
        XCTAssertTrue(app.buttons["presupuestosIA_pro"].exists, "Sin Pro no sale la línea hacia Pro.")
        XCTAssertFalse(app.buttons["presupuestosIA_usar"].exists, "Sin Pro salió la sugerencia de la IA.")
    }

    /// La IA falla (tarea aún sin desplegar): se dice y no se rompe nada.
    func test_tarjeta_errorDeIA() {
        let app = lanzar("error-ia")
        abrirPresupuesto(app)
        XCTAssertTrue(elemento(app, "presupuestosIA_noDisponible").waitForExistence(timeout: 15),
                      "Con la IA caída no dice «aún no disponible».")
        XCTAssertTrue(app.buttons["presupuestosIA_reintentar"].exists)
    }

    // MARK: - Presupuestos para ti

    /// Dos presupuestos nuevos y un ajuste, todos marcados: «Crear 2 y ajustar 1»; aplicarlo deja la confirmación.
    func test_paraTi_crearDosYAjustarUno() {
        let app = lanzar("para-ti")
        abrirParaTi(app)
        let aplicar = app.buttons["presupuestosIA_paraTi_aplicar"].firstMatch
        XCTAssertTrue(aplicar.waitForExistence(timeout: 15), "No sale el botón de aplicar.")
        XCTAssertEqual(app.buttons.matching(identifier: "presupuestosIA_paraTi_fila_nuevo").count, 2)
        XCTAssertEqual(app.buttons.matching(identifier: "presupuestosIA_paraTi_fila_ajuste").count, 1)
        XCTAssertTrue(aplicar.label.contains("2") && aplicar.label.contains("1"), "El botón dice: \(aplicar.label)")
        // Desmarcar el ajuste cambia el botón.
        app.buttons["presupuestosIA_paraTi_fila_ajuste"].firstMatch.tap()
        XCTAssertFalse(aplicar.label.contains("1"), "Desmarcar no cambió el botón: \(aplicar.label)")
        app.buttons["presupuestosIA_paraTi_fila_ajuste"].firstMatch.tap()
        aplicar.tap()
        XCTAssertTrue(elemento(app, "presupuestosIA_paraTi_listo").waitForExistence(timeout: 5), "No dijo «Listo».")
    }

    /// Con un mes de historia: solo presupuestos nuevos, y lo explica.
    func test_paraTi_unMes() {
        let app = lanzar("un-mes")
        abrirParaTi(app)
        XCTAssertTrue(elemento(app, "presupuestosIA_paraTi_unMes").waitForExistence(timeout: 15), "No explica el mes.")
        XCTAssertEqual(app.buttons.matching(identifier: "presupuestosIA_paraTi_fila_ajuste").count, 0)
        XCTAssertGreaterThan(app.buttons.matching(identifier: "presupuestosIA_paraTi_fila_nuevo").count, 0)
    }

    /// Sin un mes completo: el vacío explicado.
    func test_paraTi_vacio() {
        let app = lanzar("vacio")
        abrirParaTi(app)
        XCTAssertTrue(elemento(app, "presupuestosIA_paraTi_vacio").waitForExistence(timeout: 15), "No sale el vacío.")
        XCTAssertFalse(app.buttons["presupuestosIA_paraTi_aplicar"].exists)
    }

    /// Sin Pro: la línea hacia Pro, sin lista.
    func test_paraTi_sinPro() {
        let app = lanzar("sin-pro", pro: false)
        abrirParaTi(app)
        XCTAssertTrue(elemento(app, "presupuestosIA_paraTi_pro").waitForExistence(timeout: 15), "Sin Pro no sale la línea.")
        XCTAssertFalse(app.buttons["presupuestosIA_paraTi_aplicar"].exists)
    }

    // MARK: - Ajustes y Bandeja

    /// Perfil › Notificaciones: «Avisos inteligentes» bajo «Presupuestos», apagado de fábrica, y se enciende.
    func test_ajustes_interruptorDeAvisosInteligentes() {
        let app = lanzar("sugerencia", deeplink: "budgets")
        _ = app.openProfile()
        app.openSettingsSection("profile_notifications")
        let presupuesto = app.switches["avisos24_presupuesto"].firstMatch
        let inteligentes = app.switches["presupuestosIA_avisosInteligentes"].firstMatch
        for _ in 0..<8 where !(inteligentes.exists && inteligentes.isHittable) { app.swipeUp() }
        XCTAssertTrue(inteligentes.waitForExistence(timeout: 10), "No sale «Avisos inteligentes».")
        if (presupuesto.value as? String) != "1" {
            let s = presupuesto.switches.firstMatch
            (s.exists ? s : presupuesto).tap()
        }
        XCTAssertEqual(inteligentes.value as? String, "0", "De fábrica tenía que estar apagado.")
        let s = inteligentes.switches.firstMatch
        (s.exists ? s : inteligentes).tap()
        XCTAssertEqual(inteligentes.value as? String, "1", "No se encendió.")
    }

    /// El aviso «a punto de pasarte» en Bandeja › Avisos, con su texto.
    func test_bandeja_avisoAPunto() {
        let app = lanzar("sugerencia", deeplink: "inbox")
        // Desde el 14-dic-2026 los avisos viven en su chip de la Bandeja, no arriba de Pendientes.
        let chip = app.buttons["inbox_filter_avisos"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No sale el chip Avisos en la Bandeja.")
        chip.tap()
        let tarjeta = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Comida fuera'")).firstMatch
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 15), "No sale el aviso en Bandeja › Avisos.")
    }
}
