//
//  CompartidoCategoriaElegidaSyncTests.swift
//  YalaTests
//
//  Compartido · la categoría elegida por ti se respeta · Modo Nube: la categoría que el grupo le puso a tu registro viaja en
//  `tx_items.subcategory_from_group_id` (manifest v12). Molde de `BandejaUnirSyncTests`: con un Worker v11 la columna no
//  sale y se apunta; al subir a v12 se reemite sola; entre dos teléfonos v12 llega; un teléfono v11 no la pisa.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Compartido · categoría elegida · Modo Nube (subcategory_from_group_id, v12)", .serialized)
@MainActor
struct CompartidoCategoriaElegidaSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CategoriaElegidaSync-\(UUID().uuidString)", isDirectory: true)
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
            "CES-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "CES-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "CES-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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

    private let fromGroup = "6A1B2C3D-1111-4222-8333-944455556666"

    private func item(_ context: ModelContext, fromGroup: String? = nil) -> TransactionItem {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: -50, currencyCode: "USD",
                                 note: "Cena")
        tx.syncID = UUID()
        tx.splitExpenseID = UUID().uuidString
        tx.subcategoryFromGroupID = fromGroup
        context.insert(tx)
        return tx
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    @Test func capability_v12_estrenaLaColumna() {
        #expect(SyncCapability.subcategoryFromGroupSince == 12)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.subcategoryFromGroupSince)
        #expect(EntityEmissionMap.transactionItem.columns.contains("subcategory_from_group_id"))
    }

    @Test func emission_v12_llevaElApunte_v11_no() throws {
        let context = try makeContext(freshDir())
        let tx = item(context, fromGroup: fromGroup)
        let emission = EntityEmissionMap.transactionItem
        let v12 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 12)
        #expect(v12.fields["subcategory_from_group_id"] == .string(fromGroup))
        let v11 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 11)
        #expect(v11.fields["subcategory_from_group_id"] == nil)
        #expect(v11.fields["note"] == .string("Cena"), "el resto de la fila sí viaja")
        let plain = DeltaEmitter.emit(model: item(context), emission: emission, changedColumns: emission.columns,
                                      hlc: hlc(2), capabilityLevel: 12)
        #expect(plain.fields["subcategory_from_group_id"] == .null, "sin apunte viaja NULL, como nace en el servidor")
    }

    @Test func drain_v11_apuntaElRegistro_v12_mandaSoloElApunte() throws {
        let restoreCapability = isolateCapability(backend: 11)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = item(context)
        let syncID = try #require(tx.syncID)
        try context.save()
        engine.drainOnce(context: context)

        tx.subcategoryFromGroupID = fromGroup
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == 1,
                "con v11, cambiar solo el apunte no saca ninguna fila")
        #expect(SyncCapability.suppressedSubcategoriesFromGroup == [syncID])

        SyncCapability.defaults.set(12, forKey: SyncCapability.backendManifestVersionKey)
        tx.subcategoryFromGroupID = nil
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(update).keys) == ["subcategory_from_group_id"])
    }

    private func page(for tx: TransactionItem, columns: Set<String>, counter: Int, level: Int = 12) throws -> PulledPage {
        let emission = EntityEmissionMap.transactionItem
        let emitted = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: Set(emission.groupByColumn.keys))
        let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(counter))\"" }.joined(separator: ",")
        let syncID = try #require(tx.syncID).uuidString.lowercased()
        let delta = """
        {"entity_type":"tx_items","sync_id":"\(syncID)","op":"upsert",\
        "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(counter))","server_seq":\(counter),"schema_version":1}
        """
        let json = "{\"deltas\":[\(delta)],\"max_server_seq\":\(counter),\"manifest_version\":\(level)}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    @Test func criterio_elApunteViajaEntreDosTelefonos() throws {
        let restoreCapability = isolateCapability(backend: 12)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let tx = item(phoneA, fromGroup: fromGroup)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: tx, columns: EntityEmissionMap.transactionItem.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<TransactionItem>()).first { $0.syncID == tx.syncID })
        #expect(arrived.subcategoryFromGroupID == fromGroup)

        tx.subcategoryFromGroupID = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: tx, columns: ["subcategory_from_group_id"], counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(arrived.subcategoryFromGroupID == nil, "con la key presente manda el servidor, también con NULL")
    }

    /// Un Worker o un teléfono que aún hablan v11 no conocen la columna: lo que bajan no borra el apunte de aquí.
    @Test func compatibilidad_unaFilaSinLaColumna_noBorraElApunte() throws {
        let restoreCapability = isolateCapability(backend: 11)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = item(phoneA)
        remote.note = "Cena en Lima"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let local = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: -50, currencyCode: "USD",
                                    note: "Cena")
        local.syncID = remote.syncID
        local.subcategoryFromGroupID = fromGroup
        phoneB.insert(local)
        try phoneB.save()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.transactionItem.columns, counter: 2,
                                           level: 11), context: phoneB, now: applyNow))
        #expect(local.note == "Cena en Lima", "el cambio de la otra versión sí llega")
        #expect(local.subcategoryFromGroupID == fromGroup, "y el apunte, que esa versión no conoce, se queda")
    }

    @Test func subirAv12_reemiteElRegistroApuntado_soloConElApunte() throws {
        let restoreCapability = isolateCapability(backend: 11)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = item(context)
        let syncID = try #require(tx.syncID)
        try context.save()
        engine.drainOnce(context: context)
        tx.subcategoryFromGroupID = fromGroup
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        #expect(SyncCapability.suppressedSubcategoriesFromGroup == [syncID])

        SyncCapability.defaults.set(11, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(12)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(reemitted).keys) == ["subcategory_from_group_id"])
        #expect(SyncCapability.suppressedSubcategoriesFromGroup.isEmpty)
    }
}
