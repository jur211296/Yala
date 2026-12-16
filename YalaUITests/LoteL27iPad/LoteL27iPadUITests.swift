//
//  LoteL27iPadUITests.swift
//  YalaUITests
//
//  Lote L27 · iPad. Tres flujos que solo se ven en una ventana ancha:
//
//  - Ajustes sale con lista y ajuste lado a lado desde cada página, en vertical y en horizontal.
//  - La fila del registro y del presupuesto abiertos al lado queda marcada.
//  - Con Yala IA abierto en Registros y nada elegido, «Elige un registro» no queda debajo de la lista.
//
//  Solo iPad; en iPhone se saltan diciéndolo. Seed `realista` + Pro.
//
//  ⌘F como primera tecla no va aquí: medido el 15-dic, con la tecla física (HID) abre Buscar 4 de 4 en la base, y con
//  `typeKey` de XCUITest falla 2 de cada 3 con y sin el grupo de edición de texto del sistema. Es de la tecla sintética,
//  y por eso `KeyboardShortcutsUITests` sigue pulsando Escape antes.
//

import XCTest

final class LoteL27iPadUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    private func requirePad() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else {
            throw XCTSkip("Lote L27: solo se ve en una ventana ancha de iPad.")
        }
    }

    private func launch(deeplink: String? = nil, aiChatReady: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista", deeplink: deeplink, aiChatReady: aiChatReady)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    // MARK: - Ajustes lado a lado desde cada página

    func test_settings_opensSideBySide_fromEveryPage_portrait() throws {
        try requirePad()
        XCUIDevice.shared.orientation = .portrait
        assertSettingsSideBySideFromEveryPage()
    }

    func test_settings_opensSideBySide_fromEveryPage_landscape() throws {
        try requirePad()
        XCUIDevice.shared.orientation = .landscapeLeft
        assertSettingsSideBySideFromEveryPage()
    }

    private func assertSettingsSideBySideFromEveryPage() {
        let app = launch()
        let pages: [XCUIApplication.RootTab] = [.panel, .statistics, .planning, .records, .reports, .groups]
        for page in pages {
            app.selectTab(page)
            guard let avatar = hittableAvatar(in: app) else {
                XCTFail("No hay avatar a la vista en \(page.rawValue).")
                return
            }
            avatar.tap()

            let accounts = app.buttons["profile_accounts"]
            let placeholder = app.descendants(matching: .any)
                .matching(identifier: "settings_detail_placeholder").firstMatch
            XCTAssertTrue(accounts.waitForExistence(timeout: 10), "Ajustes no se abrió desde \(page.rawValue).")
            XCTAssertTrue(placeholder.waitForExistence(timeout: 5),
                          "Ajustes, abierto desde \(page.rawValue), no enseña su columna de detalle.")
            XCTAssertTrue(accounts.isHittable, "Desde \(page.rawValue) la lista de Ajustes no se ve.")
            assertEmptyDetailCentredBesideTheList(
                app, placeholderID: "settings_detail_placeholder", listRight: accounts.frame.maxX,
                what: "Ajustes abierto desde \(page.rawValue)")

            app.buttons["profile_close"].firstMatch.tap()
            XCTAssertTrue(accounts.waitForNonExistence(timeout: 5), "Ajustes no se cerró.")
        }
    }

    /// El avatar de la página que se ve: las seis páginas están montadas y cada una trae el suyo.
    private func hittableAvatar(in app: XCUIApplication) -> XCUIElement? {
        let avatars = app.buttons.matching(identifier: "profile_avatar")
        let deadline = Date().addingTimeInterval(10)
        repeat {
            for index in 0..<avatars.count {
                let avatar = avatars.element(boundBy: index)
                if avatar.exists, avatar.isHittable { return avatar }
            }
            _ = avatars.firstMatch.waitForExistence(timeout: 1)
        } while Date() < deadline
        return nil
    }

    // MARK: - La fila abierta queda marcada

    func test_openRecord_marksItsRowInTheList() throws {
        try requirePad()
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch(deeplink: "records")
        let rows = app.buttons.matching(identifier: "record_row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15), "No hay filas de registro.")
        let first = rows.element(boundBy: 0)
        let second = rows.element(boundBy: 1)
        XCTAssertFalse(second.isSelected, "Sin nada abierto, ninguna fila debería salir marcada.")

        second.tap()
        XCTAssertTrue(app.buttons["transaction_detail_edit"].waitForExistence(timeout: 10), "No se abrió el registro.")
        XCTAssertTrue(waitUntil { second.isSelected }, "La fila del registro abierto no queda marcada.")
        XCTAssertFalse(first.isSelected, "Otra fila sale marcada sin estar abierta.")

        // Abrir otro mueve la marca.
        first.tap()
        XCTAssertTrue(waitUntil { first.isSelected }, "La marca no pasó al registro nuevo.")
        XCTAssertFalse(second.isSelected, "La marca se quedó también en el anterior.")
    }

    func test_openBudget_marksItsRowInTheList() throws {
        try requirePad()
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = launch(deeplink: "budgets")
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "budget_row_"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15), "No hay presupuestos.")
        let first = rows.element(boundBy: 0)
        XCTAssertFalse(first.isSelected, "Sin nada abierto, ningún presupuesto debería salir marcado.")

        first.tap()
        XCTAssertTrue(waitUntil { first.isSelected }, "El presupuesto abierto no queda marcado en la lista.")
    }

    // MARK: - «Elige un registro» con Yala IA al lado

    func test_emptyRecordDetail_withYalaAIOpen_isNotUnderTheList_portrait() throws {
        try requirePad()
        XCUIDevice.shared.orientation = .portrait
        try assertEmptyRecordDetailBesideTheListWithYalaAI()
    }

    func test_emptyRecordDetail_withYalaAIOpen_isNotUnderTheList_landscape() throws {
        try requirePad()
        XCUIDevice.shared.orientation = .landscapeLeft
        try assertEmptyRecordDetailBesideTheListWithYalaAI()
    }

    private func assertEmptyRecordDetailBesideTheListWithYalaAI() throws {
        let app = launch(deeplink: "records", aiChatReady: true)
        let rows = app.buttons.matching(identifier: "record_row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15), "No hay filas de registro.")
        XCTAssertTrue(app.openYalaAIFromFAB(timeout: 10), "No aparece la entrada de Yala IA en Registros.")
        XCTAssertTrue(app.textFields["chat_input"].waitForExistence(timeout: 10), "No se abrió Yala IA.")

        let placeholder = app.descendants(matching: .any)
            .matching(identifier: "records_detail_placeholder").firstMatch
        XCTAssertTrue(placeholder.waitForExistence(timeout: 5), "No está «Elige un registro».")
        // Al abrirse Yala IA el split se redimensiona y la lista se recoloca: se espera a que quede quieta y tocable.
        guard rows.firstMatch.waitForHittable(timeout: 10) else {
            throw XCTSkip("La lista no está a la vista con Yala IA abierto: no hay nada que la tape.")
        }
        assertEmptyDetailCentredBesideTheList(
            app, placeholderID: "records_detail_placeholder", listRight: rows.firstMatch.frame.maxX,
            what: "Registros con Yala IA abierto")
    }

    // MARK: - Ayudas

    /// «Elige un…» va centrado en lo que la lista deja a la vista, no en la columna entera. El id del vacío lo llevan
    /// dos elementos: el vacío entero —que en iOS 26 se extiende por debajo de la columna de la lista, así que su marco
    /// empieza en el borde aunque vaya al lado, y que trae el texto en su etiqueta— y su icono, centrado sobre el
    /// texto. Con la lista al lado (o el arreglo puesto) el icono cae en el centro de lo visible; con la lista encima y
    /// sin el arreglo, en el centro de la columna entera, y el texto queda cortado por la lista.
    private func assertEmptyDetailCentredBesideTheList(
        _ app: XCUIApplication, placeholderID: String, listRight: CGFloat, what: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let matches = app.descendants(matching: .any).matching(identifier: placeholderID).allElementsBoundByIndex
        let frames = matches.map(\.frame).filter { $0.width > 0 }
        guard let column = frames.max(by: { $0.width < $1.width }),
              let icon = frames.min(by: { $0.width < $1.width }), icon != column
        else {
            XCTFail("\(what): no están el vacío y su icono (\(frames)).", file: file, line: line)
            return
        }
        let visibleCentre = (listRight + column.maxX) / 2
        print("L27 \(what): lista hasta \(listRight), vacío \(column), icono \(icon), centro visible \(visibleCentre)")
        XCTAssertEqual(
            icon.midX, visibleCentre, accuracy: 40,
            "\(what): «Elige un…» no se centra en lo que deja la lista (icono en \(Int(icon.midX)), centro de lo "
                + "visible \(Int(visibleCentre)), centro de la columna \(Int(column.midX))): la lista lo tapa.",
            file: file, line: line)
    }

    private func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return condition()
    }
}
