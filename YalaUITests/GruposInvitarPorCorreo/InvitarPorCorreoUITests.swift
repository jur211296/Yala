//
//  InvitarPorCorreoUITests.swift
//  YalaUITests
//
//  Invitar por correo desde Miembros (YAL-40), con el envío fingido (`-uitest-invite-email`): un correo mal escrito se
//  avisa, uno bueno queda en la lista enmascarado, el envío 21 del día avisa del tope y sin red el botón lo explica.
//  Las capturas van a `YALA_CAPTURES` si está puesta, en claro y en oscuro; el antes es la misma pantalla apagada.
//

import XCTest

final class InvitarPorCorreoUITests: XCTestCase {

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

    private func abrirMiembros(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", extraArguments: args)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let card = app.buttons.matching(identifier: "group_card")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Viaje a Cusco")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30), "No apareció «Viaje a Cusco».")
        card.tap()
        let miembros = app.buttons["group_members_button"].firstMatch
        XCTAssertTrue(miembros.waitForExistence(timeout: 15), "El detalle no enseñó el botón de Miembros.")
        miembros.tap()
        XCTAssertTrue(app.buttons["group_members_invite_share"].waitForExistence(timeout: 10), "No se abrió Miembros.")
        return app
    }

    private func abrirHoja(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["group_members_invite_email"].tap()
        let campo = app.textFields["invite_email_field"]
        XCTAssertTrue(campo.waitForExistence(timeout: 5), "No se abrió «Invitar por correo».")
        return campo
    }

    func test_invitarPorCorreo_apagado_noSale() {
        for variant in variants {
            let app = abrirMiembros(variant.args)
            XCTAssertFalse(app.buttons["group_members_invite_email"].exists, "La entrada sale sin que el servidor la anuncie.")
            capture(app, "antes-miembros-\(variant.name)")
            app.terminate()
        }
    }

    func test_invitarPorCorreo_validaEnviaYAvisaDelTope() {
        for variant in variants {
            let app = abrirMiembros(variant.args + ["-uitest-invite-email"])
            let campo = abrirHoja(app)
            let aviso = app.descendants(matching: .any)["invite_email_notice"].firstMatch

            campo.tap()
            campo.typeText("ana@\n")
            XCTAssertTrue(aviso.waitForExistence(timeout: 5), "Un correo a medias no avisó.")
            XCTAssertEqual(campo.value as? String, "ana@", "Lo mal escrito no se quedó en el campo.")
            campo.tap()
            campo.typeText(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue)
            campo.typeText(XCUIKeyboardKey.delete.rawValue + XCUIKeyboardKey.delete.rawValue)
            campo.typeText("prueba-ana@yala.test\n")
            XCTAssertTrue(app.buttons["invite_email_chip_prueba-ana@yala.test"].waitForExistence(timeout: 5),
                          "El correo no pasó a la lista.")
            capture(app, "despues-hoja-\(variant.name)")
            app.buttons["invite_email_send"].tap()

            let fila = app.descendants(matching: .any)["invite_email_row"].firstMatch
            XCTAssertTrue(fila.waitForExistence(timeout: 10), "La invitación no quedó en Miembros.")
            XCTAssertTrue(fila.label.contains("p…@yala.test"), "El correo no va enmascarado: \(fila.label)")
            XCTAssertFalse(fila.label.contains("prueba-ana"), "El correo se ve entero: \(fila.label)")
            XCTAssertTrue(campo.waitForNonExistence(timeout: 5), "La hoja no se cerró al enviar.")
            capture(app, "despues-miembros-\(variant.name)")

            let campo2 = abrirHoja(app)
            campo2.tap()
            campo2.typeText("tope@yala.test\n")
            app.buttons["invite_email_send"].tap()
            XCTAssertTrue(aviso.waitForExistence(timeout: 5), "El tope del día no avisó.")
            XCTAssertTrue(app.buttons["invite_email_chip_tope@yala.test"].exists, "El tope vació la lista.")
            capture(app, "despues-tope-\(variant.name)")
            app.terminate()
        }
    }

    func test_invitarPorCorreo_sinRed_elBotonLoExplica() {
        let app = abrirMiembros(["-userTheme", "1", "-uitest-invite-email", "-uitest-network-offline"])
        _ = abrirHoja(app)
        XCTAssertTrue(app.descendants(matching: .any)["invite_email_notice"].firstMatch.waitForExistence(timeout: 5),
                      "Sin red no se explica.")
        XCTAssertFalse(app.buttons["invite_email_send"].isEnabled, "Sin red se puede enviar.")
        capture(app, "despues-sin-red-claro")
    }
}
