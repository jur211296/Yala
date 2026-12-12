//
//  CuotasChipRegistroCapturasUITests.swift
//  YalaUITests
//
//  Capturas del chip de cuotas (3B y 2A, 11-dic-2026) para la entrega: Nuevo registro con la Visa y 6 cuotas, y el
//  editor de la Bandeja, en claro y oscuro, con texto normal y AX5. No afirma diseño: deja los adjuntos con el nombre
//  del simulador delante (se corre en el iPhone SE y en el Pro Max). Comprueba solo que el chip está y se ve entero.
//

import XCTest

final class CuotasChipRegistroCapturasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    private var aparato: String {
        ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "iPhone"
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = "\(aparato) · \(nombre)"
        foto.lifetime = .keepAlways
        add(foto)
    }

    private func lanzar(oscuro: Bool, ax5: Bool) -> XCUIApplication {
        XCUIDevice.shared.appearance = oscuro ? .dark : .light
        let app = XCUIApplication()
        let texto = ax5 ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        // El tema de fábrica (Liquid Glass) es oscuro siempre: «Claro» (1) y «Oscuro» (2) se piden a mano.
        let tema = ["-userTheme", oscuro ? "2" : "1"]
        app.launchForUITest(pro: true, seed: "tarjeta-limite",
                            extraArguments: ["-uitest-seed-registro-unificado"] + texto + tema)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    /// Cabe de lado a lado. El alto no se mira: con AX5 en el SE el formulario abre desplazado hacia el monto y el chip
    /// queda arriba, fuera de la vista (se ve al subir).
    private func dentroDeLaPantalla(_ app: XCUIApplication, _ elemento: XCUIElement, _ nombre: String) {
        let ventana = app.windows.firstMatch.frame
        XCTAssertTrue(elemento.frame.minX >= ventana.minX && elemento.frame.maxX <= ventana.maxX,
                      "«\(nombre)» no cabe a lo ancho: \(elemento.frame) en \(ventana).")
    }

    private func recorrer(oscuro: Bool, ax5: Bool) {
        let variante = "\(oscuro ? "oscuro" : "claro") · \(ax5 ? "AX5" : "texto normal")"
        let app = lanzar(oscuro: oscuro, ax5: ax5)

        // Nuevo registro con la Visa y 6 cuotas.
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForExistence(timeout: 15))
        app.openNewRecordFromFAB()
        XCTAssertTrue(app.textFields["new_transaction_note"].waitForExistence(timeout: 10))
        _ = app.openSelectorFirstRow(chip: "new_transaction_account_chip", rowPrefix: "account_selector_row_")
        let visa = app.buttons["account_selector_row_Visa QA"]
        XCTAssertTrue(visa.waitForExistence(timeout: 5))
        visa.tap()
        XCTAssertTrue(visa.waitForNonExistence(timeout: 5))
        let chip = app.buttons["new_transaction_installments_chip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "Con la Visa no sale el chip.")
        dentroDeLaPantalla(app, chip, "chip de cuotas")
        adjuntar(app, "Nuevo registro · 1 cuota · \(variante)")
        // Con AX5 el formulario abre desplazado hacia el monto y el chip puede quedar bajo la barra de arriba: un toque
        // ahí cae en la barra. Solo se toca si está entero debajo de la X.
        let barra = app.buttons["new_transaction_close"].frame.maxY
        if chip.frame.minY > barra {
            chip.tap()
            let listo = app.buttons["cuotas_editor_save"]
            XCTAssertTrue(listo.waitForExistence(timeout: 5), "El chip no abrió el formulario de cuotas.")
            adjuntar(app, "Formulario de cuotas · \(variante)")
            listo.tap()
            XCTAssertTrue(listo.waitForNonExistence(timeout: 5))
            adjuntar(app, "Nuevo registro · 6 cuotas · \(variante)")
        }
        // La Bandeja, solo con texto normal: con AX5 su lista necesita otro recorrido y el tope de pruebas no lo cubre.
        guard !ax5 else { app.terminate(); return }
        app.closeNewTransactionDiscarding()

        // Editor de la Bandeja.
        let bandeja = app.buttons["panel_inbox_button"]
        XCTAssertTrue(bandeja.waitForExistence(timeout: 10))
        bandeja.tap()
        let fila = app.buttons["inbox_draft_row_Almuerzo con el equipo"]
        XCTAssertTrue(fila.waitForExistence(timeout: 10))
        fila.tap()
        let chipBandeja = app.buttons["draft_editor_installments_chip"]
        XCTAssertTrue(chipBandeja.waitForExistence(timeout: 5), "El editor de la Bandeja no tiene el chip.")
        dentroDeLaPantalla(app, chipBandeja, "chip de cuotas de la Bandeja")
        adjuntar(app, "Bandeja · \(variante)")
        app.terminate()
    }

    func test_capturas_claroNormal() { recorrer(oscuro: false, ax5: false) }
    func test_capturas_oscuroNormal() { recorrer(oscuro: true, ax5: false) }
    func test_capturas_claroAX5() { recorrer(oscuro: false, ax5: true) }
    func test_capturas_oscuroAX5() { recorrer(oscuro: true, ax5: true) }
}
