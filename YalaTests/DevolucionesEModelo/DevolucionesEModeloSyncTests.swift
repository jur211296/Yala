//
//  DevolucionesEModeloSyncTests.swift
//  YalaTests
//
//  Devoluciones de un gasto (propuesta E, card YAL-920) · Modo Nube: la unión viaja en `tx_items.refund_bag_id` (manifest
//  v20). Molde de `AdelantoParcialNubeSyncTests` (v19): con un servidor v19 la columna no sale y se apunta (también al
//  quitar una devolución); al subir a v20 se reemite sola; entre dos teléfonos v20 llega, también al quitarla (NULL).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Devoluciones de un gasto · Modo Nube (refund_bag_id, v20)", .serialized)
@MainActor
struct DevolucionesEModeloSyncTests {

    private let column = "refund_bag_id"
    /// En minúsculas a propósito: el valor se compara tal cual y ningún paso le cambia las mayúsculas.
    private let bag = "7d1f0c52-9a3e-4b77-8f10-2c5e6a9b0d41"

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DevolucionesEModelo-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            Issue.record("No se pudo crear el directorio: \(error)")
        }
        retireTestStoreDirectoryLater(dir)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "DEM-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "DEM-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "DEM-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func isolateCapability(backend level: Int?) -> () -> Void {
        let previous = SyncCapability.defaults
        let suite = "test.syncCapability.\(UUID().uuidString)"
        let isolated = testDefaults(suiteName: suite) ?? previous
        SyncCapability.defaults = isolated
        if let level { isolated.set(level, forKey: SyncCapability.backendManifestVersionKey) }
        return {
            isolated.removePersistentDomain(forName: suite)
            SyncCapability.defaults = previous
        }
    }

    private let node = "0123456789abcdef"
    private let applyNow = Date(timeIntervalSince1970: 1_700_000_100)
    private func hlc(_ counter: Int) -> String {
        "2023-11-14T22:13:20.000Z-\(String(format: "%04x", counter))-\(node)"
    }

    private func record(_ context: ModelContext, _ amount: Double, _ note: String) -> TransactionItem {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: amount,
                                 currencyCode: "PEN", note: note)
        tx.syncID = UUID()
        context.insert(tx)
        return tx
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    private func page(for tx: TransactionItem, columns: Set<String>, counter: Int, level: Int = 20) throws -> PulledPage {
        let emission = EntityEmissionMap.transactionItem
        let emitted = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: Set(emission.groupByColumn.keys))
        let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(counter))\"" }.joined(separator: ",")
        let syncID = try #require(tx.syncID)
        let delta = """
        {"entity_type":"tx_items","sync_id":"\(syncID.uuidString.lowercased())","op":"upsert",\
        "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(counter))","server_seq":\(counter),"schema_version":1}
        """
        let json = "{\"deltas\":[\(delta)],\"max_server_seq\":\(counter),\"manifest_version\":\(level)}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    private func synced(_ tx: TransactionItem, in context: ModelContext) throws -> TransactionItem {
        try #require(try context.fetch(FetchDescriptor<TransactionItem>()).first { $0.syncID == tx.syncID })
    }

    // MARK: - Versión y emisión

    @Test func capability_v20_estrenaLaColumna() {
        #expect(SyncCapability.devolucionesSince == 20)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.devolucionesSince)
        #expect(EntityEmissionMap.transactionItem.columns.contains(column))
        #expect(EntityEmissionMap.transactionItem.groupByColumn[column] == nil, "va suelta: no arrastra el importe")
    }

    @Test func emision_v20_llevaLaUnionTalCual_v19_noYLaApunta() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let tx = record(context, -120, "PRUEBA-Cena")
        tx.refundBagID = bag
        let emission = EntityEmissionMap.transactionItem
        let v20 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: [column], hlc: hlc(1),
                                    capabilityLevel: 20)
        let json = try Canonc1Codec.encode(v20.fields, groupedColumns: Set(emission.groupByColumn.keys))
        #expect(json == "{\"refund_bag_id\":\"\(bag)\"}")
        #expect(SyncCapability.suppressedRefundBags.isEmpty)
        let v19 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: [column], hlc: hlc(2),
                                    capabilityLevel: 19)
        #expect(v19.fields[column] == nil)
        #expect(SyncCapability.suppressedRefundBags == [try #require(tx.syncID)])
    }

    // MARK: - Drain con el servidor viejo

    /// Con el servidor v19, unir no saca fila nueva y se apunta; quitar (NULL) también. El valor local se conserva. Con v20
    /// sale solo la columna cambiada.
    @Test func drain_v19_apuntaAlUnirYAlQuitar_v20_mandaSoloLaColumna() throws {
        let restoreCapability = isolateCapability(backend: 19)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = record(context, -120, "PRUEBA-Cena")
        let syncID = try #require(tx.syncID)
        try context.save()
        engine.drainOnce(context: context)
        let antes = try outbox(context).filter { $0.syncID == syncID }
        #expect(!antes.isEmpty, "control: el alta del gasto sí sube")
        #expect(try antes.allSatisfy { try fields($0)[column] == nil }, "el servidor v19 rechazaría la fila entera")

        tx.refundBagID = bag
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == antes.count,
                "con v19, unir no saca ninguna fila nueva")
        #expect(SyncCapability.suppressedRefundBags == [syncID])
        #expect(tx.refundBagID == bag, "el teléfono no pierde lo que la persona unió")

        SyncCapability.clearSuppressedRefundBags([syncID])
        tx.refundBagID = nil
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedRefundBags == [syncID], "quitar la unión también se apunta")

        SyncCapability.defaults.set(20, forKey: SyncCapability.backendManifestVersionKey)
        tx.refundBagID = bag
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(try fields(update)[column] as? String == bag)
        #expect(Set(try fields(update).keys) == [column], "con v20 sale solo la columna cambiada")
    }

    // MARK: - Entre dos teléfonos

    @Test func criterio_laUnionViajaEntreDosTelefonos_tambienAlQuitarla() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let gasto = record(phoneA, -120, "PRUEBA-Cena")
        let devolucion = record(phoneA, 40, "PRUEBA-Yape de Ana")
        gasto.refundBagID = bag
        devolucion.refundBagID = bag
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let todas = EntityEmissionMap.transactionItem.columns
        #expect(engineB.applyPage(try page(for: gasto, columns: todas, counter: 2), context: phoneB, now: applyNow))
        #expect(engineB.applyPage(try page(for: devolucion, columns: todas, counter: 3), context: phoneB, now: applyNow))
        let gastoB = try synced(gasto, in: phoneB)
        let devolucionB = try synced(devolucion, in: phoneB)
        #expect(gastoB.refundBagID == bag)
        #expect(devolucionB.refundBagID == bag)
        #expect(gastoB.amount == -120 && devolucionB.amount == 40, "los importes no cambian")

        devolucion.refundBagID = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: devolucion, columns: [column], counter: 4), context: phoneB, now: applyNow))
        #expect(devolucionB.refundBagID == nil, "con la key presente manda el servidor, también con NULL")
        #expect(gastoB.refundBagID == bag, "el gasto conserva su unión")
    }

    /// Editar desde una app anterior: su página trae el gasto entero sin la key, y la unión de aquí se queda.
    @Test func edicionDesdeUnaAppAnterior_noBorraLaUnion() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let tx = record(phoneA, -120, "PRUEBA-Cena")
        tx.refundBagID = bag
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let todas = EntityEmissionMap.transactionItem.columns
        #expect(engineB.applyPage(try page(for: tx, columns: todas, counter: 2), context: phoneB, now: applyNow))

        tx.note = "PRUEBA-Cena editada"
        tx.amount = -150
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: tx, columns: todas, counter: 3, level: 19), context: phoneB, now: applyNow))
        let arrived = try synced(tx, in: phoneB)
        #expect(arrived.note == "PRUEBA-Cena editada")
        #expect(arrived.amount == -150)
        #expect(arrived.refundBagID == bag)
    }

    // MARK: - Subir a v20

    @Test func subirAv20_reemiteSoloLoApuntado_yLimpiaElApunte() throws {
        let restoreCapability = isolateCapability(backend: 19)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = record(context, -120, "PRUEBA-Cena")
        let untouched = record(context, -30, "PRUEBA-Taxi")
        try context.save()
        engine.drainOnce(context: context)
        tx.refundBagID = bag
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        let syncID = try #require(tx.syncID)
        #expect(SyncCapability.suppressedRefundBags == [syncID])

        SyncCapability.defaults.set(19, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(20)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(reemitted).keys) == [column])
        #expect(try fields(reemitted)[column] as? String == bag)
        #expect(try !outbox(context).contains { $0.syncID == untouched.syncID }, "un gasto sin unión no se reemite")
        #expect(SyncCapability.suppressedRefundBags.isEmpty)
    }

    /// Si al subir a v20 no se pueden leer los relojes, la unión apuntada en v19 no se pierde.
    @Test func subirAv20_conLosRelojesIlegibles_noPierdeElApunte() throws {
        let restoreCapability = isolateCapability(backend: 19)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = record(context, -120, "PRUEBA-Cena")
        try context.save()
        engine.drainOnce(context: context)
        tx.refundBagID = bag
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        let apuntado = SyncCapability.suppressedRefundBags
        #expect(apuntado == [try #require(tx.syncID)])

        SyncCapability.defaults.set(19, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(20)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) { try engine.applyCapabilityUpgradeIfPending(context: context) }
        #expect(SyncCapability.upgradePending, "la petición sigue puesta para el ciclo siguiente")
        #expect(try outbox(context).isEmpty)
        #expect(SyncCapability.suppressedRefundBags == apuntado, "lo apuntado no se pierde")
    }
}
