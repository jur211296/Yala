//
//  AvisoBancoPushUITests.swift
//  YalaUITests
//
//  Aviso del banco por push (2.3, aviso-banco-push):
//  - tocar la notificación con la app cerrada abre la Bandeja EN ese borrador;
//  - lo que propuso la IA de la lectura lleva «Sugerido por Yala IA» en la fila;
//  - la hoja del borrador ofrece guardar los 4 dígitos del aviso en la cuenta, y al guardarlos lo confirma;
//  - al terminar el paso 4 de la guía de Gmail, Yala explica para qué quiere avisar antes del permiso del sistema, y no
//    lo vuelve a pedir si ya está concedido.
//
//  El simulador no deja tocar el banner de iOS: el toque se finge con `-uitest-inbox-notification-tap`, que entra por el
//  mismo `NotificationService.routeTap` que el real. El borrador lo crea `-uitest-bank-mail-draft` por el camino de
//  verdad (`BankEmailDraftService.materialize`). La llegada del push y la notificación en la pantalla de bloqueo se
//  prueban en el iPhone (guion del ticket).
//

import XCTest

final class AvisoBancoPushUITests: XCTestCase {
    private let mailDraftID = "dddddddd-dddd-4ddd-8ddd-dddddddddddd"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_tocarLaNotificacion_resaltaEseBorrador_yAlAbrirloOfreceLosDigitos() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: [
            "-uitest-bank-mail-draft",
            "-uitest-inbox-notification-tap", "cold",
            "-uitest-notification-tap-link", "inbox/mail/\(mailDraftID)",
        ])

        // Desde el 15-dic (YAL-364) el toque deja la fila del borrador a la vista y resaltada, sin abrirla; se abre a mano.
        let resaltada = app.descendants(matching: .any)["inbox_fila_resaltada"].firstMatch
        XCTAssertTrue(resaltada.waitForExistence(timeout: 40), "El toque no dejó a la vista el borrador del aviso.")
        XCTAssertFalse(app.textFields["draft_editor_note"].exists, "El toque abrió la hoja del registro suelto.")
        let fila = app.buttons["inbox_draft_row_TAMBO SAN ISIDRO"].firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "La fila resaltada no es la del aviso.")
        fila.tap()
        let note = app.textFields["draft_editor_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 15), "Tocar la fila resaltada no abrió el borrador.")
        XCTAssertEqual(note.value as? String, "TAMBO SAN ISIDRO", "Abrió otro borrador.")

        // La cuenta sin los 4 dígitos: se ofrece guardarlos.
        let save = app.buttons["draft_editor_last4_save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "No se ofrece guardar los 4 dígitos del aviso.")
        let offer = app.descendants(matching: .any)["draft_editor_last4_offer"]
        XCTAssertTrue(offer.label.contains("9523") || app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "9523")).firstMatch.exists, "La oferta no nombra la terminación 9523.")
        save.tap()
        XCTAssertTrue(app.staticTexts["draft_editor_last4_saved"].waitForExistence(timeout: 5),
                      "Al guardar los dígitos no se confirmó.")
        XCTAssertFalse(save.exists, "Tras guardar, la oferta sigue ahí.")
    }

    /// El toque fingido con el enlace «inbox» trae, además del aviso del banco, el pago de Apple Pay que la notificación
    /// anuncia («Wong»), y ése llega por la cola del App Group (`InboundCaptureDrain`), la misma que deja sin nada a la
    /// Bandeja si quedó armado el borrado de un cierre de sesión. Hasta el 5-dic esta prueba solo miraba la marca del
    /// aviso, que se crea por otro camino: con el borrado armado pasaba igual (medido en el lote nocturno B y aquí, con
    /// `-cloudSync.signOutWipeArmed YES`). Ahora exige también las dos filas: la del aviso, con la marca, y la de Apple Pay.
    func test_laFila_ensenaSugeridoPorYalaIA() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: [
            "-uitest-bank-mail-draft",
            "-uitest-inbox-notification-tap", "cold",
            "-uitest-notification-tap-link", "inbox",
        ])
        XCTAssertTrue(app.buttons["inbox_close"].waitForExistence(timeout: 40), "No se abrió la Bandeja.")
        let bankRow = app.descendants(matching: .any)["inbox_draft_row_TAMBO SAN ISIDRO"]
        XCTAssertTrue(bankRow.waitForExistence(timeout: 10), "La Bandeja no enseña la fila del aviso del banco.")
        let mark = app.descendants(matching: .any)["inbox_draft_ai_suggested"]
        XCTAssertTrue(mark.waitForExistence(timeout: 10), "La fila del aviso no enseña «Sugerido por Yala IA».")
        let queued = app.descendants(matching: .any)["inbox_draft_row_Wong"]
        XCTAssertTrue(queued.waitForExistence(timeout: 10), """
            El pago de Apple Pay que anuncia la notificación no llegó a la Bandeja: la cola del App Group no se drenó \
            (¿quedó armado el borrado de un cierre de sesión en el simulador?).
            """)
    }

    func test_alTerminarElPaso4_explicaYPideElPermiso() {
        let app = launchGuideAtFilterStep(permission: "-uitest-bank-email-notify-ask")
        app.buttons["integracion_guia_next"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Al terminar el paso 4 no salió el aviso del permiso.")
        XCTAssertTrue(alert.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "movimiento")).firstMatch.exists,
                      "El aviso no dice para qué es.")
        XCTAssertTrue(alert.buttons["Avisarme"].exists)
        alert.buttons["Ahora no"].tap()
        assertListening(app)
    }

    func test_conElPermisoYaDado_noLoVuelveAPedir() {
        let app = launchGuideAtFilterStep(permission: "-uitest-bank-email-notify-granted")
        app.buttons["integracion_guia_next"].tap()
        assertListening(app)
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 3), "Con el permiso concedido volvió a pedirlo.")
    }

    // MARK: - Ayudantes

    /// La guía de Correos (Gmail) abierta en el paso del filtro, el último antes de «Listo, a probar». Integraciones 2.4
    /// (parte 2): un paso por pantalla; el filtro es el 7.º de Gmail (índice 6) y el avance se guarda en la misma clave.
    private func launchGuideAtFilterStep(permission: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bank-email", permission, "-stepGuide.progress.bankEmailGmail", "6",
                                             "-integracionGuia.eleccion.bankEmailGmail", "app=yape;correo=gmail;ia=claude"])
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        app.openIntegracionGuide("correos")
        let filtro = app.buttons["integracion_guia_dot_6"]
        XCTAssertTrue(filtro.waitForExistence(timeout: 10), "No se abrió la guía de Correos.")
        let elegido = NSPredicate(format: "isSelected == true")
        XCTAssertEqual(XCTWaiter().wait(for: [expectation(for: elegido, evaluatedWith: filtro)], timeout: 5), .completed,
                       "La guía no retomó en el paso del filtro.")
        return app
    }

    private func assertListening(_ app: XCUIApplication) {
        XCTAssertTrue(app.staticTexts["integracion_guia_listening"].waitForExistence(timeout: 5),
                      "Tras el filtro no se llegó a «Esperando tu primer gasto».")
    }
}
