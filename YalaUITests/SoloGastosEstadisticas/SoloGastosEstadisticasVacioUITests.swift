//
//  SoloGastosEstadisticasVacioUITests.swift
//  YalaUITests
//
//  «Solo gastos» sin ningún gasto: el hero de las cuatro pestañas de Estadísticas dice «Gastos del período» y «Sin
//  gastos aún» (período en curso) o «Sin gastos en este período» (cerrado), y Registros no culpa a unos filtros que la
//  persona no puso. Lote C de la auditoría «Solo gastos» (2026-12).
//
//  Antes: el hero de Resumen se quedaba solo con la píldora del período, y Registros decía «No hay registros con estos
//  filtros» con un «Limpiar filtros» que no limpiaba nada (el único filtro era el del modo).
//
//  Seed `sin-registros` y `-uitest-expenses-only`.
//

import XCTest

final class SoloGastosEstadisticasVacioUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// `-uitest-expenses-only` PERSISTE: un arranque con `-uitest-reset` lo apaga (molde de `ExpensesOnlyHeroesUITests`).
    override func tearDown() {
        let cleanup = XCUIApplication()
        cleanup.launchForUITest(seed: nil)
        _ = cleanup.waitForUITestReady()
        cleanup.terminate()
        super.tearDown()
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(seed: "sin-registros", extraArguments: ["-uitest-expenses-only", "-defaultPeriod", "thisMonth"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openChip(_ app: XCUIApplication, _ identifier: String) {
        let chip = app.buttons[identifier]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "No apareció el chip \(identifier).")
        chip.tap()
    }

    /// El hero vacío del modo: el rótulo del gasto y, en el sitio de la cifra, el texto del vacío.
    private func assertEmptyHero(_ app: XCUIApplication, says expected: String, in place: String,
                                 file: StaticString = #filePath, line: UInt = #line) {
        let caption = app.staticTexts["stats_hero_caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 15),
                      "\(place): el hero vacío no tiene rótulo; solo queda la píldora.", file: file, line: line)
        XCTAssertEqual(caption.label, "Gastos del período", "\(place): el rótulo no es el del gasto.",
                       file: file, line: line)
        let empty = app.staticTexts["stats_hero_empty"]
        XCTAssertTrue(empty.waitForExistence(timeout: 10), "\(place): falta el texto del vacío en el hero.",
                      file: file, line: line)
        XCTAssertEqual(empty.label, expected, "\(place): el vacío del hero no dice lo esperado.", file: file, line: line)
    }

    func test_withoutExpenses_everyTabSaysSo_andRecordsDoesNotBlameFilters() {
        let app = launch()
        app.selectTab(.statistics)

        assertEmptyHero(app, says: "Sin gastos aún", in: "Resumen")
        capture(app, "solo-gastos-vacio-resumen")

        openChip(app, "detail_chip_tendencias")
        assertEmptyHero(app, says: "Sin gastos aún", in: "Tendencias")

        openChip(app, "detail_chip_categorías")
        assertEmptyHero(app, says: "Sin gastos aún", in: "Distribución")

        openChip(app, "detail_chip_registros")
        assertEmptyHero(app, says: "Sin gastos aún", in: "Registros")
        XCTAssertFalse(app.buttons["Limpiar filtros"].exists,
                       "Registros ofrece «Limpiar filtros» cuando el único filtro es el del modo.")
        XCTAssertFalse(app.staticTexts["No hay registros con estos filtros"].exists,
                       "Registros culpa a unos filtros que la persona no puso.")
        capture(app, "solo-gastos-vacio-registros")

        // Período cerrado: el vacío ya no promete que vendrán gastos.
        let previous = app.buttons["stats_period_previous"]
        XCTAssertTrue(previous.waitForExistence(timeout: 10), "No apareció la flecha del período anterior.")
        previous.tap()
        assertEmptyHero(app, says: "Sin gastos en este período", in: "Registros, mes pasado")
        XCTAssertFalse(app.buttons["Limpiar filtros"].exists, "Mes pasado: vuelve «Limpiar filtros».")
        capture(app, "solo-gastos-vacio-registros-cerrado")
    }
}
