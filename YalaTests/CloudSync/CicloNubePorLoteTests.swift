//
//  CicloNubePorLoteTests.swift
//  YalaTests / CloudSync
//
//  Tirones 2.3.1 · 2 (2026-12-05): el ciclo de la nube confirma las subidas y prepara los relojes por LOTE, no fila a
//  fila. Medido en el iPhone 14 de Jürgen: 274-316 ms confirmando y 129 ms preparando relojes, en el hilo principal, por
//  ciclo con cambios. Aquí se fija que (1) se lee una vez por tramo de 400 `syncID`, (2) el resultado es el mismo que fila
//  a fila —también con un reloj o una fila de outbox duplicados— y (3) «no pude leer» sigue lanzando.
//
//  Store ON-DISK con los tres stores, como `SyncOutboxMirrorTests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Ciclo de la nube · confirmar y preparar relojes por lote", .serialized)
@MainActor
struct CicloNubePorLoteTests {

    // MARK: - Infra

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CicloNubePorLote-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Issue.record("no se pudo crear \(dir.path): \(error)")
        }
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "CNL-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none
        )
        let groupsCfg = ModelConfiguration(
            "CNL-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none
        )
        let syncMetaCfg = ModelConfiguration(
            "CNL-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg
        )
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private let hlcA = "2021-01-01T00:00:00.000Z-0000-00000000000000a1"
    private let hlcB = "2021-01-01T00:00:01.000Z-0000-00000000000000a2"

    private func seedClock(_ syncID: UUID, unit: String, hlc: String, context: ModelContext) {
        context.insert(SyncUnitClock(
            syncID: syncID, entityTable: "tx_items",
            unitHlcsJSON: SyncUnitClockStore.encodeMap([unit: hlc])
        ))
    }

    // MARK: - Relojes por lote

    @Test func findRows_leeUnaVezPorTramo_yDevuelveLoMismoQueFilaAFila() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let conReloj = (0..<5).map { _ in UUID() }
        for id in conReloj { seedClock(id, unit: "money", hlc: hlcA, context: context) }
        try context.save()
        let sinReloj = UUID()

        let antes = SyncUnitClockStore._testBatchFetches
        let leidos = try SyncUnitClockStore.findRows(syncIDs: conReloj + [sinReloj], context: context)
        #expect(SyncUnitClockStore._testBatchFetches - antes == 1)
        #expect(Set(leidos.keys) == Set(conReloj))
        for id in conReloj {
            #expect(leidos[id]?.persistentModelID == (try SyncUnitClockStore.findRow(syncID: id, context: context))?.persistentModelID)
        }
        #expect(leidos[sinReloj] == nil)
    }

    @Test func findRows_401syncIDs_sonDosLecturas() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let ids = (0..<(SyncUnitClockStore.batchChunkSize + 1)).map { _ in UUID() }
        // Uno en cada tramo, para que el segundo tramo no se lea en vano.
        seedClock(ids[0], unit: "money", hlc: hlcA, context: context)
        seedClock(ids[SyncUnitClockStore.batchChunkSize], unit: "money", hlc: hlcA, context: context)
        try context.save()

        let antes = SyncUnitClockStore._testBatchFetches
        let leidos = try SyncUnitClockStore.findRows(syncIDs: ids, context: context)
        #expect(SyncUnitClockStore._testBatchFetches - antes == 2)
        #expect(leidos.count == 2)
    }

    @Test func findRows_lecturaFallida_lanza() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) {
            _ = try SyncUnitClockStore.findRows(syncIDs: [UUID()], context: context)
        }
        // Y el lote del drain también: lanza antes de mutar nada.
        #expect(throws: (any Error).self) {
            _ = try SyncUnitClockStore.prepareWrites(
                [.upsert(syncID: UUID(), entityTable: "tx_items", unitHlcs: ["money": hlcA])], context: context)
        }
    }

    @Test func prepareWrites_unaLectura_yAplicaComoAntes() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let existente = UUID(), aBorrar = UUID(), nuevo = UUID()
        seedClock(existente, unit: "money", hlc: hlcA, context: context)
        seedClock(aBorrar, unit: "money", hlc: hlcA, context: context)
        try context.save()

        let antes = SyncUnitClockStore._testBatchFetches
        let lote = try SyncUnitClockStore.prepareWrites([
            .upsert(syncID: existente, entityTable: "tx_items", unitHlcs: ["money": hlcB, "note": hlcA]),
            .delete(syncID: aBorrar),
            .upsert(syncID: nuevo, entityTable: "tx_items", unitHlcs: ["money": hlcA]),
            // Segunda escritura del mismo syncID en el lote: ve la primera sin volver a leer.
            .upsert(syncID: nuevo, entityTable: "tx_items", unitHlcs: ["note": hlcB]),
        ], context: context)
        #expect(SyncUnitClockStore._testBatchFetches - antes == 1)
        lote.apply(context: context)
        try context.save()

        let todos = try context.fetch(FetchDescriptor<SyncUnitClock>())
        #expect(todos.count == 2)
        let mapaExistente = SyncUnitClockStore.decodeMap(todos.first { $0.syncID == existente }?.unitHlcsJSON)
        #expect(mapaExistente == ["money": hlcB, "note": hlcA])
        let mapaNuevo = SyncUnitClockStore.decodeMap(todos.first { $0.syncID == nuevo }?.unitHlcsJSON)
        #expect(mapaNuevo == ["money": hlcA, "note": hlcB])
        #expect(!todos.contains { $0.syncID == aBorrar })
    }

    // MARK: - Confirmar subidas por lote

    private func seedOutbox(_ syncID: UUID, hlc: String, mirror: SyncOutboxMirror, context: ModelContext) throws {
        let cmid = UUID()
        let createdAt = Date(timeIntervalSince1970: 1_000)
        context.insert(SyncOutbox(
            syncID: syncID, entityType: SyncEntityType.transactionItem, op: .upsert, hlc: hlc,
            clientMutationID: cmid, fieldsJSON: #"{"amount":"1.0000"}"#, author: SyncOutboxMirror.author,
            createdAt: createdAt
        ))
        try mirror.write(OutboxMirrorEntry(
            userID: "userA", syncID: syncID, entityType: SyncEntityType.transactionItem,
            op: SyncOutboxOp.upsert.rawValue, hlc: hlc, clientMutationID: cmid,
            fieldsJSON: #"{"amount":"1.0000"}"#, fieldHlcsJSON: nil, tombstoneReason: nil,
            author: SyncOutboxMirror.author, createdAt: createdAt
        ))
    }

    @Test func confirmUploaded_porLote_purgaLoMismoQueFilaAFila() async throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let mirror = SyncOutboxMirror(directoryURL: dir.appendingPathComponent("Mirror", isDirectory: true))
        let engine = CloudSyncEngine(nodeID: NodeID.generate())
        engine.outboxMirror = mirror
        engine.currentUserID = "userA"

        let a = UUID(), b = UUID(), c = UUID()
        try seedOutbox(a, hlc: hlcA, mirror: mirror, context: context)
        try seedOutbox(a, hlc: hlcA, mirror: mirror, context: context)  // duplicada: también se purga
        try seedOutbox(a, hlc: hlcB, mirror: mirror, context: context)  // otra edición de la misma fila: se queda
        try seedOutbox(b, hlc: hlcA, mirror: mirror, context: context)
        try seedOutbox(c, hlc: hlcB, mirror: mirror, context: context)  // no subida: se queda
        try context.save()

        await engine.confirmUploaded([(syncID: a, hlc: hlcA), (syncID: b, hlc: hlcA)], context: context)

        #expect(engine._testConfirmChunks == 1)
        let quedan = try context.fetch(FetchDescriptor<SyncOutbox>()).map { "\($0.syncID)|\($0.hlc)" }.sorted()
        #expect(quedan == ["\(a)|\(hlcB)", "\(c)|\(hlcB)"].sorted())
        #expect(!context.hasChanges)  // el tramo se guardó
        let espejo = mirror.entriesForUser("userA").map { "\($0.syncID)|\($0.hlc)" }.sorted()
        #expect(espejo == ["\(a)|\(hlcB)", "\(c)|\(hlcB)"].sorted())
    }

    @Test func confirmUploaded_401subidas_sonDosTramos() async throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine(nodeID: NodeID.generate())
        let primera = UUID(), ultima = UUID()
        let mirror = SyncOutboxMirror(directoryURL: dir.appendingPathComponent("Mirror", isDirectory: true))
        try seedOutbox(primera, hlc: hlcA, mirror: mirror, context: context)
        try seedOutbox(ultima, hlc: hlcA, mirror: mirror, context: context)
        try context.save()

        var subidas = [(syncID: primera, hlc: hlcA)]
        subidas += (0..<(SyncUnitClockStore.batchChunkSize - 1)).map { _ in (syncID: UUID(), hlc: hlcA) }
        subidas.append((syncID: ultima, hlc: hlcA))
        await engine.confirmUploaded(subidas, context: context)

        #expect(engine._testConfirmChunks == 2)
        #expect(try context.fetch(FetchDescriptor<SyncOutbox>()).isEmpty)
    }
}
