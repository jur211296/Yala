//
//  LoteL23NubeStores.swift
//  YalaTests / LoteL23Nube
//
//  Andamio común del lote L23 (entrar y salir de la cuenta en la nube): los tres stores en disco —el History es por
//  CONTAINER, y el drain solo ve lo que se guardó de verdad— con el molde de `PersonalClockRollbackDrainTests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
enum LoteL23NubeStores {

    static func freshDir(_ tag: String) -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("L23-\(tag)-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Issue.record("no se pudo crear el directorio del test: \(error)")
        }
        return dir
    }

    static func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "L23-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "L23-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "L23-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        // Un harness en disco no deja guardados diferidos sueltos (regla de `testing.md`).
        context.autosaveEnabled = false
        return context
    }

    static func transactionRows(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>()).filter { $0.entityType == SyncEntityType.transactionItem }
    }
}
