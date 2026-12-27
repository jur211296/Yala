//
//  CalendarioPagosOpcionAUITests.swift
//  YalaUITests
//
//  Calendario de Pagos planificados, opción A (Jürgen, 29-nov-2026): el mes en tres cápsulas sobre el calendario y, al
//  tocar un día, la lista de ese día con su total en la cabecera. Seed `minimal` sembrado como si hoy fuera el día 1
//  (`-uitest-scheduled-seed-day 1`). La cápsula de vencidos se compara con las celdas del calendario: no se deduce del
//  día del mes, porque la semilla de registros paga los pagos de los últimos 7 días (la nocturna del 1-dic-2026 pilló el
//  «siempre hay vencidos» y el 5-dic el «desde el día 5 hay vencidos»).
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

    /// Arrastra lo justo, hacia arriba o hacia abajo, hasta dejar el elemento en la franja central (bajo la barra de chips
    /// `isHittable` miente). Lento y con el dedo quieto al soltar, para que la lista no siga por inercia: el arrastre de
    /// antes solo subía y, si se pasaba, los siguientes alejaban más el día (gate del 25-dic-2026).
    private func bringToMiddle(_ app: XCUIApplication, _ target: XCUIElement,
                               file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.firstMatch
        let height = window.frame.height
        for _ in 0..<10 {
            guard target.exists else { break }
            let frame = target.frame
            if frame.minY > height * 0.3, frame.maxY < height * 0.75 { return }
            // Hasta el centro de la franja, con tope para que el dedo no salga de la lista.
            let shift = max(-height * 0.25, min(height * 0.25, height * 0.525 - frame.midY))
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: shift < 0 ? 0.7 : 0.45))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: shift)),
                        withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTFail("El elemento no llegó a la franja central.", file: file, line: line)
    }

    func test_calendar_monthInThreeCapsules_andTheDayListCarriesItsTotal() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, scheduledSeedDay: 1)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openScheduledPaymentsList()

        app.buttons["scheduled_view_mode_calendar"].tap()
        XCTAssertTrue(element(app, "scheduled_calendar_total_paid").waitForExistence(timeout: 5), "Falta la cápsula de pagado.")
        XCTAssertTrue(element(app, "scheduled_calendar_total_to_pay").exists, "Falta la cápsula de por pagar.")
        // Que haya algo vencido depende del día: la semilla de registros cubre los últimos 7 días y paga cada pago
        // planificado cuyo día cae dentro, así que del 5 al ~10 el alquiler y el gimnasio salen pagados y no hay vencidos
        // (medido el 7-dic-2026: «Pagaste S/ 2,350»). La cápsula se compara con las celdas del mismo calendario, que dicen
        // «Vencido» en su valor: sale si alguna lo dice, y no sale si ninguna.
        let overdueDays = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND value == %@", "scheduled_calendar_day_", "Vencido"))
        XCTAssertTrue(app.buttons["scheduled_calendar_day_1"].waitForExistence(timeout: 5), "No se montó la celda del día 1.")
        if overdueDays.count > 0 {
            XCTAssertTrue(element(app, "scheduled_calendar_total_overdue").exists, "Con fechas vencidas falta su cápsula.")
        } else {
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
