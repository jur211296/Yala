//
//  MetasNubeSyncTests.swift
//  YalaTests
//
//  Metas 2.4 · Modo Nube (criterio 11): una meta creada en un teléfono llega al segundo por la nube, con sus cuentas y
//  sus movimientos, y un cambio posterior también. La tabla `savings_goals` entera estrena la v17, igual que
//  `tx_items.meta_ref` y `accounts.annual_yield_rate`: un teléfono que habla v16 no las emite. Molde de
//  `CuotasNubeSyncTests` (v16).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Metas 2.4 · Modo Nube (savings_goals, meta_ref y TREA, v17)", .serialized)
@MainActor
struct MetasNubeSyncTests {

    private func freshDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MetasNubeSync-\(UUID().uuidString)", isDirectory: true)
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
            "MNS-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "MNS-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "MNS-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private let node = "0123456789abcdef"
    private let applyNow = Date(timeIntervalSince1970: 1_700_000_100)
    private let creada = Date(timeIntervalSince1970: 1_700_000_000)
    private let objetivo = Date(timeIntervalSince1970: 1_712_000_000)
    private func hlc(_ counter: Int) -> String {
        "2023-11-14T22:13:20.000Z-\(String(format: "%04x", counter))-\(node)"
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

    private func page(for goal: SavingsGoal, columns: Set<String>, counter: Int, level: Int = 17) throws -> PulledPage {
        let emission = EntityEmissionMap.savingsGoal
        let emitted = DeltaEmitter.emit(model: goal, emission: emission, changedColumns: columns, hlc: hlc(counter),
                                        capabilityLevel: level)
        return try pageJSON(entity: "savings_goals", syncID: goal.id, emitted: (emitted.fields, emitted.fieldHlcs),
                            grouped: Set(emission.groupByColumn.keys), counter: counter, level: level)
    }

    private func meta(_ context: ModelContext, cuenta: UUID) -> SavingsGoal {
        let goal = SavingsGoal(name: "Viaje a Cusco", targetAmount: 3_000, targetDate: objetivo, monthlyAmount: 300,
                               currencyCode: "PEN", accountIDs: [cuenta], sortOrder: 1, createdAt: creada)
        goal.movements = [MetasCalculo.Ajuste(tipo: .agregar, cuenta: cuenta, monto: 38_000, fecha: creada)]
        context.insert(goal)
        return goal
    }

    // MARK: - Versión

    @Test func capability_v17_estrenaLaTablaYLasColumnas() {
        #expect(SyncCapability.metasSince == 17)
        #expect(SyncCapability.clientManifestVersion >= SyncCapability.metasSince)
        #expect(EntityEmissionMap.tableSince("savings_goals") == 17)
        #expect(EntityEmissionMap.tableSince("tx_items") == 1)
        #expect(EntityEmissionMap.savingsGoal.columns(upTo: 16).isEmpty, "un teléfono v16 no emite ni hashea la tabla")
        #expect(EntityEmissionMap.savingsGoal.columns(upTo: 17) == EntityEmissionMap.savingsGoal.columns)
        #expect(!EntityEmissionMap.transactionItem.columns(upTo: 16).contains("meta_ref"))
        #expect(EntityEmissionMap.transactionItem.columns(upTo: 17).contains("meta_ref"))
        for column in SyncCapability.savingsYieldColumns {
            #expect(!EntityEmissionMap.account.columns(upTo: 16).contains(column))
            #expect(EntityEmissionMap.account.columns(upTo: 17).contains(column))
        }
    }

    @Test func emission_v17_llevaElUsoYLaTREA_v16_no() throws {
        let context = try makeContext(freshDir())
        let tx = TransactionItem(date: creada, amount: -380, currencyCode: "PEN", note: "Pasajes")
        tx.syncID = UUID()
        tx.metaRef = MetaRef.uso(UUID())
        context.insert(tx)
        let txEmission = EntityEmissionMap.transactionItem
        let v17 = DeltaEmitter.emit(model: tx, emission: txEmission, changedColumns: txEmission.columns,
                                    hlc: hlc(1), capabilityLevel: 17)
        #expect(v17.fields["meta_ref"] == .string(try #require(tx.metaRef)))
        let v16 = DeltaEmitter.emit(model: tx, emission: txEmission, changedColumns: txEmission.columns,
                                    hlc: hlc(1), capabilityLevel: 16)
        #expect(v16.fields["meta_ref"] == nil)
        #expect(v16.fields["note"] == .string("Pasajes"), "el resto del gasto sí viaja")

        let account = Account(name: "Ahorros", currencyCode: "PEN", colorHex: "#0E9F8A", iconName: "banknote",
                              type: AccountType.savings.rawValue)
        account.annualYieldRate = 0.035
        context.insert(account)
        let accountEmission = EntityEmissionMap.account
        let a17 = DeltaEmitter.emit(model: account, emission: accountEmission, changedColumns: accountEmission.columns,
                                    hlc: hlc(2), capabilityLevel: 17)
        #expect(a17.fields["annual_yield_rate"] == .rate(0.035))
        #expect(a17.fields["term_deposit_maturity"] == .null)
        let a16 = DeltaEmitter.emit(model: account, emission: accountEmission, changedColumns: accountEmission.columns,
                                    hlc: hlc(2), capabilityLevel: 16)
        #expect(a16.fields["annual_yield_rate"] == nil)
    }

    // MARK: - De un teléfono a otro (criterio 11)

    @Test func meta_llegaAlSegundoTelefono_conSusCuentasYMovimientos_yLuegoSuCambio() throws {
        let contextA = try makeContext(freshDir())
        let contextB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let cuenta = UUID()
        let goal = meta(contextA, cuenta: cuenta)
        let all = EntityEmissionMap.savingsGoal.columns

        #expect(engineB.applyPage(try page(for: goal, columns: all, counter: 1), context: contextB, now: applyNow))
        let llegada = try #require(try contextB.fetch(FetchDescriptor<SavingsGoal>()).first { $0.id == goal.id })
        #expect(llegada.name == "Viaje a Cusco")
        #expect(llegada.targetAmount == 3_000)
        #expect(llegada.monthlyAmount == 300)
        #expect(llegada.targetDate == objetivo)
        #expect(llegada.accountIDs == [cuenta])
        #expect(llegada.sortOrder == 1)
        #expect(llegada.movements == goal.movements, "los movimientos que decidió la persona viajan tal cual")
        #expect(llegada.calculo().objetivo == goal.calculo().objetivo)

        // El primer teléfono usa 380 de la meta y la renombra.
        goal.name = "Cusco en abril"
        goal.movements += [MetasCalculo.Ajuste(tipo: .usar, cuenta: cuenta, monto: -38_000, fecha: applyNow)]
        #expect(engineB.applyPage(try page(for: goal, columns: ["name", "movements_raw"], counter: 2),
                                  context: contextB, now: applyNow))
        let cambiada = try #require(try contextB.fetch(FetchDescriptor<SavingsGoal>()).first { $0.id == goal.id })
        #expect(cambiada.name == "Cusco en abril")
        #expect(cambiada.movements.count == 2)
        #expect(cambiada.movements.last?.tipo == .usar)
        #expect(cambiada.targetAmount == 3_000, "lo que no cambió se queda")
        #expect(try contextB.fetchCount(FetchDescriptor<SavingsGoal>()) == 1, "el cambio no crea una segunda meta")
    }

    // MARK: - Lectura que falla y lectura por lote (revisor con checklist, 10-dic-2026)

    /// Una página con varias metas nuevas, cada una con su `server_seq`.
    private func paginaDeMetas(_ goals: [SavingsGoal], desde counter: Int) throws -> PulledPage {
        let emission = EntityEmissionMap.savingsGoal
        let deltas = try goals.enumerated().map { offset, goal in
            let seq = counter + offset
            let emitted = DeltaEmitter.emit(model: goal, emission: emission, changedColumns: emission.columns,
                                            hlc: hlc(seq), capabilityLevel: 17)
            let fieldsJSON = try Canonc1Codec.encode(emitted.fields, groupedColumns: Set(emission.groupByColumn.keys))
            let hlcs = emitted.fieldHlcs.keys.sorted().map { "\"\($0)\":\"\(hlc(seq))\"" }.joined(separator: ",")
            return """
            {"entity_type":"savings_goals","sync_id":"\(goal.id.uuidString.lowercased())","op":"upsert",\
            "fields":\(fieldsJSON),"field_hlcs":{\(hlcs)},"hlc":"\(hlc(seq))","server_seq":\(seq),"schema_version":1}
            """
        }
        let maxSeq = counter + goals.count - 1
        let json = "{\"deltas\":[\(deltas.joined(separator: ","))],\"max_server_seq\":\(maxSeq),\"manifest_version\":17}"
        return try SyncPullClient.decodePage(Data(json.utf8))
    }

    /// «No pude leer» no es «no existe» (`lectura-fallida-no-es-vacio`): si la meta que ya está aquí no se deja leer, la
    /// página no se aplica y no nace una segunda meta con los mismos movimientos. Control: sin el seam, sí se aplica.
    @Test func unaMetaQueNoSeDejaLeer_noSeDuplica_yLaPaginaNoSeAplica() throws {
        let contextA = try makeContext(freshDir())
        let contextB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let goal = meta(contextA, cuenta: UUID())
        #expect(engineB.applyPage(try page(for: goal, columns: EntityEmissionMap.savingsGoal.columns, counter: 1),
                                  context: contextB, now: applyNow))

        goal.name = "Cusco en abril"
        let cambio = try page(for: goal, columns: ["name"], counter: 2)
        EntityApplyMap._testThrowOnFetchOf = ["SavingsGoal"]
        let aplicada = engineB.applyPage(cambio, context: contextB, now: applyNow)
        EntityApplyMap._testThrowOnFetchOf = []
        #expect(!aplicada, "con la meta ilegible, la página espera")
        #expect(try contextB.fetchCount(FetchDescriptor<SavingsGoal>()) == 1, "no nace una meta duplicada")
        #expect(try contextB.fetch(FetchDescriptor<SavingsGoal>()).first?.name == "Viaje a Cusco")

        #expect(engineB.applyPage(cambio, context: contextB, now: applyNow), "control: con la lectura sana se aplica")
        #expect(try contextB.fetch(FetchDescriptor<SavingsGoal>()).first?.name == "Cusco en abril")
        #expect(try contextB.fetchCount(FetchDescriptor<SavingsGoal>()) == 1)
    }

    /// El apply de una página busca las metas por lote, no una a una (`drain-y-apply-sin-tablas-enteras`). Molde de
    /// `ApplyPageBatchLookupTests`: el testigo es `_testSingleRowFetches`, que sin el lote crece con cada meta.
    @Test func unaPaginaDeMetas_noBuscaUnaMetaPorDelta() throws {
        let contextA = try makeContext(freshDir())
        let contextB = try makeContext(freshDir())
        let engineB = CloudSyncEngine()
        let metas = (0..<40).map { _ in meta(contextA, cuenta: UUID()) }

        EntityApplyMap._testSingleRowFetches = 0
        #expect(engineB.applyPage(try paginaDeMetas(metas, desde: 1), context: contextB, now: applyNow))
        let altas = EntityApplyMap._testSingleRowFetches
        #expect(altas < 10, "búsquedas sueltas al bajar 40 metas nuevas: \(altas)")
        #expect(try contextB.fetchCount(FetchDescriptor<SavingsGoal>()) == 40)

        for goal in metas { goal.name += " (editada)" }
        EntityApplyMap._testSingleRowFetches = 0
        #expect(engineB.applyPage(try paginaDeMetas(metas, desde: 100), context: contextB, now: applyNow))
        let cambios = EntityApplyMap._testSingleRowFetches
        #expect(cambios < 10, "búsquedas sueltas al cambiar 40 metas: \(cambios)")
        let bajadas = try contextB.fetch(FetchDescriptor<SavingsGoal>())
        #expect(bajadas.count == 40, "un cambio no crea otra meta")
        #expect(bajadas.allSatisfy { $0.name.hasSuffix("(editada)") })
    }
}
