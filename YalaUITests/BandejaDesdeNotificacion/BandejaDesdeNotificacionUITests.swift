//
//  BandejaDesdeNotificacionUITests.swift
//  YalaUITests
//
//  Tocar la notificación de un movimiento del banco cuando el borrador todavía no llegó (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`). Hasta el 6-dic la Bandeja se abría vacía y no se enteraba
//  cuando llegaba: había que cerrar la app. Ahora dice «Buscando…» y abre el borrador en cuanto llega.
//
//  El simulador no deja tocar el banner: el toque se finge con `-uitest-inbox-notification-tap`, por el mismo
//  `NotificationService.routeTap` que el real. Que el borrador «llegue» 4 s después lo finge `-uitest-bank-mail-late`, que
//  sustituye solo la pregunta a la cola (sin sesión de la nube no responde en el simulador) y lo crea por el camino de
//  verdad, con el mismo id que nombra el enlace.
//

import XCTest

final class BandejaDesdeNotificacionUITests: XCTestCase {
    private let mailDraftID = "dddddddd-dddd-4ddd-8ddd-dddddddddddd"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private enum Estado: String { case frio = "cold", segundoPlano = "warm-tap-first" }

    private func lanzar(_ estado: Estado) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: [
            "-uitest-inbox-notification-tap", estado.rawValue,
            "-uitest-notification-tap-link", "inbox/mail/\(mailDraftID)",
            "-uitest-bank-mail-late", "4",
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

    /// La Bandeja dice que lo está buscando y, cuando llega, abre ESE borrador sin cerrar la app.
    private func assertBuscaYAbre(_ app: XCUIApplication) {
        let buscando = app.descendants(matching: .any)["inbox_bank_search"].firstMatch
        XCTAssertTrue(buscando.waitForExistence(timeout: 40),
                      "Con el borrador sin llegar, la Bandeja no dijo que lo está buscando (vacía en silencio).")

        let note = app.textFields["draft_editor_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 30),
                      "El borrador llegó y la Bandeja no lo abrió: había que cerrar la app.")
        XCTAssertEqual(note.value as? String, "TAMBO SAN ISIDRO", "Abrió otro borrador.")
        XCTAssertFalse(app.descendants(matching: .any)["inbox_bank_search"].firstMatch.exists,
                       "Con el borrador ya abierto, «Buscando…» sigue puesto.")
    }

    func test_conLaAppCerrada_buscaElMovimiento_yLoAbreCuandoLlega() {
        assertBuscaYAbre(lanzar(.frio))
    }

    func test_conLaAppEnSegundoPlano_buscaElMovimiento_yLoAbreCuandoLlega() {
        assertBuscaYAbre(lanzar(.segundoPlano))
    }
}
