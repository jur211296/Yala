//
//  CuotasYaIbaEnCuotasUITests.swift
//  YalaUITests
//
//  Pregunta C, opción B de Jürgen (11-dic-2026, card YAL-396): al pasar a cuotas un gasto de un corte que ya cerró, el
//  editor pregunta «Ya iba en cuotas en el banco» (por defecto: la primera cuota cuenta desde la compra) o «La paso
//  ahora» (desde hoy). «Editar cuotas» vuelve a cargar lo elegido y no mueve la primera cuota.
//  Semilla `tarjeta-limite` («Visa QA» con corte y pago; «Supermercado QA» es de antes del último corte), idioma fijo de
//  la suite (es-419).
//

import XCTest

final class CuotasYaIbaEnCuotasUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func adjuntar(_ app: XCUIApplication, _ nombre: String) {
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = nombre
        foto.lifetime = .keepAlways
        add(foto)
    }

    /// La frase bajo «Primera cuota» (corte y día de pago): el valor del selector no llega al árbol de accesibilidad.
    private func primeraCuota(_ app: XCUIApplication) -> String {
        let frase = app.staticTexts["cuotas_editor_first_payment_footer"]
        XCTAssertTrue(frase.waitForExistence(timeout: 5), "No está la frase de la primera cuota.")
        return frase.label
    }

    func test_corteCerrado_preguntaYaIba_yEditarCargaLoGuardado() {
        let app = XCUIApplication()
        app.launchForUITest(seed: "tarjeta-limite", deeplink: "records")
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Supermercado QA'")).firstMatch
        // Con texto de accesibilidad la fila queda más abajo: se baja hasta ella.
        var intentos = 0
        while !fila.waitForExistence(timeout: intentos == 0 ? 15 : 2), intentos < 6 {
            app.swipeUp()
            intentos += 1
        }
        XCTAssertTrue(fila.exists, "No está «Supermercado QA» en Registros.")
        fila.tap()

        let pasar = app.buttons["transaction_detail_convert_installments"]
        XCTAssertTrue(pasar.waitForExistence(timeout: 10), "El detalle no ofrece «Pasar a cuotas».")
        // Con texto de accesibilidad el pie del detalle tapa la fila a media altura: se estira la hoja.
        var estiradas = 0
        while !pasar.isHittable, estiradas < 3 {
            app.swipeUp()
            estiradas += 1
        }
        pasar.tap()
        XCTAssertTrue(app.buttons["cuotas_editor_save"].waitForExistence(timeout: 10), "No se abrió el formulario.")

        // La pregunta sale, con «Ya iba en cuotas en el banco» elegida.
        let cabecera = app.staticTexts["cuotas_editor_base_header"]
        XCTAssertTrue(cabecera.waitForExistence(timeout: 5), "No sale la pregunta de un corte que ya cerró.")
        XCTAssertEqual(cabecera.label, "Esta compra es de un corte que ya cerró")
        let yaIba = app.descendants(matching: .any)["cuotas_editor_base_ya_iba"]
        let ahora = app.descendants(matching: .any)["cuotas_editor_base_ahora"]
        XCTAssertTrue(yaIba.exists && ahora.exists, "Faltan las dos opciones.")
        XCTAssertTrue(yaIba.label.contains("Ya iba en cuotas en el banco"), "«\(yaIba.label)»")
        XCTAssertTrue(yaIba.label.contains("Primera cuota el"), "La opción no dice su primera cuota: «\(yaIba.label)».")
        XCTAssertTrue(yaIba.isSelected, "«Ya iba en cuotas» no es la elegida por defecto.")
        XCTAssertFalse(ahora.isSelected)
        let desdeLaCompra = primeraCuota(app)
        let frase = app.staticTexts["cuotas_editor_first_payment_footer"]
        XCTAssertTrue(frase.exists && frase.label.contains("corte del"), "La frase no nombra el corte.")
        adjuntar(app, "despues-ya-iba")

        // «La paso ahora» mueve la primera cuota al corte siguiente.
        ahora.tap()
        XCTAssertTrue(ahora.isSelected, "Tocar «La paso ahora» no la eligió.")
        XCTAssertFalse(yaIba.isSelected)
        let desdeHoy = primeraCuota(app)
        XCTAssertNotEqual(desdeHoy, desdeLaCompra, "Las dos opciones dan la misma primera cuota.")
        XCTAssertTrue(frase.label.contains("que ya cerró"), "La frase no explica el corte cerrado: «\(frase.label)».")
        adjuntar(app, "despues-la-paso-ahora")

        // Se guarda «Ya iba» y «Editar cuotas» lo vuelve a cargar con la misma primera cuota.
        yaIba.tap()
        XCTAssertTrue(yaIba.isSelected)
        app.buttons["cuotas_editor_save"].tap()
        let editar = app.buttons["transaction_detail_installments"]
        XCTAssertTrue(editar.waitForExistence(timeout: 10), "Tras guardar, el detalle no muestra las cuotas.")
        editar.tap()
        XCTAssertTrue(app.navigationBars["Editar cuotas"].waitForExistence(timeout: 10), "No se abrió «Editar cuotas».")
        XCTAssertTrue(app.descendants(matching: .any)["cuotas_editor_base_ya_iba"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["cuotas_editor_base_ya_iba"].isSelected,
                      "«Editar cuotas» no cargó «Ya iba en cuotas».")
        XCTAssertEqual(primeraCuota(app), desdeLaCompra, "«Editar cuotas» movió la primera cuota guardada.")
        adjuntar(app, "despues-editar")
    }
}
