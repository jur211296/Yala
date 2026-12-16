//
//  ImportUndoTrasVaciarTests.swift
//  YalaTests
//
//  Barrido de 2.4 antes de la build 3 (card YAL-467): tras vaciar los datos, Importar seguía diciendo «Tu última
//  importación: 3 registros. Puedes deshacerla», con los registros ya borrados. El borrado se lleva ese registro.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Barrido 2.4 build 3 · vaciar olvida la última importación", .serialized, .wipeAppGroupMirrorIsolated)
@MainActor
struct ImportUndoTrasVaciarTests {

    private static let ahora = Date(timeIntervalSince1970: 1_797_000_000)

    private func escribirRegistro() throws {
        let registro = ImportUndoRecord(
            importedAt: Self.ahora, windowStart: Self.ahora, windowEnd: Self.ahora,
            transactions: [.init(createdAt: Self.ahora, date: Self.ahora, amount: -10)],
            categories: [], subcategoryIDs: [], tagIDs: [], accountIDs: [], initialBalanceDates: [])
        let url = ImportUndoService.defaultURL
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(registro).write(to: url, options: .atomic)
    }

    private var hayRegistro: Bool { FileManager.default.fileExists(atPath: ImportUndoService.defaultURL.path) }

    /// Las preferencias reales que el borrado reinicia vuelven a como estaban.
    private func conPreferenciasAparte(_ body: () throws -> Void) throws {
        let dominio = try #require(Bundle.main.bundleIdentifier)
        let antes = UserDefaults.standard.persistentDomain(forName: dominio) ?? [:]
        defer { UserDefaults.standard.setPersistentDomain(antes, forName: dominio) }
        try body()
    }

    @Test("Vaciar, conservando o no los ajustes, olvida la última importación", arguments: [true, false])
    func vaciarLaOlvida(reiniciaAjustes: Bool) throws {
        try conPreferenciasAparte {
            let context = try makeTestContext()
            try escribirRegistro()
            #expect(hayRegistro)
            try DataWipeService.wipeAllUserData(
                in: context, reseedInitialData: false, broadcastSignal: false, resetsPreferences: reiniciaAjustes)
            #expect(!hayRegistro)
        }
    }

    /// Cerrar sesión reinicia singletons de toda la app, así que aquí se mira el cableado, no se ejecuta.
    @Test("Cerrar sesión también la olvida")
    func cerrarSesionLaOlvida() throws {
        let raiz = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let codigo = try String(
            contentsOf: raiz.appendingPathComponent("Yala/Utils/DataWipeService.swift"), encoding: .utf8)
        let desde = try #require(codigo.range(of: "static func resetForSignOutWipe() {")).upperBound
        let hasta = try #require(codigo.range(of: "\n    }\n", range: desde..<codigo.endIndex)).lowerBound
        let lineas = codigo[desde..<hasta].split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(lineas.contains("ImportUndoService.forgetAfterWipe()"))
    }
}
