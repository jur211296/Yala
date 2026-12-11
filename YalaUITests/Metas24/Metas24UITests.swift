//
//  Metas24UITests.swift
//  YalaUITests
//
//  Metas 2.4 (lote P06). Dos recorridos que se ven:
//  - Planificación › Metas: crear una meta atada a «Sueldo QA» con 300 al mes y, tras registrar un ingreso de 1,000 en
//    esa cuenta, la meta tiene esos 300 (el reparto es un monto fijo, solo al entrar: decisiones `reparto` y
//    `reparto_cuando`).
//  - Reportes › Flujo de caja: el mes en curso enseña «Para metas» con lo que falta apartar y «Después de tus metas» (decisión
//    `metas_flujo`).
//  Semillas `cuentas-24` (muchas cuentas: la lista del formulario se recorre) y `realista` (historia para el plan).
//

import XCTest

final class Metas24UITests: XCTestCase {

    /// La cuenta a la que se ata la meta: «Sueldo QA» con la semilla `cuentas-24`, «Cuenta Principal» con `realista`.
    private var cuenta = "Sueldo QA"
    private let nombre = "Viaje QA"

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

    private func esperar(_ elemento: XCUIElement, _ mensaje: String, timeout: TimeInterval = 10,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(elemento.waitForExistence(timeout: timeout), mensaje, file: file, line: line)
    }

