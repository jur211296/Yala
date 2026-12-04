//
//  EstoLeiTextoGrandeUITests.swift
//  YalaUITests
//
//  Lote «Arreglos 2.3 (1 de 3)», pase de estrés del 25-nov: «Esto leí» con el texto al máximo (AX5) tenía el monto más
//  chico que la descripción, los chips de fecha y cuenta reducidos al icono y la flecha de «Ver todo» sobre el borde.
//  Fija: con AX5 el monto no queda por debajo de la descripción, la flecha queda dentro de la tarjeta y fecha y cuenta
//  van en filas propias, enteras; con el texto normal, la fila de chips sigue siendo una.
//

import XCTest

final class EstoLeiTextoGrandeUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func openEstoLei(contentSize: String?) -> XCUIApplication {
        let app = XCUIApplication()
        var extra = ["-uitest-image-result", "single", "-uitest-image-autoclose-seconds", "60"]
        if let contentSize { extra += ["-UIPreferredContentSizeCategoryName", contentSize] }
        app.launchForUITest(pro: true, seed: "minimal", aiConsent: true, extraArguments: extra)
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        app.revealPanelFAB().tap()
        let image = app.buttons["fab_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 5), "El menú del FAB no ofreció imagen (fab_image).")
        image.tap()
        let photos = app.buttons["image_source_photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 15), "La hoja no abrió eligiendo (image_source_photos).")
        photos.tap()
        let card = app.descendants(matching: .any)["voice_draft_card"]
        XCTAssertTrue(card.waitForExistence(timeout: 20), "No apareció la tarjeta de «Esto leí».")
        return app
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func test_textoAlMaximo_montoFlechaYChipsLegibles() {
        let app = openEstoLei(contentSize: "UICTContentSizeCategoryAccessibilityXXXL")
        attach(app, "esto_lei_ax5")
        let card = app.descendants(matching: .any)["voice_draft_card"].frame
        let window = app.windows.firstMatch.frame

        // La tarjeta no se sale de la pantalla.
        XCTAssertLessThanOrEqual(card.maxX, window.maxX + 0.5, "La tarjeta se sale por la derecha: \(card) en \(window).")

        // La flecha de «Ver todo», entera dentro de la tarjeta.
        let chevron = app.buttons["esto_lei_ver_todo"].frame
        XCTAssertTrue(card.insetBy(dx: -0.5, dy: -0.5).contains(chevron),
                      "La flecha de «Ver todo» \(chevron) asoma fuera de la tarjeta \(card).")

        // El monto no queda más chico que la descripción (una línea de cada uno).
        let amount = app.staticTexts["esto_lei_amount"].frame
        let note = app.buttons["image_draft_note"].firstMatch
        XCTAssertTrue(note.exists, "No está la descripción editable (image_draft_note).")
        // «Restaurante El Buen Gusto» ocupa sus dos líneas (`lineLimit(2)`) con el texto al máximo, en el SE y en el 17 Pro.
        let noteLine = note.frame.height / 2
        XCTAssertGreaterThanOrEqual(amount.height, noteLine,
                                    "El monto (\(amount.height) pt) es más bajo que una línea de la descripción (\(noteLine) pt).")

        // Fecha y cuenta, cada una en su fila y dentro de la tarjeta.
        let date = app.descendants(matching: .any)["voice_draft_chip_date"].frame
        let account = app.descendants(matching: .any)["voice_draft_chip_account"].frame
        XCTAssertGreaterThanOrEqual(account.minY, date.maxY - 0.5,
                                    "Fecha \(date) y cuenta \(account) siguen en la misma fila con el texto al máximo.")
        for (name, chip) in [("fecha", date), ("cuenta", account)] {
            XCTAssertTrue(card.insetBy(dx: -0.5, dy: -0.5).contains(chip), "El chip de \(name) \(chip) se sale de la tarjeta \(card).")
        }
        // Legible: no se queda en el icono. «Cuenta» a AX5 mide bastante más que un icono con media letra. Se compara con el
        // alto de UNA línea (el chip de la fecha) y no con el del propio chip: desde el 29-nov-2026 un nombre largo parte
        // en dos líneas y el chip crece en alto (arreglos chicos, cuenta larga en el SE).
        XCTAssertGreaterThan(account.width, date.height * 2.5,
                             "El chip de cuenta (\(account.width)×\(account.height)) se quedó en el icono.")

        // La captura de los chips: se desplaza la hoja hasta que se ven.
        app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        attach(app, "esto_lei_ax5_chips")
    }

    func test_textoNormal_chipsEnUnaSolaFila() {
        let app = openEstoLei(contentSize: nil)
        attach(app, "esto_lei_normal")
        let date = app.descendants(matching: .any)["voice_draft_chip_date"].frame
        let account = app.descendants(matching: .any)["voice_draft_chip_account"].frame
        XCTAssertEqual(date.midY, account.midY, accuracy: 2, "Con el texto normal fecha y cuenta deben ir en una fila.")
        let amount = app.staticTexts["esto_lei_amount"].frame
        let capsule = app.descendants(matching: .any)["esto_lei_currency_capsule"].firstMatch
        if capsule.exists {
            XCTAssertEqual(capsule.frame.midY, amount.midY, accuracy: 3, "Con el texto normal la moneda va al lado del monto.")
        }
    }
}
