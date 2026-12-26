//
//  GuiasWebEnlaceUITests.swift
//  YalaUITests
//
//  YAL-55: el enlace del QR de una guía de la web abre Yala en esa guía y en ese paso, también con el nombre de antes.
//  `XCUIApplication.open(_:)` entrega el enlace https a la app sin pasar por el archivo de asociación del sitio (que en el
//  simulador no está) y la relanza: es un arranque en frío. Que iOS elija Yala al escanear se prueba en un iPhone con el
//  sitio desplegado.
//

import XCTest

final class GuiasWebEnlaceUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func comprobar(_ enlace: String, abre raiz: String, enElPaso rayita: Int,
                           file: StaticString = #filePath, line: UInt = #line) throws {
        let app = XCUIApplication()
        app.launchForUITest(extraArguments: ["-uitest-integraciones"])
        XCTAssertTrue(app.waitForUITestReady(), "uitest_ready ausente — bootstrap/seed no completó.", file: file, line: line)
        app.open(try XCTUnwrap(URL(string: enlace)))
        XCTAssertTrue(app.descendants(matching: .any)[raiz].firstMatch.waitForExistence(timeout: 30),
                      "El enlace no abrió la guía.", file: file, line: line)
        XCTAssertTrue(app.buttons["integracion_guia_dot_\(rayita)"].isSelected, "No está en el paso del enlace.",
                      file: file, line: line)
        let foto = XCTAttachment(screenshot: app.screenshot())
        foto.name = raiz
        foto.lifetime = .keepAlways
        add(foto)
    }

    func test_elEnlaceDeHoy_abreLaGuiaEnSuPaso() throws {
        try comprobar("https://yala-app.pe/guias/avisos-de-apps/?paso=4", abre: "integracion_guia_avisos", enElPaso: 3)
    }

    func test_elEnlaceDeAntes_abreLaMismaGuia() throws {
        try comprobar("https://yala-app.pe/guias/correo-del-banco/?paso=3", abre: "integracion_guia_correos", enElPaso: 2)
    }
}
