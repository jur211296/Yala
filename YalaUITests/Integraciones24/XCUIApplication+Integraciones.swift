//
//  XCUIApplication+Integraciones.swift
//  YalaUITests
//
//  La ruta nueva a las guías (2.4, parte 1): Ajustes › Preferencias › Integraciones › detalle › «Empezar». Las pruebas
//  que antes llegaban a cada guía por su fila de Ajustes (Siri y Atajos, Avisos del banco, Correo del banco, Tu IA)
//  pasan por aquí.
//

import XCTest

extension XCUIApplication {
    /// Abre Ajustes y entra en Integraciones.
    func openIntegraciones(file: StaticString = #filePath, line: UInt = #line) {
        _ = openProfile()
        let row = buttons["profile_integraciones"]
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 12 {
            swipeUp()
            swipes += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Falta «Integraciones» en Preferencias.", file: file, line: line)
        row.tap()
        XCTAssertTrue(descendants(matching: .any)["integraciones_root"].firstMatch.waitForExistence(timeout: 10),
                      "No se abrió Integraciones.", file: file, line: line)
    }

    /// Entra en el detalle de una integración (`avisos`, `applePay`, `correos`, `siri`, `claude`, `chatgpt`, `grok`).
    func openIntegracion(_ kind: String, file: StaticString = #filePath, line: UInt = #line) {
        openIntegraciones(file: file, line: line)
        let row = buttons["integraciones_row_\(kind)"]
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 6 {
            swipeUp()
            swipes += 1
        }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Falta la fila \(kind).", file: file, line: line)
        row.tap()
        XCTAssertTrue(descendants(matching: .any)["integracion_detail_\(kind)"].firstMatch.waitForExistence(timeout: 10),
                      "La fila \(kind) no abrió su detalle.", file: file, line: line)
    }

    /// Llega a la guía de hoy de una integración: «Empezar» sin conectar, «Ver los pasos otra vez» conectada, y en Siri
    /// «Abrir mis atajos de Yala».
    func openIntegracionGuide(_ kind: String, file: StaticString = #filePath, line: UInt = #line) {
        openIntegracion(kind, file: file, line: line)
        let candidates = ["integracion_start", "integracion_steps_again", "integracion_siri_open"].map { buttons[$0] }
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if let target = candidates.first(where: { $0.exists }) {
                var swipes = 0
                while !target.isHittable && swipes < 6 {
                    swipeUp()
                    swipes += 1
                }
                target.tap()
                return
            }
            _ = candidates[0].waitForExistence(timeout: 0.5)
        }
        XCTFail("El detalle de \(kind) no ofrece entrar a la guía.", file: file, line: line)
    }
}
