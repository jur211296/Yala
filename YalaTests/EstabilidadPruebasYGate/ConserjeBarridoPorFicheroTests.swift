//
//  ConserjeBarridoPorFicheroTests.swift
//  YalaTests
//
//  El barrido masivo del conserje retira el `.plist` de cada dominio de prueba sin pasar por `cfprefsd` (29-nov-2026).
//  Miles de `removePersistentDomain` + `CFPreferencesAppSynchronize` al salir dejaban el `cfprefsd` del simulador sin
//  descriptores («Too many open files»), y la corrida siguiente no podía escribir ninguna preferencia hasta reiniciar el
//  simulador: así caían los casos que afirman un borrado de `UserDefaults` en la segunda corrida entera seguida.
//  Medido con `lsof` en la Max (cabecera de `TestSimulatorJanitor.swift`). Esta suite fija la pieza y su cableado; el
//  efecto sobre `cfprefsd` solo se ve desde el Mac.
//

import Foundation
import Testing

@testable import Yala

@Suite("Conserje · el barrido retira ficheros, no dominios", .serialized)
struct ConserjeBarridoPorFicheroTests {

    @Test func retirarElFichero_quitaElPlist_ySinPlistNoFalla() throws {
        let name = "yala.tests.barridoPorFichero.\(UUID().uuidString)"
        let defaults = try #require(testDefaults(suiteName: name))
        defaults.set("x", forKey: "k")
        defaults.synchronize()
        let plist = TestSimulatorJanitor.defaultsPlistURL(name)
        #expect(FileManager.default.fileExists(atPath: plist.path), "Control: el dominio tiene su .plist en disco")

        TestSimulatorJanitor.retireDefaultsDomainFile(name)
        #expect(!FileManager.default.fileExists(atPath: plist.path))

        TestSimulatorJanitor.retireDefaultsDomainFile(name)
        #expect(!FileManager.default.fileExists(atPath: plist.path))
    }

    private static func janitorCode() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("YalaTests/TestSimulatorJanitor.swift"), encoding: .utf8)
            .split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
    }

    /// El cuerpo de la función `signature` hasta la siguiente declaración de función del fichero.
    private static func body(_ code: String, _ signature: String) throws -> String {
        let start = try #require(code.range(of: signature), "No se encontró \(signature)")
        let rest = code[start.upperBound...]
        let end = rest.range(of: "static func ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    @Test(arguments: [
        "nonisolated static func startProcess()",
        "nonisolated static func finishProcess()",
        "nonisolated static func sweepStrayDefaultsFiles()",
    ])
    func elBarrido_noPasaPorCfprefsd(_ signature: String) throws {
        let body = try Self.body(Self.janitorCode(), signature)
        #expect(body.contains("retireDefaultsDomainFile("), "\(signature) tiene que retirar los dominios por fichero")
        #expect(!body.contains("removeDefaultsDomain("), "\(signature) no puede vaciar dominios con la API al salir")
        #expect(!body.contains("removePersistentDomain("), "\(signature) no puede vaciar dominios con la API al salir")
    }
}
