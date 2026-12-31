//
//  OjoTapaTodoUITests.swift
//  YalaUITests
//
//  Con el ojo cerrado, ninguna pantalla enseña un monto (PANEL-38, YAL-882). Recorre las pantallas desde «Más» y busca una
//  divisa seguida de una cifra en lo que se lee, que es lo mismo que se ve.
//
//  Capturas (opcional, a mano): con `TEST_RUNNER_CAPTURA_DIR=<carpeta>` guarda una por pantalla.
//

import XCTest

final class OjoTapaTodoUITests: XCTestCase {

    /// `S/ 1,234.50`, `PEN -45`, `$80`. Con el ojo cerrado sale `S/ •••••`.
    private static let monto = NSPredicate(format: "label MATCHES %@", #"(?s).*(S/|PEN|USD|\$|€) ?[-−+]?[0-9].*"#)

    /// Cada pantalla y el identificador (o su prefijo) que dice que llegó.
    private let pantallas: [(id: String, destino: String)] = [
        ("panel", "panel_inbox_button"),
        ("records", "record_row"),
        ("insights", "detail_chip_insights"),
        ("trends", "detail_chip_tendencias"),
        ("categories", "detail_chip_categorías"),
        ("budgets", "budgets_create_button"),
        ("scheduledPayments", "scheduled_payments_create_button"),
        ("installments", "cuotas_"),
        ("goals", "metas_"),
        ("comparativa", "report_chip_comparativa"),
        ("flujoDeCaja", "report_chip_flujoDeCaja"),
        ("groups", "groups_global_settings_button"),
    ]

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    func test_conElOjoCerrado_ningunaPantallaEnsenaUnMonto() throws {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-moreTopAccesses", "panel,records", "-panelAmountsHidden", "YES"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        try app.skipUnlessMoreTab("El recorrido")

        for (id, destino) in pantallas {
            app.selectTabExpandingCompactBar(.more)
            let acceso = app.buttons["more_card_\(id)"].firstMatch
            guard acceso.waitForExistence(timeout: 10) else { XCTFail("Más no trae «\(id)»."); continue }
            for _ in 0..<4 where !acceso.isHittable { app.swipeUp() }
            acceso.tap()
            let llego = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", destino)).firstMatch
            XCTAssertTrue(llego.waitForExistence(timeout: 10), "«\(id)» no abrió su pantalla.")
            revisar(app, id)
            app.swipeUp()
            revisar(app, "\(id)-abajo")
            app.swipeDown(velocity: .fast)
        }

        // El detalle de un registro es una hoja: hereda el ojo.
        app.selectTabExpandingCompactBar(.more)
        app.buttons["more_card_records"].firstMatch.tap()
        let fila = app.descendants(matching: .any)["record_row"].firstMatch
        XCTAssertTrue(fila.waitForExistence(timeout: 10))
        XCTAssertTrue(fila.label.contains("Monto oculto"), "VoiceOver lee «\(fila.label)».")
        fila.tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5))
        revisar(app, "registro")
    }

    /// Control: con el ojo abierto la misma búsqueda sí encuentra montos. Sin esto, el recorrido pasaría también si el
    /// patrón dejara de casar con lo que se pinta.
    func test_conElOjoAbierto_laBusquedaEncuentraMontos() {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-panelAmountsHidden", "NO"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.")
        XCTAssertTrue(app.descendants(matching: .any).matching(Self.monto).firstMatch.waitForExistence(timeout: 10))
    }

    private func revisar(_ app: XCUIApplication, _ pantalla: String) {
        let sueltos = app.descendants(matching: .any).matching(Self.monto)
        let vistos = (0..<min(sueltos.count, 5)).map { sueltos.element(boundBy: $0).label }
        XCTAssertTrue(vistos.isEmpty, "«\(pantalla)» enseña montos con el ojo cerrado: \(vistos)")
        guard let dir = ProcessInfo.processInfo.environment["CAPTURA_DIR"] else { return }
        do {
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("ojo-\(pantalla).png"))
        } catch {
            XCTFail("No se pudo guardar la captura: \(error)")
        }
    }
}
