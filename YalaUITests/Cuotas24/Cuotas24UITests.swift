//
//  Cuotas24UITests.swift
//  YalaUITests
//
//  Cuotas 2.4 (lote P04). Tres recorridos que se ven:
//  - Registros: un gasto con tarjeta de crédito ofrece «Pasar a cuotas»; el formulario llega con el gasto y, al guardar,
//    el detalle dice en qué cuota va (y no hay un segundo gasto).
//  - Planificación › Cuotas: el chip existe junto a Presupuestos y Planificados, y su «+» abre el mismo formulario.
//  - Planificación › Planificados: el préstamo del banco es una fila más de la lista (Todos y Recurrentes), una sola vez,
//    con su etiqueta, su cuota y lo que debes; sin sección arriba (opción 1A, 11-dic-2026).
//  Semilla `tarjeta-limite` (la «Visa QA» con «Supermercado QA» y «Restaurante QA»), idioma fijo de la suite (es-419).
//

import XCTest

final class Cuotas24UITests: XCTestCase {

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

    private func lanzar(deeplink: String) -> XCUIApplication {
        let app = XCUIApplication()
        // Solo para sacar capturas con otro tema (`TEST_RUNNER_CUOTAS24_TEMA=1` es Claro); sin la variable, el de fábrica.
        let tema = ProcessInfo.processInfo.environment["CUOTAS24_TEMA"].map { ["-userTheme", $0] } ?? []
        // Igual para el tamaño del texto (`TEST_RUNNER_CUOTAS24_TEXTO=UICTContentSizeCategoryAccessibilityXXXL`).
        let texto = ProcessInfo.processInfo.environment["CUOTAS24_TEXTO"]
            .map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
        app.launchForUITest(seed: "tarjeta-limite", deeplink: deeplink, extraArguments: tema + texto)
        XCTAssertTrue(app.waitForUITestReady(timeout: 90), "uitest_ready ausente — bootstrap/seed no completó.")
        return app
    }

    private func esperar(_ elemento: XCUIElement, _ mensaje: String, timeout: TimeInterval = 10,
                         file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(elemento.waitForExistence(timeout: timeout), mensaje, file: file, line: line)
    }

