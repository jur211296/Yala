//
//  CuotasNubeSyncTests.swift
//  YalaTests
//
//  Cuotas 2.4 · Modo Nube: la compra en cuotas viaja en `tx_items.installment_*` y el préstamo del banco en
//  `scheduled_payments.loan_*` (manifest v15). Molde de `LogoCatalogoNubeSyncTests` (v14) y del apunte POR COLUMNA de la
//  v8: con un Worker v14 las columnas no salen y se apuntan; al subir a v15 se reemiten solas, solo las apuntadas; entre
//  dos teléfonos v15 llegan, también al quitarlas (NULL); y lo que baja de una versión vieja no las pisa.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Cuotas 2.4 · Modo Nube (installment_* y loan_*, v15)", .serialized)
@MainActor
struct CuotasNubeSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CuotasNubeSync-\(UUID().uuidString)", isDirectory: true)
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
            "CNS-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "CNS-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "CNS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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

    private func purchase(_ context: ModelContext, count: Int? = nil) -> TransactionItem {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_700_000_000), amount: -1_199.90,
                                 currencyCode: "PEN", note: "Televisor")
        tx.syncID = UUID()
        tx.installmentCount = count
        if count != nil {
            tx.installmentAnnualRate = 0.35
            tx.installmentFirstDueDate = firstDue
        }
        context.insert(tx)
        return tx
    }

    private func payment(_ context: ModelContext, loan: Bool = false) -> ScheduledPayment {
        let payment = ScheduledPayment(name: "Préstamo del banco", amount: 494.88, currencyCode: "PEN",
                                       nextDueDate: Date(timeIntervalSince1970: 1_700_000_000))
        payment.createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        if loan {
            payment.loanPrincipal = 10_000
            payment.loanAnnualRate = 0.185
            payment.loanInstallmentCount = 24
            payment.loanFirstDueDate = firstDue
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

    private func page(for tx: TransactionItem, columns: Set<String>, counter: Int, level: Int = 15) throws -> PulledPage {
        let emission = EntityEmissionMap.transactionItem
        let emitted = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        return try pageJSON(entity: "tx_items", syncID: try #require(tx.syncID),
                            emitted: (emitted.fields, emitted.fieldHlcs),
                            grouped: Set(emission.groupByColumn.keys), counter: counter, level: level)
    }

    private func page(for pago: ScheduledPayment, columns: Set<String>, counter: Int,
                      level: Int = 15) throws -> PulledPage {
        let emission = EntityEmissionMap.scheduledPayment
        let emitted = DeltaEmitter.emit(model: pago, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        return try pageJSON(entity: "scheduled_payments", syncID: pago.id,
                            emitted: (emitted.fields, emitted.fieldHlcs),
                            grouped: Set(emission.groupByColumn.keys), counter: counter, level: level)
    }

    // MARK: - Versión y emisión

    @Test func capability_v15_estrenaLasSieteColumnas() {
        #expect(SyncCapability.cuotasSince == 15)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.cuotasSince)
        for column in SyncCapability.installmentColumns {
            #expect(EntityEmissionMap.transactionItem.columns.contains(column))
            #expect(!EntityEmissionMap.transactionItem.columns(upTo: 14).contains(column),
                    "un teléfono que declara v14 no emite ni hashea \(column)")
            #expect(EntityEmissionMap.transactionItem.columns(upTo: 15).contains(column))
        }
        for column in SyncCapability.loanColumns {
            #expect(EntityEmissionMap.scheduledPayment.columns.contains(column))
            #expect(!EntityEmissionMap.scheduledPayment.columns(upTo: 14).contains(column))
            #expect(EntityEmissionMap.scheduledPayment.columns(upTo: 15).contains(column))
        }
    }

    @Test func emission_v15_llevaLasCuotas_v14_no() throws {
        let context = try makeContext(freshDir())
        let emission = EntityEmissionMap.transactionItem
        let tx = purchase(context, count: 6)
        let v15 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 15)
        #expect(v15.fields["installment_count"] == .int(6))
        #expect(v15.fields["installment_annual_rate"] == .rate(0.35))
        #expect(v15.fields["installment_first_due_date"] == .timestamp(firstDue))
        let v14 = DeltaEmitter.emit(model: tx, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 14)
        for column in SyncCapability.installmentColumns {
            #expect(v14.fields[column] == nil)
            #expect(v14.fieldHlcs[column] == nil)
        }
        #expect(v14.fields["note"] == .string("Televisor"), "el resto del gasto sí viaja")

        let plain = DeltaEmitter.emit(model: purchase(context), emission: emission, changedColumns: emission.columns,
                                      hlc: hlc(2), capabilityLevel: 15)
        #expect(plain.fields["installment_count"] == .null, "un gasto sin cuotas viaja NULL, como nace en el servidor")
    }

    @Test func emission_v15_llevaElPrestamo_v14_no() throws {
        let context = try makeContext(freshDir())
        let emission = EntityEmissionMap.scheduledPayment
        let loan = payment(context, loan: true)
        let v15 = DeltaEmitter.emit(model: loan, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 15)
        #expect(v15.fields["loan_principal"] == .money(10_000))
        #expect(v15.fields["loan_annual_rate"] == .rate(0.185))
        #expect(v15.fields["loan_installment_count"] == .int(24))
        #expect(v15.fields["loan_first_due_date"] == .timestamp(firstDue))
        let v14 = DeltaEmitter.emit(model: loan, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 14)
        for column in SyncCapability.loanColumns { #expect(v14.fields[column] == nil) }
        #expect(v14.fields["name"] == .string("Préstamo del banco"))
    }

    // MARK: - Drain con un Worker viejo y con uno nuevo

    @Test func drain_v14_apuntaSoloLasColumnasConValor_v15_mandaSoloLasCuotas() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context)
        let syncID = try #require(tx.syncID)
        try context.save()
        engine.drainOnce(context: context)

        // «Pasar a cuotas» con el Worker viejo: el número y el primer pago, sin tasa (sin intereses).
        tx.installmentCount = 6
        tx.installmentFirstDueDate = firstDue
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == 1,
                "con v14, pasar a cuotas no saca ninguna fila nueva")
        #expect(SyncCapability.suppressedInstallments == [syncID: ["installment_count", "installment_first_due_date"]])

        SyncCapability.defaults.set(15, forKey: SyncCapability.backendManifestVersionKey)
        tx.installmentCount = 12
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(update).keys) == ["installment_count"], "con v15 sale solo la columna cambiada")
    }

    /// Desde el chip la compra NACE en cuotas: con el Worker viejo, el alta apunta solo las columnas con valor (aquí sin
    /// intereses: el número y el primer pago, no la tasa, que nace NULL en el servidor).
    @Test func drain_v14_altaYaEnCuotas_apuntaSoloLasColumnasConValor() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context, count: 6)
        tx.installmentAnnualRate = nil
        let syncID = try #require(tx.syncID)
        SyncCapability.clearSuppressedInstallments(SyncCapability.suppressedInstallments)
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == syncID }.count == 1, "el alta sale, sin las cuotas")
        #expect(SyncCapability.suppressedInstallments == [syncID: ["installment_count", "installment_first_due_date"]])
    }

    /// Quitar las cuotas con un Worker viejo también se apunta: si no, el servidor se quedaría con la compra en cuotas.
    @Test func drain_v14_quitarLasCuotas_tambienSeApunta() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context, count: 6)
        let syncID = try #require(tx.syncID)
        try context.save()
        engine.drainOnce(context: context)
        SyncCapability.clearSuppressedInstallments(SyncCapability.suppressedInstallments)
        #expect(SyncCapability.suppressedInstallments.isEmpty, "control: se parte sin apunte")

        tx.installmentCount = nil
        tx.installmentAnnualRate = nil
        tx.installmentFirstDueDate = nil
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedInstallments[syncID] == SyncCapability.installmentColumns)
    }

    @Test func drain_v14_apuntaElPrestamo() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context)
        try context.save()
        engine.drainOnce(context: context)

        pago.loanPrincipal = 10_000
        pago.loanInstallmentCount = 24
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedLoans == [pago.id: ["loan_principal", "loan_installment_count"]])
    }

    // MARK: - Entre dos teléfonos

    @Test func criterio_laCompraEnCuotasViajaEntreDosTelefonos_tambienAlQuitarla() throws {
        let restoreCapability = isolateCapability(backend: 15)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let tx = purchase(phoneA, count: 6)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: tx, columns: EntityEmissionMap.transactionItem.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<TransactionItem>()).first { $0.syncID == tx.syncID })
        #expect(arrived.installmentCount == 6)
        #expect(arrived.installmentAnnualRate == 0.35)
        #expect(arrived.installmentFirstDueDate == firstDue)
        #expect(arrived.amount == -1_199.90, "la compra sigue siendo un solo gasto, entero")

        tx.installmentCount = nil
        tx.installmentAnnualRate = nil
        tx.installmentFirstDueDate = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: tx, columns: SyncCapability.installmentColumns, counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(arrived.installmentCount == nil, "con la key presente manda el servidor, también con NULL")
        #expect(arrived.installmentFirstDueDate == nil)
    }

    @Test func criterio_elPrestamoViajaEntreDosTelefonos() throws {
        let restoreCapability = isolateCapability(backend: 15)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let pago = payment(phoneA, loan: true)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: pago, columns: EntityEmissionMap.scheduledPayment.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<ScheduledPayment>()).first { $0.id == pago.id })
        #expect(arrived.loanPrincipal == 10_000)
        #expect(arrived.loanAnnualRate == 0.185)
        #expect(arrived.loanInstallmentCount == 24)
        #expect(arrived.loanFirstDueDate == firstDue)
    }

    /// Un Worker o un teléfono que aún hablan v14 no conocen las columnas: lo que bajan no borra las cuotas de aquí.
    @Test func compatibilidad_unaFilaSinLasColumnas_noBorraLasCuotasNiElPrestamo() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remoteTx = purchase(phoneA)
        remoteTx.note = "Televisor 55\""
        let remotePago = payment(phoneA)
        remotePago.name = "Préstamo BCP"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let localTx = purchase(phoneB, count: 6)
        localTx.syncID = remoteTx.syncID
        let localPago = payment(phoneB, loan: true)
        localPago.id = remotePago.id
        try phoneB.save()

        #expect(engineB.applyPage(try page(for: remoteTx, columns: EntityEmissionMap.transactionItem.columns,
                                           counter: 2, level: 14), context: phoneB, now: applyNow))
        #expect(engineB.applyPage(try page(for: remotePago, columns: EntityEmissionMap.scheduledPayment.columns,
                                           counter: 3, level: 14), context: phoneB, now: applyNow))
        #expect(localTx.note == "Televisor 55\"", "el cambio de la otra versión sí llega")
        #expect(localTx.installmentCount == 6, "y las cuotas, que esa versión no conoce, se quedan")
        #expect(localPago.name == "Préstamo BCP")
        #expect(localPago.loanInstallmentCount == 24)
        #expect(localPago.loanPrincipal == 10_000)
    }

    // MARK: - Subida de v14 a v15

    @Test func subirAv15_reemiteSoloLasColumnasApuntadas_yLimpiaElApunte() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context)
        let untouched = purchase(context)
        let pago = payment(context)
        try context.save()
        engine.drainOnce(context: context)
        tx.installmentCount = 6
        pago.loanInstallmentCount = 24
        pago.loanPrincipal = 10_000
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        let syncID = try #require(tx.syncID)
        #expect(SyncCapability.suppressedInstallments == [syncID: ["installment_count"]])

        SyncCapability.defaults.set(14, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(15)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == syncID })
        #expect(Set(try fields(reemitted).keys) == ["installment_count"],
                "solo la columna que cambió aquí: las otras dos pueden ser de otro teléfono")
        let reemittedLoan = try #require(try outbox(context).last { $0.syncID == pago.id })
        #expect(Set(try fields(reemittedLoan).keys) == ["loan_installment_count", "loan_principal"])
        #expect(try !outbox(context).contains { $0.syncID == untouched.syncID }, "un gasto sin cuotas no se reemite")
        #expect(SyncCapability.suppressedInstallments.isEmpty)
        #expect(SyncCapability.suppressedLoans.isEmpty)
    }

    /// Si los relojes no se dejan leer, la subida a la v15 no se da por hecha: no encola, no limpia lo apuntado y la
    /// petición sigue para el ciclo siguiente (pedido del revisor con checklist, gate del 10-dic; molde de
    /// `LogoCatalogoNubeSyncTests.subirAv14_conLosRelojesIlegibles_noSeDaPorHecha`).
    @Test func subirAv15_conLosRelojesIlegibles_noSeDaPorHecha() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let tx = purchase(context)
        let pago = payment(context)
        try context.save()
        engine.drainOnce(context: context)
        tx.installmentCount = 6
        pago.loanInstallmentCount = 24
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        let installments = SyncCapability.suppressedInstallments
        let loans = SyncCapability.suppressedLoans
        #expect(!installments.isEmpty)
        #expect(!loans.isEmpty)

        SyncCapability.defaults.set(14, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(15)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) { try engine.applyCapabilityUpgradeIfPending(context: context) }
        #expect(SyncCapability.upgradePending, "la petición sigue puesta para el ciclo siguiente")
        #expect(try outbox(context).isEmpty)
        #expect(SyncCapability.suppressedInstallments == installments, "lo apuntado no se pierde")
        #expect(SyncCapability.suppressedLoans == loans)
    }
}
