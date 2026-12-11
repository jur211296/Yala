//
//  VentasNubeSyncTests.swift
//  YalaTests
//
//  Ventas en cuotas 2.4, criterio 14 · Modo Nube: la venta viaja en `scheduled_payments.sale_*` (manifest v18). Molde
//  de `CuotasNubeSyncTests` (v16): con un Worker v16 las columnas no salen y se apuntan; al subir a v18 se reemiten
//  solas, solo las apuntadas; entre dos teléfonos v18 llegan; y lo que baja de una versión vieja no las pisa. Sus cobros
//  son registros de ingreso normales con `scheduledPaymentID`, que ya viajaba.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Ventas en cuotas 2.4 · Modo Nube (sale_*, v18)", .serialized)
@MainActor
struct VentasNubeSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VentasNubeSync-\(UUID().uuidString)", isDirectory: true)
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
            "VNS-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "VNS-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "VNS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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

    // MARK: - Fixtures

    private func payment(_ context: ModelContext, sale: Bool = false) -> ScheduledPayment {
        let payment = ScheduledPayment(name: "iPhone 13", amount: 300, currencyCode: "PEN", transactionType: "income",
                                       nextDueDate: Date(timeIntervalSince1970: 1_700_000_000))
        payment.createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        if sale {
            payment.saleTotal = 1_800
            payment.saleInstallmentCount = 6
            payment.saleFirstDueDate = firstDue
            payment.saleCountsAs = "repayment"
            payment.salePersonZoneID = "zona-diego"
        }
        context.insert(payment)
        return payment
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    private func pageJSON(entity: String, syncID: UUID, emitted: (fields: [String: CanonValue], fieldHlcs: [String: String]),
                          grouped: Set<String>, counter: Int, level: Int) throws -> PulledPage {
        let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: grouped)
        let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(counter))\"" }.joined(separator: ",")
        let delta = """
        {"entity_type":"\(entity)","sync_id":"\(syncID.uuidString.lowercased())","op":"upsert",\
        "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(counter))","server_seq":\(counter),"schema_version":1}
        """
        let json = "{\"deltas\":[\(delta)],\"max_server_seq\":\(counter),\"manifest_version\":\(level)}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    private func page(for pago: ScheduledPayment, columns: Set<String>, counter: Int,
                      level: Int = 18) throws -> PulledPage {
        let emission = EntityEmissionMap.scheduledPayment
        let emitted = DeltaEmitter.emit(model: pago, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        return try pageJSON(entity: "scheduled_payments", syncID: pago.id,
                            emitted: (emitted.fields, emitted.fieldHlcs),
                            grouped: Set(emission.groupByColumn.keys), counter: counter, level: level)
    }

    // MARK: - Versión y emisión

    @Test func capability_v18_estrenaLasCincoColumnas() {
        #expect(SyncCapability.ventasCuotasSince == 18)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.ventasCuotasSince)
        for column in SyncCapability.saleColumns {
            #expect(EntityEmissionMap.scheduledPayment.columns.contains(column))
            #expect(!EntityEmissionMap.scheduledPayment.columns(upTo: 16).contains(column),
                    "un teléfono que declara v16 no emite ni hashea \(column)")
            #expect(EntityEmissionMap.scheduledPayment.columns(upTo: 18).contains(column))
        }
    }

    @Test func emission_v18_llevaLaVenta_v16_no() throws {
        let context = try makeContext(freshDir())
        let emission = EntityEmissionMap.scheduledPayment
        let venta = payment(context, sale: true)
        let v18 = DeltaEmitter.emit(model: venta, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 18)
        #expect(v18.fields["sale_total"] == .money(1_800))
        #expect(v18.fields["sale_installment_count"] == .int(6))
        #expect(v18.fields["sale_first_due_date"] == .timestamp(firstDue))
        #expect(v18.fields["sale_counts_as"] == .string("repayment"))
        #expect(v18.fields["sale_person_zone_id"] == .string("zona-diego"))
        let v16 = DeltaEmitter.emit(model: venta, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 16)
        for column in SyncCapability.saleColumns {
            #expect(v16.fields[column] == nil)
            #expect(v16.fieldHlcs[column] == nil)
        }
        #expect(v16.fields["name"] == .string("iPhone 13"), "el resto del pago sí viaja")

        let plain = DeltaEmitter.emit(model: payment(context), emission: emission, changedColumns: emission.columns,
                                      hlc: hlc(2), capabilityLevel: 18)
        #expect(plain.fields["sale_total"] == .null, "un pago que no es venta viaja NULL, como nace en el servidor")
    }

    // MARK: - Drain con un Worker viejo

    @Test func drain_v16_apuntaSoloLasColumnasConValor() throws {
        let restoreCapability = isolateCapability(backend: 16)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context)
        try context.save()
        engine.drainOnce(context: context)

        pago.saleTotal = 1_800
        pago.saleInstallmentCount = 6
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedSales == [pago.id: ["sale_total", "sale_installment_count"]])
    }

    // MARK: - Entre dos teléfonos

    @Test func criterio14_laVentaViajaEntreDosTelefonos() throws {
        let restoreCapability = isolateCapability(backend: 18)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let pago = payment(phoneA, sale: true)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: pago, columns: EntityEmissionMap.scheduledPayment.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<ScheduledPayment>()).first { $0.id == pago.id })
        #expect(arrived.saleTotal == 1_800)
        #expect(arrived.saleInstallmentCount == 6)
        #expect(arrived.saleFirstDueDate == firstDue)
        #expect(arrived.saleCountsAs == "repayment")
        #expect(arrived.salePersonZoneID == "zona-diego")
        #expect(arrived.transactionType == "income")
    }

    /// Un Worker o un teléfono que aún hablan v16 no conocen las columnas: lo que bajan no borra la venta de aquí.
    @Test func compatibilidad_unaFilaSinLasColumnas_noBorraLaVenta() throws {
        let restoreCapability = isolateCapability(backend: 16)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remoto = payment(phoneA)
        remoto.name = "iPhone 13 Pro"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let local = payment(phoneB, sale: true)
        local.id = remoto.id
        try phoneB.save()

        #expect(engineB.applyPage(try page(for: remoto, columns: EntityEmissionMap.scheduledPayment.columns,
                                           counter: 3, level: 16), context: phoneB, now: applyNow))
        #expect(local.name == "iPhone 13 Pro", "el cambio de la otra versión sí llega")
        #expect(local.saleTotal == 1_800, "y la venta, que esa versión no conoce, se queda")
        #expect(local.saleCountsAs == "repayment")
    }

    // MARK: - Subida de v16 a v18

    @Test func subirAv18_reemiteSoloLasColumnasApuntadas_yLimpiaElApunte() throws {
        let restoreCapability = isolateCapability(backend: 16)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context)
        let untouched = payment(context)
        try context.save()
        engine.drainOnce(context: context)
        pago.saleTotal = 1_800
        pago.saleCountsAs = "repayment"
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        #expect(SyncCapability.suppressedSales == [pago.id: ["sale_total", "sale_counts_as"]])

        SyncCapability.defaults.set(16, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(18)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == pago.id })
        #expect(Set(try fields(reemitted).keys) == ["sale_counts_as", "sale_total"])
        #expect(try !outbox(context).contains { $0.syncID == untouched.id }, "un pago sin venta no se reemite")
        #expect(SyncCapability.suppressedSales.isEmpty)
    }
}
