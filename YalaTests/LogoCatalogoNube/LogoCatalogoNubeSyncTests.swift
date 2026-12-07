//
//  LogoCatalogoNubeSyncTests.swift
//  YalaTests
//
//  Pagos planificados · el logo del catálogo elegido a mano · Modo Nube: viaja en `scheduled_payments.brand_logo_id`
//  (manifest v14). Molde de `BandejaGrupoGuardadoSyncTests` (v13) y `PagoLogoPropioSyncTests` (v7): con un Worker v13 la
//  columna no sale y se apunta; al subir a v14 se reemite sola, solo con esa columna; entre dos teléfonos v14 llega,
//  también «Sin logo» (`"none"`) y la vuelta a automático (NULL); lo que baja de una versión vieja no la pisa; una
//  elección propia pendiente no la pisa un remoto más viejo; y la foto propia no se toca.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Pagos planificados · logo del catálogo · Modo Nube (brand_logo_id, v14)", .serialized)
@MainActor
struct LogoCatalogoNubeSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LogoCatalogoNubeSync-\(UUID().uuidString)", isDirectory: true)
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
            "LCN-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "LCN-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "LCN-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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

    /// Un id del catálogo cualquiera: el motor no lo interpreta, lo lleva tal cual.
    private let brandID = "netflix"

    private func payment(_ context: ModelContext, brand: String? = nil) -> ScheduledPayment {
        let payment = ScheduledPayment(name: "Suscripción del banco", amount: 45, currencyCode: "PEN",
                                       nextDueDate: Date(timeIntervalSince1970: 1_700_000_000))
        payment.createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        payment.brandLogoID = brand
        context.insert(payment)
        return payment
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    private func page(for pago: ScheduledPayment, columns: Set<String>, counter: Int,
                      level: Int = 14) throws -> PulledPage {
        let emission = EntityEmissionMap.scheduledPayment
        let emitted = DeltaEmitter.emit(model: pago, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: Set(emission.groupByColumn.keys))
        let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(counter))\"" }.joined(separator: ",")
        let delta = """
        {"entity_type":"scheduled_payments","sync_id":"\(pago.id.uuidString.lowercased())","op":"upsert",\
        "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(counter))","server_seq":\(counter),"schema_version":1}
        """
        let json = "{\"deltas\":[\(delta)],\"max_server_seq\":\(counter),\"manifest_version\":\(level)}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    // MARK: - Versión y emisión

    @Test func capability_v14_estrenaLaColumna() {
        #expect(SyncCapability.brandLogoSince == 14)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.brandLogoSince)
        #expect(EntityEmissionMap.scheduledPayment.columns.contains("brand_logo_id"))
        #expect(!EntityEmissionMap.scheduledPayment.columns(upTo: 13).contains("brand_logo_id"),
                "un teléfono que declara v13 no la emite ni la hashea")
        #expect(EntityEmissionMap.scheduledPayment.columns(upTo: 14).contains("brand_logo_id"))
    }

    @Test func emission_v14_llevaElLogo_v13_no() throws {
        let context = try makeContext(freshDir())
        let emission = EntityEmissionMap.scheduledPayment
        let chosen = payment(context, brand: brandID)
        let v14 = DeltaEmitter.emit(model: chosen, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 14)
        #expect(v14.fields["brand_logo_id"] == .string(brandID))
        #expect(v14.fieldHlcs["brand_logo_id"] != nil)
        let v13 = DeltaEmitter.emit(model: chosen, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 13)
        #expect(v13.fields["brand_logo_id"] == nil)
        #expect(v13.fieldHlcs["brand_logo_id"] == nil)
        #expect(v13.fields["name"] == .string("Suscripción del banco"), "el resto del pago sí viaja")

        let none = DeltaEmitter.emit(model: payment(context, brand: SubscriptionBrandCatalog.noneID),
                                     emission: emission, changedColumns: emission.columns,
                                     hlc: hlc(2), capabilityLevel: 14)
        #expect(none.fields["brand_logo_id"] == .string(SubscriptionBrandCatalog.noneID), "«Sin logo» también viaja")
        let auto = DeltaEmitter.emit(model: payment(context), emission: emission, changedColumns: emission.columns,
                                     hlc: hlc(3), capabilityLevel: 14)
        #expect(auto.fields["brand_logo_id"] == .null, "automático viaja NULL, como nace en el servidor")
    }

    // MARK: - Drain con un Worker viejo y con uno nuevo

    @Test func drain_v13_apuntaElPago_v14_mandaSoloElLogo() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context)
        try context.save()
        engine.drainOnce(context: context)

        pago.brandLogoID = brandID
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == pago.id }.count == 1,
                "con v13, cambiar solo el logo no saca ninguna fila")
        #expect(SyncCapability.suppressedBrandLogos == [pago.id])

        SyncCapability.defaults.set(14, forKey: SyncCapability.backendManifestVersionKey)
        pago.brandLogoID = SubscriptionBrandCatalog.noneID
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == pago.id })
        #expect(Set(try fields(update).keys) == ["brand_logo_id"])
        #expect(try fields(update)["brand_logo_id"] as? String == SubscriptionBrandCatalog.noneID)
    }

    /// Volver a automático con un Worker viejo también se apunta: si no, el servidor se quedaría con el elegido.
    @Test func drain_v13_volverAAutomatico_tambienSeApunta() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context, brand: brandID)
        try context.save()
        engine.drainOnce(context: context)
        SyncCapability.clearSuppressedBrandLogos([pago.id])
        #expect(SyncCapability.suppressedBrandLogos.isEmpty, "control: se parte sin apunte")

        pago.brandLogoID = nil
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedBrandLogos == [pago.id])
    }

    // MARK: - Entre dos teléfonos

    @Test func criterio_elLogoViajaEntreDosTelefonos_conSinLogoYAutomatico() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let pago = payment(phoneA, brand: brandID)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: pago, columns: EntityEmissionMap.scheduledPayment.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let arrived = try #require(try phoneB.fetch(FetchDescriptor<ScheduledPayment>()).first { $0.id == pago.id })
        #expect(arrived.brandLogoID == brandID)

        pago.brandLogoID = SubscriptionBrandCatalog.noneID
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: pago, columns: ["brand_logo_id"], counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(arrived.brandLogoID == SubscriptionBrandCatalog.noneID, "«Sin logo» llega")

        pago.brandLogoID = nil
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: pago, columns: ["brand_logo_id"], counter: 4),
                                  context: phoneB, now: applyNow))
        #expect(arrived.brandLogoID == nil, "con la key presente manda el servidor, también con NULL")
    }

    /// Un Worker o un teléfono que aún hablan v13 no conocen la columna: lo que bajan no borra el logo de aquí.
    @Test func compatibilidad_unaFilaSinLaColumna_noBorraElLogo() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = payment(phoneA)
        remote.name = "Suscripción del banco BCP"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let local = payment(phoneB, brand: brandID)
        local.id = remote.id
        try phoneB.save()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.scheduledPayment.columns,
                                           counter: 2, level: 13), context: phoneB, now: applyNow))
        #expect(local.name == "Suscripción del banco BCP", "el cambio de la otra versión sí llega")
        #expect(local.brandLogoID == brandID, "y el logo, que esa versión no conoce, se queda")
    }

    /// El automático (NULL) que baja con un reloj más viejo no pisa una elección de aquí aún sin subir: el guard de lo
    /// pendiente compara por campo, como con el resto de columnas.
    @Test func convivencia_unNullMasViejo_noPisaLaEleccionPendiente() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = payment(phoneA)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.scheduledPayment.columns,
                                           counter: 2), context: phoneB, now: applyNow))
        let local = try #require(try phoneB.fetch(FetchDescriptor<ScheduledPayment>()).first { $0.id == remote.id })
        engineB.drainOnce(context: phoneB)
        local.brandLogoID = brandID
        try phoneB.save()
        engineB.drainOnce(context: phoneB)
        let pending = try outbox(phoneB).filter { $0.syncID == remote.id }
        #expect(try pending.contains { try fields($0)["brand_logo_id"] as? String == brandID },
                "control: la elección de B espera en el outbox")

        #expect(engineB.applyPage(try page(for: remote, columns: ["brand_logo_id"], counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(local.brandLogoID == brandID, "el NULL más viejo no pisa la elección más nueva")
    }

    /// Con foto propia el logo del catálogo queda en `"none"`; que llegue no suelta la foto ni su referencia.
    @Test func convivencia_conFotoPropia_elLogoNoTocaLaFoto() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = payment(phoneA, brand: SubscriptionBrandCatalog.noneID)
        remote.customLogoRef = "foto-1.jpg"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.scheduledPayment.columns,
                                           counter: 2), context: phoneB, now: applyNow))
        let local = try #require(try phoneB.fetch(FetchDescriptor<ScheduledPayment>()).first { $0.id == remote.id })
        let photo = Data([0xFF, 0xD8, 0xFF])  // la foto ya bajada por la pasada de Storage
        local.customLogoData = photo
        try phoneB.save()

        #expect(engineB.applyPage(try page(for: remote, columns: ["brand_logo_id"], counter: 3),
                                  context: phoneB, now: applyNow))
        #expect(local.brandLogoID == SubscriptionBrandCatalog.noneID)
        #expect(local.customLogoRef == "foto-1.jpg")
        #expect(local.customLogoData == photo, "la foto manda: el logo del catálogo no la suelta")
    }

    // MARK: - Subida de v13 a v14

    @Test func subirAv14_reemiteElPagoApuntado_soloConElLogo() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context)
        let untouched = payment(context)
        try context.save()
        engine.drainOnce(context: context)
        pago.brandLogoID = brandID
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        #expect(SyncCapability.suppressedBrandLogos == [pago.id])

        SyncCapability.defaults.set(13, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(14)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitted = try #require(try outbox(context).last { $0.syncID == pago.id })
        #expect(Set(try fields(reemitted).keys) == ["brand_logo_id"])
        #expect(try fields(reemitted)["brand_logo_id"] as? String == brandID)
        #expect(try !outbox(context).contains { $0.syncID == untouched.id },
                "un pago en automático no se reemite")
        #expect(SyncCapability.suppressedBrandLogos.isEmpty)
    }

    /// La 2.3 ya guardaba el logo elegido sin apuntar nada (`noteSuppressedBrandLogo` no existía). Al subir a v14 ese
    /// valor sube igual, porque su reloj no tiene la unidad, y la re-bajada con el NULL del servidor ya no lo borra.
    @Test func subirAv14_subeElLogoQueLa23GuardoSinApunte_yLaRebajadaNoLoBorra() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let pago = payment(context, brand: brandID)
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        SyncCapability.clearSuppressedBrandLogos(SyncCapability.suppressedBrandLogos)  // así quedaba con la 2.3
        let clock = try #require(try SyncUnitClockStore.findRow(syncID: pago.id, context: context),
                                 "control: el pago ya se subió y tiene reloj")
        #expect(SyncUnitClockStore.decodeMap(clock.unitHlcsJSON)["brand_logo_id"] == nil,
                "control: el servidor nunca recibió el logo")

        SyncCapability.defaults.set(13, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(14)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))
        let reemitted = try #require(try outbox(context).last { $0.syncID == pago.id })
        #expect(Set(try fields(reemitted).keys) == ["brand_logo_id"])
        #expect(try fields(reemitted)["brand_logo_id"] as? String == brandID)

        // La re-bajada desde 0 trae la fila del servidor sin logo (NULL, con un reloj viejo): no borra el elegido.
        let server = payment(try makeContext(freshDir()))
        server.id = pago.id
        #expect(engine.applyPage(try page(for: server, columns: EntityEmissionMap.scheduledPayment.columns, counter: 9),
                                 context: context, now: applyNow))
        #expect(pago.brandLogoID == brandID)
    }

    /// Un logo que bajó de otro teléfono v14 ya tiene reloj: la subida no lo reemite con un HLC fresco.
    @Test func subirAv14_noReemiteUnLogoQueYaBajoDelServidor() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remote = payment(phoneA, brand: brandID)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: remote, columns: EntityEmissionMap.scheduledPayment.columns,
                                           counter: 2), context: phoneB, now: applyNow))
        let clock = try #require(try SyncUnitClockStore.findRow(syncID: remote.id, context: phoneB))
        #expect(SyncUnitClockStore.decodeMap(clock.unitHlcsJSON)["brand_logo_id"] != nil,
                "control: lo bajado deja la unidad en el reloj")

        SyncCapability.defaults.set(13, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(14)
        #expect(SyncCapability.upgradePending)
        #expect(try engineB.applyCapabilityUpgradeIfPending(context: phoneB))
        #expect(try !outbox(phoneB).contains { $0.syncID == remote.id })
    }

    /// Si los relojes no se dejan leer, la subida no se da por hecha: no encola, no limpia y la petición sigue.
    @Test func subirAv14_conLosRelojesIlegibles_noSeDaPorHecha() throws {
        let restoreCapability = isolateCapability(backend: 13)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        _ = payment(context, brand: brandID)
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        SyncCapability.clearSuppressedBrandLogos(SyncCapability.suppressedBrandLogos)

        SyncCapability.defaults.set(13, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(14)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) { try engine.applyCapabilityUpgradeIfPending(context: context) }
        #expect(SyncCapability.upgradePending, "la petición sigue puesta para el ciclo siguiente")
        #expect(try outbox(context).isEmpty)
    }
}
