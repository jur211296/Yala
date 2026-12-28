//
//  BandejaDesdeNotificacionUITests.swift
//  YalaUITests
//
//  Tocar la notificación de un movimiento del banco cuando el borrador todavía no llegó (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`). Hasta el 6-dic la Bandeja se abría vacía y no se enteraba
//  cuando llegaba: había que cerrar la app. Ahora dice «Buscando…» y abre el borrador en cuanto llega.
//
//  El simulador no deja tocar el banner: el toque se finge con `-uitest-inbox-notification-tap`, por el mismo
//  `NotificationService.routeTap` que el real. Que el borrador «llegue» 16 s después lo finge `-uitest-bank-mail-late`, que
//  sustituye solo la pregunta a la cola (sin sesión de la nube no responde en el simulador) y lo crea por el camino de
//  verdad, con el mismo id que nombra el enlace.
//
//  Y si no llega dentro de la búsqueda (ticket `2026-12-07-movimiento-banco-perdido-bandeja`), la Bandeja ya no quita el
//  aviso en silencio: dice que aparecerá en cuanto llegue y ofrece «Reintentar». Ese caso lanza con 999 s de retraso.
//
//  Desde el 15-dic (card YAL-364) cuando llega no se abre la hoja del registro: la Bandeja lo deja a la vista y lo resalta.
//

import XCTest

final class BandejaDesdeNotificacionUITests: XCTestCase {
    private let mailDraftID = "dddddddd-dddd-4ddd-8ddd-dddddddddddd"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private enum Estado: String { case frio = "cold", segundoPlano = "warm-tap-first" }

    /// 16 s y no 4: el reloj corre dentro de la app desde su primera pregunta, y en el primer arranque tras instalar el
    /// borrador ya había llegado cuando XCUITest miraba. Con 16, llega en la mirada de los 22 s (`instantes`) y aún queda la de 30.
    private func lanzar(_ estado: Estado, llegaA segundos: Int = 16) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: [
            "-uitest-inbox-notification-tap", estado.rawValue,
            "-uitest-notification-tap-link", "inbox/mail/\(mailDraftID)",
            "-uitest-bank-mail-late", String(segundos),
        ])
        if estado == .segundoPlano {
            XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground, timeout: 15), "Yala no pasó a segundo plano.")
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "Yala no volvió delante.")
        }
        return app
    }

    /// La Bandeja dice que lo está buscando y, cuando llega, deja ESE borrador a la vista y resaltado, sin abrirlo.
    private func assertBuscaYResalta(_ app: XCUIApplication) {
        let buscando = app.descendants(matching: .any)["inbox_bank_search"].firstMatch
        XCTAssertTrue(buscando.waitForExistence(timeout: 40),
                      "Con el borrador sin llegar, la Bandeja no dijo que lo está buscando (vacía en silencio).")

        let resaltada = app.descendants(matching: .any)["inbox_fila_resaltada"].firstMatch
        XCTAssertTrue(resaltada.waitForExistence(timeout: 40),
                      "El borrador llegó y la Bandeja no lo resaltó: había que cerrar la app.")
        XCTAssertTrue(app.buttons["inbox_draft_row_TAMBO SAN ISIDRO"].firstMatch.exists, "Resaltó otro borrador.")
        XCTAssertFalse(app.textFields["draft_editor_note"].exists,
                       "Abrió la hoja del registro suelto: desde ahí no se puede unir a otro (YAL-364).")
        XCTAssertFalse(app.descendants(matching: .any)["inbox_bank_search"].firstMatch.exists,
                       "Con el borrador ya a la vista, «Buscando…» sigue puesto.")
    }

    func test_conLaAppCerrada_buscaElMovimiento_yLoResaltaCuandoLlega() {
        assertBuscaYResalta(lanzar(.frio))
    }

    func test_conLaAppEnSegundoPlano_buscaElMovimiento_yLoResaltaCuandoLlega() {
        assertBuscaYResalta(lanzar(.segundoPlano))
    }

    /// La búsqueda se acaba sin encontrarlo: la Bandeja lo dice (sin la rueda) y «Reintentar» vuelve a buscar.
    func test_noLlega_laBandejaLoDiceYOfreceReintentar() {
        let app = lanzar(.frio, llegaA: 999)
        let buscando = app.descendants(matching: .any)["inbox_bank_search"].firstMatch
        XCTAssertTrue(buscando.waitForExistence(timeout: 40), "La Bandeja no dijo que lo está buscando.")

        let noLlego = app.descendants(matching: .any)["inbox_bank_not_arrived"].firstMatch
        XCTAssertTrue(noLlego.waitForExistence(timeout: 60),
                      "La búsqueda se acabó y la Bandeja quitó el aviso sin decir que el movimiento no llegó.")
        XCTAssertFalse(buscando.exists, "Con la búsqueda acabada sigue diciendo «Buscando…».")

        let reintentar = app.buttons["inbox_bank_search_retry"].firstMatch
        XCTAssertTrue(reintentar.waitForExistence(timeout: 5), "No hay «Reintentar».")
        reintentar.tap()
        XCTAssertTrue(app.descendants(matching: .any)["inbox_bank_search"].firstMatch.waitForExistence(timeout: 10),
                      "«Reintentar» no volvió a buscar.")
        XCTAssertFalse(app.descendants(matching: .any)["inbox_bank_not_arrived"].firstMatch.exists,
                       "Buscando otra vez y el aviso de que no llegó sigue puesto.")
    }
}
