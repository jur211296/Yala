//
//  BorradoAntesDelRelevoTests.swift
//  YalaTests / LoteMovimientoBorradoRelevo
//
//  Ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief`, opción B de Jürgen (2026-12-08/09): lo que el
//  líder subió y ESTE teléfono borró antes del relevo sale del servidor con su tombstone, solo en las tablas de identidad
//  propia y solo con testigo positivo del borrado en el historial (sin el autor del espejo ni el del motor).
//
//  Escena: el líder callado subió cuentas, un presupuesto y una categoría; aquí llegaron por el espejo (autor de la
//  importación de CloudKit) y la persona borró algunas. El relevo prueba el linaje (`checkForwardLineage` → `.proven`) y,
//  con él, encola los tombstones con testigo. Tres stores en disco: el historial es por CONTAINER.
//
//  Dobles propios: los de `MigrationWorkExecutorTests` son `private` a su fichero.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Dobles

@MainActor
private final class RelevoSession: CloudSyncSessionProviding {
    var currentUserID: String? { "sub-1" }
    func accessToken() async -> String? { "jwt" }
    var canRenewSession: Bool { true }
    func attestToken() async throws -> String? { nil }
}

/// La enumeración del backend: sirve sus páginas en orden y después una vacía, que agota la paginación.
@MainActor
private final class RelevoBackendSource: ReverseTombstoneSource {
    var pages: [PulledPage] = []
    private var index = 0
    func pullPage(since: Int64, limit: Int) async -> PullOutcome {
        if index < pages.count { defer { index += 1 }; return .page(pages[index]) }
        return .page(PulledPage(deltas: [], maxServerSeq: 0))
    }
}

/// Merkle coherente con la enumeración, lease confirmado y push que ecoa `applied` guardando lo que subió.
private final class RelevoHTTP: SyncHTTPSession, @unchecked Sendable {
    var merkleBody = Data()
    private let lock = NSLock()
    private var pushed: [[String: Any]] = []
    var pushedDeltas: [[String: Any]] { lock.withLock { pushed } }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let path = request.url?.path ?? ""
        let ok = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        if path.contains("sync/merkle") { return (merkleBody, ok) }
        if path.contains("account/migration") { return (Data("{\"ok\":true}".utf8), ok) }
        if path.contains("sync/pull") { return (Data("{\"deltas\":[],\"max_server_seq\":0}".utf8), ok) }
        if path.contains("sync/push") {
            var results: [[String: Any]] = []
            if let json = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any],
               let deltas = json["deltas"] as? [[String: Any]] {
                lock.withLock { pushed += deltas }
                for d in deltas {
                    results.append(["sync_id": d["sync_id"] as? String ?? "",
                                    "client_mutation_id": d["client_mutation_id"] as? String ?? "",
                                    "status": "applied"])
                }
            }
            return (try JSONSerialization.data(withJSONObject: ["results": results]), ok)
        }
        return (Data(), HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!)
    }
}

// MARK: - Escena

@Suite("Relevo · lo borrado aquí antes del relevo sale con su tombstone (opción B)", .serialized)
@MainActor
struct BorradoAntesDelRelevoTests {

    private let fixedNow = Date(timeIntervalSince1970: 1_700_000_000)
    private let workerURL = URL(string: "https://stub.yala.test")!

