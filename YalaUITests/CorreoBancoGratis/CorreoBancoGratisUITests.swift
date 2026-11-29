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
        let profile = app.buttons["profile_avatar"]
        XCTAssertTrue(profile.waitForExistence(timeout: 20), "No apareció profile_avatar.")
        profile.tap()
        XCTAssertTrue(app.buttons["profile_accounts"].waitForExistence(timeout: 10), "No se abrió Ajustes.")
        let row = app.buttons["profile_bank_email"]
        var attempts = 0
        while !(row.exists && row.isHittable) && attempts < 10 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "No apareció la fila «Correo del banco».")
        row.tap()

        // Presencia que discrimina: la dirección ya llegó (la respuesta vieja se leyó) y las guías están pintadas.
        let address = app.descendants(matching: .any)["bank_email_address"]
        XCTAssertTrue(address.waitForExistence(timeout: 10), "No salió la dirección de Yala.")
        XCTAssertEqual(address.label, "auto+k7m2xq9wpb@yalainbox.com")
        XCTAssertTrue(app.buttons["bank_email_provider_gmail"].exists, "No están las guías.")

        XCTAssertFalse(app.descendants(matching: .any)["bank_email_quota"].exists, "Sigue la línea del cupo de prueba.")
        XCTAssertFalse(app.descendants(matching: .any)["bank_email_see_pro"].exists, "Sigue el botón «Ver Yala Pro».")
        for text in ["Yala Pro", "sin leerse", "de prueba"] {
            let match = app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
            XCTAssertFalse(match.exists, "La pantalla todavía dice «\(text)»: «\(match.label)».")
        }
    }
}
