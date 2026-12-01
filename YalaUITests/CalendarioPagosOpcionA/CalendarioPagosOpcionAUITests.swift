//
//  CalendarioPagosOpcionAUITests.swift
//  YalaUITests
//
//  Calendario de Pagos planificados, opción A (Jürgen, 29-nov-2026): el mes en tres cápsulas sobre el calendario y, al
//  tocar un día, la lista de ese día con su total en la cabecera. Seed `minimal` sembrado como si hoy fuera el día 1
//  (`-uitest-scheduled-seed-day 1`): el primer pago del seed vence el día 3, así que del día 5 en adelante hay fechas
//  vencidas y sale su cápsula; los días 1 y 2 no hay ninguna y la cápsula no sale (la nocturna del 1-dic-2026 lo pilló:
//  la prueba daba por hecho que siempre había vencidos). Los días 3 y 4 no se afirma: depende de la hora.
//

import XCTest

final class CalendarioPagosOpcionAUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Arrastres cortos hasta dejar el elemento en la franja central (bajo la barra de chips `isHittable` miente).
    private func bringToMiddle(_ app: XCUIApplication, _ target: XCUIElement) {
        let window = app.windows.firstMatch.frame
        for _ in 0..<10 {
            let frame = target.frame
            if target.exists, frame.minY > window.height * 0.3, frame.maxY < window.height * 0.75 { return }
            let start = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            let end = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
    }

    func test_calendar_monthInThreeCapsules_andTheDayListCarriesItsTotal() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, scheduledSeedDay: 1)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openScheduledPaymentsList()

        app.buttons["scheduled_view_mode_calendar"].tap()
        XCTAssertTrue(element(app, "scheduled_calendar_total_paid").waitForExistence(timeout: 5), "Falta la cápsula de pagado.")
        XCTAssertTrue(element(app, "scheduled_calendar_total_to_pay").exists, "Falta la cápsula de por pagar.")
        let today = Calendar.current.component(.day, from: Date())
        if today >= 5 {
            XCTAssertTrue(element(app, "scheduled_calendar_total_overdue").exists, "Con fechas vencidas falta su cápsula.")
        } else if today <= 2 {
            XCTAssertFalse(element(app, "scheduled_calendar_total_overdue").exists, "Sin nada vencido sobra su cápsula.")
        }
        XCTAssertTrue(element(app, "scheduled_calendar_legend").exists, "El calendario no lleva leyenda.")
        // Sin día elegido no hay total del día.
        XCTAssertFalse(element(app, "scheduled_calendar_day_total").exists)

        // El día 3 tiene el gimnasio del seed: al tocarlo, su total sale en la cabecera de la lista.
        let day = app.buttons["scheduled_calendar_day_3"]
        XCTAssertTrue(day.waitForExistence(timeout: 5), "No se montó la celda del día 3.")
        bringToMiddle(app, day)
        day.tap()
        XCTAssertTrue(day.isSelected, "El toque no eligió el día 3.")
        XCTAssertTrue(element(app, "scheduled_calendar_day_total").waitForExistence(timeout: 5), "La lista del día no lleva su total.")

        // «Ver todo» vuelve al mes entero y el total del día se va.
        app.buttons["scheduled_calendar_show_all"].tap()
        XCTAssertTrue(element(app, "scheduled_calendar_day_total").waitForNonExistence(timeout: 5))
    }
}
