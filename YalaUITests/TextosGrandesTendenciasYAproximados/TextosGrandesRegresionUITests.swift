//
//  TextosGrandesRegresionUITests.swift
//  YalaUITests
//
//  Encargo del 29-nov-2026. Cada caso cae con el código de antes:
//  - Tendencias con texto al máximo: la cifra del saldo iba en fila con la variación y se cortaba («S/ 7…70»); ahora la
//    variación va debajo de la cifra.
//  - Detalle de una línea del Flujo de caja con texto al máximo: el mes iba entre las dos flechas y se partía con guion
//    («noviem-bre»); ahora va encima de ellas.
//  - «Categoría ▾» de Registros: al elegir una categoría, la hoja bajaba hasta el final y dejaba la fila de arriba medio
//    tapada por la barra de la hoja; ahora ninguna tarjeta queda cortada por la barra.
//  - Avisos del banco en inglés: el aviso de ejemplo decía «Tu banco · Pagaste USD 25.00…»; ahora va en inglés y la
//    prueba sigue leyendo el importe y el comercio.
//  Seed `minimal` salvo donde hace falta período anterior o un plan de flujo de caja (`realista`). Scheme Yala Dev.
//

import XCTest

final class TextosGrandesRegresionUITests: XCTestCase {
    private let maxText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_tendencias_textoAlMaximo_laVariacionVaDebajoDelSaldo() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "realista", extraArguments: maxText + ["-defaultPeriod", "thisMonth"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.selectTab(.statistics)
        let chip = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "El chip Tendencias no apareció.")
        chip.tap()
        let kpi = app.descendants(matching: .any)["trends_chart_kpi"].firstMatch
        let variation = app.descendants(matching: .any)["trends_chart_variation"].firstMatch
        var drags = 0
        while !(kpi.exists && variation.exists && variation.frame.maxY < app.frame.height * 0.85) && drags < 10 {
            let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.7))
            desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.45)),
                        withVelocity: .slow, thenHoldForDuration: 0.3)
            drags += 1
        }
        XCTAssertTrue(kpi.exists, "No está la cifra de la tarjeta de la gráfica.")
        XCTAssertTrue(variation.exists, "No está la variación (el seed debería tener período anterior).")
        XCTAssertGreaterThanOrEqual(variation.frame.minY, kpi.frame.maxY - 1,
                                    "La variación va al lado de la cifra: kpi \(kpi.frame), variación \(variation.frame).")
        XCTAssertLessThanOrEqual(kpi.frame.maxX, app.frame.maxX, "La cifra se sale por la derecha: \(kpi.frame).")
    }

    func test_detalleDeLinea_textoAlMaximo_elMesVaEncimaDeLasFlechas() {
        let app = XCUIApplication()
        // Reportes no va en la barra de pestañas por defecto.
        let tabs = ["-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"statistics\",\"reports\"]}""#]
        app.launchForUITest(seed: "realista", extraArguments: maxText + tabs)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        TextosGrandesNavegacion.openCashFlowPlan(app)
        TextosGrandesNavegacion.openLine(app, index: 0)
        let month = app.staticTexts["cashflow_detail_month"]
        XCTAssertTrue(month.waitForExistence(timeout: 10), "No está el mes del detalle de línea.")
        let previous = app.buttons["cashflow_detail_previous_month"]
        let next = app.buttons["cashflow_detail_next_month"]
        XCTAssertTrue(previous.exists && next.exists, "Faltan las flechas de mes.")
        XCTAssertLessThanOrEqual(month.frame.maxY, previous.frame.minY + 1,
                                 "El mes sigue entre las flechas: mes \(month.frame), flecha \(previous.frame).")
        XCTAssertLessThanOrEqual(month.frame.maxY, next.frame.minY + 1, "El mes sigue entre las flechas.")
    }

    func test_filtroDeCategorias_alElegir_ningunaTarjetaQuedaCortadaPorLaBarra() {
        let app = XCUIApplication()
        app.launchForUITest(deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let chip = app.descendants(matching: .any)["records_quick_category"].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        let tiles = app.buttons.matching(identifier: "records_quick_category_tile")
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 5), "No se abrió la hoja de categorías.")
        tiles.element(boundBy: 0).tap()

        let subcategories = app.buttons.matching(identifier: "records_quick_subcategory")
        let done = app.buttons["records_quick_category_done"].firstMatch
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline,
              !(subcategories.firstMatch.exists && subcategories.firstMatch.frame.maxY < done.frame.minY) {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        // Que acabe de moverse antes de medir.
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        XCTAssertTrue(subcategories.firstMatch.exists && subcategories.firstMatch.frame.maxY < done.frame.minY,
                      "Elegir una categoría no dejó sus subcategorías a la vista sobre «Listo».")
        let lastSub = subcategories.element(boundBy: subcategories.count - 1)
        XCTAssertLessThanOrEqual(lastSub.frame.maxY, done.frame.minY + 1, "El grupo no quedó entero sobre «Listo».")

        let all = app.buttons["records_quick_category_all"].firstMatch
        let bar = app.navigationBars.containing(.button, identifier: "records_quick_category_all").firstMatch
        let barBottom = bar.exists ? bar.frame.maxY : all.frame.maxY
        for index in 0..<tiles.count {
            let tile = tiles.element(boundBy: index)
            guard tile.exists else { continue }
            let frame = tile.frame
            let cut = frame.minY < barBottom - 1 && frame.maxY > barBottom + 1
            XCTAssertFalse(cut, "La tarjeta \(index) queda cortada por la barra: \(frame), barra hasta \(barBottom).")
        }
    }

    func test_avisoDeEjemplo_enIngles_vaEnIngles_yLaPruebaLoLee() {
        let app = XCUIApplication()
        // Integraciones 2.4 (parte 2): la pantalla de «Otra app» se abre desde el detalle de Avisos de apps, con la app
        // sembrada (`XCUIApplication.bankNoticeSeedArguments`).
        app.launchForUITest(seed: "minimal", appleLanguages: "(en)", appleLocale: "en_US",
                            extraArguments: ["-defaultCurrencyCode", "USD"] + XCUIApplication.bankNoticeSeedArguments("other"))
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        TextosGrandesNavegacion.openBankSample(app, bankID: "bank_notices_bank_other")
        let sample = app.staticTexts["bank_notice_sample"]
        XCTAssertTrue(sample.waitForExistence(timeout: 5), "No está el aviso de ejemplo.")
        XCTAssertTrue(sample.label.contains("You paid USD 25.00 at CAFE CENTRAL"), "No va en inglés: \(sample.label)")
        XCTAssertFalse(sample.label.contains("Pagaste"), "Sigue en español: \(sample.label)")
        app.buttons["bank_notice_test_button"].tap()
        // El texto, no el ícono: la etiqueta lleva el identificador en los dos, y en inglés el primero que salía era el
        // ícono («Text In A Viewfinder»). Rojo de todas las nocturnas hasta el 1-dic-2026.
        let result = app.staticTexts["bank_notice_test_result"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10), "La prueba no dio resultado.")
        XCTAssertTrue(result.label.contains("CAFE CENTRAL") && result.label.contains("25"),
                      "La prueba no leyó el importe y el comercio del ejemplo: \(result.label)")
    }
}
