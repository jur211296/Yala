//
//  BuscarEnGrupoUITests.swift
//  YalaUITests
//
//  Buscar dentro de un grupo (lote P09, card YAL-13). En «Viaje a Cusco» (seed `grupos`): en reposo el campo no se ve;
//  al tirar de la lista asoma; filtra por quién pagó, por importe y por descripción; y sin coincidencias enseña su vacío.
//  Las capturas van a `YALA_CAPTURES` si está puesta, en claro y en oscuro.
//

import XCTest

final class BuscarEnGrupoUITests: XCTestCase {

    private let variants: [(name: String, args: [String])] = [("claro", ["-userTheme", "1"]), ("oscuro", [])]

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURES"], !dir.isEmpty else { return }
        do {
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }

    private func row(_ app: XCUIApplication, _ description: String) -> XCUIElement {
        app.buttons["group_expense_row_\(description)"]
    }

    private func openGroup(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let card = app.buttons.matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Viaje a Cusco")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), "No apareció «Viaje a Cusco».")
        card.tap()
        XCTAssertTrue(row(app, "Mercado").waitForExistence(timeout: 15), "El detalle no enseñó los gastos.")
        return app
    }

    private func search(_ app: XCUIApplication, _ text: String) {
        let field = app.textFields["group_search_field"]
        let clear = app.buttons["group_search_clear"]
        if field.exists, clear.exists {
            clear.tap()
            XCTAssertTrue(field.waitForNonExistence(timeout: 5), "La X no escondió el buscador.")
        }
        if !field.exists {
            // Tirar de la lista desde una fila (en la pantalla hay otros scrolls: la barra de chips).
            let start = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "group_expense_row_"))
                .firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 220)))
        }
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Tirar de la lista no hizo asomar el buscador.")
        field.tap()
        // El Intro busca y baja el teclado: lo filtrado queda a la vista.
        field.typeText(text + "\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no bajó al buscar.")
        XCTAssertEqual(field.value as? String, text, "El texto no quedó en el buscador.")
    }

    func test_buscarEnGrupo_porPagadorImporteYDescripcion_ySinResultados() {
        for variant in variants {
            let app = openGroup(variant.args)

            // En reposo el campo no ocupa sitio: la pantalla es la de siempre.
            XCTAssertFalse(app.textFields["group_search_field"].exists, "El buscador se ve sin tirar de la lista.")
            capture(app, "antes-\(variant.name)")

            // Quién pagó: Ana pagó «Mercado», no «Souvenirs».
            search(app, "Ana")
            XCTAssertTrue(row(app, "Mercado").waitForExistence(timeout: 5))
            XCTAssertTrue(row(app, "Souvenirs").waitForNonExistence(timeout: 5), "«Ana» no filtró por quién pagó.")
            capture(app, "despues-pagador-\(variant.name)")

            // Importe con separador decimal: 240.00 → «Cena grupal».
            search(app, "240,00")
            XCTAssertTrue(row(app, "Cena grupal").waitForExistence(timeout: 5), "«240,00» no encontró «Cena grupal».")
            XCTAssertFalse(row(app, "Mercado").exists)
            capture(app, "despues-importe-\(variant.name)")

            // Descripción, sin mayúsculas.
            search(app, "taxi")
            XCTAssertTrue(row(app, "Taxi aeropuerto").waitForExistence(timeout: 5))

            // Sin coincidencias: su vacío, no «Sin gastos».
            search(app, "pizza")
            XCTAssertTrue(app.descendants(matching: .any)["group_search_no_results"].waitForExistence(timeout: 5),
                          "Sin coincidencias no salió «Sin resultados».")
            capture(app, "despues-sin-resultados-\(variant.name)")

            // La X lo vacía y lo vuelve a esconder.
            app.buttons["group_search_clear"].tap()
            XCTAssertTrue(app.textFields["group_search_field"].waitForNonExistence(timeout: 5))
            XCTAssertTrue(row(app, "Mercado").waitForExistence(timeout: 5))
            app.terminate()
        }
    }
}