    private struct Escena {
        let dir: URL
        let context: ModelContext
        let engine: CloudSyncEngine
        let http: RelevoHTTP
        let source: RelevoBackendSource
        let executor: MigrationWorkExecutor
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "Relevo-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "Relevo-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "Relevo-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("Relevo-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// El backend del líder: filas VIVAS por tabla (la enumeración) y el Merkle con sus cuentas.
    private func escena(backend rows: [(table: String, id: UUID)]) throws -> Escena {
        let dir = try freshDir()
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        let http = RelevoHTTP()
        var counts: [String: Int] = [:]
        for row in rows { counts[row.table, default: 0] += 1 }
        var entities: [String: Any] = [:]
        for (table, count) in counts { entities[table] = ["count": count, "hash": "h"] }
        http.merkleBody = try JSONSerialization.data(withJSONObject: [
            "canon_version": "c1", "capability_set": "v1", "root": "r", "entities": entities,
        ])
        let source = RelevoBackendSource()
        source.pages = [PulledPage(deltas: rows.enumerated().map {
            PulledDelta(entityType: $0.element.table, syncID: $0.element.id, op: .upsert, fields: [:], fieldHlcs: [:],
                        hlc: "hlc", serverSeq: Int64($0.offset + 1), schemaVersion: 1, rawDelta: "{}")
        }, maxServerSeq: Int64(rows.count))]
        let token: () async -> String? = { "jwt" }
        let personalStoreURL = dir.appendingPathComponent("personal.sqlite")
        let ledgerURL = dir.appendingPathComponent("relay-identity-ledger.json")
        engine.relayIdentityLedgerURL = ledgerURL
        let executor = MigrationWorkExecutor(
            engine: engine,
            pushClient: SyncPushClient(baseURL: workerURL, tokenProvider: token, attestProvider: { nil }, urlSession: http),
            pullClient: SyncPullClient(baseURL: workerURL, tokenProvider: token, urlSession: http),
            merkleClient: SyncMerkleClient(baseURL: workerURL, tokenProvider: token, urlSession: http),
            accountClient: CloudAccountClient(baseURL: workerURL, urlSession: http),
            session: RelevoSession(), context: context,
            calendar: Calendar(identifier: .gregorian), now: { self.fixedNow },
            deviceID: "device-1", personalStoreURL: personalStoreURL,
            storageDefaults: makeIsolatedDefaults(prefix: "relevo.storage"),
            reverseTombstoneSource: source,
            relayIdentityLedgerURL: ledgerURL)
        return Escena(dir: dir, context: context, engine: engine, http: http, source: source, executor: executor)
    }

    /// Guarda como la importación del espejo de CloudKit: lo que BAJÓ del líder.
    private func saveAsImported(_ context: ModelContext) throws {
        context.author = "NSCloudKitMirroringDelegate.import"
        defer { context.author = nil }
        try context.save()
    }

    private func importAccount(_ id: UUID, _ name: String, in context: ModelContext) -> Account {
        let account = Account(name: name, currencyCode: "USD", colorHex: "#111111", iconName: "banknote", type: "cash")
        account.shortcutID = id
        context.insert(account)
        return account
    }

    private func importBudget(_ id: UUID, in context: ModelContext) -> Budget {
        let budget = Budget(currencyCode: "USD", limitAmount: 50, name: "del líder")
        budget.id = id
        context.insert(budget)
        return budget
    }

    private func tombstones(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>()).filter { $0.opRaw == SyncOutboxOp.tombstone.rawValue }
    }

    // MARK: - El caso del ticket

    /// La persona borró aquí una cuenta y un presupuesto que el líder ya había subido. El relevo los encuentra en el
    /// historial —borrado sin el autor del espejo— y encola su tombstone, con la identidad del backend, el tipo de clase y
    /// `reason = user`. La cuenta compartida que sigue aquí no sale.
    @Test("checkForwardLineage: una cuenta y un presupuesto borrados aquí antes del relevo salen con su tombstone")
    func borradoAqui_saleSuTombstone() async throws {
        let shared = UUID(), deletedAccount = UUID(), deletedBudget = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", deletedAccount), ("budgets", deletedBudget)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(deletedAccount, "Borrada", in: e.context)
        let budget = importBudget(deletedBudget, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        e.context.delete(budget)
        try e.context.save()                       // la persona: sin autor del espejo

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))

