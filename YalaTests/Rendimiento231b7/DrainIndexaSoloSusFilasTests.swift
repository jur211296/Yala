//
//  DrainIndexaSoloSusFilasTests.swift
//  YalaTests
//
//  Tirones 2.3.1 · 7, traba 5. El drain personal indexaba la tabla ENTERA de un tipo en cuanto cambiaba una fila suya
//  (`buildLookups` → índice persistentID→modelo): 60-74 ms con 3.100 movimientos en cada ciclo con cambios, en el hilo
//  principal. Ahora lee solo las filas que nombra el History (un `IN` por tipo), y la tabla entera solo por encima de
//  `CloudSyncEngine.drainIndexRowsCeiling`.
//
//  El oráculo es doble, como en `DrainIndexesOnlyWhatItTranslatesTests`: el testigo de lo cargado
//  (`lastDrainIndexedRows`, `lastDrainWholeTableEntities`) y que las filas del outbox sigan saliendo, porque una fila sin
//  índice se lee como «borrada» y su cambio no sale.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · 7 · el drain indexa solo sus filas", .serialized)
@MainActor
struct DrainIndexaSoloSusFilasTests {

    // MARK: - Infra (molde de `DrainIndexesOnlyWhatItTranslatesTests`: 3 stores on-disk, el History es por-container)

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DrainSusFilas-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Issue.record("no pude crear el directorio del store: \(error)")
        }
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "DSF-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "DSF-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "DSF-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema,
            configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func accountRows(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>()).filter { $0.entityType == SyncEntityType.account }
    }

    private func newAccount(_ name: String) -> Account {
        Account(name: name, currencyCode: "USD", colorHex: "#6366F1", iconName: "creditcard", type: "checking")
    }

    private func settle(_ engine: CloudSyncEngine, _ context: ModelContext) {
        for _ in 0..<4 {
            engine.drainOnce(context: context)
            if engine.lastDrainIndexedEntities == [] { return }
        }
    }

    /// Una tabla con muchas filas y una nueva: se carga UNA, no la tabla, y la fila sale.
    @Test func unaFilaNueva_entreMuchas_cargaSoloEsa() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        for i in 0..<40 { context.insert(newAccount("Cuenta \(i)")) }
        try context.save()
        let engine = CloudSyncEngine()
        settle(engine, context)
        let antes = try accountRows(context).count

        context.insert(newAccount("Nueva"))
        try context.save()
        #expect(engine.drainOnce(context: context))
        #expect(engine.lastDrainIndexedEntities == [SyncEntityType.account])
        #expect(engine.lastDrainIndexedRows == 1, "una fila nombrada, una fila cargada (antes: las 41)")
        #expect(engine.lastDrainWholeTableEntities.isEmpty)
        #expect(try accountRows(context).count == antes + 1, "y su cambio sale")
    }

    /// Editar una fila que ya existía también la encuentra: el `IN` por `persistentModelID` casa con el History.
    @Test func editarUnaFila_laEncuentra_ySale() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let caja = newAccount("Caja")
        context.insert(caja)
        for i in 0..<20 { context.insert(newAccount("Cuenta \(i)")) }
        try context.save()
        let engine = CloudSyncEngine()
        settle(engine, context)
        let antes = try accountRows(context).count

        caja.name = "Caja chica"
        try context.save()
        #expect(engine.drainOnce(context: context))
        #expect(engine.lastDrainIndexedRows == 1)
        #expect(try accountRows(context).count == antes + 1, "la edición sale: el índice no la leyó como borrada")
    }

    /// Por encima del tope, la tabla entera (lo de siempre), y todas salen.
    @Test func porEncimaDelTope_leeLaTablaEntera() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        context.insert(newAccount("Primera"))
        try context.save()
        let engine = CloudSyncEngine()
        settle(engine, context)
        let antes = try accountRows(context).count

        let n = CloudSyncEngine.drainIndexRowsCeiling + 1
        for i in 0..<n { context.insert(newAccount("Lote \(i)")) }
        try context.save()
        #expect(engine.drainOnce(context: context))
        #expect(engine.lastDrainWholeTableEntities == [SyncEntityType.account])
        #expect(engine.lastDrainIndexedRows == n + 1, "la tabla entera: el lote y la que ya estaba")
        #expect(try accountRows(context).count == antes + n)
    }

    /// Borrar una fila sigue saliendo como borrado (el tombstone no lee el índice).
    @Test func borrarUnaFila_sigueSaliendo() throws {
        let dir = freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let caja = newAccount("Caja")
        context.insert(caja)
        context.insert(newAccount("Banco"))
        try context.save()
        let engine = CloudSyncEngine()
        settle(engine, context)
        let antes = try accountRows(context).count

        context.delete(caja)
        try context.save()
        #expect(engine.drainOnce(context: context))
        #expect(try accountRows(context).count == antes + 1)
    }
}
