//
//  XCUIApplication+AsistenteCreacion.swift
//  YalaUITests
//
//  Lo común de los asistentes «Nuevo…» tras tocar «Crear».
//

import XCTest

extension XCUIApplication {

    /// Al crear, la Gota celebra (1,4 s) y la hoja se cierra sola. La lista de debajo ya está en el árbol mientras tanto,
    /// pero un toque en ella caería en la hoja: se espera a que se vaya antes de seguir.
    func esperarCierreDelAsistente(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(descendants(matching: .any)["asistente_progress"].firstMatch.waitForNonExistence(timeout: 10),
                      "El asistente no se cerró tras crear.", file: file, line: line)
    }
}
