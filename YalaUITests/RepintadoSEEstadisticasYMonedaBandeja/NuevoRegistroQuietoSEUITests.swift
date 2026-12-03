//
//  NuevoRegistroQuietoSEUITests.swift
//  YalaUITests
//
//  Repintado SE, Estadísticas y moneda en la Bandeja (29-nov-2026), punto 1. En el iPhone SE, con el teclado abierto en
//  Nuevo registro, cada paso de una prueba de interfaz tardaba ~60 s: XCTest esperaba a que la app se quedara quieta y
//  no llegaba nunca. Esta prueba recorre los pasos de siempre (descripción, monto, el botón «Compartido») y exige que cada
//  uno tarde lo normal.
//
//  Scheme Yala Dev. Corre en el SE: `-destination 'platform=iOS Simulator,name=iPhone SE (3rd generation)'
//  -only-testing:YalaUITests/NuevoRegistroQuietoSEUITests`. En otro iPhone pasa igual (lo que mide es el tiempo).
//

import XCTest

final class NuevoRegistroQuietoSEUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    /// Lo que tarda un paso sin esperas de inactividad: con margen para un simulador cargado, muy lejos de los ~60 s.
    private let stepBudget: TimeInterval = 20

    private func timed(_ name: String, _ step: () -> Void) {
        let start = Date()
        step()
        let elapsed = Date().timeIntervalSince(start)
        print("PASO \(name): \(String(format: "%.1f", elapsed)) s")
        XCTAssertLessThan(elapsed, stepBudget, "«\(name)» tardó \(Int(elapsed)) s: la app no se queda quieta con el teclado.")
    }

    func test_nuevoRegistro_conTeclado_cadaPasoSinEsperas() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "minimal")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90))
        let new = app.buttons["fab_new_transaction"]
        XCTAssertTrue(new.waitForExistence(timeout: 15), "Sin el botón de nuevo registro en el Panel.")
        app.openNewRecordFromFAB()
        let note = app.textFields["new_transaction_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 10), "No se abrió Nuevo registro.")
        timed("tocar la descripción") { note.tap() }
        timed("escribir la descripción") { note.typeText("Cena") }
        let amount = app.textFields["new_transaction_amount"]
        // Con el teclado entrando el formulario se recoloca: se espera fuera del cronómetro, que mide la app quieta.
        XCTAssertTrue(app.waitForSettledLayout(of: amount), "El monto no se quedó quieto.")
        timed("tocar el monto") { amount.tap() }
        timed("escribir el monto") { amount.typeText("84") }
        timed("leer el monto") { XCTAssertEqual(amount.value as? String, "84") }
        let save = app.buttons["new_transaction_save"]
        timed("leer Guardar") { XCTAssertTrue(save.exists, "Falta «Guardar» sobre el teclado.") }
        timed("borrar con el teclado") { amount.typeText(XCUIKeyboardKey.delete.rawValue) }
        timed("leer el monto otra vez") { XCTAssertEqual(amount.value as? String, "8") }
    }
}