    /// El detalle abre a media altura y la tarjeta de cuotas queda bajo el pie (Duplicar · Recurrente · Eliminar):
    /// tocada ahí, el toque abre «Duplicar». Se desplaza como lo haría una persona hasta tenerla encima del pie.
    private func traerSobreElPie(_ app: XCUIApplication, _ elemento: XCUIElement) {
        let pie = app.buttons["transaction_detail_duplicate"]
        esperar(pie, "No está el pie del detalle.")
        for _ in 0..<4 where elemento.frame.maxY > pie.frame.minY - 8 {
            let tipo = app.staticTexts.matching(NSPredicate(format: "label == 'Tipo'")).firstMatch
            let origen = (tipo.exists ? tipo : pie).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: tipo.exists ? 0.5 : -1.5))
            origen.press(forDuration: 0.05, thenDragTo: origen.withOffset(CGVector(dx: 0, dy: -220)))
        }
        XCTAssertLessThan(elemento.frame.maxY, pie.frame.minY, "«\(elemento.identifier)» sigue bajo el pie del detalle.")
    }

    /// Sin Intro entre campos (el teclado empezaba a bajar y el toque siguiente caía fuera): se toca el campo siguiente
    /// con el teclado arriba. El formulario es una hoja: «Guardar» está en la barra y se toca con el teclado puesto
    /// (tocar el título no lo baja y arrastrar pediría cerrar la hoja), así que se espera a que «Guardar» quede quieto.
    private func esperarQuieto(_ app: XCUIApplication, _ guardar: String,
                               file: StaticString = #filePath, line: UInt = #line) {
        let boton = app.buttons[guardar]
        XCTAssertTrue(boton.waitForExistence(timeout: 5), "No está «Guardar».", file: file, line: line)
        XCTAssertTrue(app.waitForSettledLayout(of: boton), "«Guardar» no dejó de moverse.", file: file, line: line)
    }

    private func abrirChip(_ app: XCUIApplication, _ tab: String) {
        let chip = app.buttons["planning_chip_\(tab)"]
        esperar(chip, "No está el chip «\(tab)» de Planificación.")
        chip.tap()
    }

    // MARK: - Registros

    func test_registros_pasarACuotas_desdeElGastoConTarjeta() {
        let app = lanzar(deeplink: "records")
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Supermercado QA'")).firstMatch
        esperar(fila, "No está «Supermercado QA» en Registros.", timeout: 15)
        fila.tap()

        let pasar = app.buttons["transaction_detail_convert_installments"]
        esperar(pasar, "El detalle de un gasto con tarjeta no ofrece «Pasar a cuotas».")
        traerSobreElPie(app, pasar)
        adjuntar(app, "detalle-con-pasar-a-cuotas")
        pasar.tap()

        // Al convertir, el monto no se escribe: viene del gasto (S/ 1,240.00 en la semilla). Lo dice el total.
        esperar(app.buttons["cuotas_editor_save"], "No se abrió el formulario de cuotas.")
        XCTAssertFalse(app.textFields["cuotas_editor_amount"].exists, "Al convertir un gasto se vuelve a pedir el monto.")
        let total = app.staticTexts["cuotas_editor_summary_total"]
        esperar(total, "El formulario no enseña el total con el gasto ya puesto.")
        XCTAssertTrue(total.label.contains("1,240.00"), "El total no es el del gasto: «\(total.label)».")
        esperar(app.descendants(matching: .any)["cuotas_editor_summary_installment"],
                "El formulario no enseña la cuota con el gasto ya puesto.")
        adjuntar(app, "formulario-desde-el-gasto")

        let guardar = app.buttons["cuotas_editor_save"]
        esperar(guardar, "No está «Guardar».")
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con el gasto, la tarjeta y 6 cuotas puestos.")
        guardar.tap()

        let enCuotas = app.buttons["transaction_detail_installments"]
        esperar(enCuotas, "Tras guardar, el detalle no dice que el gasto va en cuotas.")
        XCTAssertFalse(app.buttons["transaction_detail_convert_installments"].exists,
                       "El gasto ya en cuotas sigue ofreciendo «Pasar a cuotas».")
        adjuntar(app, "detalle-en-cuotas")
    }

    /// Un gasto que no es de tarjeta de crédito no ofrece pasar a cuotas: las cuotas son del banco de la tarjeta.
    func test_registros_unGastoSinTarjeta_noOfrecePasarACuotas() {
        let app = lanzar(deeplink: "records")
        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'record_row' AND label CONTAINS 'Mercado QA' AND NOT label CONTAINS 'Supermercado'"))
            .firstMatch
        esperar(fila, "No está «Mercado QA» (cuenta de ahorros) en Registros.", timeout: 15)
        fila.tap()
        esperar(app.buttons["transaction_detail_duplicate"], "No se abrió el detalle del registro.")
        XCTAssertFalse(app.buttons["transaction_detail_convert_installments"].exists,
                       "Un gasto de la cuenta de ahorros ofrece «Pasar a cuotas».")
    }

    // MARK: - Chip Cuotas

    func test_chipCuotas_registraUnaCompraEnCuotas() {
        let app = lanzar(deeplink: "scheduledPayments")
        let planificados = app.buttons["planning_chip_scheduledPayments"]
        esperar(planificados, "No está el chip de Planificados.")
        XCTAssertTrue(planificados.label.contains("Planificados"), "El chip sigue diciendo «\(planificados.label)».")
        abrirChip(app, "installments")

        // La semilla no trae compras en cuotas: el «+» es el del vacío.
        let agregar = app.buttons["cuotas_empty_add_button"]
        esperar(agregar, "El chip Cuotas vacío no ofrece «Agregar».")
        adjuntar(app, "chip-cuotas-vacio")
        agregar.tap()

        let descripcion = app.textFields["cuotas_editor_description"]
        esperar(descripcion, "No se abrió el formulario de cuotas.")
        // La categoría se elige antes de escribir: con el teclado abierto el formulario se recoloca bajo el toque.
        app.chooseFirstSelectorRow(chip: "cuotas_editor_category", rowPrefix: "subcategory_selector_row_")
        descripcion.tap()
        descripcion.typeText("Televisor")
        let monto = app.textFields["cuotas_editor_amount"]
        monto.tap()
        monto.typeText("1199.90")
        esperarQuieto(app, "cuotas_editor_save")

        esperar(app.descendants(matching: .any)["cuotas_editor_summary_installment"],
                "Con monto y tarjeta, el formulario no enseña la cuota.")
        let guardar = app.buttons["cuotas_editor_save"]
        XCTAssertTrue(guardar.waitForExistence(timeout: 5))
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con descripción, monto, categoría y tarjeta puestos.")
        adjuntar(app, "formulario-desde-el-chip")
        guardar.tap()

        let fila = app.buttons.matching(NSPredicate(
            format: "identifier == 'cuotas_row' AND label CONTAINS 'Televisor'")).firstMatch
        esperar(fila, "La compra en cuotas no aparece en la lista del chip.")
        adjuntar(app, "chip-cuotas-con-compra")
    }

    // MARK: - Préstamo del banco

    /// El préstamo del banco es una fila más de la lista (opción 1A, 11-dic-2026): sin la sección «Préstamos» de arriba,
    /// sale UNA vez en Todos y en Recurrentes, con su etiqueta, su cuota y lo que debes; en Suscripciones, no. Se crea
    /// con el acceso temporal del pie hasta que el asistente tenga «Préstamo del banco». El nombre del caso se queda.
    func test_planificados_prestamoArribaDeLaLista_conSuAvance() {
        let app = lanzar(deeplink: "scheduledPayments")
        let selector = app.segmentedControls["scheduled_tab_picker"]
        esperar(selector, "No cargó Planificados.", timeout: 15)
        XCTAssertFalse(app.descendants(matching: .any)["prestamos_section"].exists,
                       "Planificados sigue con la sección de préstamos arriba.")

        // El enlace está en el árbol aunque quede fuera de pantalla (pila no perezosa), y `isHittable` lanza en ese caso:
        // se baja hasta que su marco quede por encima de la barra de pestañas.
        let agregar = app.buttons["prestamo_add_button"]
        esperar(agregar, "No está el acceso «Agregar préstamo» al pie de la lista.")
        let barra = app.tabBars.firstMatch
        let tope = { barra.exists ? barra.frame.minY : app.windows.firstMatch.frame.maxY }
        for _ in 0..<6 where !(agregar.frame.minY > 0 && agregar.frame.maxY < tope()) { app.swipeUp() }
        XCTAssertLessThan(agregar.frame.maxY, tope(), "«Agregar préstamo» sigue bajo la barra de pestañas.")
        agregar.tap()

        let nombre = app.textFields["prestamo_editor_name"]
        esperar(nombre, "No se abrió el formulario del préstamo.")
        nombre.tap()
        nombre.typeText("Préstamo BCP")
        let principal = app.textFields["prestamo_editor_principal"]
        principal.tap()
        principal.typeText("10000")
        let tasa = app.textFields["prestamo_editor_rate"]
        esperar(tasa, "No está la TEA.")
        tasa.tap()
        tasa.typeText("18.5")
        esperarQuieto(app, "prestamo_editor_save")
        adjuntar(app, "formulario-prestamo")

        let guardar = app.buttons["prestamo_editor_save"]
        XCTAssertTrue(guardar.waitForExistence(timeout: 5))
        XCTAssertTrue(guardar.isEnabled, "«Guardar» apagado con nombre, monto, TEA y 24 cuotas.")
        guardar.tap()
        // El toque siguiente es a un segmento: antes, la hoja y el teclado tienen que haberse ido.
        XCTAssertTrue(nombre.waitForNonExistence(timeout: 10), "El formulario del préstamo no se cerró al guardar.")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "El teclado sigue en pantalla.")

        // El formulario propone la primera cuota dentro de un mes (YAL-393) y la lista es por mes: se mira ese mes, donde
        // la fila es la cuota 1. Arriba del todo primero (el selector de segmentos sube la lista), luego la flecha.
        elegirSegmento(app, selector, 0)
        let mes = app.descendants(matching: .any)["period_navigation_label"].firstMatch
        esperar(mes, "No está el mes de la lista.")
        let mesAntes = mes.label
        app.buttons["period_navigation_next"].firstMatch.tap()
        let otroMes = expectation(for: NSPredicate(format: "label != %@", mesAntes), evaluatedWith: mes)
        XCTAssertEqual(XCTWaiter.wait(for: [otroMes], timeout: 5), .completed, "La lista no pasó al mes siguiente.")

        let filas = app.buttons.matching(NSPredicate(
            format: "identifier == 'scheduled_payment_row' AND label CONTAINS 'Préstamo BCP'"))
        // Recurrentes (0) y Todos (2): una sola fila, con la etiqueta, la cuota del método francés y lo que debes.
        for indice in [0, 2] {
            elegirSegmento(app, selector, indice)
            esperar(filas.firstMatch, "El préstamo no sale en la lista (segmento \(indice)).")
            XCTAssertEqual(filas.count, 1, "El préstamo sale \(filas.count) veces (segmento \(indice)).")
            let etiqueta = filas.firstMatch.label
            XCTAssertTrue(etiqueta.contains("494.88"), "La fila no dice la cuota del método francés: «\(etiqueta)».")
            XCTAssertTrue(etiqueta.contains("Cuota 1 de 24"), "La fila no dice qué cuota es: «\(etiqueta)».")
            XCTAssertTrue(etiqueta.contains("Debes") && etiqueta.contains("10,000.00"),
                          "La fila no dice lo que debes: «\(etiqueta)».")
            // «Préstamo BCP» y la etiqueta «Préstamo»: la palabra sale dos veces en lo que lee VoiceOver.
            XCTAssertGreaterThanOrEqual(etiqueta.components(separatedBy: "Préstamo").count - 1, 2,
                                        "La fila no lleva la etiqueta «Préstamo»: «\(etiqueta)».")
            // Para la captura: la fila entera a la vista, por encima de la barra de pestañas (con texto grande, varias
            // pantallas más abajo).
            for _ in 0..<6 where filas.firstMatch.frame.maxY > tope() - 8 {
                app.swipeUp()
            }
            adjuntar(app, "planificados-prestamo-en-la-lista-\(indice)")
        }
        XCTAssertFalse(app.descendants(matching: .any)["prestamos_section"].exists,
                       "La sección de préstamos volvió a salir arriba.")

        // Suscripciones (1): el préstamo no es una suscripción.
        elegirSegmento(app, selector, 1)
        XCTAssertTrue(filas.firstMatch.waitForNonExistence(timeout: 5), "El préstamo sale en Suscripciones.")
    }

    /// Sube la lista hasta el selector (vive dentro del scroll) y toca el segmento; comprueba que quedó elegido, para que
    /// un toque perdido no deje mirando otra pestaña (la de fábrica es Todos).
    private func elegirSegmento(_ app: XCUIApplication, _ selector: XCUIElement, _ indice: Int,
                                file: StaticString = #filePath, line: UInt = #line) {
        // Hasta arriba del todo (hasta que el selector deja de moverse): con texto grande, una franja fija lo dejaba bajo
        // la barra de chips de Planificación, que crece con el texto, y el toque caía en un chip.
        var anterior = CGFloat.nan
        for _ in 0..<12 where selector.frame.minY != anterior {
            anterior = selector.frame.minY
            app.swipeDown()
        }
        let segmento = selector.buttons.element(boundBy: indice)
        segmento.tap()
        let elegido = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: segmento)
        XCTAssertEqual(XCTWaiter.wait(for: [elegido], timeout: 5), .completed,
                       "El toque no eligió el segmento \(indice).", file: file, line: line)
    }
}
