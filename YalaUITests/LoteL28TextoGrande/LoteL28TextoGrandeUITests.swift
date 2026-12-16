//
//  LoteL28TextoGrandeUITests.swift
//  YalaUITests
//
//  Lote L28 «Texto grande y VoiceOver» (15-dic-2026): los botones se alcanzan con el texto al máximo y VoiceOver oye la
//  cifra. Los fallos se midieron en el iPhone SE (3.ª gen); las aserciones valen en cualquier iPhone.
//

import XCTest

final class LoteL28TextoGrandeUITests: XCTestCase {

    private static let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func dentro(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons[id].firstMatch
        XCTAssertTrue(boton.waitForExistence(timeout: 10), "No está «\(id)».", file: file, line: line)
        _ = app.waitForSettledLayout(of: boton)
        let ventana = app.windows.firstMatch.frame
        XCTAssertTrue(ventana.contains(boton.frame), "«\(id)» no se ve entero: \(boton.frame) en \(ventana).",
                      file: file, line: line)
    }

    /// YAL-79: los dos botones se alcanzan (a la vista o desplazando) con el texto al máximo.
    func test_datosViejosEnICloud_losDosBotonesSeAlcanzan() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "minimal", fakeAttestSupport: true, pendingICloudWipe: true, extraArguments: Self.ax5)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        LoteL28Navegacion.abreDatosViejos(app)
        for id in ["late_icloud_armed_finish_confirm_destructive", "late_icloud_armed_finish_confirm_primary"] {
            LoteL28Navegacion.desplaza(app, hasta: app.buttons[id].firstMatch)
            dentro(app, id)
        }
        // Se queda como estaba: este caso no borra nada.
        app.buttons["late_icloud_armed_finish_confirm_primary"].firstMatch.tap()
        XCTAssertTrue(app.buttons["late_icloud_armed_finish_confirm_primary"].waitForNonExistence(timeout: 5))
    }

    /// YAL-103: escuchando a media altura, «Cancelar» y «Listo» se ven enteros sin desplazar.
    func test_vozAMediaAltura_cancelarYListoEnteros() {
        let app = XCUIApplication()
        LoteL28Navegacion.abreVoz(app)
        dentro(app, "voice_cancel")
        dentro(app, "voice_done")
    }

    /// YAL-83: en cada paso de la guía, la tarjeta deja a la vista «Omitir» y «Siguiente» con el texto al máximo.
    func test_guia_botonesALaVistaEnCadaPaso() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", extraArguments: Self.ax5)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        LoteL28Navegacion.abreGuiaDelFlujo(app)
        for paso in 1...3 {
            let avance = app.staticTexts["coach_mark_progress"]
            let esPaso = NSPredicate(format: "label BEGINSWITH %@", "\(paso)")
            expectation(for: esPaso, evaluatedWith: avance)
            waitForExpectations(timeout: 10)
            dentro(app, "coach_mark_skip")
            dentro(app, "coach_mark_primary")
            // Y entre las barras: la tarjeta pasaba por debajo de la de arriba ya con XXL.
            let barra = app.navigationBars.firstMatch.frame.maxY
            XCTAssertGreaterThanOrEqual(avance.frame.minY, barra, "Paso \(paso): la tarjeta se mete bajo la barra.")
            app.buttons["coach_mark_primary"].tap()
        }
        XCTAssertTrue(app.buttons["coach_mark_primary"].waitForNonExistence(timeout: 10), "La guía no terminó.")
    }

    /// YAL-83: la bienvenida a Pro deja «Comenzar» a la vista con el texto al máximo.
    func test_exitoPro_comenzarALaVista() {
        let app = XCUIApplication()
        LoteL28Navegacion.compraDesdeLaVoz(app, extra: Self.ax5)
        dentro(app, "subscription_success_continue")
    }

    /// YAL-82: «¿Cuánto recibes al mes?» dice la cifra además de la pregunta.
    func test_ingresoDelFlujo_voiceOverOyeLaCifra() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        app.openReport("flujoDeCaja")
        let ingreso = app.buttons["cashflow_setup_income_amount"]
        LoteL28Navegacion.desplaza(app, hasta: ingreso)
        XCTAssertTrue(ingreso.waitForExistence(timeout: 10), "Sin ingresos, el armado no pregunta cuánto recibes.")
        XCTAssertTrue((ingreso.value as? String ?? "").contains("S/"),
                      "VoiceOver lee «\(ingreso.label)» sin la cifra: value=\(String(describing: ingreso.value)).")
    }
}
