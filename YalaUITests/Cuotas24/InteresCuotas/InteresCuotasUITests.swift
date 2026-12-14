//
//  InteresCuotasUITests.swift
//  YalaUITests
//
//  Compras en cuotas con intereses (card YAL-400). Desde un gasto con tarjeta cuyo corte ya cerró («Supermercado QA» de
//  la semilla `tarjeta-limite`): «Pasar a cuotas» › «Con intereses» › «Cuota del banco». Con la cuota que cobra el banco
//  el formulario dice la TEA que sale; una cuota que no alcanza no deja guardar. Al guardar con «Ya iba en cuotas en el
//  banco», el corte de la primera cuota ya pasó y su interés aparece en Registros como un gasto de la tarjeta.
//

import XCTest

final class InteresCuotasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Adjunta la captura al resultado y, con `TEST_RUNNER_INTERES_CAPTURAS=<carpeta>`, la guarda además ahí en png (para
    /// la evidencia de antes y después).
    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let captura = app.screenshot()
        let foto = XCTAttachment(screenshot: captura)
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
        if let carpeta = ProcessInfo.processInfo.environment["INTERES_CAPTURAS"] {
            let url = URL(fileURLWithPath: carpeta).appendingPathComponent("\(nombre).png")
            do { try captura.pngRepresentation.write(to: url) } catch { print("InteresCuotasUITests: \(error)") }
        }
    }

    private func esperar(_ elemento: XCUIElement, _ mensaje: String, timeout: TimeInterval = 10,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(elemento.waitForExistence(timeout: timeout), mensaje, file: file, line: line)
    }

    /// El detalle abre a media altura y la fila de cuotas queda bajo el pie: se arrastra hasta tenerla encima.
    private func traerSobreElPie(_ app: XCUIApplication, _ elemento: XCUIElement) {
        let pie = app.buttons["transaction_detail_duplicate"]
        esperar(pie, "No está el pie del detalle.")
        for _ in 0..<4 where elemento.frame.maxY > pie.frame.minY - 8 {
            let tipo = app.staticTexts.matching(NSPredicate(format: "label == 'Tipo'")).firstMatch
            let origen = (tipo.exists ? tipo : pie).coordinate(
                withNormalizedOffset: CGVector(dx: 0.5, dy: tipo.exists ? 0.5 : -1.5))
            origen.press(forDuration: 0.05, thenDragTo: origen.withOffset(CGVector(dx: 0, dy: -220)))
        }
        XCTAssertLessThan(elemento.frame.maxY, pie.frame.minY, "«\(elemento.identifier)» sigue bajo el pie del detalle.")
    }

    func test_conLaCuotaDelBanco_saleLaTEA_yElInteresApareceEnRegistros() {
        let app = XCUIApplication()
        let tema = ProcessInfo.processInfo.environment["CUOTAS24_TEMA"].map { ["-userTheme", $0] } ?? []
        app.launchForUITest(seed: "tarjeta-limite", deeplink: "records", extraArguments: tema)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Supermercado QA'")).firstMatch
        esperar(fila, "No está «Supermercado QA» en Registros.", timeout: 15)
        fila.tap()
        let pasar = app.buttons["transaction_detail_convert_installments"]
        esperar(pasar, "El detalle no ofrece «Pasar a cuotas».")
        traerSobreElPie(app, pasar)
        pasar.tap()

        let guardar = app.buttons["cuotas_editor_save"]
        esperar(guardar, "No se abrió el formulario de cuotas.")
        // El corte de la compra ya cerró: por defecto «Ya iba en cuotas en el banco».
        esperar(app.buttons["cuotas_editor_base_ya_iba"], "No sale la pregunta de un corte que ya cerró.")

        let conIntereses = app.switches["cuotas_editor_with_interest"]
        esperar(conIntereses, "No está «Con intereses».")
        conIntereses.switches.firstMatch.tap()
        let desde = app.segmentedControls["cuotas_editor_interest_source"]
        esperar(desde, "Con intereses no sale «TEA | Cuota del banco».")
        desde.buttons.element(boundBy: 1).tap()

        // 1,240.00 en 6 cuotas: sin intereses serían 206.67. Con 90 no alcanza y no deja guardar.
        let cuota = app.textFields["cuotas_editor_bank_installment"]
        esperar(cuota, "No está el campo de la cuota del banco.")
        cuota.tap()
        cuota.typeText("90")
        let resultado = app.staticTexts["cuotas_editor_bank_installment_result"]
        esperar(resultado, "No sale qué da la cuota escrita.")
        XCTAssertTrue(resultado.label.contains("no alcanza"), "Con 90 no dice que no alcanza: «\(resultado.label)».")
        XCTAssertFalse(guardar.isEnabled, "«Guardar» encendido con una cuota que no paga la compra.")

        // Con la cuota del banco, la TEA que sale.
        cuota.typeText(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue + "230")
        let predicado = NSPredicate(format: "label CONTAINS 'TEA'")
        wait(for: [expectation(for: predicado, evaluatedWith: resultado)], timeout: 5)
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con una cuota que da una TEA.")
        adjuntar(app, "formulario-cuota-del-banco")
        guardar.tap()

        esperar(app.buttons["transaction_detail_installments"], "Tras guardar, el detalle no dice que va en cuotas.")
        adjuntar(app, "detalle-en-cuotas")
        app.swipeDown(velocity: .fast)

        let interes = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Supermercado QA' AND label CONTAINS[c] 'inter'"))
            .firstMatch
        esperar(interes, "El interés de la primera cuota no aparece en Registros.", timeout: 15)
        adjuntar(app, "registros-con-el-interes")
    }
}
