//
//  BandejaGrupoGuardadoSyncTests.swift
//  YalaTests
//
//  Bandeja · el grupo de «Dejar para después» · Modo Nube: viaja en `inbox_drafts.chosen_group_id` (manifest v13).
//  Molde de `CompartidoCategoriaElegidaSyncTests`: con un Worker v12 la columna no sale y se apunta; al subir a v13 se
//  reemite sola, solo con esa columna; entre dos teléfonos v13 llega; lo que baja de un teléfono v12 no la pisa.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Bandeja · grupo guardado · Modo Nube (chosen_group_id, v13)", .serialized)
@MainActor
struct BandejaGrupoGuardadoSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BandejaGrupoGuardadoSync-\(UUID().uuidString)", isDirectory: true)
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
            "BGG-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "BGG-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "BGG-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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

    private let groupID = "3c4d5e6f-7777-4888-9999-aaaabbbbcccc"

    private func draft(_ context: ModelContext, group: String? = nil) -> InboxDraft {
        let draft = InboxDraft(note: "Cena", amount: -30, date: Date(timeIntervalSince1970: 1_700_000_000),
                               sourceType: .manual)
        draft.syncID = UUID()
        draft.chosenGroupID = group
        context.insert(draft)
        return draft
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    @Test func capability_v13_estrenaLaColumna() {
        #expect(SyncCapability.inboxChosenGroupSince == 13)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.inboxChosenGroupSince)
        #expect(EntityEmissionMap.inboxDraft.columns.contains("chosen_group_id"))
    }

    @Test func emission_v13_llevaElGrupo_v12_no() throws {
        let context = try makeContext(freshDir())
        let withGroup = draft(context, group: groupID)
        let emission = EntityEmissionMap.inboxDraft
        let v13 = DeltaEmitter.emit(model: withGroup, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 13)
        #expect(v13.fields["chosen_group_id"] == .string(groupID))
        let v12 = DeltaEmitter.emit(model: withGroup, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 12)
        #expect(v12.fields["chosen_group_id"] == nil)
        #expect(v12.fields["note"] == .string("Cena"), "el resto del borrador sí viaja")
        let personal = DeltaEmitter.emit(model: draft(context), emission: emission, changedColumns: emission.columns,
                                         hlc: hlc(2), capabilityLevel: 13)
        #expect(personal.fields["chosen_group_id"] == .null, "sin grupo viaja NULL, como nace en el servidor")
    }

    @Test func drain_v12_apuntaElBorrador_v13_mandaSoloElGrupo() throws {
        let restoreCapability = isolateCapability(backend: 12)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pending = draft(context)
        let syncID = try #require(pending.syncID)
        try context.save()
        engine.drainOnce(context: context)

        pending.chosenGroupID = groupID
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == 1,
                "con v12, cambiar solo el grupo no saca ninguna fila")
        #expect(SyncCapability.suppressedInboxChosenGroups == [syncID])

        SyncCapability.defaults.set(13, forKey: SyncCapability.backendManifestVersionKey)
        pending.chosenGroupID = nil
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(update).keys) == ["chosen_group_id"])
    }

    private func page(for draft: InboxDraft, columns: Set<String>, counter: Int, level: Int = 13) throws -> PulledPage {
        let emission = EntityEmissionMap.inboxDraft
        let emitted = DeltaEmitter.emit(model: draft, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: Set(emission.groupByColumn.keys))
        let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(counter))\"" }.joined(separator: ",")
        let syncID = try #require(draft.syncID).uuidString.lowercased()
        let delta = """
        {"entity_type":"inbox_drafts","sync_id":"\(syncID)","op":"upsert",\
        "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(counter))","server_seq":\(counter),"schema_version":1}
        """
        let json = "{\"deltas\":[\(delta)],\"max_server_seq\":\(counter),\"manifest_version\":\(level)}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    @Test func criterio_elGrupoViajaEntreDosTelefonos() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let pending = draft(phoneA, group: groupID)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: pending, columns: EntityEmissionMap.inboxDraft.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<InboxDraft>()).first { $0.syncID == pending.syncID })
        #expect(arrived.chosenGroupID == groupID)

        pending.chosenGroupID = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: pending, columns: ["chosen_group_id"], counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(arrived.chosenGroupID == nil, "con la key presente manda el servidor, también con NULL")
    }

    /// Un Worker o un teléfono que aún hablan v12 no conocen la columna: lo que bajan no borra el grupo de aquí.
    @Test func compatibilidad_unaFilaSinLaColumna_noBorraElGrupo() throws {
        let restoreCapability = isolateCapability(backend: 12)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = draft(phoneA)
        remote.note = "Cena en Lima"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let local = InboxDraft(note: "Cena", amount: -30, sourceType: .manual)
        local.syncID = remote.syncID
        local.chosenGroupID = groupID
        phoneB.insert(local)
        try phoneB.save()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.inboxDraft.columns, counter: 2,
                                           level: 12), context: phoneB, now: applyNow))
        #expect(local.note == "Cena en Lima", "el cambio de la otra versión sí llega")
        #expect(local.chosenGroupID == groupID, "y el grupo, que esa versión no conoce, se queda")
    }

    @Test func subirAv13_reemiteElBorradorApuntado_soloConElGrupo() throws {
        let restoreCapability = isolateCapability(backend: 12)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pending = draft(context)
        let syncID = try #require(pending.syncID)
        try context.save()
        engine.drainOnce(context: context)
        pending.chosenGroupID = groupID
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        #expect(SyncCapability.suppressedInboxChosenGroups == [syncID])

        SyncCapability.defaults.set(12, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(13)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(reemitted).keys) == ["chosen_group_id"])
        #expect(SyncCapability.suppressedInboxChosenGroups.isEmpty)
    }
}
