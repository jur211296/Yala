//
//  Paridad4GruposUITests.swift
//  YalaUITests
//
//  Lo que el grupo del iPhone gana de Yala web (YAL-892): «Recordar» y «Marcar todo como pagado» en Saldos, y los enlaces
//  de invitación en Miembros, con la lista fingida (`-uitest-invite-links`). Las capturas van a `YALA_CAPTURES`.
//

import XCTest

final class Paridad4GruposUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["YALA_CAPTURES"], !dir.isEmpty else { return }
        do {
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }

    private func abrirGrupo(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let card = app.buttons.matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Viaje a Cusco")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), "No apareció «Viaje a Cusco».")
        card.tap()
        return app
    }

    func test_saldos_recuerda_yMarcaTodoComoPagado_conDeshacer() {
        // El aviso dura 5 s y en el runner del CI cada consulta cuesta 1-3 s.
        let app = abrirGrupo(["-uitest-undo-notice-seconds", "30"])
        let saldos = app.buttons["group_detail_tab_balances"].firstMatch
        XCTAssertTrue(saldos.waitForExistence(timeout: 15), "El detalle no enseñó Saldos.")
        saldos.tap()
        let recordar = app.buttons.matching(identifier: "group_debt_remind")
        XCTAssertTrue(recordar.firstMatch.waitForExistence(timeout: 10), "No sale «Recordar».")
        XCTAssertEqual(recordar.count, 2, "«Recordar» va solo en lo que te deben.")
        capture(app, "despues-saldos-oscuro")

        let todo = app.buttons["group_mark_all_paid"].firstMatch
        for _ in 0..<4 where !todo.isHittable { app.swipeUp() }
        XCTAssertTrue(todo.isHittable, "No sale «Marcar todo como pagado».")
        todo.tap()
        let confirmar = app.alerts.buttons["group_mark_all_confirm"].firstMatch
        XCTAssertTrue(confirmar.waitForExistence(timeout: 5), "No pregunta antes de apuntar.")
        capture(app, "despues-marcar-todo-oscuro")
        confirmar.tap()
        let deshacer = app.buttons["group_mark_all_undo"].firstMatch
        XCTAssertTrue(deshacer.waitForExistence(timeout: 5), "No ofrece «Deshacer».")
        XCTAssertFalse(app.buttons["group_debt_remind"].exists, "Siguen las deudas tras marcar todo.")
        deshacer.tap()
        XCTAssertTrue(recordar.firstMatch.waitForExistence(timeout: 5), "«Deshacer» no devolvió las deudas.")
    }

    func test_miembros_enlaces_revocaUno() {
        let app = abrirGrupo(["-userTheme", "1", "-uitest-invite-links"])
        let miembros = app.buttons["group_members_button"].firstMatch
        XCTAssertTrue(miembros.waitForExistence(timeout: 15), "El detalle no enseñó el botón de Miembros.")
        miembros.tap()
        let filas = app.descendants(matching: .any).matching(identifier: "group_invite_link_row")
        XCTAssertTrue(app.buttons["group_members_invite_share"].waitForExistence(timeout: 10), "No se abrió Miembros.")
        let acciones = app.buttons.matching(identifier: "group_invite_link_actions")
        for _ in 0..<4 where !acciones.firstMatch.isHittable { app.swipeUp() }
        XCTAssertTrue(filas.firstMatch.waitForExistence(timeout: 5), "No salen los enlaces.")
        XCTAssertEqual(acciones.count, 2)
        capture(app, "despues-miembros-claro")
        acciones.firstMatch.tap()
        let revocar = app.buttons["group_invite_link_revoke"].firstMatch
        XCTAssertTrue(revocar.waitForExistence(timeout: 5), "El menú no ofrece revocar.")
        capture(app, "despues-enlace-menu-claro")
        revocar.tap()
        let confirmar = app.alerts.buttons["group_invite_link_revoke_confirm"].firstMatch
        XCTAssertTrue(confirmar.waitForExistence(timeout: 5), "No pregunta antes de revocar.")
        capture(app, "despues-enlace-revocar-claro")
        confirmar.tap()
        XCTAssertTrue(confirmar.waitForNonExistence(timeout: 5))
        let una = NSPredicate(format: "count == 1")
        expectation(for: una, evaluatedWith: acciones)
        waitForExpectations(timeout: 5)
    }
}