    private func lanzar(seed: String = "cuentas-24") -> XCUIApplication {
        let app = XCUIApplication()
        // Solo para las capturas a mano: `TEST_RUNNER_METAS_TEMA=1` las saca con el tema Claro. Sin él, el tema de fábrica.
        let tema = ProcessInfo.processInfo.environment["METAS_TEMA"].map { ["-userTheme", $0] } ?? []
        app.launchForUITest(pro: true, seed: seed, deeplink: "scheduledPayments", extraArguments: tema)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func abrirMetas(_ app: XCUIApplication) {
        let chip = app.buttons["planning_chip_goals"]
        esperar(chip, "No está el chip «Metas» de Planificación.")
        // «Metas» es el cuarto chip de una fila desplazable: en un iPhone queda fuera, a la derecha.
        var intentos = 0
        while chip.frame.maxX > app.frame.maxX, intentos < 4 {
            let fila = chip.frame.midY
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * 0.8, dy: fila))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: app.frame.width * 0.2, dy: fila)))
            intentos += 1
        }
        XCTAssertTrue(app.waitForSettledLayout(of: chip), "El chip «Metas» no dejó de moverse.")
        chip.tap()
        XCTAssertTrue(chip.isSelected || app.buttons["metas_empty_add_button"].waitForExistence(timeout: 5)
                      || app.buttons["metas_add_button"].exists, "El toque no abrió «Metas».")
    }

    private func fila(_ app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'metas_row' AND label CONTAINS %@", nombre)).firstMatch
    }

    /// Baja el formulario con arrastres cortos (en una hoja, nunca hacia abajo: eso pregunta si se descarta) hasta dejar
    /// `elemento` en la franja central de la pantalla. La lista de cuentas de la semilla es larga y perezosa.
    private func bajarHasta(_ app: XCUIElement, _ elemento: XCUIElement, file: StaticString = #filePath,
                            line: UInt = #line) {
        var intentos = 0
        while !(elemento.exists && elemento.frame.midY > app.frame.height * 0.2
                && elemento.frame.midY < app.frame.height * 0.6), intentos < 15 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            intentos += 1
        }
        XCTAssertTrue(elemento.exists, "No apareció \(elemento) al bajar el formulario.", file: file, line: line)
    }

    /// Crea «Viaje QA»: objetivo 3,000, atada a «Sueldo QA», sin monto inicial y con 300 al mes.
    private func crearMeta(_ app: XCUIApplication) {
        abrirMetas(app)
        let agregar = app.buttons["metas_empty_add_button"]
        esperar(agregar, "Metas vacío no ofrece «Agregar meta».")
        XCTAssertTrue(app.waitForSettledLayout(of: agregar), "«Nueva meta» no dejó de moverse.")
        adjuntar(app, "metas-vacio")
        agregar.tap()

        // Arriba, el objetivo (teclado numérico, sin Intro) y luego el nombre, cuyo Intro cierra el teclado antes de
        // bajar por la lista de cuentas.
        let objetivo = app.textFields["metas_editor_target"]
        esperar(objetivo, "No se abrió el formulario de la meta.")
        objetivo.tap()
        objetivo.typeText("3000")
        let campoNombre = app.textFields["metas_editor_name"]
        campoNombre.tap()
        campoNombre.typeText(nombre + "\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'metas_editor_account' AND label CONTAINS %@", cuenta)).firstMatch
        bajarHasta(app, fila)
        XCTAssertTrue(app.waitForSettledLayout(of: fila), "La fila de «\(cuenta)» no dejó de moverse.")
        fila.tap()
        XCTAssertTrue(fila.isSelected, "«\(cuenta)» no quedó elegida.")

        let mensual = app.textFields["metas_editor_monthly"]
        bajarHasta(app, mensual)
        XCTAssertTrue(app.waitForSettledLayout(of: mensual), "El monto mensual no dejó de moverse.")
        mensual.tap()
        mensual.typeText("300")

        let guardar = app.buttons["metas_editor_save"]
        esperar(guardar, "Falta «Guardar».")
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con nombre, objetivo y cuenta puestos.")
        adjuntar(app, "editor-lleno")
        guardar.tap()
        esperar(self.fila(app), "La meta no aparece en la lista tras guardar.")
    }

    /// Un ingreso de 1,000 en «Sueldo QA» desde el Panel.
    private func registrarIngreso(_ app: XCUIApplication) {
        app.selectTab(.panel)
        app.openNewRecordFromFAB()
        let monto = app.textFields["new_transaction_amount"]
        esperar(monto, "La hoja de Nuevo registro no abrió.")
        monto.tap()
        monto.typeText("1000")
        app.chooseNewTransactionType("income")
        app.chooseFirstSelectorRow(chip: "new_transaction_account_chip", rowPrefix: "account_selector_row_\(cuenta)")
        app.chooseFirstSelectorRow(chip: "new_transaction_subcategory_chip", rowPrefix: "subcategory_selector_row_")
        let guardar = app.buttons["new_transaction_save"]
        esperar(guardar, "Falta «Guardar» en Nuevo registro.")
        guardar.tap()
        app.dismissTransactionSuccess()
    }

    // MARK: - Metas

    func test_metaAtada_loQueEntraLaLlena() {
        let app = lanzar()
        crearMeta(app)
        let antes = fila(app).label
        XCTAssertFalse(antes.contains("300"), "La meta recién creada ya tiene 300: «\(antes)».")
        adjuntar(app, "meta-creada")

        registrarIngreso(app)
        app.selectTab(.planning)
        abrirMetas(app)
        let despues = fila(app)
        esperar(despues, "La meta no está al volver a Metas.")
        let llena = NSPredicate(format: "label CONTAINS '300'")
        expectation(for: llena, evaluatedWith: despues)
        waitForExpectations(timeout: 10)
        adjuntar(app, "meta-con-lo-que-entro")
    }

    // MARK: - Flujo de caja

    func test_flujoDeCaja_paraMetas_restaLoApartado() {
        // El plan pide historia (al menos un mes de registros): `cuentas-24` no la tiene y `realista` sí.
        cuenta = "Cuenta Principal"
        let app = lanzar(seed: "realista")
        // Sin ingresos tras crearla, el mes en curso aparta los 300 enteros: «Para metas» es lo que falta apartar este
        // mes (`MetasCalculo.paraMetas`), y lo ya repartido ya está en la cuenta.
        crearMeta(app)

        app.openReport("flujoDeCaja")
        esperar(app.descendants(matching: .any)["cashflow_setup_view"].firstMatch, "La vista de Flujo de caja no montó.",
                timeout: 15)
        saltarCoachMark(app)
        let crear = app.buttons["primary_button"]
        esperar(crear, "No apareció «Crear mi plan».")
        crear.tap()
        esperar(app.staticTexts["cashflow_month_title"], "El plan no se creó.", timeout: 15)
        saltarCoachMark(app)

        let linea = app.buttons["cashflow_goals_line"]
        var intentos = 0
        while !linea.exists || linea.frame.maxY > app.frame.height * 0.8, intentos < 12 {
            let desde = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            desde.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
            intentos += 1
        }
        esperar(linea, "El mes no enseña «Para metas».")
        // La fila combina sus textos: «Para metas, −S/ 300.00, Después de tus metas: S/ …».
        XCTAssertTrue(linea.label.contains("300"), "«Para metas» no es lo apartado: «\(linea.label)».")
        XCTAssertTrue(linea.label.contains("Después de tus metas"), "Falta «Después de tus metas»: «\(linea.label)».")
        adjuntar(app, "flujo-para-metas")

        linea.tap()
        esperar(fila(app), "«Para metas» no lleva a la lista de metas.")
    }

    private func saltarCoachMark(_ app: XCUIApplication) {
        let saltar = app.buttons["coach_mark_skip"]
        if saltar.waitForExistence(timeout: 4) {
            saltar.tap()
            _ = saltar.waitForNonExistence(timeout: 5)
        }
    }
}
