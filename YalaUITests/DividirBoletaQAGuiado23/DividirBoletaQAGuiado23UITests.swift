//
//  DividirBoletaQAGuiado23UITests.swift
//  YalaUITests
//
//  QA guiado de la 2.3 build 13 (30-nov-2026), dos bugs de «Dividir una boleta» que se ven en pantalla:
//  1. Sin grupos, Compartido no enseñaba «Dividir una boleta», y en una cuenta gratis no había otra entrada (la foto de
//     Registros pide Pro). Aquí, cuenta gratis y semilla sin grupos.
//  2. Tocar fuera del campo no cerraba el teclado: nombres, total a mano, propina y resultado.
//
//  Capturas con `TEST_RUNNER_CAPTURA=1` (se adjuntan al resultado).
//

import XCTest

final class DividirBoletaQAGuiado23UITests: XCTestCase {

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

    // MARK: - 1. Compartido sin grupos

    /// Cuenta gratis, sin ningún grupo: «Dividir una boleta» está en Compartido y abre el flujo, sin pedir Pro.
    func test_compartidoSinGrupos_gratis_enseniaDividirUnaBoletaYAbre() {
        let app = XCUIApplication()
        app.launchForUITest(pro: false, deeplink: "groups", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "boleta", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")

        // Discrimina la rama: sin grupos, la vista vacía de Compartido, no la lista.
        XCTAssertTrue(app.descendants(matching: .any)["compartido_empty_full"].waitForExistence(timeout: 15),
                      "Compartido no está en su vista sin grupos: la prueba no mide la rama vacía.")
        let entry = app.buttons["groups_dividir_boleta"]
        XCTAssertTrue(entry.waitForHittable(timeout: 10), "Sin grupos, Compartido no enseña «Dividir una boleta».")
        attach(app, "compartido-sin-grupos")
        entry.tap()

        XCTAssertTrue(app.buttons["dividir_boleta_source_photos"].waitForHittable(timeout: 10),
                      "«Dividir una boleta» no abrió el flujo (Cámara, Fotos y Archivo).")
        XCTAssertFalse(app.descendants(matching: .any)["upgrade_prompt_title"].exists,
                       "En una cuenta gratis salió la oferta de Pro.")
    }

    // MARK: - 2. Tocar fuera cierra el teclado

    /// Un teclado de verdad en pantalla: con la marca de teclado físico del simulador no se pinta y el caso no mediría.
    private func assertKeyboardShown(_ app: XCUIApplication, _ where_: String, file: StaticString = #filePath, line: UInt = #line) {
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5), "\(where_): no se abrió el teclado.", file: file, line: line)
        XCTAssertGreaterThan(keyboard.frame.height, 150, "\(where_): no hay teclado en pantalla (\(keyboard.frame)).",
                             file: file, line: line)
    }

    private func assertKeyboardGone(_ app: XCUIApplication, _ where_: String, file: StaticString = #filePath, line: UInt = #line) {
        let gone = expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: app.keyboards)
        let result = XCTWaiter().wait(for: [gone], timeout: 4)
        XCTAssertEqual(result, .completed, "\(where_): tocar fuera del campo no cerró el teclado.", file: file, line: line)
    }

    /// Toca un texto que no es un control (un rótulo o un pie), por coordenada en su centro.
    private func tapOutside(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    func test_tocarFuera_cierraElTeclado_enNombresPropinaYResultado() {
        let app = XCUIApplication()
        // Sin nombre en el perfil: el resultado pide «Tu nombre» y tiene su campo.
        app.launchForUITest(pro: true, deeplink: "records", aiConsent: true,
                            extraArguments: ["-uitest-receipt-split", "boleta", "-userTheme", "1"])
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let action = app.buttons["fab_new_transaction"]
        XCTAssertTrue(action.waitForHittable(timeout: 15), "Falta la acción de foto de Registros.")
        app.openImageEntryFromFAB()
        let entry = app.buttons["image_dividir_boleta"]
        XCTAssertTrue(entry.waitForHittable(timeout: 15), "Falta «Dividir una boleta».")
        entry.tap()
        let photos = app.buttons["dividir_boleta_source_photos"]
        XCTAssertTrue(photos.waitForHittable(timeout: 10))
        photos.tap()

        // ¿Entre quiénes?: escribir un nombre, tocar el pie de la sección.
        let field = app.textFields["dividir_boleta_name_field"]
        XCTAssertTrue(field.waitForHittable(timeout: 10), "Falta el campo del nombre.")
        field.tap()
        assertKeyboardShown(app, "Nombres")
        field.typeText("Carla")
        attach(app, "nombres-con-teclado")
        let footer = app.descendants(matching: .any)["dividir_boleta_people_footer"]
        XCTAssertTrue(footer.exists)
        tapOutside(footer)
        assertKeyboardGone(app, "Nombres")
        // Y el botón de al lado sigue funcionando: «+» añade a Carla.
        let add = app.buttons["dividir_boleta_add_person"]
        XCTAssertTrue(add.waitForHittable(timeout: 5))
        add.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dividir_boleta_person_Carla"].waitForExistence(timeout: 5),
                      "Con el gesto puesto, «+» dejó de añadir.")

        // La frase: escribir y tocar el título de la sección de personas.
        let phrase = app.textViews["dividir_boleta_phrase"].exists
            ? app.textViews["dividir_boleta_phrase"] : app.textFields["dividir_boleta_phrase"]
        if phrase.waitForExistence(timeout: 3) {
            phrase.tap()
            assertKeyboardShown(app, "Frase")
            phrase.typeText("todo por igual")
            tapOutside(footer)
            assertKeyboardGone(app, "Frase")
        }

        let split = app.buttons["dividir_boleta_split"]
        XCTAssertTrue(split.waitForHittable(timeout: 10))
        split.tap()
        XCTAssertTrue(app.buttons["dividir_boleta_review_continue"].waitForExistence(timeout: 20), "No llegó la revisión.")
        // La revisión es una lista que monta solo lo visible: arrastres cortos hasta «Añadir propina» en la franja central.
        let addSurcharge = app.buttons["dividir_boleta_add_surcharge"]
        let list = app.collectionViews.firstMatch
        let window = app.windows.firstMatch.frame
        for _ in 0..<12 where !(addSurcharge.exists && addSurcharge.frame.midY < window.height * 0.7) {
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
        }
        XCTAssertTrue(addSurcharge.waitForHittable(timeout: 5), "Falta «Añadir propina o servicio» en la revisión.")
        addSurcharge.tap()

        // Hoja de propina (una lista): escribir el valor, tocar la cabecera de su sección.
        let value = app.textFields["dividir_boleta_extra_value"]
        XCTAssertTrue(value.waitForHittable(timeout: 5), "No abrió la hoja de propina.")
        value.tap()
        assertKeyboardShown(app, "Propina")
        attach(app, "propina-con-teclado")
        let nameField = app.textFields["dividir_boleta_extra_name"]
        let sheet = app.descendants(matching: .any)["dividir_boleta_extra_sheet"]
        // Fuera de cualquier campo: la franja vacía de arriba de la lista, sobre el selector de propina/servicio.
        let kind = app.segmentedControls["dividir_boleta_extra_kind"]
        XCTAssertTrue(kind.exists && sheet.exists)
        let blank = sheet.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: kind.frame.midX - sheet.frame.minX, dy: (nameField.frame.minY - sheet.frame.minY) - 14))
        blank.tap()
        assertKeyboardGone(app, "Propina")
        // Tocar el campo del nombre sigue abriendo su teclado (el gesto no se queda los toques de los campos).
        nameField.tap()
        assertKeyboardShown(app, "Propina, nombre")
        // Y una fila de reparto sigue respondiendo con el teclado abierto.
        let equal = app.buttons["dividir_boleta_extra_share_equal"]
        if equal.waitForExistence(timeout: 3), equal.isHittable {
            equal.tap()
            XCTAssertTrue(equal.isSelected, "Con el gesto puesto, la fila «A partes iguales» dejó de elegirse.")
        }
        app.buttons["dividir_boleta_extra_cancel"].tap()

        // Resultado: «Tu nombre», tocar el pie del resultado.
        let next = app.buttons["dividir_boleta_review_continue"]
        XCTAssertTrue(next.waitForHittable(timeout: 10))
        next.tap()
        let myName = app.textFields["dividir_boleta_my_name"]
        let result = app.scrollViews["dividir_boleta_result"]
        XCTAssertTrue(result.waitForExistence(timeout: 10), "No llegó el resultado.")
        for _ in 0..<6 where !(myName.exists && myName.isHittable) { result.swipeUp() }
        XCTAssertTrue(myName.isHittable, "Sin nombre en el perfil falta «Tu nombre».")
        myName.tap()
        assertKeyboardShown(app, "Resultado")
        myName.typeText("Jürgen")
        attach(app, "resultado-con-teclado")
        // Sin desplazar (arrastrar también podría bajarlo): el rótulo «Tu nombre», justo encima del campo.
        myName.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0)).withOffset(CGVector(dx: 0, dy: -16)).tap()
        assertKeyboardGone(app, "Resultado")
    }
}
