//
//  AdelantoParcialNubeSyncTests.swift
//  YalaTests
//
//  Adelantar cuotas (card YAL-598) · Modo Nube: las cuotas adelantadas viajan en `tx_items.installment_prepaid_count`
//  (manifest v19). Molde de `CuotasNubeSyncTests` (v16) con el apunte de una sola columna de `meta_ref`: con un Worker
//  v18 la columna no sale y se apunta (también al deshacer); al subir a v19 se reemite sola; entre dos teléfonos v19
//  llega, también al quitarla (NULL).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Cuotas · adelantar cuotas · Modo Nube (installment_prepaid_count, v19)", .serialized)
@MainActor
struct AdelantoParcialNubeSyncTests {

    private let column = "installment_prepaid_count"

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AdelantoParcialSync-\(UUID().uuidString)", isDirectory: true)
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
            "APS-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "APS-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "APS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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
    private let firstDue = Date(timeIntervalSince1970: 1_702_000_000)
    private func hlc(_ counter: Int) -> String {
        "2023-11-14T22:13:20.000Z-\(String(format: "%04x", counter))-\(node)"
    }

    /// Una compra en 12 cuotas, sin adelantos.
    private func purchase(_ context: ModelContext) -> TransactionItem {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: -6_000,
                                 currencyCode: "PEN", note: "PRUEBA-Laptop")
        tx.syncID = UUID()
        tx.installmentCount = 12
        tx.installmentAnnualRate = 0.45
        tx.installmentFirstDueDate = firstDue
        context.insert(tx)
        return tx
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    private func page(for tx: TransactionItem, columns: Set<String>, counter: Int, level: Int = 19) throws -> PulledPage {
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

    // MARK: - Versión y emisión

    @Test func capability_v19_estrenaLaColumna() {
        #expect(SyncCapability.cuotasAdelantoSince == 19)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.cuotasAdelantoSince)
        #expect(EntityEmissionMap.transactionItem.columns.contains(column))
    }

    @Test func emision_v19_llevaLaColumna_v18_no() throws {
        let restoreCapability = isolateCapability(backend: 19)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let tx = purchase(context)
        tx.installmentPrepaidCount = 3
        let emission = EntityEmissionMap.transactionItem
        let v19 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: [column], hlc: hlc(1),
                                    capabilityLevel: 19)
        #expect(v19.fields[column] != nil)
        let v18 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: [column], hlc: hlc(2),
                                    capabilityLevel: 18)
        #expect(v18.fields[column] == nil)
        #expect(SyncCapability.suppressedInstallmentPrepaid == [try #require(tx.syncID)])
    }

    // MARK: - Drain con el Worker viejo

    /// Con el Worker v18, adelantar no saca fila nueva y se apunta; deshacer (NULL) también se apunta. Con v19 sale
    /// solo la columna cambiada.
    @Test func drain_v18_apuntaAlAdelantarYAlDeshacer_v19_mandaSoloLaColumna() throws {
        let restoreCapability = isolateCapability(backend: 18)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context)
        let syncID = try #require(tx.syncID)
        try context.save()
        engine.drainOnce(context: context)
        let antes = try outbox(context).filter { $0.syncID == syncID }.count

        tx.installmentPrepaidCount = 2
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == antes,
                "con v18, adelantar no saca ninguna fila nueva")
        #expect(SyncCapability.suppressedInstallmentPrepaid == [syncID])

        SyncCapability.clearSuppressedInstallmentPrepaid([syncID])
        tx.installmentPrepaidCount = nil
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedInstallmentPrepaid == [syncID], "deshacer también se apunta")

        SyncCapability.defaults.set(19, forKey: SyncCapability.backendManifestVersionKey)
        tx.installmentPrepaidCount = 4
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(update).keys) == [column], "con v19 sale solo la columna cambiada")
    }

    // MARK: - Entre dos teléfonos

    @Test func criterio_elAdelantoViajaEntreDosTelefonos_tambienAlQuitarlo() throws {
        let restoreCapability = isolateCapability(backend: 19)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let tx = purchase(phoneA)
        tx.installmentPrepaidCount = 2
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: tx, columns: EntityEmissionMap.transactionItem.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<TransactionItem>()).first { $0.syncID == tx.syncID })
        #expect(arrived.installmentPrepaidCount == 2)
        #expect(arrived.installmentCount == 12)

        tx.installmentPrepaidCount = 5
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: tx, columns: [column], counter: 3), context: phoneB, now: applyNow))
        #expect(arrived.installmentPrepaidCount == 5)

        tx.installmentPrepaidCount = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: tx, columns: [column], counter: 4), context: phoneB, now: applyNow))
        #expect(arrived.installmentPrepaidCount == nil, "con la key presente manda el servidor, también con NULL")
    }

    /// Lo que baja de una versión anterior (sin la key) no pisa el adelanto local.
    @Test func paginaV18_sinLaKey_noPisaElAdelanto() throws {
        let restoreCapability = isolateCapability(backend: 19)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let tx = purchase(phoneA)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: tx, columns: EntityEmissionMap.transactionItem.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<TransactionItem>()).first { $0.syncID == tx.syncID })
        arrived.installmentPrepaidCount = 3
        try phoneB.save()

        tx.note = "PRUEBA-Laptop nueva"
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: tx, columns: EntityEmissionMap.transactionItem.columns, counter: 3,
                                           level: 18),
                                  context: phoneB, now: applyNow))
        #expect(arrived.note == "PRUEBA-Laptop nueva")
        #expect(arrived.installmentPrepaidCount == 3)
    }

    // MARK: - Subir a v19

    @Test func subirAv19_reemiteSoloLaColumnaApuntada_yLimpiaElApunte() throws {
        let restoreCapability = isolateCapability(backend: 18)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context)
        let untouched = purchase(context)
        try context.save()
        engine.drainOnce(context: context)
        tx.installmentPrepaidCount = 2
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        let syncID = try #require(tx.syncID)
        #expect(SyncCapability.suppressedInstallmentPrepaid == [syncID])

        SyncCapability.defaults.set(18, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(19)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(reemitted).keys) == [column])
        #expect(try !outbox(context).contains { $0.syncID == untouched.syncID }, "una compra sin adelanto no se reemite")
        #expect(SyncCapability.suppressedInstallmentPrepaid.isEmpty)
    }

    /// Si al subir a v19 no se pueden leer los relojes, el adelanto apuntado en v18 no se pierde:
    /// la subida lanza, la petición sigue puesta y el apunte queda para el ciclo siguiente.
    @Test func subirAv19_conLosRelojesIlegibles_noPierdeElApunte() throws {
        let restoreCapability = isolateCapability(backend: 18)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context)
        try context.save()
        engine.drainOnce(context: context)
        tx.installmentPrepaidCount = 2
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        let apuntado = SyncCapability.suppressedInstallmentPrepaid
        #expect(apuntado == [try #require(tx.syncID)])

        SyncCapability.defaults.set(18, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(19)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) { try engine.applyCapabilityUpgradeIfPending(context: context) }
        #expect(SyncCapability.upgradePending, "la petición sigue puesta para el ciclo siguiente")
        #expect(try outbox(context).isEmpty)
        #expect(SyncCapability.suppressedInstallmentPrepaid == apuntado, "lo apuntado no se pierde")
    }
}
