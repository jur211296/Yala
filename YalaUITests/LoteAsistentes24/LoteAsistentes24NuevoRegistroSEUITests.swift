//
//  LoteAsistentes24NuevoRegistroSEUITests.swift
//  YalaUITests
//
//  Lote de asistentes y Nuevo registro (2.4, 7-dic-2026), arreglo 3: en el iPhone SE con el texto al máximo, la barra de
//  «Guardar» (con la línea de lo que falta encima, 204 pt) tapaba el monto, y arrastrar sobre el monto tocaba la barra en
//  vez de desplazar el formulario. Ahora la línea baja al final del formulario con poco alto y texto de accesibilidad.
//
//  Se mide en el iPhone SE (3.ª gen), pero las aserciones valen en cualquier iPhone: en uno alto el monto tampoco queda
//  tapado. La decisión por tamaño se prueba en `YalaTests/LoteAsistentes24/` (`missingLineGoesInForm`).
//

import XCTest

final class LoteAsistentes24NuevoRegistroSEUITests: XCTestCase {

    private static let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Con el texto al máximo, el monto queda entero por encima de lo que tapa por abajo, y un arrastre que empieza en el
    /// monto desplaza el formulario.
    func test_textoAlMaximo_elMontoNoQuedaTapado_yArrastrarDesdeElMontoDesplaza() {
        let app = abrirNuevoRegistro(extra: Self.ax5)
        let amount = elemento(app, "new_transaction_amount")
        let save = app.buttons["new_transaction_save"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5), "Sin el campo del monto.")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Sin «Guardar».")
        _ = app.waitForSettledLayout(of: amount)
        captura(app, "se-ax5-al-abrir")

        let line = elemento(app, "new_transaction_missing_line")
        let tapaDesde = line.exists ? min(line.frame.minY, save.frame.minY) : save.frame.minY
        XCTAssertLessThanOrEqual(amount.frame.maxY, tapaDesde,
                                 "El monto (\(amount.frame)) queda bajo la barra de «Guardar» (empieza en y \(tapaDesde)).")

        let antes = amount.frame.minY
        let desde = amount.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
        _ = app.waitForSettledLayout(of: amount)
        captura(app, "se-ax5-tras-arrastrar-desde-el-monto")
        XCTAssertLessThan(amount.frame.minY, antes - 20,
                          "Arrastrar desde el monto no desplazó el formulario (de y \(antes) a \(amount.frame.minY)).")
    }

    /// A tamaño normal nada cambia: la línea de lo que falta sigue encima de «Guardar», en su barra.
    func test_textoNormal_laLineaSigueEncimaDeGuardar() {
        let app = abrirNuevoRegistro(extra: [])
        let line = elemento(app, "new_transaction_missing_line")
        let save = app.buttons["new_transaction_save"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "Sin nada escrito, la línea dice lo que falta.")
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Sin «Guardar».")
        _ = app.waitForSettledLayout(of: line)
        captura(app, "se-normal")
        XCTAssertLessThanOrEqual(line.frame.maxY, save.frame.minY + 1, "La línea no está encima de «Guardar».")
        XCTAssertLessThan(save.frame.minY - line.frame.maxY, 40,
                          "La línea se separó de «Guardar» (\(line.frame) · \(save.frame)): ya no va en su barra.")
    }

    // MARK: - Ayudantes

    private func abrirNuevoRegistro(extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal", extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.openNewRecordFromFAB(), "No se abrió «Nuevo registro».")
        // El teclado del monto llega un instante después de abrir; la línea del formulario solo sale sin él.
        if app.keyboards.firstMatch.waitForExistence(timeout: 2) {
            let question = app.staticTexts["new_transaction_amount_question"]
            if question.waitForExistence(timeout: 5) {
                _ = app.waitForSettledLayout(of: question)
                question.tap()
            }
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
        }
        return app
    }

    private func elemento(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = nombre
        shot.lifetime = .keepAlways
        add(shot)
    }
}
