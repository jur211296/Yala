//
//  Finde23ProductoDecididoUITests.swift
//  YalaUITests
//
//  Lote 5 de 2.3 (fin de semana del 28-nov-2026), en pantalla:
//
//  - Estadísticas con pocos datos (decisión 27: F1 + F2 + F4): con la semilla `minimal` (7 días de registros) la tarjeta
//    del día de la semana dice cuándo estará y la gráfica de saldo dice cuánto cambió; en Distribución ninguna fila dice
//    «N/A».
//  - «Apuntarlo ahora» deja el aviso «Apuntaste … · Deshacer» y «Ya no está pagado» pregunta (decisión 24: D1 + D2).
//  - La oferta de prueba de Pro dice «Te avisamos antes de que termine la prueba» con permiso de avisos.
//  - «Pagos que se repiten» tiene su fila en Ajustes y la abre.
//
//  Los casos `test_capturas_*` solo dejan capturas, sin aserciones de lo nuevo: se corrieron sobre la base para el «antes».
//  Las aserciones van en los demás. La lógica la fijan los tests de `YalaTests/Finde23ProductoDecidido/`.
//

import XCTest

final class Finde23ProductoDecididoUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Ayudantes

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Desliza despacio hasta dejar el elemento en la franja central (uno rápido lo subía bajo la barra de chips).
    @discardableResult
    private func scrollToCenter(_ app: XCUIApplication, _ target: XCUIElement, maxSwipes: Int = 14) -> Bool {
        let window = app.windows.firstMatch
        for _ in 0..<maxSwipes {
            let height = window.frame.height
            if target.exists, !target.frame.isEmpty {
                let frame = target.frame
                if frame.minY > height * 0.15, frame.maxY < height * 0.85 { return true }
                if frame.maxY <= height * 0.15 {
                    window.swipeDown(velocity: .slow)
                    continue
                }
            }
            window.swipeUp(velocity: .slow)
        }
        return target.exists
    }

    /// `period`: «Este mes» por defecto, porque con «Todo el tiempo» no hay período anterior y Distribución no pinta chips
    /// de cambio. Lo que necesita la semana entera del seed pide «Últimos 7 días»: los primeros días del mes, «Este mes»
    /// solo trae un día y la gráfica de saldo no tiene de dónde partir (nocturna del 1-dic-2026).
    private func launchStatistics(_ app: XCUIApplication, tab: String, period: String = "thisMonth") {
        app.launchForUITest(seed: "minimal", deeplinkURL: "yaladev://statistics/\(tab)",
                            extraArguments: ["-defaultPeriod", period])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
    }

    /// `longUndo`: el aviso con «Deshacer» dura 30 s, para el caso que lo toca tras otra espera (regla de `testing.md`).
    /// Los demás lo dejan con su duración normal y esperan a que se retire antes de tocar lo de abajo.
    private func launchPlanning(_ app: XCUIApplication, longUndo: Bool = false) {
        app.launchForUITest(pro: true, scheduledSeedDay: 1,
                            extraArguments: longUndo ? ["-uitest-undo-notice-seconds", "30"] : [])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
    }

    /// El detalle del primer pago por pagar, con su mes apuntado por «Ya lo pagué → Apuntarlo ahora».
    private func recordFirstPendingPayment(_ app: XCUIApplication) {
        app.openScheduledPaymentsList()
        let row = app.buttons["scheduled_payment_row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "No se montó ninguna fila de pagos.")
        row.tap()
        XCTAssertTrue(element(app, "scheduled_detail_status").waitForExistence(timeout: 5), "No se abrió el detalle.")
        app.buttons["scheduled_detail_paid_button"].tap()
        let recordNow = app.buttons["scheduled_paid_record_now"]
        XCTAssertTrue(recordNow.waitForExistence(timeout: 5), "La hoja «Ya lo pagué» no ofreció «Apuntarlo ahora».")
        recordNow.tap()
        XCTAssertTrue(element(app, "scheduled_detail_month_paid").waitForExistence(timeout: 8), "El mes no quedó pagado.")
    }

    /// El aviso «Apuntaste … · Deshacer» ocupa la parte de abajo y no se despide con un gesto: se espera a que se retire.
    private func waitForRecordedNoticeToLeave(_ app: XCUIApplication) {
        XCTAssertTrue(element(app, "scheduled_recorded_notice").waitForNonExistence(timeout: 12),
                      "El aviso «Apuntaste …» no se retiró.")
    }

    /// «Ya no está pagado» de la fecha pagada: el menú de su fila.
    private func tapNoLongerPaid(_ app: XCUIApplication) {
        let paidRow = app.buttons.matching(
            NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "scheduled_occurrence", "Pagado")).firstMatch
        XCTAssertTrue(paidRow.waitForExistence(timeout: 5), "No hay filas de fechas en el detalle.")
        scrollToCenter(app, paidRow)
        paidRow.tap()
        let unlink = app.buttons["Ya no está pagado"].firstMatch
        XCTAssertTrue(unlink.waitForExistence(timeout: 5), "El menú de la fecha pagada no ofreció «Ya no está pagado».")
        unlink.tap()
    }

    // MARK: - Capturas (antes y después)

    func test_capturas_1_tendencias() {
        let app = XCUIApplication()
        launchStatistics(app, tab: "trends")
        XCTAssertTrue(element(app, "stats_tab_trends").waitForExistence(timeout: 15), "La tab Tendencias no montó.")
        sleep(2)
        attach(app, "1-tendencias-saldo")
        let weekday = app.staticTexts["Gasto por día de la semana"].firstMatch
        scrollToCenter(app, weekday)
        attach(app, "2-tendencias-dia-de-la-semana")
        let summary = element(app, "trends_insight_title")
        scrollToCenter(app, summary)
        app.swipeUp()
        attach(app, "3-tendencias-resumen")
    }

    func test_capturas_2_distribucion() {
        let app = XCUIApplication()
        launchStatistics(app, tab: "categories")
        XCTAssertTrue(element(app, "stats_tab_categories").waitForExistence(timeout: 15), "La tab Distribución no montó.")
        sleep(2)
        app.swipeUp()
        attach(app, "4-distribucion-filas")
    }

    func test_capturas_3_planificacion() {
        let app = XCUIApplication()
        launchPlanning(app)
        recordFirstPendingPayment(app)
        sleep(1)
        attach(app, "5-apuntado")
        waitForRecordedNoticeToLeave(app)
        tapNoLongerPaid(app)
        sleep(1)
        attach(app, "6-ya-no-esta-pagado")
    }

    func test_capturas_4_oferta_y_ajustes() {
        let app = XCUIApplication()
        app.launchForUITest(trialOffer: true, extraArguments: ["-uitest-notifications-authorized"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let timeline = element(app, "pro_trial_timeline")
        XCTAssertTrue(timeline.waitForExistence(timeout: 15), "La oferta de prueba no pintó «Así funciona la prueba».")
        scrollToCenter(app, timeline)
        attach(app, "7-oferta-de-prueba")
        app.terminate()

        let settings = XCUIApplication()
        settings.launchForUITest()
        XCTAssertTrue(settings.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        settings.openProfile()
        let favorites = settings.buttons["profile_favorites"]
        XCTAssertTrue(favorites.waitForExistence(timeout: 10), "No apareció «Registros favoritos».")
        scrollToCenter(settings, favorites)
        attach(settings, "8-ajustes-organizacion")
        let row = settings.buttons["profile_recurring_proposals"]
        if row.exists {
            row.tap()
            XCTAssertTrue(settings.switches.firstMatch.waitForExistence(timeout: 5))
            attach(settings, "9-pagos-que-se-repiten")
        }
    }

    // MARK: - Lo nuevo, con aserciones

    /// F1 + F4: con una semana de registros, la tarjeta del día dice cuándo estará y la gráfica de saldo, cuánto cambió.
    func test_tendencias_conUnaSemana_esperaYDiceCuantoCambio() {
        let app = XCUIApplication()
        launchStatistics(app, tab: "trends", period: "last7Days")
        XCTAssertTrue(element(app, "stats_tab_trends").waitForExistence(timeout: 15), "La tab Tendencias no montó.")
        XCTAssertTrue(element(app, "trends_balance_start_end").waitForExistence(timeout: 15),
                      "La gráfica de saldo no dice de dónde partió y dónde está.")
        let waiting = element(app, "weekday_waiting_card")
        XCTAssertTrue(scrollToCenter(app, waiting), "La tarjeta del día de la semana no dice cuándo estará.")
        XCTAssertFalse(element(app, "weekday_priciest_line").exists, "Con una semana no nombra el día más caro.")
        XCTAssertFalse(element(app, "trends_insight_bullet_weekday").exists,
                       "El resumen no habla del día de la semana mientras la tarjeta espera.")
    }

    /// F2: ninguna fila de Distribución dice «N/A».
    func test_distribucion_sinNA() {
        let app = XCUIApplication()
        launchStatistics(app, tab: "categories")
        XCTAssertTrue(element(app, "stats_tab_categories").waitForExistence(timeout: 15), "La tab Distribución no montó.")
        sleep(2)
        XCTAssertFalse(app.staticTexts["N/A"].exists, "Una fila de Distribución sigue diciendo «N/A».")
    }

    /// D1: «Apuntarlo ahora» deja «Apuntaste … · Deshacer», y «Deshacer» devuelve la fecha a por pagar.
    func test_apuntar_dejaDeshacer_yDeshacerDevuelveLaFecha() {
        let app = XCUIApplication()
        launchPlanning(app, longUndo: true)
        recordFirstPendingPayment(app)
        let undo = app.buttons["scheduled_recorded_undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Tras apuntar no salió «Apuntaste … · Deshacer».")
        undo.tap()
        XCTAssertTrue(app.buttons["record_deleted_undo"].waitForExistence(timeout: 5),
                      "El registro no espera su borrado con su propio «Deshacer», como en Registros.")
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: element(app, "scheduled_detail_month_paid"))
        waitForExpectations(timeout: 8)
    }

    /// D2: «Ya no está pagado» pregunta; «Cancelar» no cambia nada.
    func test_yaNoEstaPagado_pregunta_yCancelarNoCambiaNada() {
        let app = XCUIApplication()
        launchPlanning(app)
        recordFirstPendingPayment(app)
        waitForRecordedNoticeToLeave(app)
        tapNoLongerPaid(app)
        let delete = app.buttons["Borrar el registro"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "«Ya no está pagado» no preguntó qué hacer con el registro.")
        XCTAssertTrue(app.buttons["Dejarlo suelto"].firstMatch.exists, "Falta «Dejarlo suelto».")
        app.buttons["Cancelar"].firstMatch.tap()
        XCTAssertTrue(element(app, "scheduled_detail_month_paid").waitForExistence(timeout: 3),
                      "Cancelar cambió el pago: el mes ya no está pagado.")
    }

    /// La oferta de prueba promete el aviso cuando hay permiso de avisos.
    func test_ofertaDePrueba_diceQueAvisa() {
        let app = XCUIApplication()
        app.launchForUITest(trialOffer: true, extraArguments: ["-uitest-notifications-authorized"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(element(app, "pro_trial_timeline").waitForExistence(timeout: 15), "Falta «Así funciona la prueba».")
        let line = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Te avisamos antes de que termine")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 5), "La oferta no dice que avisa antes de que termine la prueba.")
    }

    /// La fila «Pagos que se repiten» de Ajustes abre su pantalla, con el interruptor.
    func test_ajustes_filaPagosQueSeRepiten_abreSuPantalla() {
        let app = XCUIApplication()
        app.launchForUITest()
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.openProfile()
        let row = app.buttons["profile_recurring_proposals"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Ajustes no tiene la fila «Pagos que se repiten».")
        scrollToCenter(app, row)
        row.tap()
        XCTAssertTrue(app.navigationBars["Pagos que se repiten"].waitForExistence(timeout: 5),
                      "La fila no abrió «Pagos que se repiten».")
        XCTAssertTrue(element(app, "recurring_settings_toggle").waitForExistence(timeout: 5), "Falta el interruptor.")
        XCTAssertFalse(app.buttons["recurring_settings_done"].exists, "Empujada en Ajustes no lleva «Listo».")
    }
}
