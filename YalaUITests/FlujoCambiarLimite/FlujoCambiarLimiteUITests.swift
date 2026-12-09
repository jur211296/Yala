//
//  FlujoCambiarLimiteUITests.swift
//  YalaUITests
//
//  S4 del replanteo del flujo de caja (18-nov-2026): cambiar el límite pregunta qué meses cambian, trae «desde este mes en
//  adelante» elegido y admite 0. Desde el 19-nov-2026 se llega por el único «Cambiar» del detalle, que abre «Cálculo del
//  monto»: «Monto fijo» pone el campo arriba y el alcance debajo (`FlujoCalculoMontoSheet`).
//

import XCTest

final class FlujoCambiarLimiteUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func monthKey(_ offset: Int) -> String {
        let calendar = Calendar.current
        let date = calendar.date(byAdding: .month, value: offset, to: .now) ?? .now
        let comps = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", comps.year ?? 0, comps.month ?? 0)
    }

    /// «Solo este mes» con 0: al guardar, el mes en curso toma el 0 y el mes siguiente sigue igual.
    func test_soloEsteMes_conCero_cambiaSoloEseMes() {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "realista")
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente.")
        app.openReport("flujoDeCaja")
        XCTAssertTrue(app.descendants(matching: .any)["cashflow_setup_view"].firstMatch.waitForExistence(timeout: 15),
                      "La vista de Flujo de caja no montó.")
        skipCoachMark(app)
        let create = app.buttons["primary_button"]
        XCTAssertTrue(create.waitForExistence(timeout: 10), "No apareció «Crear mi plan».")
        create.tap()
        XCTAssertTrue(app.staticTexts["cashflow_month_title"].waitForExistence(timeout: 15), "El plan no se creó.")
        skipCoachMark(app)

        // La primera línea de gastos (las dos primeras filas son los ingresos de la semilla).
        let first = app.buttons.matching(identifier: "cashflow_detail_line").element(boundBy: 2)
        XCTAssertTrue(first.waitForExistence(timeout: 10), "No hay líneas de gasto en el mes.")
        let name = String(first.label.split(separator: ",").first ?? "")
        XCTAssertFalse(name.isEmpty)
        showMonth(app, monthKey(1))
        let nextBefore = lineRow(app, named: name).label
        showMonth(app, monthKey(0))
        let row = lineRow(app, named: name)
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let currentBefore = row.label
        var tries = 0
        while row.frame.maxY > app.frame.height * 0.7, tries < 8 { app.swipeUp(velocity: .slow); tries += 1 }
        row.tap()
        let detail = app.scrollViews["cashflow_cell_detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "No se abrió el detalle de la línea.")
        let adjust = app.buttons["cashflow_adjust_amount"]
        tries = 0
        while !adjust.isHittable, tries < 6 { detail.swipeUp(); tries += 1 }
        adjust.tap()

        // «Cálculo del monto»: «Monto fijo» trae el campo arriba y el alcance con «desde este mes» elegido (P3).
        let manual = app.buttons["cashflow_method_manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5), "No se abrió «Cálculo del monto».")
        manual.tap()
        let from = app.buttons["cashflow_method_scope_desdeEsteMes"]
        XCTAssertTrue(from.waitForExistence(timeout: 5), "Con «Monto fijo» no aparece qué meses cambian.")
        XCTAssertTrue(from.isSelected, "«Desde este mes en adelante» tiene que venir elegido.")
        let field = app.textFields["cashflow_method_manual_amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "No apareció el campo del monto.")
        XCTAssertLessThan(field.frame.minY, from.frame.minY, "El campo va arriba, antes que el alcance.")

        let only = app.buttons["cashflow_method_scope_soloEsteMes"]
        only.tap()
        XCTAssertTrue(only.isSelected)

        // El toque, en el borde derecho: deja el cursor al final. Con un toque al centro el cursor puede caer delante del
        // texto; los borrados no hacen nada y el «0» se escribe delante («02,200», que el filtro deja en 2,200). Así se
        // lee el rojo de la nocturna del 1-dic-2026: lo guardado era el mismo límite.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        emptyAmountField(field)
        field.typeText("0")
        XCTAssertEqual(field.value as? String, "0", "El campo no quedó en 0 antes de guardar.")

        let save = app.buttons["cashflow_method_save"]
        XCTAssertTrue(save.isEnabled, "0 se puede guardar.")
        XCTAssertTrue(app.waitForSettledLayout(of: save), "«Guardar» no se quedó quieto.")
        save.tap()
        XCTAssertTrue(manual.waitForNonExistence(timeout: 5), "«Cálculo del monto» no se cerró al guardar.")
        let close = app.buttons["cashflow_cell_detail_close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()
        XCTAssertTrue(detail.waitForNonExistence(timeout: 5), "El detalle no se cerró.")

        showMonth(app, monthKey(0))
        let currentAfter = lineRow(app, named: name)
        XCTAssertTrue(currentAfter.waitForExistence(timeout: 5))
        XCTAssertNotEqual(currentAfter.label, currentBefore, "El mes en curso no tomó el 0.")
        showMonth(app, monthKey(1))
        let nextAfter = lineRow(app, named: name)
        XCTAssertTrue(nextAfter.waitForExistence(timeout: 5))
        XCTAssertEqual(nextAfter.label, nextBefore, "«Solo este mes» cambió también el mes siguiente.")
    }

    /// Vacía el campo del monto de una tecla en una. El campo pone la coma de miles con cada tecla, y una tecla que llega
    /// mientras se reformatea se pierde (`swiftui-ds.md`, «Un `TextField` de SwiftUI que se reformatea…»): los ⌫ de una
    /// sola ráfaga dejaban «2,200» o «20» en el runner del CI (nocturnas del 1 y el 7-dic-2026). Cada ⌫ espera a que el
    /// valor cambie; si no cambia, el cursor no estaba al final y se vuelve a tocar el borde derecho.
    private func emptyAmountField(_ field: XCUIElement) {
        let placeholder = field.placeholderValue ?? ""
        func current() -> String {
            let value = (field.value as? String) ?? ""
            return value == placeholder ? "" : value
        }
        for _ in 0..<20 {
            let before = current()
            if before.isEmpty { return }
            field.typeText(XCUIKeyboardKey.delete.rawValue)
            let changed = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in current() != before }, object: nil)
            if XCTWaiter().wait(for: [changed], timeout: 2) != .completed {
                field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
            }
        }
        XCTAssertEqual(current(), "", "El campo del monto no se vació.")
    }

    private func lineRow(_ app: XCUIApplication, named name: String) -> XCUIElement {
        app.buttons.matching(identifier: "cashflow_detail_line")
            .matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    private func showMonth(_ app: XCUIApplication, _ key: String) {
        app.swipeDown()
        app.swipeDown()
        let capsule = app.buttons["cashflow_month_capsule_\(key)"]
        XCTAssertTrue(capsule.waitForExistence(timeout: 5), "No está el mes \(key) en la tira.")
        let title = app.staticTexts["cashflow_month_title"]
        let before = title.label
        capsule.tap()
        _ = XCTWaiter().wait(
            for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", before), object: title)],
            timeout: 2
        )
        XCTAssertTrue(app.waitForSettledLayout(of: title), "El mes \(key) no se asentó.")
    }

    private func skipCoachMark(_ app: XCUIApplication) {
        let skip = app.buttons["coach_mark_skip"]
        if skip.waitForExistence(timeout: 4) {
            skip.tap()
            _ = skip.waitForNonExistence(timeout: 5)
        }
    }
}
