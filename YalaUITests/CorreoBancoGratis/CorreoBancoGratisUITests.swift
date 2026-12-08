//
//  CorreoBancoGratisUITests.swift
//  YalaUITests
//
//  Correo del banco gratis y sin cupo (decisión de Jürgen, 29-nov-2026): la pantalla no enseña cupo de prueba, «Correos
//  que llegaron sin leerse» ni «Ver Yala Pro», tampoco cuando el servidor contesta como antes, con el cupo agotado.
//
//  `-uitest-bank-email` contesta justo eso: la respuesta vieja de una cuenta sin Pro con los 5 correos de prueba gastados
//  y 10 sin leer (el caso de la captura de Jürgen). Con la pantalla de antes este caso cae: salían «Ya usaste tus correos
//  de prueba…», «Correos que llegaron sin leerse: 10.» y el botón «Ver Yala Pro». La ausencia se afirma junto a una
//  presencia que la discrimina: la dirección y las guías ya pintadas.
//

import XCTest

final class CorreoBancoGratisUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func test_sinPro_yConElCupoViejoAgotado_laPantallaNoEnsenaCupoNiSinLeerNiYalaPro() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-bank-email"])
        XCTAssertTrue(app.waitForUITestReady(), "La app no señaló uitest_ready.")
        // Integraciones 2.4: Ajustes › Integraciones › Correos › «Empezar» (antes, la fila «Correo del banco»).
        app.openIntegracionGuide("correos")

        // Integraciones 2.4 (parte 2): la guía de un paso por pantalla; el correo se elige en el paso 2 y la dirección
        // sale en el 3. Presencia que discrimina: la dirección ya llegó (la respuesta vieja se leyó) y las guías están.
        app.buttons["integracion_guia_next"].tap()
        XCTAssertTrue(app.buttons["integracion_guia_choice_gmail"].waitForExistence(timeout: 5), "No están las guías.")
        app.buttons["integracion_guia_next"].tap()
        let address = app.descendants(matching: .any)["integracion_guia_address"].firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 10), "No salió la dirección de Yala.")
        XCTAssertEqual(address.label, "auto+k7m2xq9wpb@yalainbox.com")

        XCTAssertFalse(app.descendants(matching: .any)["bank_email_quota"].exists, "Sigue la línea del cupo de prueba.")
        XCTAssertFalse(app.descendants(matching: .any)["bank_email_see_pro"].exists, "Sigue el botón «Ver Yala Pro».")
        for text in ["Yala Pro", "sin leerse", "de prueba"] {
            let match = app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
            XCTAssertFalse(match.exists, "La pantalla todavía dice «\(text)»: «\(match.label)».")
        }
    }
}
