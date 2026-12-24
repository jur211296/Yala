//
//  AdaptiveNavigationUITests.swift
//  YalaUITests
//
//  Navegación adaptativa (carril adaptativo, fases 1 y 2). La forma depende del ESPACIO de la ventana:
//
//  - Ventana ancha (iPad a pantalla completa): barra lateral con todas las páginas y sin «Más»;
//    en Registros y Planificación, la lista y el detalle a la vez.
//  - Ventana compacta (iPhone): la barra de pestañas de siempre; el registro abre su hoja y el
//    presupuesto se empuja.
//  - Fase 2: Grupos y Ajustes con lista y detalle a la vez en ancho (en iPhone, empujados), y Yala IA en
//    una columna al lado de los datos (en iPhone, la hoja de siempre).
//  - Fase 2b: el Panel y Estadísticas en pares en ancho (cabecera en banda, Resumen en dos columnas) y el
//    registro de Estadísticas › Registros en un panel al lado de la lista (en iPhone, la hoja de siempre).
//
//  El mismo test corre en los dos: el runner pregunta al propio dispositivo qué forma esperar. Correrlo
//  por UDID en `YalaLane-Adapt-iPad-Pro-13` y `YalaLane-Adapt-iPhone-ProMax` (reglas del carril).
//  Seed `realista` + Pro: hace falta más de un presupuesto y registros de varios días.
//  Los casos de «Estrechar la ventana» necesitan además Ajustes → Multitarea y gestos → «Apps en ventanas» en el
//  iPad; sin eso, o en iPhone, se saltan diciéndolo (`XCTSkip`). Redimensionan con `XCUIApplication+Window`.
//

import XCTest

