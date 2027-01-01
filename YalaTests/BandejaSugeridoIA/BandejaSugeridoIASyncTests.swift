//
//  BandejaSugeridoIASyncTests.swift
//  YalaTests
//
//  Bandeja · «Sugerido por Yala IA» · Modo Nube: viaja en `inbox_drafts.ai_suggestion_raw` (manifest v21, YAL-937).
//  Molde de `BandejaGrupoGuardadoSyncTests`: con un Worker v20 la columna no sale y se apunta; al subir a v21 se
//  reemite sola, solo con esa columna; entre dos teléfonos v21 llega; lo que baja de un teléfono v20 no la pisa.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Bandeja · «Sugerido por Yala IA» · Modo Nube (ai_suggestion_raw, v21)", .serialized)
@MainActor
struct BandejaSugeridoIASyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("BandejaSugeridoIASync-\(UUID().uuidString)", isDirectory: true)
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
            "BSI-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "BSI-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "BSI-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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
        "2023-11-14T22:21:20.000Z-\(String(format: "%04x", counter))-\(node)"
    }

    private let marca = "3C4D5E6F-7777-4888-9999-AAAABBBBCCCC:4D5E6F70-8888-4999-8AAA-BBBBCCCCDDDD"

    private func draft(_ context: ModelContext, marca: String? = nil) -> InboxDraft {
        let draft = InboxDraft(note: "Cena", amount: -30, date: Date(timeIntervalSince1970: 1_700_000_000),
                               sourceType: .manual)
        draft.syncID = UUID()
        draft.aiSuggestionRaw = marca
        context.insert(draft)
        return draft
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    @Test func capability_v21_estrenaLaColumna() {
        #expect(SyncCapability.inboxAISuggestionSince == 21)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.inboxAISuggestionSince)
        #expect(EntityEmissionMap.inboxDraft.columns.contains("ai_suggestion_raw"))
    }

    @Test func emission_v21_llevaLaMarca_v20_no() throws {
        let context = try makeContext(freshDir())
        let conMarca = draft(context, marca: marca)
        let emission = EntityEmissionMap.inboxDraft
        let v21 = DeltaEmitter.emit(model: conMarca, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 21)
        #expect(v21.fields["ai_suggestion_raw"] == .string(marca))
        let v20 = DeltaEmitter.emit(model: conMarca, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 20)
        #expect(v20.fields["ai_suggestion_raw"] == nil)
        #expect(v20.fields["note"] == .string("Cena"), "el resto del borrador sí viaja")
        let personal = DeltaEmitter.emit(model: draft(context), emission: emission, changedColumns: emission.columns,
                                         hlc: hlc(2), capabilityLevel: 21)
        #expect(personal.fields["ai_suggestion_raw"] == .null, "sin propuesta viaja NULL, como nace en el servidor")
    }

    @Test func drain_v20_apuntaElBorrador_v21_mandaSoloLaMarca() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pending = draft(context)
        let syncID = try #require(pending.syncID)
        try context.save()
        engine.drainOnce(context: context)

        pending.aiSuggestionRaw = marca
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == 1,
                "con v20, cambiar solo la marca no saca ninguna fila")
        #expect(SyncCapability.suppressedInboxAISuggestions == [syncID])

        SyncCapability.defaults.set(21, forKey: SyncCapability.backendManifestVersionKey)
        pending.aiSuggestionRaw = nil
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(update).keys) == ["ai_suggestion_raw"])
    }

    private func page(for draft: InboxDraft, columns: Set<String>, counter: Int, level: Int = 21) throws -> PulledPage {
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

    @Test func criterio_laMarcaViajaEntreDosTelefonos() throws {
        let restoreCapability = isolateCapability(backend: 21)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let pending = draft(phoneA, marca: marca)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: pending, columns: EntityEmissionMap.inboxDraft.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<InboxDraft>()).first { $0.syncID == pending.syncID })
        #expect(arrived.aiSuggestionRaw == marca)

        pending.aiSuggestionRaw = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: pending, columns: ["ai_suggestion_raw"], counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(arrived.aiSuggestionRaw == nil, "con la key presente manda el servidor, también con NULL")
    }

    /// Un Worker o un teléfono que aún hablan v20 no conocen la columna: lo que bajan no borra la marca de aquí.
    @Test func compatibilidad_unaFilaSinLaColumna_noBorraLaMarca() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = draft(phoneA)
        remote.note = "Cena en Lima"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let local = InboxDraft(note: "Cena", amount: -30, sourceType: .manual)
        local.syncID = remote.syncID
        local.aiSuggestionRaw = marca
        phoneB.insert(local)
        try phoneB.save()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.inboxDraft.columns, counter: 2,
                                           level: 20), context: phoneB, now: applyNow))
        #expect(local.note == "Cena en Lima", "el cambio de la otra versión sí llega")
        #expect(local.aiSuggestionRaw == marca, "y la marca, que esa versión no conoce, se queda")
    }

    @Test func subirAv21_reemiteElBorradorApuntado_soloConLaMarca() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pending = draft(context)
        let syncID = try #require(pending.syncID)
        try context.save()
        engine.drainOnce(context: context)
        pending.aiSuggestionRaw = marca
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        #expect(SyncCapability.suppressedInboxAISuggestions == [syncID])

        SyncCapability.defaults.set(20, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(21)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(reemitted).keys) == ["ai_suggestion_raw"])
        #expect(SyncCapability.suppressedInboxAISuggestions.isEmpty)
    }

    /// Si al subir a v21 no se pueden leer los relojes, la marca apuntada en v20 no se pierde.
    @Test func subirAv21_conLosRelojesIlegibles_noPierdeElApunte() throws {
        let restoreCapability = isolateCapability(backend: 20)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pending = draft(context)
        let syncID = try #require(pending.syncID)
        try context.save()
        engine.drainOnce(context: context)
        pending.aiSuggestionRaw = marca
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        #expect(SyncCapability.suppressedInboxAISuggestions == [syncID])

        SyncCapability.defaults.set(20, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(21)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) { try engine.applyCapabilityUpgradeIfPending(context: context) }
        #expect(SyncCapability.upgradePending, "la petición sigue puesta para el ciclo siguiente")
        #expect(try outbox(context).isEmpty)
        #expect(SyncCapability.suppressedInboxAISuggestions == [syncID], "lo apuntado no se pierde")
    }
}