        let rows = try tombstones(e.context)
        #expect(Set(rows.map(\.syncID)) == [deletedAccount, deletedBudget])
        #expect(rows.first { $0.syncID == deletedAccount }?.entityType == SyncEntityType.account)
        #expect(rows.first { $0.syncID == deletedBudget }?.entityType == SyncEntityType.budget)
        #expect(rows.allSatisfy { $0.tombstoneReason == SyncTombstoneReason.user.rawValue })
        #expect(!rows.contains { $0.syncID == shared })
    }

    /// Y el tombstone VIAJA: la primera página de la subida empuja el outbox entero, también lo encolado en la identidad.
    @Test("el tombstone del relevo sube con la primera página de la subida")
    func borradoAqui_subeConLaPrimeraPagina() async throws {
        let shared = UUID(), deletedAccount = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", deletedAccount)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(deletedAccount, "Borrada", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        // La puerta del runner antes de cada página (`driveUpload`): sin el lease confirmado no sube nada.
        #expect(await e.executor.confirmMigrationLease() == .held)
        _ = await e.executor.uploadSnapshot(cursor: nil)

        let sent = e.http.pushedDeltas.filter { ($0["sync_id"] as? String) == deletedAccount.uuidString.lowercased() }
        #expect(sent.count == 1)
        #expect(sent.first?["op"] as? String == "tombstone")
        #expect(sent.first?["entity_type"] as? String == "accounts")
    }

    /// Un reintento del mismo relevo (kill antes de journalear la prueba) no encola un segundo tombstone de la misma fila.
    @Test("repetir checkForwardLineage no duplica el tombstone")
    func reintento_noDuplica() async throws {
        let shared = UUID(), deletedAccount = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", deletedAccount)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(deletedAccount, "Borrada", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        e.source.pages = [PulledPage(deltas: [
            PulledDelta(entityType: "accounts", syncID: shared, op: .upsert, fields: [:], fieldHlcs: [:], hlc: "hlc",
                        serverSeq: 1, schemaVersion: 1, rawDelta: "{}"),
            PulledDelta(entityType: "accounts", syncID: deletedAccount, op: .upsert, fields: [:], fieldHlcs: [:],
                        hlc: "hlc", serverSeq: 2, schemaVersion: 1, rawDelta: "{}"),
        ], maxServerSeq: 2)]
        let again = try escenaReusando(e)
        #expect(await again.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).filter { $0.syncID == deletedAccount }.count == 1)
    }

    /// Otro ejecutor sobre el MISMO store y backend (la pasada siguiente tras un kill).
    private func escenaReusando(_ e: Escena) throws -> MigrationWorkExecutor {
        let token: () async -> String? = { "jwt" }
        let source = RelevoBackendSource()
        source.pages = e.source.pages
        return MigrationWorkExecutor(
            engine: CloudSyncEngine(),
            pushClient: SyncPushClient(baseURL: workerURL, tokenProvider: token, attestProvider: { nil }, urlSession: e.http),
            pullClient: SyncPullClient(baseURL: workerURL, tokenProvider: token, urlSession: e.http),
            merkleClient: SyncMerkleClient(baseURL: workerURL, tokenProvider: token, urlSession: e.http),
            accountClient: CloudAccountClient(baseURL: workerURL, urlSession: e.http),
            session: RelevoSession(), context: e.context,
            calendar: Calendar(identifier: .gregorian), now: { self.fixedNow },
            deviceID: "device-1", personalStoreURL: e.dir.appendingPathComponent("personal.sqlite"),
            storageDefaults: makeIsolatedDefaults(prefix: "relevo.storage"),
            reverseTombstoneSource: source,
            relayIdentityLedgerURL: e.dir.appendingPathComponent("relay-identity-ledger.json"))
    }

    // MARK: - Controles que NO emiten

    /// Borrada por el ESPEJO (el borrado llegó de iCloud): no es un borrado de esta persona en este teléfono.
    @Test("control: una fila que borró el espejo no sale")
    func borradaPorElEspejo_noSale() async throws {
        let shared = UUID(), mirrored = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", mirrored)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(mirrored, "La borró iCloud", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try saveAsImported(e.context)

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Borrada por el MOTOR (aplicó lo que mandó el servidor): tampoco es un borrado de la persona.
    @Test("control: una fila que borró el motor no sale")
    func borradaPorElMotor_noSale() async throws {
        let shared = UUID(), engineDeleted = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", engineDeleted)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(engineDeleted, "La borró el motor", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        e.context.author = CloudSyncEngine.outboxSaveAuthor
        try e.context.save()
        e.context.author = nil

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Tabla SINTÉTICA (categorías): borrada aquí con testigo, pero fuera de la opción B.
    @Test("control: una categoría (tabla sintética) borrada aquí no sale")
    func sintetica_noSale() async throws {
        let shared = UUID(), category = UUID()
        let e = try escena(backend: [("accounts", shared), ("categories", category)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let cat = Category(name: "del líder", colorHex: "#ABCDEF", isIncome: false, isDefaultSeed: false)
        cat.syncID = category
        e.context.insert(cat)
        try saveAsImported(e.context)
        e.context.delete(cat)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// SIN testigo: la fila del backend nunca estuvo aquí (no hay borrado en el historial). Falla cerrado.
    @Test("control: una fila que falta sin su borrado en el historial no sale")
    func sinTestigo_noSale() async throws {
        let shared = UUID(), neverHere = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", neverHere)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        try saveAsImported(e.context)

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Historial ilegible: no sale nada y el relevo NO se para (sigue `.proven`, como antes del ticket).
    @Test("control: con el historial ilegible no sale nada y el relevo sigue")
    func historialIlegible_noSaleYSigue() async throws {
        let shared = UUID(), deletedAccount = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", deletedAccount)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(deletedAccount, "Borrada", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()
        e.executor._testInventoryFetchThrows = { step, _ in step == "relief-witnessed-deletes" }

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// El reloj lógico de este teléfono va un día por delante (la hora se adelantó y se corrigió). El relevo se da por
    /// probado aunque el encolado falle y no vuelve a mirar, así que una deriva que lanzara perdería el borrado para
    /// siempre. Con `sendLocal` sale igual, con un HLC por encima del reloj persistido.
    @Test("con el reloj lógico un día adelantado, el tombstone sale igual")
    func relojAdelantado_saleIgual() async throws {
        let shared = UUID(), deletedAccount = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", deletedAccount)])
        defer { discardTestStoreDirectory(e.dir) }
        let ahead = try HLC(physicalMs: Int64(fixedNow.timeIntervalSince1970 * 1000) + 86_400_000, counter: 0,
                            nodeID: NodeID(validating: "0123456789abcdef"))
        let cursor = SyncCursor()
        cursor.clockLatestHLC = ahead.description
        e.context.insert(cursor)
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(deletedAccount, "Borrada", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        let row = try #require(try tombstones(e.context).first { $0.syncID == deletedAccount })
        #expect(try HLC.parse(row.hlc).physicalMs >= ahead.physicalMs)
    }

    /// El encolado falla (los relojes por unidad no se dejan leer): no sale nada y el relevo sigue `.proven`.
    @Test("control: si el encolado falla, no sale nada y el relevo sigue")
    func encoladoFalla_noSaleYSigue() async throws {
        let shared = UUID(), deletedAccount = UUID()
        let e = try escena(backend: [("accounts", shared), ("accounts", deletedAccount)])
        defer { discardTestStoreDirectory(e.dir) }
        _ = importAccount(shared, "Compartida", in: e.context)
        let gone = importAccount(deletedAccount, "Borrada", in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()
        EntityApplyMap._testThrowOnFetchOf = ["SyncUnitClock"]
        defer { EntityApplyMap._testThrowOnFetchOf = [] }

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    // MARK: - El filtro de tablas, puro

    /// Solo las tablas de identidad propia; las sintéticas y los tipos de cambio nunca, aunque falten.
    @Test("reliefOwnIdentityMissing: solo cuenta las tablas de identidad propia")
    func filtroDeTablas() {
        let account = UUID(), category = UUID(), tx = UUID(), rate = UUID(), schedule = UUID()
        let missing = MigrationWorkExecutor.reliefOwnIdentityMissing(
            inventory: [],
            liveByTable: ["accounts": [account], "categories": [category], "tx_items": [tx],
                          "exchange_rates": [rate], "scheduled_payments": [schedule]])
        #expect(missing == ["accounts": [account], "scheduled_payments": [schedule]])
        #expect(Set(MigrationWorkExecutor.reliefOwnIdentityTables.keys).isDisjoint(with: LineageTwinKey.syntheticTables))
    }

    // MARK: - La función del motor

    /// `enqueueSnapshotTombstones`: un tombstone por identidad con su `reason`, y una segunda llamada no lo repite.
    @Test("enqueueSnapshotTombstones encola tombstones con su reason y no duplica")
    func motor_encolaYNoDuplica() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        let a = UUID(), b = UUID()
        let inputs = [SnapshotTombstoneInput(syncID: a, entityType: SyncEntityType.account, reason: .user),
                      SnapshotTombstoneInput(syncID: b, entityType: SyncEntityType.cashFlowPlan, reason: .cascade)]
        #expect(try engine.enqueueSnapshotTombstones(inputs, context: context, now: fixedNow) == 2)
        let rows = try tombstones(context)
        #expect(rows.count == 2)
        #expect(rows.first { $0.syncID == a }?.tombstoneReason == "user")
        #expect(rows.first { $0.syncID == b }?.tombstoneReason == "cascade")
        #expect(rows.allSatisfy { $0.fieldsJSON == "{}" && $0.author == CloudSyncEngine.outboxSaveAuthor })
        #expect(try engine.enqueueSnapshotTombstones(inputs, context: context, now: fixedNow) == 0)
        #expect(try tombstones(context).count == 2)
        #expect(try engine.enqueueSnapshotTombstones([], context: context, now: fixedNow) == 0)
    }
}
