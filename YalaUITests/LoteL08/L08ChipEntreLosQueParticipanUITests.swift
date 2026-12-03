//
//  L08ChipEntreLosQueParticipanUITests.swift
//  YalaUITests
//
//  Lote L08 de 2.3.1 (3-dic-2026): en Grupos «Desde un recibo», una línea sin asignar ni «entre todos» dicho la pagan
//  los que participan, y el chip decía «Entre todos». Ahora dice «Entre los que participan»; elegido «Entre todos» en el
//  menú, dice «Entre todos». La cena de `-uitest-receipt-split cusco` trae la jarra de chicha sin nadie.
//
//  Con `TEST_RUNNER_L08_CAPTURE` (ruta de un PNG) guarda la revisión con el chip a la vista: así se sacaron
//  `capturas/antes.png` y `capturas/despues.png`.
//

import XCTest

final class L08ChipEntreLosQueParticipanUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func openReview() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchForUITest(pro: true, seed: "grupos", deeplink: "groups", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "cusco"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        let card = app.descendants(matching: .any).matching(identifier: "group_card").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No apareció la tarjeta del grupo.")
        card.tap()
        let photo = app.buttons["group_detail_receipt_photo"]
        XCTAssertTrue(photo.waitForExistence(timeout: 10), "No está Foto bajo el saldo del grupo.")
        photo.tap()
        let library = app.buttons["group_photo_source_photos"]
        XCTAssertTrue(library.waitForExistence(timeout: 5), "No se abrió la hoja de Foto.")
        library.tap()
        XCTAssertTrue(app.buttons["receipt_split_use"].waitForExistence(timeout: 10), "No llegó la revisión.")
        return app
    }

    /// La lista de la revisión monta solo lo visible: arrastres cortos hasta que el chip se pueda tocar.
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        for _ in 0..<8 {
            if element.exists, element.isHittable { return true }
            let list = app.collectionViews.firstMatch
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            start.press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        return element.exists && element.isHittable
    }

    private func capture(_ app: XCUIApplication) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "chip-chicha"
        attachment.lifetime = .keepAlways
        add(attachment)
        if let path = ProcessInfo.processInfo.environment["L08_CAPTURE"], !path.isEmpty {
            do {
                try shot.pngRepresentation.write(to: URL(fileURLWithPath: path))
            } catch {
                XCTFail("No pude guardar la captura en \(path): \(error)")
            }
        }
    }

    func test_lineaSinAsignar_diceEntreLosQueParticipan_yElegidaEntreTodos_diceEntreTodos() {
        let app = openReview()
        let chip = app.buttons["receipt_split_people_Jarra de chicha"]
        XCTAssertTrue(scrollTo(chip, in: app), "No llegué al chip de la jarra de chicha.")
        XCTAssertTrue(app.waitForSettledLayout(of: chip), "El chip no se quedó quieto.")
        capture(app)
        XCTAssertTrue(chip.label.contains("Entre los que participan"),
                      "La chicha sin asignar debería decir «Entre los que participan» y dice «\(chip.label)».")
        XCTAssertFalse(chip.label.contains("Entre todos"), "El chip volvió a prometer «Entre todos»: «\(chip.label)».")

        chip.tap()
        let everyone = app.buttons["Entre todos"].firstMatch
        XCTAssertTrue(everyone.waitForExistence(timeout: 5), "El menú del chip no ofrece «Entre todos».")
        everyone.tap()
        let saysEveryone = NSPredicate(format: "label CONTAINS %@", "Entre todos")
        expectation(for: saysEveryone, evaluatedWith: chip)
        waitForExpectations(timeout: 5)
    }
}
