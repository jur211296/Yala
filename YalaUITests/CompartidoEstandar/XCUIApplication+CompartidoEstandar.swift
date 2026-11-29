//
//  XCUIApplication+CompartidoEstandar.swift
//  YalaUITests
//
//  Pasos que repiten las pruebas del botón «Compartido» (encargo del 29-nov-2026).
//

import XCTest

extension XCUIApplication {

    /// Estadísticas › Registros › el «Bus» de hoy › Editar (molde de `PersonalToGroupConversionUITests.openBusEditor`).
    func openTodayBusEditorForSharing(file: StaticString = #filePath, line: UInt = #line) {
        selectTab(.statistics)
        let recordsChip = buttons["detail_chip_registros"]
        XCTAssertTrue(recordsChip.waitForExistence(timeout: 10), "Falta el chip Registros.", file: file, line: line)
        let chipsBar = scrollViews.containing(.button, identifier: "detail_chip_insights").firstMatch
        if chipsBar.exists { chipsBar.swipeLeft() }
        recordsChip.tap()
        let row = buttons.matching(identifier: "record_row").matching(NSPredicate(format: "label CONTAINS 'Bus'")).firstMatch
        let bounds = windows.firstMatch.frame
        var drags = 0
        while drags < 10, !(row.exists && row.frame.midY > bounds.height * 0.35 && row.frame.midY < bounds.height * 0.65) {
            let goingUp = !row.exists || row.frame.midY >= bounds.height * 0.65
            let from = windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goingUp ? 0.6 : 0.4))
            let to = windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: goingUp ? 0.4 : 0.6))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            drags += 1
        }
        let edit = buttons["transaction_detail_edit"]
        for _ in 0..<2 where !edit.exists {
            _ = waitForSettledLayout(of: row, timeout: 5)
            guard row.exists, row.isHittable else { break }
            row.tap()
            if edit.waitForExistence(timeout: 8) { break }
        }
        XCTAssertTrue(edit.waitForExistence(timeout: 2), "El detalle no ofrece «Editar».", file: file, line: line)
        edit.tap()
        XCTAssertTrue(buttons["new_transaction_save"].waitForExistence(timeout: 8), "No abrió el editor.",
                      file: file, line: line)
    }
}
