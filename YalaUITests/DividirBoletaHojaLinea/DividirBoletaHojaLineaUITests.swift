//
//  DividirBoletaHojaLineaUITests.swift
//  YalaUITests
//
//  La hoja de la línea de «Dividir una boleta» (selector B de Jürgen, 21-dic-2026, tras la cena de 13): con 13 personas,
//  tocar la cápsula abre la hoja, «Todos» y quitar a Lucho lo deja fuera en dos toques sin que la hoja se cierre, y la
//  cápsula pasa a decir «12 de 13 · Iguales». Después, la misma línea en % (60-30-10): «Listo» no se activa hasta cuadrar.
//
//  Capturas con `CAPTURA=1` (se adjuntan al resultado).
//

import XCTest

final class DividirBoletaHojaLineaUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private var captures: Bool { ProcessInfo.processInfo.environment["CAPTURA"] == "1" }

    private func attach(_ app: XCUIApplication, _ name: String) {
        guard captures else { return }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Yo + 12: las de la boleta de prueba (Carla, Martín, Rocío) y nueve más de la mesa, Lucho entre ellas.
    private static let names = ["Carla", "Martín", "Rocío", "Lucho", "Caro", "Raqs", "Gaby", "Diego", "Ana", "Beto", "Coco",
                                "Dani"]

    /// Abre «Dividir una boleta», escribe a las 12 personas y lee la boleta de prueba hasta «Revisa el reparto».
    private func openReviewWith13(_ app: XCUIApplication) {
        app.launchForUITest(pro: true, deeplink: "records", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "boleta", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.buttons["fab_new_transaction"].waitForHittable(timeout: 15), "Falta el + de Registros.")
        app.openImageEntryFromFAB()
        let entry = app.buttons["image_dividir_boleta"]
        XCTAssertTrue(entry.waitForHittable(timeout: 15), "Falta «Dividir una boleta».")
        entry.tap()
        let photos = app.buttons["dividir_boleta_source_photos"]
        XCTAssertTrue(photos.waitForHittable(timeout: 10))
        photos.tap()

        let field = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(field.waitForHittable(timeout: 10), "Falta el campo del nombre.")
        field.tap()
        for name in Self.names {
            field.typeText(name + "\n")
            XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_person_\(name)"].waitForExistence(timeout: 5),
                          "No se añadió \(name).")
        }
        let split = app.buttons["dividir_boleta_split"]
        XCTAssertTrue(split.waitForHittable(timeout: 10))
        split.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForExistence(timeout: 20), "No llegó la revisión.")
    }

    func test_13personas_todosYQuitarALucho_enDosToques_sinCerrarLaHoja() {
        let app = XCUIApplication()
        openReviewWith13(app)

        // «Chicha morada 1 L» llega sin nadie: «Entre todos».
        let chip = app.buttons["dividir_boleta_people_Chicha morada 1 L"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "Falta la cápsula de la chicha.")
        XCTAssertTrue(chip.label.contains("Entre todos"), "La cápsula de una línea sin nadie no dice «Entre todos»: \(chip.label)")
        attach(app, "revisa-el-reparto-13")
        chip.tap()

        let sheet = app.descendants(matching: .any)["dividir_boleta_linea_sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10), "La cápsula no abrió la hoja de la línea.")

        // Dos toques: «Todos» y Lucho.
        let all = app.buttons["dividir_boleta_linea_todos"]
        XCTAssertTrue(all.waitForHittable(timeout: 5))
        all.tap()
        let lucho = app.buttons["dividir_boleta_linea_persona_Lucho"]
        XCTAssertTrue(lucho.waitForExistence(timeout: 5), "Falta Lucho en la hoja.")
        if !lucho.isHittable { app.swipeUp() }
        XCTAssertTrue(lucho.waitForHittable(timeout: 5))
        lucho.tap()

        // La hoja sigue abierta y cuenta 12 de 13.
        XCTAssertTrue(sheet.exists, "Quitar a Lucho cerró la hoja.")
        XCTAssertFalse(lucho.isSelected, "Lucho sigue marcado.")
        XCTAssertTrue(app.buttons["dividir_boleta_linea_persona_Carla"].isSelected, "«Todos» no marcó a Carla.")
        let counter = app.staticTexts.matching(identifier: "dividir_boleta_linea_contador").firstMatch
        XCTAssertTrue(counter.label.contains("12") && counter.label.contains("13"),
                      "El contador de la hoja no dice 12 de 13: \(counter.label)")
        attach(app, "hoja-12-de-13")

        let done = app.buttons["dividir_boleta_linea_listo"]
        XCTAssertTrue(done.isEnabled, "Con Iguales, Listo debería estar activo.")
        done.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5), "Listo no cerró la hoja.")
        let saved = app.buttons["dividir_boleta_people_Chicha morada 1 L"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertTrue(saved.label.contains("12") && saved.label.contains("13"),
                      "La cápsula no dice cuántos van: \(saved.label)")
        attach(app, "revisa-el-reparto-12-de-13")
    }

    /// Escribe el % de una persona y baja el teclado con su «Listo»: abierto, tapa los campos de abajo.
    private func typePercent(_ app: XCUIApplication, _ name: String, _ value: String) {
        let field = app.textFields["dividir_boleta_linea_pct_\(name)"]
        XCTAssertTrue(field.waitForHittable(timeout: 5), "Falta el campo de % de \(name).")
        field.tap()
        field.typeText(value)
        let close = app.buttons["dividir_boleta_linea_teclado_listo"]
        XCTAssertTrue(close.waitForHittable(timeout: 5), "Falta el «Listo» del teclado.")
        close.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado no se cerró.")
    }

    func test_porcentaje_60_30_10_listoSoloAlCuadrar() {
        let app = XCUIApplication()
        openReviewWith13(app)

        let chip = app.buttons["dividir_boleta_people_Chicha morada 1 L"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_linea_sheet"].waitForExistence(timeout: 10))

        for name in ["Carla", "Martín", "Rocío"] {
            let row = app.buttons["dividir_boleta_linea_persona_\(name)"]
            XCTAssertTrue(row.waitForHittable(timeout: 5), "Falta \(name) en la hoja.")
            row.tap()
        }
        let mode = app.segmentedControls["dividir_boleta_linea_modo"]
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        mode.buttons.element(boundBy: 2).tap()

        let done = app.buttons["dividir_boleta_linea_listo"]
        let balance = app.descendants(matching: .any)["dividir_boleta_linea_balance"]
        for (name, value) in [("Carla", "60"), ("Martín", "30")] {
            typePercent(app, name, value)
        }
        XCTAssertTrue(balance.waitForExistence(timeout: 5), "Falta la franja de lo que falta.")
        XCTAssertFalse(done.isEnabled, "Con 90 %, Listo no puede estar activo.")
        attach(app, "hoja-porcentaje-falta")

        typePercent(app, "Rocío", "10")
        let enabled = expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: done)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 5), .completed, "Con 60-30-10, Listo sigue apagado.")
        attach(app, "hoja-porcentaje-60-30-10")
        done.tap()
        let saved = app.buttons["dividir_boleta_people_Chicha morada 1 L"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertTrue(saved.label.contains("3") && saved.label.contains("%"), "La cápsula no dice «3 de 13 · %»: \(saved.label)")
    }
}
