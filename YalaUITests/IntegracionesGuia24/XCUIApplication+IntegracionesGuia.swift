//
//  XCUIApplication+IntegracionesGuia.swift
//  YalaUITests
//
//  Integraciones 2.4 (parte 2): la pantalla de una app de Avisos («Cuenta para BCP», `BankNoticeBankView`) ya no se
//  abre desde «¿De qué banco?» —esa lista es ahora el primer paso de la guía—, sino desde el detalle de Avisos de apps,
//  con la app ya entre tus apps. Las pruebas la siembran con `-uitest-integraciones -uitest-integraciones-avisos <app>`
//  (`IntegracionesSemillaUITest`, almacén aparte): la pantalla de la app sigue leyendo el App Group real, así que su
//  estado es el de una app sin configurar, como antes.
//

import XCTest

extension XCUIApplication {
    /// Los argumentos para que `bank` salga en el detalle de Avisos de apps.
    static func bankNoticeSeedArguments(_ bank: String) -> [String] {
        ["-uitest-integraciones", "-uitest-integraciones-avisos", bank]
    }

    /// Ajustes › Integraciones › Avisos de apps › «Cuenta para <app>».
    func openBankNoticePage(_ bank: String, file: StaticString = #filePath, line: UInt = #line) {
        openIntegracion("avisos", file: file, line: line)
        let cuenta = buttons["integracion_app_account_\(bank)"]
        var swipes = 0
        while !(cuenta.exists && cuenta.isHittable) && swipes < 8 {
            swipeUp()
            swipes += 1
        }
        XCTAssertTrue(cuenta.waitForExistence(timeout: 5), "Falta «Cuenta para \(bank)».", file: file, line: line)
        cuenta.tap()
        XCTAssertTrue(staticTexts["bank_notice_status_title"].firstMatch.waitForExistence(timeout: 10),
                      "No se abrió la pantalla de \(bank).", file: file, line: line)
    }
}
