//
//  TopPrimaryActionUITests.swift
//  YalaUITests
//
//  Encargo «Fluidez del scroll» (Jürgen, 2-dic-2026): el «+» ya no depende de que un botón de arriba se vaya con el
//  scroll (card kzhe), que repintaba la página entera cada vez que el botón entraba o salía de la vista. En Panel,
//  Estadísticas y Registros el «+» está siempre; en Presupuestos (y Pagos) queda solo la fila de arriba, sin flotante.
//
//  Cada caso afirma las dos mitades: arriba y tras bajar. Seed `realista` y Pro: hace falta contenido para desplazar y
//  que el límite de presupuestos no salte.
//

import XCTest

final class TopPrimaryActionUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Baja unas pantallas y devuelve si `floating` sigue alcanzable, ya quieto.
    private func floatingStaysAfterScrolling(_ app: XCUIApplication, floating: XCUIElement, swipes: Int = 4) -> Bool {
        for _ in 0..<swipes { app.swipeUp() }
        return floating.waitForHittable(timeout: 5)
    }

    /// Jürgen, 2-dic-2026: en Presupuestos vuelve «Nuevo presupuesto» arriba, bajo el hero, y NO hay «+» flotante, ni
    /// arriba ni al bajar. La fila es la única entrada.
    func test_budgets_newButtonOnTop_neverAFloating() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "budgets")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let top = app.buttons["budgets_create_button"]
        XCTAssertTrue(top.waitForExistence(timeout: 15), "Falta «Nuevo presupuesto» arriba (budgets_create_button).")
        XCTAssertTrue(top.waitForHittable(timeout: 5), "«Nuevo presupuesto» no es alcanzable arriba.")
        let floating = app.buttons["budgets_create_fab"]
        XCTAssertFalse(floating.exists, "Volvió el «+» flotante a Presupuestos.")
        XCTAssertFalse(app.buttons["fab_new_transaction"].exists, "El «+» de registros asoma en Presupuestos.")

        // Jürgen, 2026-10-28 (card ca00): el selector de tipo (Semanal / Mensual / Anual / Único) es la píldora de
        // calendario de las demás pantallas, en la MISMA fila que «Nuevo presupuesto» y a su derecha; arranca en Mensual.
        // Debajo, el navegador del período.
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "presupuestos-nuevo-arriba"
        shot.lifetime = .keepAlways
        add(shot)
        let picker = app.buttons["budgets_period_type_picker"]
        let period = app.descendants(matching: .any)["period_navigation_label"].firstMatch
        XCTAssertTrue(picker.exists && period.exists, "Control: el selector de tipo y el período se ven.")
        XCTAssertFalse(app.segmentedControls["budgets_period_type_picker"].exists,
                       "Volvió el segmento de cuatro opciones a lo ancho.")
        XCTAssertEqual(picker.frame.midY, top.frame.midY, accuracy: 2,
                       "El selector de tipo no está a la altura de «Nuevo presupuesto».")
        XCTAssertGreaterThan(picker.frame.minX, top.frame.maxX, "El selector de tipo va a la derecha de «Nuevo presupuesto».")
        XCTAssertLessThan(picker.frame.maxY, period.frame.minY, "El selector de tipo va encima del navegador del período.")
        XCTAssertEqual(picker.value as? String, "Mensual", "El selector de tipo no arranca en Mensual.")

        // Sin flotante, el hueco de abajo es corto (24 pt) y con esta semilla la lista llega al final con la fila aún bajo la
        // barra: el control es que la lista se desplazó, no que la fila saliera del todo.
        let topBefore = top.frame.minY
        for _ in 0..<4 { app.swipeUp() }
        XCTAssertLessThan(top.frame.minY, topBefore - 60, "Control: la lista no se desplazó.")
        XCTAssertFalse(floating.waitForExistence(timeout: 3), "Al bajar, salió un «+» flotante en Presupuestos.")
    }

    func test_statistics_floatingNewAlwaysShown_noActionsRow() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "statistics")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let floating = app.buttons["fab_new_transaction"]
        XCTAssertTrue(floating.waitForExistence(timeout: 15), "Falta el «+» de Estadísticas (fab_new_transaction).")
        XCTAssertTrue(floating.waitForHittable(timeout: 5), "El «+» de Estadísticas no es alcanzable sin desplazar.")
        XCTAssertFalse(app.buttons["stats_action_new"].exists, "Volvió la fila de botones bajo el hero (variante B).")

        XCTAssertTrue(floatingStaysAfterScrolling(app, floating: floating),
                      "Al bajar, el «+» de Estadísticas dejó de estar a la vista.")
    }

    // MARK: - Registros (página), card rtyu

    /// Registros desde Más (`-uitest-deeplink records`): «+» arriba sin fila; al bajar y quieto abajo, sigue; de vuelta
    /// arriba, sigue.
    func test_recordsPage_floatingNewAlwaysShown_noActionsRow() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        assertRecordsPageKeepsTheFloating(app, capturePrefix: "registros-desde-mas")
    }

    /// Registros como pestaña de la barra personalizada: la misma página, el mismo comportamiento. En iPad no hay barra de
    /// abajo que personalizar: se entra por su página (pestañas de arriba o barra lateral) y se mide lo mismo.
    func test_recordsTab_fromTheCustomTabBar_floatingNewAlwaysShown() {
        let app = XCUIApplication()
        // Entre comillas de plist: sin ellas `{…}` llega como diccionario y `@AppStorage` lo ignora (testing.md).
        app.launchForUITest(pro: true, seed: "realista", extraArguments: [
            "-tabBarConfiguration", #""{\"activeTabs\":[\"panel\",\"records\",\"planning\"]}""#,
        ])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        // Con barra de abajo, `selectTab` busca «Registros» DENTRO de ella: sigue fallando si la personalizada no la lleva.
        app.selectTab(.records, timeout: 15)
        assertRecordsPageKeepsTheFloating(app, capturePrefix: "registros-pestana")
    }

    private func assertRecordsPageKeepsTheFloating(_ app: XCUIApplication, capturePrefix: String) {
        let floating = app.buttons["fab_new_transaction"]
        XCTAssertTrue(floating.waitForExistence(timeout: 15), "Falta el «+» de Registros (fab_new_transaction).")
        XCTAssertTrue(floating.waitForHittable(timeout: 5), "El «+» de Registros no es alcanzable sin desplazar.")
        XCTAssertFalse(app.buttons["stats_action_new"].exists, "Volvió la fila de botones arriba en Registros (variante B).")
        XCTAssertTrue(app.buttons.matching(identifier: "record_row").firstMatch.waitForExistence(timeout: 15),
                      "Control: Registros no tiene filas que desplazar.")
        attach(app, "\(capturePrefix)-arriba")

        let shown = floatingStaysAfterScrolling(app, floating: floating)
        attach(app, "\(capturePrefix)-abajo")
        XCTAssertTrue(shown, "Al bajar en Registros, el «+» dejó de estar a la vista.")

        // Quieto abajo: el «+» se queda (no es un destello del desplazamiento).
        XCTAssertFalse(floating.waitForNonExistence(timeout: 3), "Con la lista quieta abajo, el «+» se fue.")
        XCTAssertTrue(floating.isHittable, "Con la lista quieta abajo, el «+» no es alcanzable.")

        // De vuelta arriba, sigue: ya no hay botón de arriba que lo releve.
        for _ in 0..<6 { app.swipeDown() }
        XCTAssertTrue(floating.waitForHittable(timeout: 5), "De vuelta arriba en Registros, el «+» ya no estaba.")
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
