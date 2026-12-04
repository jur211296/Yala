//
//  ComerciosEnComunSiembraDePruebaTests.swift
//  YalaTests
//
//  «Comercios en común» bajo XCUITest (29-nov-2026). La siembra de la prueba (`prepararParaUITest`, que además apaga la
//  escritura a disco) solo corría en `handleBecameActive`. En un gate de la Mini llegó tarde: el caso de Perfil apagó
//  «Aportar» con el disco encendido, `comercios-en-comun.json` quedó con `aporta = false` y `-uitest-reset` no lo borraba,
//  así que la corrida siguiente de cualquier sesión heredaba el interruptor apagado.
//
//  Medido en la Max el mismo día (simulador propio, en reposo): `handleBecameActive` llegó entre 0,5 y 1 s después de
//  empezar `bootstrap()` y antes de `uitest_ready` en los tres lanzamientos de la clase; la causa de la Mini no se
//  reprodujo. Por eso el arreglo no depende de esa causa: `bootstrap()` siembra antes de `uitest_ready`, y con la siembra
//  de `handleBecameActive` quitada a propósito la clase siguió 3 de 3 con el fichero viejo plantado.
//
//  Aquí se fija lo que un XCUITest no ve: que las dos piezas siguen cableadas y que el borrado borra.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Comercios en común · siembra de prueba y borrado con -uitest-reset", .serialized)
struct ComerciosEnComunSiembraDePruebaTests {

    private static func code(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El tramo de `text` entre `start` y la primera aparición de `end` detrás.
    private static func slice(_ text: String, from start: String, to end: String) -> String? {
        guard let from = text.range(of: start),
              let to = text.range(of: end, range: from.upperBound..<text.endIndex) else { return nil }
        return String(text[from.lowerBound..<to.lowerBound])
    }

    @Test func bootstrap_siembraBajoXCUITest_antesDelPrimerPaso() throws {
        let source = try Self.code("Yala/App/AppBootstrapper.swift")
        let start = try #require(Self.slice(
            source, from: "func bootstrap(container: ModelContainer) async {",
            to: "CashFlowWipeService.wipeCashFlowDataIfNeeded"),
            "No se encontró el principio de bootstrap()")
        let seed = "ComerciosEnComun.shared.prepararParaUITest(UserDefaults.standard.string(forKey: \"uitest-comercios-comun-lista\"))"
        #expect(start.contains("if uiTestActive {\n            \(seed)"),
                "bootstrap() tiene que sembrar «Comercios en común» bajo XCUITest antes del primer paso del arranque")
    }

    @Test func handleBecameActive_conservaSuSiembra() throws {
        let source = try Self.code("Yala/App/AppBootstrapper.swift")
        let body = try #require(Self.slice(
            source, from: "func handleBecameActive(context: ModelContext) {",
            to: "GroupTransactionBridge.shared.reconcileAllReceivables()"))
        #expect(body.contains("ComerciosEnComun.shared.prepararParaUITest("))
    }

    @Test func elReset_borraElFicheroDeComercios() throws {
        let source = try Self.code("Yala/App/AppBootstrapper.swift")
        let reset = try #require(Self.slice(
            source, from: "if UITestHooks.shouldReset {", to: "TabBarDefaultsMigration.applyForUITest"))
        #expect(reset.contains("ComerciosEnComun.borrarEstadoParaUITest()"),
                "-uitest-reset tiene que borrar comercios-en-comun.json")
    }

    @Test func borrarEstadoParaUITest_quitaElFichero_ySinFicheroNoFalla() throws {
        let url = ComerciosEnComun.defaultURL
        let previo: Data? = FileManager.default.fileExists(atPath: url.path) ? try Data(contentsOf: url) : nil
        defer {
            if let previo {
                do { try previo.write(to: url, options: .atomic) } catch { print("Test: Error: \(error)") }
            }
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"aporta":false}"#.utf8).write(to: url, options: .atomic)
        #expect(FileManager.default.fileExists(atPath: url.path))

        ComerciosEnComun.borrarEstadoParaUITest()
        #expect(!FileManager.default.fileExists(atPath: url.path), "El fichero con «Aportar» apagado tenía que irse")

        ComerciosEnComun.borrarEstadoParaUITest()
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func prepararParaUITest_dejaAportarEncendido_ySinDisco() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("comercios-\(UUID().uuidString)")
        let url = dir.appendingPathComponent("comercios-en-comun.json")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        try Data(#"{"aporta":true,"avisoMostrado":false,"lista":{"TAMBO":"supermarket"},"cola":[],"aportados":[]}"#.utf8)
            .write(to: url)

        // Control: sin sembrar, apagar «Aportar» SÍ se guarda. Es lo que dejó el simulador de la Mini sucio.
        let sinSembrar = ComerciosEnComun(archivo: url)
        sinSembrar.aporta = false
        #expect(ComerciosEnComun(archivo: url).aporta == false, "Control: sin la siembra, el gesto llega a disco")
        sinSembrar.aporta = true

        let comercios = ComerciosEnComun(archivo: url)
        comercios.prepararParaUITest(nil)
        #expect(comercios.aporta == true)
        #expect(comercios.estado.lista.isEmpty, "La siembra sin lista deja la lista común vacía")
        comercios.aporta = false
        #expect(ComerciosEnComun(archivo: url).aporta == true,
                "Tras la siembra, apagar «Aportar» no puede escribir a disco")
    }
}