final class AdaptiveNavigationUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    /// iPad a pantalla completa = ventana ancha. Solo decide QUÉ ESPERAR; la app no mira el aparato.
    private var expectsWideWindow: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    private func launch(deeplink: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: deeplink)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        // «Ventana ancha» es el iPad a pantalla completa, y el iPad no siempre arranca así: con «Apps en ventanas» la
        // ventana puede volver flotante y pequeña. Medido el 2026-11-05 (iPad Pro 13, iOS 27.2) con una traza del ancho
        // en cada arranque de esta suite: `test_root…` arrancó en horizontal con la ventana a 375 pt justo detrás de un
        // caso en vertical que la había dejado entera, y salió rojo («La barra lateral no enseña Registros»); el mismo
        // par, corrido solo, pasó. Lo que el iPad hace con sus ventanas no es de Yala: se fija el punto de partida.
        if expectsWideWindow, !app.windowIsFullScreen, app.hasResizableWindow {
            app.maximizeWindow()
        }
        return app
    }

    /// Desplaza la lista con arrastres cortos hasta que `element` quede entero entre la cabecera y la barra de pestañas.
    /// En iPhone lo de más abajo nace tapado por la barra, o ni existe todavía (la lista es perezosa): la burbuja de la
    /// mascota ocupa sitio arriba desde el 19-dic-2026. Baja primero; si no aparece, sube.
    private func scrollIntoReach(_ element: XCUIElement, in app: XCUIApplication) {
        guard !expectsWideWindow else { return }
        let window = app.windows.firstMatch.frame
        let top = window.minY + window.height * 0.2
        let bottom = app.compactTabBar.exists ? app.compactTabBar.frame.minY : window.maxY
        let maxDrags = 8
        for step in 0..<(maxDrags * 2) {
            var goesDown = step < maxDrags
            // El marco antes que `isHittable`, que lanza si el elemento está entero fuera de la pantalla.
            if element.exists {
                let frame = element.frame
                if frame.minY >= top, frame.maxY <= bottom, element.isHittable { return }
                goesDown = frame.minY >= top
            }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goesDown ? 0.7 : 0.45))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goesDown ? 0.45 : 0.7))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
    }

    /// Barra lateral: las seis páginas a la vista, sin pasar por Más. En iPhone, la barra de pestañas con Más.
    func test_rootShowsSidebarInWideWindow_andTabBarInCompact() {
        // En vertical el iPad pinta las pestañas arriba (y esconde las últimas tras «›»); la barra lateral
        // a la vista es la de horizontal. El iPhone solo gira en vertical, así que no le cambia nada.
        if expectsWideWindow { XCUIDevice.shared.orientation = .landscapeLeft }
        let app = launch()
        if expectsWideWindow {
            // Las entradas de la barra lateral no salen como `Button` en el árbol: se buscan por etiqueta.
            func sidebarEntry(_ label: String) -> XCUIElement {
                app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
            }
            for page in ["Panel", "Estadísticas", "Planificación", "Registros", "Reportes", "Compartido"] {
                XCTAssertTrue(sidebarEntry(page).waitForExistence(timeout: 10), "La barra lateral no enseña «\(page)».")
            }
            XCTAssertFalse(sidebarEntry("Más").exists, "«Más» no debería existir con barra lateral.")
            sidebarEntry("Compartido").tap()
            XCTAssertTrue(
                app.navigationBars["Compartido"].waitForExistence(timeout: 10),
                "Tocar Compartido en la barra lateral no abrió Compartido.")
        } else {
            XCTAssertTrue(app.compactTabBar.waitForExistence(timeout: 10), "No hay barra de pestañas en iPhone.")
            XCTAssertTrue(app.compactTabBar.buttons["Más"].exists, "La barra de pestañas perdió «Más».")
            XCTAssertFalse(app.compactTabBar.buttons["Registros"].exists, "Registros no está en la configuración por defecto.")
        }
    }

    /// Registros: en ancho, el registro se abre al lado y la lista sigue a la vista; Editar abre el editor
    /// y al cerrarlo el registro sigue abierto. En iPhone, la hoja de siempre.
    func test_recordOpensBesideTheList_inWideWindow_andAsSheetInCompact() {
        let app = launch(deeplink: "records")
        let rows = app.buttons.matching(identifier: "record_row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15), "No hay filas de registro.")

        if expectsWideWindow {
            XCTAssertTrue(
                app.otherElements["records_detail_placeholder"].waitForExistence(timeout: 5)
                    || app.staticTexts["Elige un registro para verlo aquí"].exists,
                "La columna de detalle vacía no aparece.")
        }

        rows.element(boundBy: 0).tap()
        let edit = app.buttons["transaction_detail_edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10), "No se abrió el detalle del registro.")

        if expectsWideWindow {
            XCTAssertFalse(app.buttons["transaction_detail_close"].exists, "En columna el detalle no lleva X.")
            XCTAssertTrue(rows.element(boundBy: 1).isHittable, "La lista dejó de verse al abrir el registro.")

            // Otro registro sustituye al primero en la misma columna.
            rows.element(boundBy: 1).tap()
            XCTAssertTrue(edit.waitForExistence(timeout: 5))

            edit.tap()
            let save = app.buttons["new_transaction_save"]
            XCTAssertTrue(save.waitForExistence(timeout: 10), "Editar no abrió el editor.")
            app.swipeDown(velocity: .fast)
            if save.exists, app.buttons["Cancelar"].exists { app.buttons["Cancelar"].firstMatch.tap() }
            XCTAssertTrue(edit.waitForExistence(timeout: 10), "Al cerrar el editor el registro dejó de estar abierto.")
        } else {
            XCTAssertTrue(app.buttons["transaction_detail_close"].exists, "La hoja de detalle perdió su X.")
            app.buttons["transaction_detail_close"].tap()
            XCTAssertTrue(edit.waitForNonExistence(timeout: 5), "La hoja de detalle no se cerró.")
        }
    }

    /// Planificación: en ancho, el presupuesto se abre en la columna de detalle con la lista a la vista.
    /// En iPhone, se empuja y Atrás vuelve a la lista.
    func test_budgetOpensBesideTheList_inWideWindow_andPushesInCompact() {
        let app = launch(deeplink: "budgets")
        let budgetRows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'budget_row_'"))
        XCTAssertTrue(budgetRows.firstMatch.waitForExistence(timeout: 15), "No hay presupuestos sembrados.")
        budgetRows.element(boundBy: 0).tap()

        let detail = app.scrollViews["budget_detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "No se abrió el detalle del presupuesto.")

        if expectsWideWindow {
            XCTAssertTrue(budgetRows.element(boundBy: 0).isHittable, "La lista de presupuestos dejó de verse.")
            XCTAssertTrue(app.buttons["planning_chip_scheduledPayments"].isHittable, "Los chips de Planificación dejaron de verse.")
        } else {
            XCTAssertFalse(budgetRows.element(boundBy: 0).isHittable, "En iPhone el detalle se empuja sobre la lista.")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(budgetRows.firstMatch.waitForExistence(timeout: 5), "Atrás no volvió a la lista.")
        }
    }

    /// Planificación: el botón de gráficas del detalle abre las gráficas, y se vuelve al detalle y a la lista.
    /// Hasta el lote 9 de la auditoría UX 2.2 no hacía nada, ni en iPhone ni en iPad: el detalle lo presenta la
    /// columna de lista del split y su `navigationDestination(isPresented:)` no tenía pila donde empujar.
    func test_budgetDetailOpensItsCharts_andBackReturnsToTheList() {
        let app = launch(deeplink: "budgets")
        let budgetRows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'budget_row_'"))
        XCTAssertTrue(budgetRows.firstMatch.waitForExistence(timeout: 15), "No hay presupuestos sembrados.")
        budgetRows.element(boundBy: 0).tap()

        let detail = app.scrollViews["budget_detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10), "No se abrió el detalle del presupuesto.")
        let chartsButton = app.buttons["budget_detail_charts_button"]
        XCTAssertTrue(chartsButton.waitForHittable(timeout: 5), "El detalle no enseña el botón de gráficas.")
        chartsButton.tap()

        let charts = app.scrollViews["budget_charts"]
        XCTAssertTrue(charts.waitForExistence(timeout: 10), "El botón de gráficas no abrió las gráficas.")
        XCTAssertFalse(detail.isHittable, "Las gráficas se empujan sobre el detalle.")

        // El «Atrás» del sistema de las gráficas, no el primer botón de cualquier barra: en ancho ese es el de la barra
        // lateral.
        app.navigationBars.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(detail.waitForHittable(timeout: 5), "Atrás desde las gráficas no volvió al detalle.")

        if expectsWideWindow {
            XCTAssertTrue(budgetRows.element(boundBy: 0).isHittable, "La lista de presupuestos dejó de verse.")
        } else {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(budgetRows.firstMatch.waitForHittable(timeout: 5), "Atrás desde el detalle no volvió a la lista.")
        }
    }

    /// Planificación: abrir otro presupuesto enseña SU gastado. En ancho el detalle se reutilizaba y el resumen se
    /// quedaba con el gastado del primero, con el límite y las categorías ya del nuevo (medido el 2026-10-12 en el
    /// iPad: «Fijos casa» con los S/ 1,168.00 de «Comidas fuera»). El gastado esperado es el que enseña la propia fila.
    func test_switchingBudgets_showsTheNewBudgetsSpentAmount() {
        let app = launch(deeplink: "budgets")
        let budgetRows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'budget_row_'"))
        XCTAssertTrue(budgetRows.firstMatch.waitForExistence(timeout: 15), "No hay presupuestos sembrados.")
        let spent = app.descendants(matching: .any).matching(identifier: "budget_detail_spent").firstMatch

        /// Abre la fila `index` y comprueba que el gastado del detalle es el que dice la fila.
        func openAndExpectItsSpent(_ index: Int) {
            if !expectsWideWindow, app.scrollViews["budget_detail"].exists {
                app.navigationBars.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(budgetRows.firstMatch.waitForHittable(timeout: 10), "Atrás no volvió a la lista.")
            }
            scrollIntoReach(budgetRows.element(boundBy: index), in: app)
            let row = budgetRows.element(boundBy: index)
            XCTAssertTrue(
                row.waitForExistence(timeout: 5) && row.waitForHittable(timeout: 5),
                "No se ve la fila \(index) de presupuestos.")
            let rowLabel = row.label
            row.tap()
            XCTAssertTrue(spent.waitForExistence(timeout: 10), "No se abrió el detalle del presupuesto.")
            let expectation = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in rowLabel.contains(spent.label) }, object: nil)
            XCTAssertEqual(
                XCTWaiter().wait(for: [expectation], timeout: 5), .completed,
                "El gastado del detalle («\(spent.label)») no es el de la fila abierta («\(rowLabel)»).")
        }

        openAndExpectItsSpent(0)
        let first = spent.label
        openAndExpectItsSpent(2)
        // Sin esto el caso no discrimina: con dos gastados iguales el bug también saldría verde.
        XCTAssertNotEqual(spent.label, first, "Los dos presupuestos sembrados gastan lo mismo: el caso no discrimina.")
    }

    /// Planificación en ancho: cambiar de chip con algo abierto devuelve la columna de detalle a «Elige un presupuesto o
    /// un pago». Antes se quedaba en negro con el triángulo amarillo de SwiftUI: el destino lo registraba la lista que se
    /// desmonta al cambiar de chip (ticket `ipad-planning-chip-switch-leaves-a-detail-without-destination`). Los dos
    /// sentidos: con un presupuesto abierto a Pagos, y con un pago abierto a Presupuestos.
    func test_switchingPlanningChip_withSomethingOpen_returnsTheDetailToItsPlaceholder() throws {
        guard expectsWideWindow else { throw XCTSkip("Solo en ventana ancha: en iPhone el detalle tapa los chips.") }
        let app = launch(deeplink: "budgets")
        let placeholder = app.descendants(matching: .any)["planning_detail_placeholder"].firstMatch
        let budgetRows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'budget_row_'"))
        XCTAssertTrue(budgetRows.firstMatch.waitForExistence(timeout: 15), "No hay presupuestos sembrados.")
        budgetRows.element(boundBy: 0).tap()
        let budgetDetail = app.scrollViews["budget_detail"]
        XCTAssertTrue(budgetDetail.waitForExistence(timeout: 10), "No se abrió el detalle del presupuesto.")
        XCTAssertFalse(placeholder.exists, "Precondición: con el presupuesto abierto no se ve el vacío.")

        app.buttons["planning_chip_scheduledPayments"].tap()
        XCTAssertTrue(placeholder.waitForExistence(timeout: 10), "Tras cambiar a Pagos, el detalle no volvió al vacío.")
        XCTAssertFalse(budgetDetail.exists, "El presupuesto sigue abierto con la lista de Pagos.")

        let paymentRow = app.buttons["scheduled_payment_row"].firstMatch
        XCTAssertTrue(paymentRow.waitForHittable(timeout: 10), "No hay pagos planificados a la vista.")
        paymentRow.tap()
        let paymentDetail = app.descendants(matching: .any)["scheduled_detail_status"].firstMatch
        XCTAssertTrue(paymentDetail.waitForExistence(timeout: 10), "No se abrió el detalle del pago.")

        app.buttons["planning_chip_budgets"].tap()
        XCTAssertTrue(placeholder.waitForExistence(timeout: 10), "Tras volver a Presupuestos, el detalle no volvió al vacío.")
        XCTAssertFalse(paymentDetail.exists, "El pago sigue abierto con la lista de Presupuestos.")
    }

    // MARK: - Fase 2

    /// Grupos: en ancho, el grupo se abre en la columna de detalle con la lista y la navegación de la app a la
    /// vista. En iPhone, se empuja, inmersivo y sin barra de pestañas, y su chevron vuelve a la lista.
    func test_groupOpensBesideTheList_inWideWindow_andPushesInCompact() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let card = app.descendants(matching: .any).matching(identifier: "group_card").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "No hay grupo sembrado.")
        if expectsWideWindow {
            XCTAssertTrue(
                app.descendants(matching: .any).matching(identifier: "groups_detail_placeholder").firstMatch
                    .waitForExistence(timeout: 5),
                "La columna de detalle vacía de Grupos no aparece.")
        }

        card.tap()
        let members = app.buttons["group_members_button"]
        XCTAssertTrue(members.waitForExistence(timeout: 10), "No se abrió el grupo.")

        if expectsWideWindow {
            XCTAssertTrue(card.isHittable, "La lista de grupos dejó de verse al abrir el grupo.")
            // En columna no hay «volver»: no hay adónde, la lista está al lado (la navegación sigue en las capturas).
            XCTAssertFalse(app.buttons["group_detail_back"].exists, "En columna el grupo no lleva chevron de volver.")
        } else {
            XCTAssertFalse(card.isHittable, "En iPhone el grupo se empuja sobre la lista.")
            XCTAssertFalse(app.compactTabBar.isHittable, "En iPhone el grupo abierto oculta la barra de pestañas.")
            app.buttons["group_detail_back"].tap()
            XCTAssertTrue(card.waitForHittable(timeout: 5), "El chevron no volvió a la lista.")
        }
    }

    /// Grupos: abrir otro grupo enseña el grupo nuevo entero, no solo su título. En ancho el detalle se queda en
    /// la misma columna y SwiftUI reutilizaba la vista: el título cambiaba y gastos, saldo y miembros seguían siendo
    /// del primero (ticket `ipad-group-detail-keeps-the-first-group-after-switching`, medido el 2026-10-12). En iPhone
    /// el mismo recorrido pasa por el chevron. Seed `ficha-mx`: Oaxaca (4 miembros, «Te deben 4,842.50») y Depa Roma
    /// Norte (3 miembros, «Debes 5,374.00»). Los montos se comparan por sus dígitos, que no dependen del formato.
    func test_switchingGroups_showsTheNewGroupsExpensesBalanceAndMembers() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "ficha-mx", deeplink: "groups")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        func card(_ name: String) -> XCUIElement {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'group_card' AND label CONTAINS %@", name)).firstMatch
        }
        func expenseRow(_ description: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: "group_expense_row_\(description)").firstMatch
        }
        func digits(_ text: String) -> String { text.filter(\.isNumber) }
        let members = app.buttons["group_members_button"]
        let balance = app.descendants(matching: .any).matching(identifier: "group_header_balance").firstMatch

        /// Abre `name` desde la lista: en ancho la lista está al lado; en compacto se vuelve con el chevron.
        func open(_ name: String) {
            if !expectsWideWindow, app.buttons["group_detail_back"].exists {
                app.buttons["group_detail_back"].tap()
            }
            let target = card(name)
            XCTAssertTrue(
                app.descendants(matching: .any).matching(identifier: "group_card").firstMatch.waitForExistence(timeout: 15),
                "No hay grupos sembrados.")
            // «Dividir una boleta» y la burbuja de la mascota van encima: en iPhone la tercera tarjeta nace bajo la barra
            // de pestañas, o sin crear todavía.
            scrollIntoReach(target, in: app)
            XCTAssertTrue(
                target.waitForExistence(timeout: 5) && target.waitForHittable(timeout: 5),
                "No se ve la tarjeta de «\(name)» en la lista.")
            target.tap()
            XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 10), "El título no pasó a «\(name)».")
        }

        /// Lo que se ve del grupo abierto: un gasto suyo y ninguno del otro, sus miembros y su saldo.
        func expectShowing(_ name: String, expense: String, notExpense: String, memberCount: String, balanceDigits: String) {
            XCTAssertTrue(
                expenseRow(expense).waitForExistence(timeout: 10),
                "Con «\(name)» abierto no aparece su gasto «\(expense)».")
            XCTAssertFalse(expenseRow(notExpense).exists, "Con «\(name)» abierto sigue el gasto «\(notExpense)» del otro grupo.")
            XCTAssertTrue(members.waitForExistence(timeout: 5), "No está el botón de miembros.")
            XCTAssertEqual(digits(members.label), memberCount, "Los miembros no son los de «\(name)»: «\(members.label)».")
            XCTAssertTrue(balance.waitForExistence(timeout: 5), "No está el saldo del grupo.")
            XCTAssertTrue(
                digits(balance.label).contains(balanceDigits),
                "El saldo no es el de «\(name)»: «\(balance.label)».")
        }

        open("Viaje a Oaxaca")
        expectShowing("Viaje a Oaxaca", expense: "Mezcalería", notExpense: "Garrafones de agua",
                      memberCount: "4", balanceDigits: "484250")

        open("Depa Roma Norte")
        expectShowing("Depa Roma Norte", expense: "Garrafones de agua", notExpense: "Mezcalería",
                      memberCount: "3", balanceDigits: "537400")

        // Y de vuelta: el primero vuelve a ser el primero.
        open("Viaje a Oaxaca")
        expectShowing("Viaje a Oaxaca", expense: "Mezcalería", notExpense: "Garrafones de agua",
                      memberCount: "4", balanceDigits: "484250")
    }

    /// Ajustes: en ancho, dos columnas dentro de su hoja (la lista y el ajuste abierto a la vez). En iPhone, la
    /// hoja de siempre, que empuja el ajuste y Atrás vuelve.
    func test_settingsShowListAndSetting_inWideWindow_andPushInCompact() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()

        let currencyRow = app.buttons["profile_currency"]
        XCTAssertTrue(currencyRow.waitForExistence(timeout: 10), "No apareció la fila Divisa en Ajustes.")
        if expectsWideWindow {
            XCTAssertTrue(
                app.descendants(matching: .any).matching(identifier: "settings_detail_placeholder").firstMatch
                    .waitForExistence(timeout: 5),
                "Ajustes no enseña su columna de detalle en una ventana ancha.")
        }

        currencyRow.tap()
        XCTAssertTrue(
            app.buttons["currency_secondary_button"].waitForExistence(timeout: 10), "No se abrió Divisa y Cambio.")

        if expectsWideWindow {
            XCTAssertTrue(app.buttons["profile_accounts"].isHittable, "La lista de Ajustes dejó de verse.")
        } else {
            XCTAssertFalse(app.buttons["profile_accounts"].isHittable, "En iPhone el ajuste se empuja sobre la lista.")
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(app.buttons["profile_accounts"].waitForHittable(timeout: 5), "Atrás no volvió a Ajustes.")
        }
    }

    /// Ajustes en ancho: el ajuste abierto deja su margen junto a la columna de la lista, no arranca pegado a ella
    /// (`YalaSettingsList`, ticket `cola-b-redesigns-must-hold-up-at-ipad-width`). Se mide del borde derecho de una
    /// fila de la lista al texto de la primera fila del ajuste: la tarjeta de la lista (16), el margen (32) y el de
    /// la fila (16). Sin el margen salían ~38 pt (medido 2026-10-03 en el iPad Pro 13 y el mini); con él, ~70. En iPhone
    /// no aplica: el ajuste se empuja sobre la lista. Por UDID en `YalaLane-Adapt-iPad-Pro-13`.
    func test_settingsDetail_keepsItsMarginBesideTheListColumn_inWideWindow() throws {
        guard expectsWideWindow else { throw XCTSkip("Solo en ventana ancha: en iPhone el ajuste tapa la lista.") }
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()

        let listRow = app.buttons["profile_accounts"]
        XCTAssertTrue(listRow.waitForExistence(timeout: 10), "No apareció la lista de Ajustes.")
        app.openSettingsSection("profile_personalization")

        // «Idioma de la app» es la primera fila de «Interfaz», debajo de la sección «Yala IA».
        let firstRow = app.buttons["personalization_row_app_language"]
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10), "No se abrió Personalización.")
        let rowText = firstRow.staticTexts.firstMatch
        XCTAssertTrue(rowText.exists, "La fila «Idioma de la app» no tiene texto.")
        // Donde lista y ajuste no caben a la vez (iPad mini en vertical) la lista flota y se aparta al abrir el ajuste:
        // no hay columna al lado que medir. Que la lista siga a la vista donde sí caben lo fija el caso de arriba.
        guard listRow.isHittable else {
            throw XCTSkip("La lista se apartó al abrir el ajuste (no caben dos columnas): no hay columna al lado.")
        }

        let gap = rowText.frame.minX - listRow.frame.maxX
        XCTAssertGreaterThanOrEqual(
            gap, 56,
            "El ajuste arranca pegado a la columna de la lista: \(Int(gap)) pt entre la lista y el texto de la fila.")
    }

    /// Yala IA: en ancho, columna al lado de Registros, que sigue a la vista y se puede tocar; al abrir un
    /// registro con el chat al lado, la lista se aparta para que el registro se lea entero, y el chat sigue. Su X lo
    /// cierra. En iPhone, la hoja de siempre, que tapa la lista.
    func test_chatOpensBesideTheData_inWideWindow_andAsSheetInCompact() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: "records", aiChatReady: true)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        let rows = app.buttons.matching(identifier: "record_row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15), "No hay filas de registro.")
        XCTAssertTrue(app.openYalaAIFromFAB(timeout: 10), "No aparece la entrada de Yala IA en Registros.")  // Yala IA, en la hoja del «+»

        let input = app.textFields["chat_input"]
        XCTAssertTrue(input.waitForExistence(timeout: 10), "No se abrió Yala IA.")

        if expectsWideWindow {
            XCTAssertTrue(rows.firstMatch.isHittable, "Con Yala IA abierto, Registros dejó de verse.")
            rows.firstMatch.tap()
            let edit = app.buttons["transaction_detail_edit"]
            XCTAssertTrue(edit.waitForExistence(timeout: 10), "Con Yala IA al lado, un registro no se abre.")
            XCTAssertTrue(edit.waitForHittable(timeout: 5), "El registro abierto queda tapado por Yala IA.")
            XCTAssertTrue(input.exists, "Abrir un registro cerró Yala IA.")
        } else {
            XCTAssertFalse(rows.firstMatch.isHittable, "En iPhone Yala IA es una hoja sobre Registros.")
        }
        app.buttons["chat_close"].tap()
        XCTAssertTrue(input.waitForNonExistence(timeout: 5), "La X no cerró Yala IA.")
    }

    // MARK: - Estrechar la ventana

    /// Las seis páginas, en la lateral y en el orden de siempre.
    private let pages = ["Panel", "Estadísticas", "Planificación", "Registros", "Reportes", "Compartido"]

    /// Toca un chip de Estadísticas. En iPhone los últimos quedan fuera del carril horizontal: se desplaza hasta verlo.
    private func tapStatisticsChip(_ id: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let chip = app.buttons[id]
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No está el chip \(id).", file: file, line: line)
        let bar = app.scrollViews.containing(.button, identifier: "detail_chip_insights").firstMatch
        var swipes = 0
        while swipes < 4 && !app.frame.insetBy(dx: 1, dy: 1).contains(chip.frame) {
            if chip.frame.minX < app.frame.minX { bar.swipeRight() } else { bar.swipeLeft() }
            swipes += 1
        }
        chip.tap()
    }

    private func label(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    /// Fase 2b: en ancho (horizontal), «Tus finanzas» sube a la derecha del saldo, en la misma banda; en iPhone sigue
    /// debajo. Se compara con el saldo (`panel_hero_figure`, columna `.leading` de `HeaderBandLayout`): desde el 2-dic-2026
    /// `fab_new_transaction` es el «+» flotante de abajo y no una fila de la cabecera (lote 2.3.1 «cierre de sesión y
    /// pruebas», card «La prueba de la cabecera del Panel busca el +»).
    func test_panelHeader_putsYourFinancesBesideTheBalance_inWideWindow() {
        if expectsWideWindow { XCUIDevice.shared.orientation = .landscapeLeft }
        let app = launch(deeplink: "panel")
        let balance = app.descendants(matching: .any)["panel_hero_figure"].firstMatch
        let finances = label("Tus finanzas", in: app)
        XCTAssertTrue(balance.waitForExistence(timeout: 15), "No está el saldo del Panel.")
        XCTAssertTrue(finances.waitForExistence(timeout: 10), "No está «Tus finanzas».")
        XCTAssertTrue(app.waitForSettledLayout(of: finances), "«Tus finanzas» no dejó de moverse.")

        if expectsWideWindow {
            XCTAssertLessThan(finances.frame.minY, balance.frame.maxY,
                              "«Tus finanzas» no está en la banda del saldo (saldo \(balance.frame), «Tus finanzas» \(finances.frame)).")
            XCTAssertGreaterThan(finances.frame.minX, balance.frame.maxX,
                                 "«Tus finanzas» no está a la derecha del saldo (saldo \(balance.frame), «Tus finanzas» \(finances.frame)).")
        } else {
            XCTAssertGreaterThan(finances.frame.minY, balance.frame.maxY,
                                 "En iPhone «Tus finanzas» dejó de ir debajo del saldo (saldo \(balance.frame), «Tus finanzas» \(finances.frame)).")
        }
    }

    /// iPhone Duo (card a5kf, 2026-10-30): el avatar va en la MISMA barra que la bandeja del Panel. Con barras
    /// horizontales (iPhone, iPad, Duo abierto en vertical) comparten fila; con barra vertical (Duo cerrado, abierto en
    /// horizontal o a medio plegar) comparten columna, y arriba no queda una franja aparte con el avatar. Antes, en el
    /// Duo abierto en horizontal, la bandeja bajaba a la barra vertical y el avatar se quedaba arriba a la derecha: ni
    /// misma fila ni misma columna. En el iPhone del CI pasa por la fila; la postura del Duo se pone en Device Hub y el
    /// caso se corre por UDID en el Duo.
    func test_profileAvatar_sharesTheInboxBar() {
        let app = launch(deeplink: "panel")
        let inbox = app.buttons["panel_inbox_button"].firstMatch
        let avatar = app.buttons["profile_avatar"].firstMatch
        XCTAssertTrue(inbox.waitForExistence(timeout: 15), "No está la bandeja del Panel.")
        XCTAssertTrue(avatar.waitForExistence(timeout: 5), "No está el avatar del Panel.")
        // En el Duo la bandeja puede pintarse un instante fuera de su sitio en el primer arranque: se lee quieta.
        XCTAssertTrue(app.waitForSettledLayout(of: inbox), "La bandeja no dejó de moverse.")
        XCTAssertTrue(app.waitForSettledLayout(of: avatar), "El avatar no dejó de moverse.")
        let sameRow = abs(inbox.frame.midY - avatar.frame.midY) < 4
        let sameColumn = abs(inbox.frame.midX - avatar.frame.midX) < 4
        XCTAssertTrue(
            sameRow || sameColumn,
            "El avatar no va en la barra de la bandeja (bandeja \(inbox.frame), avatar \(avatar.frame)): "
                + "quedó en una barra aparte.")
    }

    /// Fase 2b: Estadísticas › Resumen en pares en ancho. Desde la opción B (24-nov-2026) la franja de salud va con el
    /// bloque que la sigue: «Para decidir hoy» si hay algo que decidir, y si no, «Resumen con IA». En iPhone, uno
    /// debajo de otro.
    func test_statisticsSummary_pairsTheCards_inWideWindow() {
        if expectsWideWindow { XCUIDevice.shared.orientation = .landscapeLeft }
        let app = launch(deeplink: "statistics")
        let health = app.buttons["insights_health_strip"]
        let smart = label("Resumen con IA", in: app)
        XCTAssertTrue(health.waitForExistence(timeout: 15), "No está «Tu salud financiera».")
        XCTAssertTrue(smart.waitForExistence(timeout: 10), "No está «Resumen con IA».")
        let decide = app.descendants(matching: .any)["insights_decide"]
        let partner = decide.exists ? decide : smart

        if expectsWideWindow {
            XCTAssertGreaterThan(partner.frame.minX, health.frame.maxX, "El bloque siguiente no está al lado de la salud financiera.")
            XCTAssertLessThan(abs(partner.frame.minY - health.frame.minY), 60, "Las dos tarjetas no están en la misma fila.")
        } else {
            XCTAssertGreaterThan(partner.frame.minY, health.frame.maxY, "En iPhone el Resumen dejó de ir en una columna.")
        }
    }

    /// Fase 2b: Estadísticas › Registros. En ancho el registro se abre en un panel al lado de la lista, sin tocar la
    /// barra de Estadísticas (sigue su título grande), y su X lo cierra. En iPhone, la hoja de siempre.
    func test_statisticsRecordOpensBesideTheList_inWideWindow_andAsSheetInCompact() {
        let app = launch(deeplink: "statistics")
        tapStatisticsChip("detail_chip_registros", in: app)
        let rows = app.buttons.matching(identifier: "record_row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15), "No hay filas de registro.")

        if expectsWideWindow {
            XCTAssertTrue(
                app.descendants(matching: .any)["stats_records_detail_placeholder"].waitForExistence(timeout: 5),
                "El panel vacío no aparece al lado de la lista.")
        }

        rows.element(boundBy: 0).tap()
        let edit = app.buttons["transaction_detail_edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 10), "No se abrió el detalle del registro.")
        let close = app.buttons["transaction_detail_close"]
        XCTAssertTrue(close.exists, "El detalle no tiene X.")

        if expectsWideWindow {
            XCTAssertTrue(
                app.descendants(matching: .any)["transaction_detail_pane"].exists,
                "El registro no se abrió en el panel (¿hoja?).")
            XCTAssertFalse(app.descendants(matching: .any)["transaction_detail_sheet"].exists, "En ancho no debe salir la hoja.")
            XCTAssertTrue(rows.element(boundBy: 1).isHittable, "La lista dejó de verse al abrir el registro.")
            XCTAssertTrue(app.navigationBars["Estadísticas"].exists, "El panel cambió la barra de Estadísticas.")

            // Otro registro sustituye al primero en el mismo panel.
            rows.element(boundBy: 1).tap()
            XCTAssertTrue(edit.waitForExistence(timeout: 5))

            close.tap()
            XCTAssertTrue(
                app.descendants(matching: .any)["stats_records_detail_placeholder"].waitForExistence(timeout: 5),
                "La X no devolvió el panel a vacío.")
        } else {
            XCTAssertTrue(app.descendants(matching: .any)["transaction_detail_sheet"].exists, "En iPhone el detalle es la hoja.")
            close.tap()
            XCTAssertTrue(edit.waitForNonExistence(timeout: 5), "La hoja de detalle no se cerró.")
        }
    }

    // MARK: - iPhone grande: las gráficas de tendencia ganan alto (iphone-large-models-use-the-extra-width)

    /// La gráfica de tendencia: busca por su etiqueta de accesibilidad y, si aún no está en pantalla, baja una vez.
    private func trendChart(in app: XCUIApplication) -> XCUIElement {
        let chart = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Gráfica de tendencia")).firstMatch
        if !chart.waitForExistence(timeout: 15) { app.swipeUp() }
        XCTAssertTrue(chart.waitForExistence(timeout: 10), "No está la gráfica de tendencia.")
        return chart
    }

    /// 170 pt en un iPhone de 375 pt y en ancho regular; 200 pt en un iPhone de 440 pt (Pro Max), donde la gráfica
    /// mide ~376 de ancho. El marco de accesibilidad sale 3,5 pt más alto que la gráfica (173,5 en el SE, igual antes y
    /// después de este cambio), así que se separan los dos casos con umbrales y no con el valor exacto. Los anchos
    /// intermedios no se fijan aquí: la regla exacta la cubre `AdaptiveChartHeightTests`.
    private func assertTrendChartHeight(_ chart: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let height = chart.frame.height
        let windowWidth = app.frame.width
        if expectsWideWindow || windowWidth <= 375 {
            XCTAssertLessThan(height, 180, "La gráfica cambió de alto donde no debía (ancho \(windowWidth)).", file: file, line: line)
        } else if windowWidth >= 430 {
            XCTAssertGreaterThan(height, 195, "La gráfica no aprovecha el ancho del iPhone grande (ancho \(windowWidth)).", file: file, line: line)
            XCTAssertLessThan(height, 210, "La gráfica creció más que su techo (ancho \(windowWidth)).", file: file, line: line)
        }
    }

    func test_panelTrendChart_growsWithTheWidth_onLargePhones() {
        let app = launch(deeplink: "panel")
        assertTrendChartHeight(trendChart(in: app), in: app)
    }

    func test_statisticsTrendChart_growsWithTheWidth_onLargePhones() {
        let app = launch(deeplink: "statistics")
        tapStatisticsChip("detail_chip_tendencias", in: app)
        assertTrendChartHeight(trendChart(in: app), in: app)
    }

    /// Arranca en horizontal con la ventana a pantalla completa. Salta si no hay ventana que estrechar: en iPhone,
    /// o en un iPad con «Apps en pantalla completa» (Ajustes → Multitarea y gestos → «Apps en ventanas» lo activa).
    private func launchInResizableWindow(seed: String) throws -> XCUIApplication {
        guard expectsWideWindow else { throw XCTSkip("Solo en iPad: en iPhone la ventana no se redimensiona.") }
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: seed)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        guard app.hasResizableWindow else {
            throw XCTSkip("El iPad no tiene «Apps en ventanas» (Ajustes → Multitarea y gestos): no hay ventana que estrechar.")
        }
        app.maximizeWindow()
        // El iPad recuerda el tamaño de la ventana entre arranques. Si el caso cae con la ventana estrecha
        // (`continueAfterFailure = false` corta antes de su `maximizeWindow()`), el siguiente test arrancaba estrecho:
        // pestañas abajo y sin «Registros», y `test_rootShowsSidebar…` salía rojo solo detrás de estos casos
        // (ticket `sidebar-test-fails-after-the-narrowing-cases-on-ipad`). Se devuelve aquí, pase lo que pase.
        addTeardownBlock {
            guard app.state == .runningForeground else { return }
            app.maximizeWindow()
        }
        return app
    }

    private func sidebarEntry(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    /// Ticket `ipad-narrowing-the-window-on-groups-crashes-the-app`: estrechar la ventana con cualquiera de las seis
    /// páginas seleccionada pasa a pestañas abajo con esa página a la vista, sin cerrar la app; y al volver a ancho,
    /// la barra lateral vuelve con la misma página. Antes se cerraba con cinco de las seis: todas menos Registros.
    func test_narrowingTheWindow_keepsEveryPageOpen_andWideningBringsTheSidebarBack() throws {
        let app = try launchInResizableWindow(seed: "grupos")
        for page in pages {
            let entry = sidebarEntry(page, in: app)
            XCTAssertTrue(entry.waitForExistence(timeout: 10), "La barra lateral no enseña «\(page)».")
            entry.tap()

            app.narrowWindow()
            let tab = app.compactTabBar.buttons[page]
            XCTAssertTrue(tab.waitForExistence(timeout: 10), "Al estrechar con «\(page)», no hay pestaña «\(page)» abajo.")
            XCTAssertTrue(tab.isSelected, "Al estrechar con «\(page)», la pestaña seleccionada es otra.")
            // El BOTÓN, no cualquier elemento: con Registros abierto, iOS reciclaba el de Buscar para pintar «Más» y
            // VoiceOver leía «Buscar» (YAL-484, `RootTabLayoutLogic.mountsMoreTab`).
            let more = app.compactTabBar.buttons["Más"]
            XCTAssertTrue(more.waitForExistence(timeout: 5),
                          "La barra estrecha perdió «Más». Botones: \(app.compactTabBar.buttons.allElementsBoundByIndex.map(\.label)); "
                          + "otros: \(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Más")).allElementsBoundByIndex.map { "\($0.elementType.rawValue)" })")
            XCTAssertEqual(app.state, .runningForeground, "La app se cerró al estrechar con «\(page)».")

            app.maximizeWindow()
            XCTAssertTrue(
                more.waitForNonExistence(timeout: 10),
                "Al volver a ancho con «\(page)», «Más» sigue a la vista.")
            XCTAssertTrue(
                sidebarEntry(pages.last ?? page, in: app).waitForExistence(timeout: 10),
                "Al volver a ancho con «\(page)», la barra lateral no vuelve.")
        }
    }

    /// Fase 2b: en Estadísticas, estrechar la ventana vuelve a una columna sin perder el chip ni el período, y un
    /// registro abierto en el panel pasa a la hoja; al volver a ancho, la barra lateral vuelve con el mismo chip.
    func test_narrowingTheWindow_onStatistics_keepsTheChipThePeriodAndTheOpenRecord() throws {
        let app = try launchInResizableWindow(seed: "realista")
        let stats = sidebarEntry("Estadísticas", in: app)
        XCTAssertTrue(stats.waitForExistence(timeout: 10), "La barra lateral no enseña Estadísticas.")
        stats.tap()

        // Tendencias, con otro período que el de arranque.
        let trends = app.buttons["detail_chip_tendencias"]
        XCTAssertTrue(trends.waitForExistence(timeout: 10), "No está el chip Tendencias.")
        trends.tap()
        // La semilla arranca en «Todo el tiempo»: se cambia a «Este mes».
        let periodMenu = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Todo el tiempo")).firstMatch
        XCTAssertTrue(periodMenu.waitForExistence(timeout: 10), "No está el selector de período.")
        periodMenu.tap()
        let thisMonth = app.buttons["Este mes"]
        XCTAssertTrue(thisMonth.waitForExistence(timeout: 5), "El selector no ofrece «Este mes».")
        thisMonth.tap()
        let periodPill = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Este mes")).firstMatch
        XCTAssertTrue(periodPill.waitForExistence(timeout: 5), "El período no cambió.")

        app.narrowWindow()
        XCTAssertTrue(app.compactTabBar.buttons["Estadísticas"].waitForExistence(timeout: 10), "Al estrechar no queda Estadísticas.")
        XCTAssertTrue(app.buttons["detail_chip_tendencias"].isSelected || app.otherElements["stats_tab_trends"].exists
            || app.descendants(matching: .any)["stats_tab_trends"].exists, "Al estrechar se perdió Tendencias.")
        XCTAssertTrue(periodPill.waitForExistence(timeout: 5), "Al estrechar se perdió el período.")
        app.maximizeWindow()
        XCTAssertTrue(app.descendants(matching: .any)["stats_tab_trends"].waitForExistence(timeout: 10), "Al volver a ancho se perdió Tendencias.")
        XCTAssertTrue(periodPill.exists, "Al volver a ancho se perdió el período.")

        // Registro abierto en el panel → al estrechar, la hoja con el mismo registro.
        tapStatisticsChip("detail_chip_registros", in: app)
        let row = app.buttons.matching(identifier: "record_row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No hay filas de registro.")
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["transaction_detail_pane"].waitForExistence(timeout: 10), "No se abrió el panel.")
        app.narrowWindow()
        XCTAssertTrue(
            app.descendants(matching: .any)["transaction_detail_sheet"].waitForExistence(timeout: 10),
            "Al estrechar con un registro abierto, no pasó a la hoja.")
        XCTAssertEqual(app.state, .runningForeground, "La app se cerró al estrechar en Estadísticas.")
        app.buttons["transaction_detail_close"].tap()
        app.maximizeWindow()
    }

    /// Con un grupo abierto al lado de la lista, estrechar la ventana no cierra la app y el grupo sigue a la vista,
    /// empujado, con su chevron de volver.
    func test_narrowingTheWindow_withAGroupOpen_keepsTheGroupPushed() throws {
        let app = try launchInResizableWindow(seed: "grupos")
        let groups = sidebarEntry("Compartido", in: app)
        XCTAssertTrue(groups.waitForExistence(timeout: 10), "La barra lateral no enseña Grupos.")
        groups.tap()
        let card = app.descendants(matching: .any).matching(identifier: "group_card").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "No hay grupo sembrado.")
        card.tap()
        let members = app.buttons["group_members_button"]
        XCTAssertTrue(members.waitForExistence(timeout: 10), "No se abrió el grupo.")

        app.narrowWindow()
        XCTAssertTrue(
            app.buttons["group_detail_back"].waitForExistence(timeout: 10),
            "Al estrechar, el grupo abierto no sigue empujado con su chevron.")
        XCTAssertTrue(members.waitForHittable(timeout: 5), "Al estrechar, el grupo abierto dejó de verse.")
        XCTAssertFalse(card.isHittable, "Al estrechar, la lista tapa el grupo abierto.")
        XCTAssertEqual(app.state, .runningForeground, "La app se cerró al estrechar con un grupo abierto.")
        app.maximizeWindow()
    }
}
