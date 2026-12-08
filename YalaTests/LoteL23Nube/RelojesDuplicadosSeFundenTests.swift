//
//  RelojesDuplicadosSeFundenTests.swift
//  YalaTests / LoteL23Nube
//
//  Card «Si un teléfono ya tenía dos relojes para un movimiento, la app puede leer el viejo y pisar el importe bueno de una
//  transferencia» (ticket `unit-clocks-duplicated-before-the-fix-are-never-merged`).
//
//  Antes del 23-sep un drain que no podía leer el reloj por unidad de un movimiento insertaba otro. Los lectores toman uno
//  cualquiera y los escritores tocan solo uno. Criterios del ticket:
//   1. con dos `SyncUnitClock` para un `syncID`, tras el arreglo queda uno con el MAX por unidad de los dos;
//   2. un tombstone de ese `syncID` no deja ninguno.
//
//  Mutantes: sin la llamada en `mergeDuplicateUnitClocksOnce` (o con `mergeDuplicateRows` devolviendo 0 sin tocar nada)
//  quedan dos filas y el tombstone deja una viva; sin el merge por unidad queda una fila sin el HLC más nuevo de la otra.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("L23 · los relojes por unidad duplicados se funden", .serialized)
@MainActor
struct RelojesDuplicadosSeFundenTests {

    private let node = NodeID.generate()

    private func hlc(_ ms: Int64) throws -> String { try HLC(physicalMs: ms, counter: 0, nodeID: node).description }

    private func defaults() throws -> UserDefaults { makeIsolatedDefaults() }

    private func clocks(_ syncID: UUID, _ context: ModelContext) throws -> [SyncUnitClock] {
        try context.fetch(FetchDescriptor<SyncUnitClock>(predicate: #Predicate { $0.syncID == syncID }))
    }

    /// Dos relojes para el mismo movimiento, como los dejaba el drain de antes: cada uno con la unidad más nueva en un sitio.
    private func seedDuplicate(_ syncID: UUID, _ context: ModelContext) throws {
        context.insert(SyncUnitClock(syncID: syncID, entityTable: "tx_items",
                                     unitHlcsJSON: SyncUnitClockStore.encodeMap(["money": try hlc(2_000), "meta": try hlc(1_000)]),
                                     updatedAt: Date(timeIntervalSince1970: 100)))
        context.insert(SyncUnitClock(syncID: syncID, entityTable: "tx_items",
                                     unitHlcsJSON: SyncUnitClockStore.encodeMap(["money": try hlc(1_500), "meta": try hlc(3_000),
                                                                                 "note": try hlc(500)]),
                                     updatedAt: Date(timeIntervalSince1970: 200)))
        try context.save()
    }

    @Test func dosRelojesDelMismoMovimiento_quedaUnoConElMaximoPorUnidad() throws {
        let dir = LoteL23NubeStores.freshDir("unitclock"); defer { discardTestStoreDirectory(dir) }
        let context = try LoteL23NubeStores.makeContext(dir)
        let syncID = UUID()
        let other = UUID()
        try seedDuplicate(syncID, context)
        context.insert(SyncUnitClock(syncID: other, entityTable: "tx_items",
                                     unitHlcsJSON: SyncUnitClockStore.encodeMap(["money": try hlc(9_000)])))
        try context.save()
        #expect(try clocks(syncID, context).count == 2, "precondición: el duplicado de antes del arreglo")

        let engine = CloudSyncEngine()
        engine.unitClockMergeDefaults = try defaults()
        engine.mergeDuplicateUnitClocksOnce(context: context)

        let left = try clocks(syncID, context)
        #expect(left.count == 1, "queda un solo reloj")
        let map = SyncUnitClockStore.decodeMap(try #require(left.first).unitHlcsJSON)
        #expect(map == ["money": try hlc(2_000), "meta": try hlc(3_000), "note": try hlc(500)],
                "cada unidad conserva el HLC más nuevo de los dos")
        #expect(try clocks(other, context).count == 1, "el reloj sin duplicado no se toca")
        #expect(context.hasChanges == false, "el barrido guarda lo suyo")
        #expect(engine.unitClockMergeDefaults.bool(forKey: CloudSyncEngine.unitClockDuplicatesMergedKey))
    }

    @Test func trasFundir_elTombstoneNoDejaNingunReloj() throws {
        let dir = LoteL23NubeStores.freshDir("unitclock-tomb"); defer { discardTestStoreDirectory(dir) }
        let context = try LoteL23NubeStores.makeContext(dir)
        let syncID = UUID()
        try seedDuplicate(syncID, context)

        let engine = CloudSyncEngine()
        engine.unitClockMergeDefaults = try defaults()
        engine.mergeDuplicateUnitClocksOnce(context: context)
        try SyncUnitClockStore.deleteChecked(syncID: syncID, context: context)
        try context.save()

        #expect(try clocks(syncID, context).isEmpty, "el borrado del movimiento no deja un reloj vivo")
    }

    /// Una lectura que falla no se lee como «no hay duplicados»: no marca el centinela y el arranque siguiente reintenta.
    @Test func lecturaQueFalla_noMarcaElCentinela() throws {
        let dir = LoteL23NubeStores.freshDir("unitclock-fail"); defer { discardTestStoreDirectory(dir) }
        let context = try LoteL23NubeStores.makeContext(dir)
        let syncID = UUID()
        try seedDuplicate(syncID, context)
        let engine = CloudSyncEngine()
        engine.unitClockMergeDefaults = try defaults()

        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        engine.mergeDuplicateUnitClocksOnce(context: context)
        EntityApplyMap._testThrowOnFetchOf = []
        #expect(!engine.unitClockMergeDefaults.bool(forKey: CloudSyncEngine.unitClockDuplicatesMergedKey))
        #expect(try clocks(syncID, context).count == 2)

        engine.mergeDuplicateUnitClocksOnce(context: context)
        #expect(try clocks(syncID, context).count == 1, "el reintento funde")
    }
}
