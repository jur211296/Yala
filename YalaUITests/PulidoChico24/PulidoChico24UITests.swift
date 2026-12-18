//
//  PulidoChico24UITests.swift
//  YalaUITests
//
//  Pulido chico de 2.4:
//  - YAL-133: en Planificación, el chip elegido queda dentro de la pantalla, y con la fila al principio se nota que hay más.
//    Se corre en el iPhone 17 Pro y en el iPhone SE (con texto XXL es donde el borde caía justo entre dos chips).
//  - YAL-125: a AX5, las cuatro filas de «Así se forma tu saldo» llevan el importe debajo de su etiqueta y se leen enteras.
//

import XCTest

final class PulidoChico24UITests: XCTestCase {

    private static let xxl = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXL"]
    private static let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    private static let chips = ["budgets", "scheduledPayments", "installments", "goals"]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    // MARK: - YAL-133

    func test_planificacion_elChipElegidoQuedaALaVista() {
        recorrerChips(texto: [], nombre: "normal")
    }

    func test_planificacion_conTextoXXL_elChipElegidoQuedaALaVista_ySeNotaQueHayMas() {
        recorrerChips(texto: Self.xxl, nombre: "xxl")
    }

    private func recorrerChips(texto: [String], nombre: String) {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: texto)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.selectTab(.planning)
        let primero = app.buttons["planning_chip_budgets"]
        XCTAssertTrue(primero.waitForExistence(timeout: 10), "No está la fila de chips de Planificación.")
        XCTAssertTrue(app.waitForSettledLayout(of: primero), "La fila de chips no se quedó quieta.")
        adjuntar(app, "chips-\(nombre)-presupuestos")

        // Con la fila al principio, el borde de la pantalla corta un chip: es lo que dice que hay más.
        let ancho = app.windows.firstMatch.frame.width
        let cortado = Self.chips.contains { id in
            let marco = app.buttons["planning_chip_\(id)"].frame
            return marco.minX + 12 < ancho && marco.maxX - 12 > ancho
        }
        XCTAssertTrue(cortado, "Ningún chip asoma cortado: no se nota que hay más.")

        // De ida y de vuelta: cada chip se toca desde su vecino, que siempre asoma.
        for id in Self.chips.dropFirst() + Self.chips.dropLast().reversed() {
            elegir(app, id)
            if id == "goals" { adjuntar(app, "chips-\(nombre)-metas") }
        }
    }

    private func elegir(_ app: XCUIApplication, _ id: String) {
        let chip = app.buttons["planning_chip_\(id)"]
        let ventana = app.windows.firstMatch.frame
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "No está el chip «\(id)».")
        // Se toca en el trozo que se ve, como lo haría la persona.
        let visible = chip.frame.intersection(ventana)
        XCTAssertGreaterThan(visible.width, 12, "Del chip «\(id)» no asoma nada que tocar: \(chip.frame).")
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: visible.midX, dy: visible.midY)).tap()
        let elegido = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: chip)
        wait(for: [elegido], timeout: 5)
        XCTAssertTrue(app.waitForSettledLayout(of: chip), "El chip «\(id)» no se quedó quieto.")
        let marco = chip.frame
        XCTAssertTrue(marco.minX >= ventana.minX && marco.maxX <= ventana.maxX,
                      "El chip elegido «\(id)» queda fuera de la pantalla: \(marco) en \(ventana).")
    }

    // MARK: - YAL-125

    func test_hojaDeLaCuenta_conElTextoMasGrande_lasFilasDelSaldoSeLeenEnteras() {
        let bloque = abrirBloqueDelSaldo(texto: Self.ax5, nombre: "ax5")
        // Lado a lado, las cuatro filas a AX5 miden unos 300 pt; con el importe debajo, más de 450.
        XCTAssertGreaterThan(bloque.height, 450, "El importe sigue al lado de la etiqueta: \(bloque).")
    }

    /// El control: a tamaño normal cada fila sigue siendo una línea.
    func test_hojaDeLaCuenta_aTamanoNormal_lasFilasDelSaldoSonUnaLinea() {
        let bloque = abrirBloqueDelSaldo(texto: [], nombre: "normal")
        XCTAssertLessThan(bloque.height, 200, "A tamaño normal las filas se apilaron: \(bloque).")
    }

    private func abrirBloqueDelSaldo(texto: [String], nombre: String) -> CGRect {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: texto)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        let cuentas = app.buttons["profile_accounts"]
        bajar(app, hasta: cuentas)
        cuentas.tap()
        let fila = app.buttons["accounts_row_Cuenta Principal"]
        bajar(app, hasta: fila)
        fila.tap()
        XCTAssertTrue(app.buttons["account_detail_close"].waitForExistence(timeout: 10), "No se abrió la hoja de la cuenta.")
        let bloque = app.descendants(matching: .any)["account_detail_equation"].firstMatch
        XCTAssertTrue(bloque.waitForExistence(timeout: 10), "No está «Así se forma tu saldo».")
        adjuntar(app, "cuenta-\(nombre)-0")
        for paso in 1...3 where bloque.frame.maxY > app.windows.firstMatch.frame.maxY - 20 {
            app.swipeUp(velocity: .slow)
            _ = app.waitForSettledLayout(of: bloque)
            adjuntar(app, "cuenta-\(nombre)-\(paso)")
        }
        return bloque.frame
    }

    private func bajar(_ app: XCUIApplication, hasta elemento: XCUIElement) {
        let alto = app.windows.firstMatch.frame.height
        var intentos = 0
        while !(elemento.exists && elemento.frame.midY < alto * 0.85), intentos < 10 {
            app.swipeUp(velocity: .slow)
            intentos += 1
        }
        XCTAssertTrue(elemento.waitForExistence(timeout: 5), "No apareció \(elemento).")
        _ = app.waitForSettledLayout(of: elemento)
    }
}
