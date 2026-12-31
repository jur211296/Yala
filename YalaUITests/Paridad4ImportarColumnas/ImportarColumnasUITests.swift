//
//  ImportarColumnasUITests.swift
//  YalaUITests
//
//  «¿Qué columna es cada dato?» (REG-58, YAL-885): el Excel o el CSV del banco, con «Fecha», «Descripción» e «Importe»,
//  se lee en el iPhone como en Yala web. El archivo llega por `-uitest-import-records-file`.
//

import XCTest

final class ImportarColumnasUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private static let banco = """
    Fecha;Descripción;Importe
    14/10/2026;Panadería San Martín;-12,50
    15/10/2026;Transferencia recibida;1.500,00
    16/10/2026;Supermercado;-86,30
    """

    private func escribirCSV() throws -> String {
        let carpeta = URL(fileURLWithPath: "/tmp").appendingPathComponent("yala-uitest-columnas-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        let url = carpeta.appendingPathComponent("movimientos-banco.csv")
        try Self.banco.write(to: url, atomically: true, encoding: .utf8)
        return url.path
    }

    private func captura(_ app: XCUIApplication, _ nombre: String) {
        let adjunto = XCTAttachment(screenshot: app.screenshot())
        adjunto.name = nombre
        adjunto.lifetime = .keepAlways
        add(adjunto)
    }

    private func abrirImportar(_ app: XCUIApplication) {
        if !app.buttons["profile_import"].exists { app.openProfile(timeout: 30) }
        let fila = app.buttons["profile_import"]
        var intentos = 0
        while !(fila.exists && fila.isHittable) && intentos < 14 {
            app.swipeUp()
            intentos += 1
        }
        XCTAssertTrue(fila.waitForExistence(timeout: 10), "No apareció la fila de Importar en Ajustes.")
        fila.tap()
        XCTAssertTrue(app.buttons["import_select_file"].waitForExistence(timeout: 10), "No se abrió Importar.")
    }

    /// Una opción del menú abierto: su nombre va primero y, debajo, el valor de ejemplo.
    private func opcion(_ app: XCUIApplication, _ nombre: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", nombre)).firstMatch
    }

    private func elegir(_ app: XCUIApplication, _ dato: String, columna: String) {
        app.buttons["import_columns_field_\(dato)"].tap()
        let fila = opcion(app, columna)
        XCTAssertTrue(fila.waitForExistence(timeout: 5), "El menú no ofrece «\(columna)».")
        fila.tap()
    }

    func test_elArchivoDelBanco_seLeeEligiendoColumnas() throws {
        let ruta = try escribirCSV()
        let app = XCUIApplication()
        app.launchForUITest(pro: true, extraArguments: ["-uitest-import-records-file", ruta])
        app.waitForUITestReady()
        abrirImportar(app)
        captura(app, "despues-1-importar")
        app.buttons["import_select_file"].tap()

        // La propuesta ya viene puesta, con un ejemplo de cada columna.
        let monto = app.buttons["import_columns_field_amount"]
        XCTAssertTrue(monto.waitForExistence(timeout: 20), "No preguntó qué columna es cada dato.")
        XCTAssertEqual(monto.value as? String, "Importe, -12,50")
        XCTAssertEqual(app.buttons["import_columns_field_date"].value as? String, "Fecha, 14/10/2026")
        XCTAssertEqual(app.buttons["import_columns_field_note"].value as? String, "Descripción, Panadería San Martín")
        captura(app, "despues-2-que-columna-es-cada-dato")

        // Sin la columna del monto no se puede seguir, y se dice.
        monto.tap()
        XCTAssertTrue(opcion(app, "Descripción").waitForExistence(timeout: 5))
        captura(app, "despues-3-elegir-la-columna")
        opcion(app, "No está en el archivo").tap()
        let continuar = app.buttons["import_columns_continue"]
        XCTAssertTrue(app.staticTexts["import_columns_missing"].waitForExistence(timeout: 5))
        XCTAssertFalse(continuar.isEnabled)
        captura(app, "despues-4-falta-el-monto")
        elegir(app, "amount", columna: "Importe")
        XCTAssertTrue(continuar.waitForExistence(timeout: 5) && continuar.isEnabled)
        continuar.tap()

        // El archivo no dice la moneda: la pone la cuenta que se elige, sea cual sea.
        let cuenta = app.buttons["Cuenta Principal, Sol Peruano"]
        XCTAssertTrue(cuenta.waitForExistence(timeout: 20), "No preguntó a qué cuenta va.")
        cuenta.tap()
        app.buttons["toolbar_save_button"].tap()

        // La vista previa cuenta los tres, y entran.
        let importar = app.buttons["import_preview_confirm"]
        XCTAssertTrue(importar.waitForExistence(timeout: 20), "No salió la vista previa.")
        captura(app, "despues-5-vista-previa")
        importar.tap()
        XCTAssertTrue(app.alerts.buttons["Deshacer importación"].waitForExistence(timeout: 20), "No se importó.")
        captura(app, "despues-6-importados")
    }
}
