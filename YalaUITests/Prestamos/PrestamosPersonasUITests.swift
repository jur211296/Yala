//
//  PrestamosPersonasUITests.swift
//  YalaUITests
//
//  Préstamos con personas (2.4): desde la ficha de Diego, «Le presté» S/ 500 deja el préstamo con su desglose junto al
//  gasto sin grupo (42.50) y la barra al 0 %; un abono de 150 la deja al 30 %; la tarjeta de Personas lleva la marca
//  «Préstamo». «Me prestó» abre su propia hoja.
//
//  Semilla: `grupos` + `-uitest-seed-person-loans` (Diego, persona sin grupo, te debe 42.50 de un almuerzo).
//

import XCTest

final class PrestamosPersonasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, seed: "grupos", deeplink: "groups",
                            extraArguments: ["-uitest-seed-person-loans"])
        XCTAssertTrue(app.waitForUITestReady())
        return app
    }

    private func diegoCard(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'compartido_person_card' AND label BEGINSWITH 'Diego,'"))
            .firstMatch
    }

    /// Chip Personas → tarjeta de Diego → su detalle, ya cargado.
    private func openDiego(_ app: XCUIApplication) {
        let peopleChip = app.buttons["compartido_chip_personas"]
        XCTAssertTrue(peopleChip.waitForExistence(timeout: 15), "Faltan los chips de Compartido.")
        peopleChip.tap()
        let diego = diegoCard(app)
        // La lista monta solo lo visible: Diego (42.50) puede quedar bajo el pliegue.
        var tries = 0
        while !diego.waitForExistence(timeout: tries == 0 ? 10 : 2), tries < 6 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        XCTAssertTrue(diego.exists, "No sale la tarjeta de Diego.")
        diego.tap()
        let ready = app.descendants(matching: .any)["compartido_person_detail_ready"]
        XCTAssertTrue(ready.waitForExistence(timeout: 15), "El detalle de Diego no terminó de cargar.")
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func test_lePreste_thenPartialRepayment_showsBreakdownBarAndCardMark() {
        let app = launch()
        openDiego(app)

        let lePreste = app.buttons["prestamos_le_preste"]
        XCTAssertTrue(lePreste.waitForExistence(timeout: 10), "Falta «Le presté» en la ficha.")
        XCTAssertTrue(app.buttons["prestamos_me_presto"].exists, "Falta «Me prestó» en la ficha.")
        lePreste.tap()

        let monto = app.textFields["prestamo_alta_monto"]
        XCTAssertTrue(monto.waitForExistence(timeout: 10), "No se abrió el alta del préstamo.")
        monto.tap()
        monto.typeText("500")
        let guardar = element(app, "prestamo_alta_guardar")
        XCTAssertTrue(guardar.waitForExistence(timeout: 5))
        // «Guardar» va en la barra de abajo, que sube con el teclado: se toca con la barra quieta.
        XCTAssertTrue(app.waitForSettledLayout(of: guardar), "«Guardar» no dejó de moverse.")
        guardar.tap()
        XCTAssertTrue(monto.waitForNonExistence(timeout: 10), "La hoja del alta no se cerró al guardar.")

        // Desglose: el préstamo (500.00) y el resto sin grupo (42.50); barra al 0 %.
        let desglose = element(app, "prestamos_desglose")
        XCTAssertTrue(desglose.waitForExistence(timeout: 10), "Falta el desglose del saldo.")
        XCTAssertTrue(desglose.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '500.00'")).firstMatch.exists, "El desglose no trae el préstamo.")
        XCTAssertTrue(desglose.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '42.50'")).firstMatch.exists, "El desglose no trae el resto.")
        let barra = element(app, "prestamos_barra")
        XCTAssertTrue(barra.waitForExistence(timeout: 5))
        XCTAssertEqual(barra.value as? String, "0%", "Sin abonos, la barra va al 0 %.")

        // Abono de una parte: 150.
        let abono = app.buttons["prestamos_abono"]
        XCTAssertTrue(abono.waitForExistence(timeout: 5), "Falta «Registrar abono».")
        abono.tap()
        let alcance = element(app, "prestamo_abono_alcance")
        XCTAssertTrue(alcance.waitForExistence(timeout: 10), "No se abrió la hoja del abono.")
        alcance.buttons.element(boundBy: 1).tap()
        let parte = app.textFields["prestamo_abono_monto"]
        XCTAssertTrue(parte.waitForExistence(timeout: 5), "«Una parte» no pide el monto.")
        parte.tap()
        parte.typeText("150")
        let despues = element(app, "prestamo_abono_despues")
        XCTAssertTrue(despues.waitForExistence(timeout: 5))
        XCTAssertTrue(despues.label.contains("350.00"), "Tras el abono deberían quedar 350.00: \(despues.label)")
        let apuntar = element(app, "prestamo_abono_apuntar")
        XCTAssertTrue(app.waitForSettledLayout(of: apuntar), "«Apuntar abono» no dejó de moverse.")
        apuntar.tap()
        XCTAssertTrue(alcance.waitForNonExistence(timeout: 10), "La hoja del abono no se cerró.")

        XCTAssertTrue(element(app, "prestamos_abonado").waitForExistence(timeout: 10), "Falta «Abonó 150 de 500».")
        XCTAssertEqual(element(app, "prestamos_barra").value as? String, "30%", "Con 150 de 500, la barra va al 30 %.")

        // La tarjeta de Personas lleva la marca «Préstamo» (la tarjeta combina sus textos en su etiqueta).
        app.buttons["compartido_person_detail_back"].tap()
        let card = diegoCard(app)
        var back = 0
        while !card.waitForExistence(timeout: back == 0 ? 10 : 2), back < 6 {
            app.swipeUp(velocity: .slow)
            back += 1
        }
        XCTAssertTrue(card.exists, "No se volvió a la lista de Personas.")
        XCTAssertTrue(card.label.contains("Préstamo"), "La tarjeta de Diego no lleva la marca: \(card.label)")
    }

    func test_mePresto_opensItsOwnSheet() {
        let app = launch()
        openDiego(app)
        let mePresto = app.buttons["prestamos_me_presto"]
        XCTAssertTrue(mePresto.waitForExistence(timeout: 10), "Falta «Me prestó» en la ficha.")
        mePresto.tap()
        XCTAssertTrue(app.textFields["prestamo_alta_monto"].waitForExistence(timeout: 10),
                      "«Me prestó» no abrió el alta.")
    }
}
