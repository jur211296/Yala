//
//  LimiteNubeSyncTests.swift
//  YalaTests
//
//  Presupuestos y avisos con IA 2.4, lote 4 · la regla del límite viaja por el Modo Nube: `budgets.limit_rule` y
//  `limit_rule_percent` (manifest v15). Molde de `LogoCatalogoNubeSyncTests` (v14), con el apunte POR COLUMNA de la v5
//  (`CreditCardCycleSyncTests`): con un Worker v14 las columnas no salen y se apuntan; al subir a v15 se reemite solo lo
//  apuntado y lo que la 2.4 guardó sin reloj; entre dos teléfonos llega la regla con la misma cifra; un presupuesto de
//  antes (NULL) llega como «fijo»; y una fila de un cliente viejo no borra la regla de aquí.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Presupuestos · regla del límite · Modo Nube (limit_rule, v15)", .serialized)
@MainActor
struct LimiteNubeSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LimiteNubeSync-\(UUID().uuidString)", isDirectory: true)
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
            "LNS-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "LNS-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "LNS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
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

    private let ingresos = LimiteDelPresupuesto.Regla.segunIngresos.rawValue

    private func budget(_ context: ModelContext, rule: String = "fixed", percent: Double = 0) -> Budget {
        let budget = Budget(currencyCode: "PEN", limitAmount: 800, name: "Comida",
                            createdAt: Date(timeIntervalSince1970: 1_700_000_000))
        budget.limitRule = rule
        budget.limitRulePercent = percent
        context.insert(budget)
        return budget
    }

    private func outbox(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func fields(_ row: SyncOutbox) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(row.fieldsJSON.utf8)) as? [String: Any] ?? [:]
    }

    private func page(for budget: Budget, columns: Set<String>, counter: Int, level: Int = 15) throws -> PulledPage {
        let emission = EntityEmissionMap.budget
        let emitted = DeltaEmitter.emit(model: budget, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: Set(emission.groupByColumn.keys))
        let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(counter))\"" }.joined(separator: ",")
        let delta = """
        {"entity_type":"budgets","sync_id":"\(budget.id.uuidString.lowercased())","op":"upsert",\
        "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(counter))","server_seq":\(counter),"schema_version":1}
        """
        let json = "{\"deltas\":[\(delta)],\"max_server_seq\":\(counter),\"manifest_version\":\(level)}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    // MARK: - Versión y emisión

    @Test func capability_v15_estrenaLasDosColumnas() {
        #expect(SyncCapability.budgetLimitRuleSince == 15)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.budgetLimitRuleSince)
        let v14 = EntityEmissionMap.budget.columns(upTo: 14)
        #expect(!v14.contains("limit_rule") && !v14.contains("limit_rule_percent"),
                "un teléfono que declara v14 no las emite ni las hashea")
        let v15 = EntityEmissionMap.budget.columns(upTo: 15)
        #expect(v15.contains("limit_rule") && v15.contains("limit_rule_percent"))
    }

    @Test func emission_v15_llevaLaRegla_v14_no_yFijoViajaNull() throws {
        let context = try makeContext(freshDir())
        let emission = EntityEmissionMap.budget
        let porRegla = budget(context, rule: ingresos, percent: 0.3)
        let v15 = DeltaEmitter.emit(model: porRegla, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 15)
        #expect(v15.fields["limit_rule"] == .string(ingresos))
        #expect(v15.fieldHlcs["limit_rule"] != nil && v15.fieldHlcs["limit_rule_percent"] != nil)
        #expect(v15.fields["limit_rule_percent"] != nil && v15.fields["limit_rule_percent"] != .null)
        let v14 = DeltaEmitter.emit(model: porRegla, emission: emission, changedColumns: emission.columns,
                                    hlc: hlc(1), capabilityLevel: 14)
        #expect(v14.fields["limit_rule"] == nil && v14.fields["limit_rule_percent"] == nil)
        #expect(v14.fields["name"] == .string("Comida"), "el resto del presupuesto sí viaja")

        let fijo = DeltaEmitter.emit(model: budget(context), emission: emission, changedColumns: emission.columns,
                                     hlc: hlc(2), capabilityLevel: 15)
        #expect(fijo.fields["limit_rule"] == .null, "«fijo» viaja NULL, como nace en el servidor")
        #expect(fijo.fields["limit_rule_percent"] == .null, "el porcentaje 0 también")
    }

    @Test func wire_columnasConValor() {
        #expect(BudgetLimitRuleWire.columnsWithValue(rule: "fixed", percent: 0).isEmpty)
        #expect(BudgetLimitRuleWire.columnsWithValue(rule: ingresos, percent: 0) == ["limit_rule"])
        #expect(BudgetLimitRuleWire.columnsWithValue(rule: "fixed", percent: 0.2) == ["limit_rule_percent"])
        #expect(BudgetLimitRuleWire.ruleFromWire(nil) == "fixed")
        #expect(BudgetLimitRuleWire.ruleFromWire("") == "fixed")
        #expect(BudgetLimitRuleWire.percentFromWire(nil) == 0)
    }

    // MARK: - Drain con un Worker viejo y con uno nuevo

    @Test func drain_v14_apuntaPorColumna_v15_mandaSoloLoQueCambio() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let presupuesto = budget(context)
        try context.save()
        engine.drainOnce(context: context)

        presupuesto.limitRule = ingresos
        try context.save()
        engine.drainOnce(context: context)
        #expect(try outbox(context).filter { $0.syncID == presupuesto.id }.count == 1,
                "con v14, cambiar solo la regla no saca ninguna fila")
        #expect(SyncCapability.suppressedBudgetLimitRules == [presupuesto.id: ["limit_rule"]],
                "se apunta la columna que cambió, no las dos")

        SyncCapability.defaults.set(15, forKey: SyncCapability.backendManifestVersionKey)
        presupuesto.limitRulePercent = 0.25
        try context.save()
        engine.drainOnce(context: context)
        let update = try #require(try outbox(context).last { $0.syncID == presupuesto.id })
        #expect(Set(try fields(update).keys) == ["limit_rule_percent"])
    }

    /// Volver a «fijo» con un Worker viejo también se apunta: si no, el servidor se quedaría con la regla.
    @Test func drain_v14_volverAFijo_tambienSeApunta() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let presupuesto = budget(context, rule: ingresos, percent: 0.3)
        try context.save()
        engine.drainOnce(context: context)
        SyncCapability.clearSuppressedBudgetLimitRules(SyncCapability.suppressedBudgetLimitRules)
        #expect(SyncCapability.suppressedBudgetLimitRules.isEmpty, "control: se parte sin apunte")

        presupuesto.limitRule = "fixed"
        try context.save()
        engine.drainOnce(context: context)
        #expect(SyncCapability.suppressedBudgetLimitRules == [presupuesto.id: ["limit_rule"]])
    }

    // MARK: - Entre dos teléfonos

    @Test func criterio_laReglaElegidaEnUnTelefonoLlegaAlOtroConLaMismaCifra() throws {
        let restoreCapability = isolateCapability(backend: 15)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let presupuesto = budget(phoneA, rule: ingresos, percent: 0.3)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: presupuesto, columns: EntityEmissionMap.budget.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        let llegado = try #require(try phoneB.fetch(FetchDescriptor<Budget>()).first { $0.id == presupuesto.id })
        #expect(llegado.limitRule == ingresos)
        #expect(llegado.limitRulePercent == 0.3)

        // La misma cifra: la función que pinta y la que avisa, con los mismos datos, dan lo mismo en los dos.
        let intervalo = DateInterval(start: Date(timeIntervalSince1970: 1_700_000_000), duration: 30 * 86_400)
        let enA = LimiteDelPresupuesto.delPeriodo(presupuesto, intervalo: intervalo)
        let enB = LimiteDelPresupuesto.delPeriodo(llegado, intervalo: intervalo)
        #expect(enA.limite == enB.limite)
        #expect(enA.siguioLaRegla == enB.siguioLaRegla)

        presupuesto.limitRule = "fixed"
        presupuesto.limitRulePercent = 0
        try phoneA.save()
        #expect(engineB.applyPage(try page(for: presupuesto, columns: ["limit_rule", "limit_rule_percent"],
                                           counter: 3), context: phoneB, now: applyNow))
        #expect(llegado.limitRule == "fixed", "la vuelta a fijo llega: con la key presente manda el servidor")
        #expect(llegado.limitRulePercent == 0)
    }

    /// Un presupuesto de antes de la v15 tiene las dos columnas en NULL en el servidor: llega como «fijo».
    @Test func compatibilidad_unPresupuestoDeAntesLlegaComoFijo() throws {
        let restoreCapability = isolateCapability(backend: 15)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let deAntes = budget(phoneA)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        #expect(CloudSyncEngine().applyPage(try page(for: deAntes, columns: EntityEmissionMap.budget.columns,
                                                     counter: 2), context: phoneB, now: applyNow))
        let llegado = try #require(try phoneB.fetch(FetchDescriptor<Budget>()).first { $0.id == deAntes.id })
        #expect(llegado.limitRule == "fixed")
        #expect(llegado.limitRulePercent == 0)
        #expect(llegado.limitAmount == 800)
    }

    /// Un Worker o un teléfono que aún hablan v14 no conocen las columnas: lo que bajan no borra la regla de aquí.
    @Test func compatibilidad_unaFilaSinLasColumnas_noBorraLaRegla() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remoto = budget(phoneA)
        remoto.name = "Comida y mercado"
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let local = budget(phoneB, rule: ingresos, percent: 0.3)
        local.id = remoto.id
        try phoneB.save()
        #expect(engineB.applyPage(try page(for: remoto, columns: EntityEmissionMap.budget.columns,
                                           counter: 2, level: 14), context: phoneB, now: applyNow))
        #expect(local.name == "Comida y mercado", "el cambio de la otra versión sí llega")
        #expect(local.limitRule == ingresos, "y la regla, que esa versión no conoce, se queda")
        #expect(local.limitRulePercent == 0.3)
    }

    // MARK: - Subida de v14 a v15

    @Test func subirAv15_reemiteSoloLaColumnaApuntada() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let presupuesto = budget(context)
        let intacto = budget(context)
        try context.save()
        engine.drainOnce(context: context)
        presupuesto.limitRule = ingresos
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()

        SyncCapability.defaults.set(14, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(15)
        #expect(SyncCapability.upgradePending)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))

        let reemitida = try #require(try outbox(context).last { $0.syncID == presupuesto.id })
        #expect(Set(try fields(reemitida).keys) == ["limit_rule"])
        #expect(try fields(reemitida)["limit_rule"] as? String == ingresos)
        #expect(try !outbox(context).contains { $0.syncID == intacto.id }, "un presupuesto fijo no se reemite")
        #expect(SyncCapability.suppressedBudgetLimitRules.isEmpty)
    }

    /// La 2.4 ya guardaba la regla sin apuntar nada (antes de este lote no viajaba). Al subir a v15 sube igual,
    /// porque su reloj no tiene la unidad, y la re-bajada con el NULL del servidor ya no la borra.
    @Test func subirAv15_subeLaReglaGuardadaSinApunte_yLaRebajadaNoLaBorra() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        let presupuesto = budget(context, rule: ingresos, percent: 0.3)
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        SyncCapability.clearSuppressedBudgetLimitRules(SyncCapability.suppressedBudgetLimitRules)
        let clock = try #require(try SyncUnitClockStore.findRow(syncID: presupuesto.id, context: context),
                                 "control: el presupuesto ya se subió y tiene reloj")
        #expect(SyncUnitClockStore.decodeMap(clock.unitHlcsJSON)["limit_rule"] == nil,
                "control: el servidor nunca recibió la regla")

        SyncCapability.defaults.set(14, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(15)
        #expect(try engine.applyCapabilityUpgradeIfPending(context: context))
        let reemitida = try #require(try outbox(context).last { $0.syncID == presupuesto.id })
        #expect(Set(try fields(reemitida).keys) == ["limit_rule", "limit_rule_percent"])

        let servidor = budget(try makeContext(freshDir()))
        servidor.id = presupuesto.id
        #expect(engine.applyPage(try page(for: servidor, columns: EntityEmissionMap.budget.columns, counter: 9),
                                 context: context, now: applyNow))
        #expect(presupuesto.limitRule == ingresos)
        #expect(presupuesto.limitRulePercent == 0.3)
    }

    /// Una regla que bajó de otro teléfono v15 ya tiene reloj: la subida no la reemite con un HLC fresco.
    @Test func subirAv15_noReemiteUnaReglaQueYaBajoDelServidor() throws {
        let restoreCapability = isolateCapability(backend: 15)
        defer { restoreCapability() }
        let phoneA = try makeContext(freshDir())
        let remoto = budget(phoneA, rule: ingresos, percent: 0.3)
        try phoneA.save()

        let phoneB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        #expect(engineB.applyPage(try page(for: remoto, columns: EntityEmissionMap.budget.columns, counter: 2),
                                  context: phoneB, now: applyNow))
        SyncCapability.defaults.set(14, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(15)
        #expect(SyncCapability.upgradePending)
        #expect(try engineB.applyCapabilityUpgradeIfPending(context: phoneB))
        #expect(try !outbox(phoneB).contains { $0.syncID == remoto.id })
    }

    /// Si los relojes no se dejan leer, la subida no se da por hecha: no encola, no limpia y la petición sigue.
    @Test func subirAv15_conLosRelojesIlegibles_noSeDaPorHecha() throws {
        let restoreCapability = isolateCapability(backend: 14)
        defer { restoreCapability() }
        let context = try makeContext(freshDir())
        let engine = CloudSyncEngine()
        _ = budget(context, rule: ingresos, percent: 0.3)
        try context.save()
        engine.drainOnce(context: context)
        for row in try outbox(context) { context.delete(row) }
        try context.save()
        // Sin apunte, como la regla que guardó el lote 2: lo único que decide si sube es leer su reloj.
        SyncCapability.clearSuppressedBudgetLimitRules(SyncCapability.suppressedBudgetLimitRules)

        SyncCapability.defaults.set(14, forKey: SyncCapability.lastDeclaredLevelKey)
        SyncCapability.recordBackendManifestVersion(15)
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }
        #expect(throws: (any Error).self) { try engine.applyCapabilityUpgradeIfPending(context: context) }
        #expect(SyncCapability.upgradePending, "la petición sigue puesta para el ciclo siguiente")
        #expect(try outbox(context).isEmpty)
    }
}
