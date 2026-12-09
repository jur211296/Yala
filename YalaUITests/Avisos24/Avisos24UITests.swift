//
//  Avisos24UITests.swift
//  YalaUITests
//
//  Notificaciones 2.4, parte 1: Perfil › Notificaciones (interruptor general, lo que suena, horas de silencio, iOS
//  apagado), Bandeja › Avisos (no leídos, vacío, pago vencido) y el toque del aviso del pago automático, que abre su
//  borrador. Los datos los siembra `Avisos24Siembra` (`-uitest-avisos24 …`); todo se llama `PRUEBA-…`.
//

import XCTest

final class Avisos24UITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func lanzar(_ extra: [String] = [], notificationsDenied: Bool = false,
                        deeplink: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(deeplink: deeplink, notificationsDenied: notificationsDenied, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — el arranque no terminó.")
        return app
    }

    private func abrirAjustes(_ app: XCUIApplication) {
        _ = app.openProfile()
        app.openSettingsSection("profile_notifications")
    }

    private func interruptor(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.switches[id].firstMatch
    }

    private func tocar(_ toggle: XCUIElement) {
        let dentro = toggle.switches.firstMatch
        (dentro.exists ? dentro : toggle).tap()
    }

    private func encendido(_ toggle: XCUIElement) -> Bool { (toggle.value as? String) == "1" }

    /// Baja la lista hasta que el elemento exista y sea tocable.
    private func bajarHasta(_ app: XCUIApplication, _ el: XCUIElement, intentos: Int = 8) -> Bool {
        for _ in 0..<intentos {
            if el.exists && el.isHittable { return true }
            app.swipeUp()
        }
        return el.exists && el.isHittable
    }

    // MARK: - Ajustes

    /// De fábrica: general encendido, gastos y pagos encendidos, silencio de 22:00 a 7:00. Apagar el general deja los
    /// demás sin poder tocarse; volver a encenderlo los devuelve.
    func test_ajustes_generalApagaLaLista_yVuelve() {
        let app = lanzar()
        abrirAjustes(app)

        let general = interruptor(app, "avisos24_general")
        XCTAssertTrue(general.waitForExistence(timeout: 10), "Falta «Avisos de Yala».")
        XCTAssertTrue(encendido(general), "«Avisos de Yala» no viene encendido de fábrica.")

        let gastos = interruptor(app, "avisos24_gastosPorRevisar")
        let pagos = interruptor(app, "avisos24_pagos")
        XCTAssertTrue(gastos.waitForExistence(timeout: 5), "Falta «Gastos por revisar» en SUENAN.")
        XCTAssertTrue(encendido(gastos) && encendido(pagos), "Gastos y pagos no vienen encendidos.")
        XCTAssertTrue(gastos.isEnabled)

        tocar(general)
        XCTAssertTrue(NSPredicate(format: "value == '0'").evaluate(with: general) || !encendido(general))
        let apagado = expectation(for: NSPredicate(format: "isEnabled == false"), evaluatedWith: gastos)
        wait(for: [apagado], timeout: 5)
        XCTAssertFalse(pagos.isEnabled, "Con el general apagado, «Pagos» se puede tocar.")

        tocar(general)
        let vuelve = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: gastos)
        wait(for: [vuelve], timeout: 5)
        XCTAssertTrue(encendido(gastos), "Al volver a encender el general, «Gastos por revisar» quedó apagado.")
    }

    /// Las horas de silencio vienen encendidas de 22:00 a 7:00 y se pueden cambiar (Desde/Hasta). Apagarlas las esconde.
    func test_ajustes_silencio_desdeYHasta() {
        let app = lanzar()
        abrirAjustes(app)

        let silencio = interruptor(app, "avisos24_silencio")
        XCTAssertTrue(bajarHasta(app, silencio), "Falta el interruptor de horas de silencio.")
        XCTAssertTrue(encendido(silencio), "Las horas de silencio no vienen encendidas de fábrica.")
        let desde = app.descendants(matching: .any)["avisos24_silencio_desde"].firstMatch
        let hasta = app.descendants(matching: .any)["avisos24_silencio_hasta"].firstMatch
        XCTAssertTrue(desde.waitForExistence(timeout: 5) && hasta.exists, "Faltan «Desde» y «Hasta».")

        tocar(silencio)
        let fuera = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: desde)
        wait(for: [fuera], timeout: 5)

        tocar(silencio)
        XCTAssertTrue(desde.waitForExistence(timeout: 5), "Al volver a encender el silencio no vuelve «Desde».")
    }

    /// Con las notificaciones de iOS apagadas, la pantalla lo dice arriba y ofrece «Abrir Ajustes».
    func test_ajustes_iOSApagado_ofreceAbrirAjustes() {
        let app = lanzar(notificationsDenied: true)
        abrirAjustes(app)
        let aviso = app.descendants(matching: .any)["avisos24_ios_apagado"].firstMatch
        XCTAssertTrue(aviso.waitForExistence(timeout: 10), "Con iOS apagado no sale el aviso arriba.")
        let abrir = app.buttons["avisos24_abrir_ajustes"].firstMatch
        XCTAssertTrue(abrir.exists, "Falta «Abrir Ajustes».")
        XCTAssertGreaterThanOrEqual(abrir.frame.height, 44, "«Abrir Ajustes» mide menos de 44 pt de alto.")
    }

    // MARK: - Bandeja › Avisos

    /// Dos sin leer arriba, con «Ver los 5»; la lista entera deja marcarlo todo como leído.
    func test_bandeja_noLeidos_enseñaDosYVerTodos() {
        let app = lanzar(["-uitest-avisos24", "noLeidos"], deeplink: "inbox")
        let encabezado = app.staticTexts["avisos24_encabezado"].firstMatch
        XCTAssertTrue(encabezado.waitForExistence(timeout: 15), "No sale la sección Avisos en la Bandeja.")
        XCTAssertTrue(encabezado.label.contains("2"), "El encabezado no cuenta 2 sin leer: \(encabezado.label)")

        let tarjetas = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'avisos24_card_'"))
        XCTAssertEqual(tarjetas.count, 2, "La sección no enseña dos tarjetas.")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'PRUEBA-Martín'")).firstMatch.exists,
                      "La primera tarjeta no es la solicitud sin leer.")

        let verTodos = app.buttons["avisos24_ver_todos"].firstMatch
        XCTAssertTrue(verTodos.exists, "Falta «Ver los 5».")
        XCTAssertTrue(verTodos.label.contains("5"), "«Ver los N» no dice 5: \(verTodos.label)")
        XCTAssertGreaterThanOrEqual(verTodos.frame.height, 44, "«Ver los N» mide menos de 44 pt de alto.")
        verTodos.tap()

        let marcar = app.buttons["avisos24_marcar_leidos"].firstMatch
        XCTAssertTrue(marcar.waitForExistence(timeout: 5), "La lista de avisos no ofrece «Marcar todo como leído».")
        marcar.tap()
        let listo = app.buttons["avisos24_listo"].firstMatch
        if listo.waitForExistence(timeout: 3) { listo.tap() }

        let sinNoLeidos = expectation(for: NSPredicate(format: "NOT (label CONTAINS '2')"), evaluatedWith: encabezado)
        wait(for: [sinNoLeidos], timeout: 5)
    }

    /// Sin avisos, la sección no ocupa sitio: la Bandeja sigue como siempre.
    func test_bandeja_vacia_sinSeccion() {
        let app = lanzar(["-uitest-avisos24", "vacio"], deeplink: "inbox")
        XCTAssertTrue(app.buttons["inbox_close"].firstMatch.waitForExistence(timeout: 15), "No abrió la Bandeja.")
        XCTAssertFalse(app.staticTexts["avisos24_encabezado"].firstMatch.waitForExistence(timeout: 3),
                       "Sin avisos, la sección Avisos sigue en la Bandeja.")
    }

    /// El pago vencido sale arriba con su monto y «Abrir»; «Descartar» lo quita.
    func test_bandeja_vencido_seVeYSeDescarta() {
        let app = lanzar(["-uitest-avisos24", "vencido"], deeplink: "inbox")
        let tarjeta = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'S/ 44.90 venció'")).firstMatch
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 15), "No sale el pago vencido en Bandeja › Avisos.")

        let abrir = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'avisos24_abrir_'")).firstMatch
        XCTAssertTrue(abrir.exists, "El vencido no ofrece «Abrir».")
        XCTAssertGreaterThanOrEqual(abrir.frame.height, 44)

        let descartar = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'avisos24_descartar_'"))
            .firstMatch
        XCTAssertTrue(descartar.exists, "El vencido no ofrece «Descartar».")
        descartar.tap()
        let fuera = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: tarjeta)
        wait(for: [fuera], timeout: 5)
    }

    // MARK: - Toque del aviso del pago automático

    /// Tocar el aviso «Netflix · S/ 44.90 listo para aprobar» abre ESE borrador en la Bandeja.
    func test_toqueDelPagoAutomatico_abreSuBorrador() {
        let clave = String((820_000_000.0 as Double).bitPattern, radix: 16)
        let app = lanzar([
            "-uitest-avisos24", "pagoAutomatico",
            "-uitest-inbox-notification-tap", "cold",
            "-uitest-notification-tap-link", "inbox/draft/\(clave)",
        ])
        let note = app.textFields["draft_editor_note"]
        XCTAssertTrue(note.waitForExistence(timeout: 30), "El toque del aviso no abrió el borrador del pago.")
        XCTAssertEqual(note.value as? String, "PRUEBA-Netflix", "Abrió otro borrador.")
    }
}
