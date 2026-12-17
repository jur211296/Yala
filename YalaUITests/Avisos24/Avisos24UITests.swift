//
//  Avisos24UITests.swift
//  YalaUITests
//
//  Notificaciones 2.4, parte 1: Perfil › Notificaciones (interruptor general, lo que suena, horas de silencio, iOS
//  apagado), el chip Avisos de la Bandeja (lista por día, leído y descartar al deslizar, vacío, el vencido en «Por
//  vencer» de Pendientes) y el toque del aviso del pago automático, que abre su borrador. Los datos los siembra `Avisos24Siembra` (`-uitest-avisos24 …`); todo se llama `PRUEBA-…`.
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

    // MARK: - Bandeja › chip Avisos (variante B, 14-dic-2026)

    private func chipAvisos(_ app: XCUIApplication) -> XCUIElement { app.buttons["inbox_filter_avisos"].firstMatch }

    private func filas(_ app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'avisos24_fila_'"))
    }

    /// Los cinco avisos que siembra `Avisos24Siembra` con `noLeidos`, del más nuevo al más viejo.
    private static let filasSembradas = ["grupoSolicitud", "presupuestoParcial", "grupoActividad", "informe",
                                         "grupoTePagaron"].map { "avisos24_fila_prueba-\($0)" }

    /// Qué filas sembradas tiene la lista, por su identificador y bajando hasta el final (YAL-437). Contar
    /// `filas(app)` solo ve lo que está en pantalla: la lista es perezosa y en el iPhone SE no caben las cinco. Al
    /// terminar deja la lista arriba otra vez (arrastrar hacia abajo con la lista arriba cerraría la hoja).
    private func filasPresentes(_ app: XCUIApplication) -> Set<String> {
        var vistas = Set<String>()
        func mirar() {
            for id in Self.filasSembradas where app.descendants(matching: .any)[id].firstMatch.exists {
                vistas.insert(id)
            }
        }
        mirar()
        var bajadas = 0
        while bajadas < 4 {
            let antes = vistas
            app.swipeUp()
            bajadas += 1
            mirar()
            if vistas == antes { break }
        }
        // Vuelta arriba sin arrastrar: ir a Pendientes y volver a Avisos monta la lista desde el principio. Cambiar de
        // chip no marca nada como leído.
        if bajadas > 0 {
            app.buttons["inbox_filter_pending"].firstMatch.tap()
            chipAvisos(app).tap()
            if let primera = Self.filasSembradas.first(where: { vistas.contains($0) }) {
                XCTAssertTrue(app.descendants(matching: .any)[primera].firstMatch.waitForExistence(timeout: 5),
                              "Al volver a Avisos no sale la primera fila.")
            }
        }
        return vistas
    }

    /// Cinco avisos (dos sin leer): Pendientes ya no los enseña arriba; el chip Avisos lleva el 2, la lista por día,
    /// «Leído» al deslizar y «Marcar todo como leído», que deja el chip sin número.
    func test_bandeja_chipAvisos_listaPorDiaYLeidos() {
        let app = lanzar(["-uitest-avisos24", "noLeidos"], deeplink: "inbox")
        let chip = chipAvisos(app)
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No sale el chip Avisos en la Bandeja.")
        let contador = expectation(for: NSPredicate(format: "label CONTAINS '2'"), evaluatedWith: chip)
        wait(for: [contador], timeout: 10)

        // Pendientes: la sección de avisos ya no empuja la lista.
        XCTAssertFalse(app.staticTexts["avisos24_encabezado"].firstMatch.exists, "Sigue la sección «Avisos · N».")
        XCTAssertEqual(filas(app).count, 0, "Pendientes sigue enseñando avisos que no vencen.")
        XCTAssertFalse(app.descendants(matching: .any)["avisos24_por_vencer"].firstMatch.exists,
                       "Sin vencimientos sale «Por vencer».")

        chip.tap()
        let solicitud = app.descendants(matching: .any)["avisos24_fila_prueba-grupoSolicitud"].firstMatch
        XCTAssertTrue(solicitud.waitForExistence(timeout: 5), "El chip no enseña la solicitud sin leer.")
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_dia_0"].firstMatch.exists, "Falta la sección «Hoy».")
        XCTAssertEqual(filasPresentes(app), Set(Self.filasSembradas), "El chip no enseña los cinco avisos.")
        XCTAssertTrue(solicitud.label.hasPrefix("Sin leer"), "La fila sin leer no lo dice: \(solicitud.label)")
        XCTAssertGreaterThanOrEqual(solicitud.frame.height, 44, "La fila mide menos de 44 pt.")
        XCTAssertFalse(app.buttons["inbox_save_ready"].firstMatch.exists, "En Avisos sale «Guardar los N listos».")

        // Deslizar a la derecha: «Leído». El chip baja a 1.
        solicitud.swipeRight()
        let leidoBoton = app.buttons["Leído"].firstMatch
        if leidoBoton.waitForExistence(timeout: 2) { leidoBoton.tap() }
        let bajaA1 = expectation(for: NSPredicate(format: "NOT (label CONTAINS '2')"), evaluatedWith: chip)
        wait(for: [bajaA1], timeout: 5)
        let leida = expectation(for: NSPredicate(format: "NOT (label BEGINSWITH 'Sin leer')"), evaluatedWith: solicitud)
        wait(for: [leida], timeout: 5)

        let marcar = app.buttons["avisos24_marcar_leidos"].firstMatch
        XCTAssertTrue(marcar.waitForExistence(timeout: 5), "Con uno sin leer falta «Marcar todo como leído».")
        XCTAssertGreaterThanOrEqual(marcar.frame.height, 44)
        marcar.tap()
        let fuera = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: marcar)
        wait(for: [fuera], timeout: 5)
        let sinNumero = expectation(for: NSPredicate(format: "NOT (label CONTAINS '1')"), evaluatedWith: chip)
        wait(for: [sinNumero], timeout: 5)
        XCTAssertEqual(filasPresentes(app), Set(Self.filasSembradas), "Marcar como leído quitó avisos de la lista.")
    }

    /// Deslizar del todo a la izquierda descarta el aviso del chip.
    func test_bandeja_chipAvisos_deslizarDescarta() {
        let app = lanzar(["-uitest-avisos24", "noLeidos"], deeplink: "inbox")
        let chip = chipAvisos(app)
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No sale el chip Avisos.")
        chip.tap()
        let informe = app.descendants(matching: .any)["avisos24_fila_prueba-informe"].firstMatch
        XCTAssertTrue(informe.waitForExistence(timeout: 5), "No sale el informe en el chip.")
        informe.swipeLeft()
        let descartar = app.buttons["Descartar"].firstMatch
        if descartar.waitForExistence(timeout: 2) { descartar.tap() }
        let fuera = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: informe)
        wait(for: [fuera], timeout: 5)
        XCTAssertEqual(filasPresentes(app), Set(Self.filasSembradas).subtracting(["avisos24_fila_prueba-informe"]),
                       "Descartar no quitó solo ese aviso.")
    }

    /// Sin avisos, el chip dice «Todo al día» y no lleva número ni «Marcar todo como leído».
    func test_bandeja_chipAvisos_vacio() {
        let app = lanzar(["-uitest-avisos24", "vacio"], deeplink: "inbox")
        let chip = chipAvisos(app)
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "No sale el chip Avisos.")
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_vacio"].firstMatch.waitForExistence(timeout: 5),
                      "El chip vacío no dice «Todo al día».")
        XCTAssertFalse(app.buttons["avisos24_marcar_leidos"].firstMatch.exists, "Vacío ofrece «Marcar todo».")
        XCTAssertNil(chip.label.rangeOfCharacter(from: .decimalDigits), "El chip vacío lleva número: \(chip.label)")
    }

    /// El pago vencido se queda en Pendientes, en «Por vencer», y no cuenta en el chip Avisos.
    func test_bandeja_vencido_quedaEnPendientes() {
        let app = lanzar(["-uitest-avisos24", "vencido"], deeplink: "inbox")
        let franja = app.descendants(matching: .any)["avisos24_por_vencer"].firstMatch
        XCTAssertTrue(franja.waitForExistence(timeout: 15), "No sale «Por vencer» en Pendientes.")
        let fila = app.descendants(matching: .any)["avisos24_fila_prueba-vencido"].firstMatch
        XCTAssertTrue(fila.exists, "El vencido no sale en «Por vencer».")
        XCTAssertTrue(fila.label.contains("S/ 44.90 venció"), "La fila no dice el monto: \(fila.label)")
        XCTAssertGreaterThanOrEqual(fila.frame.height, 44)

        let chip = chipAvisos(app)
        XCTAssertTrue(chip.exists)
        XCTAssertNil(chip.label.rangeOfCharacter(from: .decimalDigits), "El vencimiento cuenta en Avisos: \(chip.label)")
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["avisos24_vacio"].firstMatch.waitForExistence(timeout: 5),
                      "El vencimiento sale también en el chip Avisos.")
    }

    // MARK: - Toque del aviso del pago automático

    /// Tocar el aviso «Netflix · S/ 44.90 listo para aprobar» deja ESE borrador a la vista en la Bandeja, resaltado y
    /// sin abrirlo (YAL-364, 15-dic; antes abría la hoja del registro suelto).
    func test_toqueDelPagoAutomatico_resaltaSuBorrador() {
        let clave = String((820_000_000.0 as Double).bitPattern, radix: 16)
        let app = lanzar([
            "-uitest-avisos24", "pagoAutomatico",
            "-uitest-inbox-notification-tap", "cold",
            "-uitest-notification-tap-link", "inbox/draft/\(clave)",
        ])
        let resaltada = app.descendants(matching: .any)["inbox_fila_resaltada"].firstMatch
        XCTAssertTrue(resaltada.waitForExistence(timeout: 30), "El toque del aviso no dejó a la vista el borrador del pago.")
        XCTAssertTrue(app.buttons["inbox_draft_row_PRUEBA-Netflix"].firstMatch.exists, "Resaltó otro borrador.")
        XCTAssertFalse(app.textFields["draft_editor_note"].exists, "El toque abrió la hoja del registro suelto.")
    }
}
