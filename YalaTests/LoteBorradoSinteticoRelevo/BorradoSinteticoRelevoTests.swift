//
//  BorradoSinteticoRelevoTests.swift
//  YalaTests / LoteBorradoSinteticoRelevo
//
//  Ticket `row-deleted-during-the-relief-wait-comes-back-after-the-relief`, opción C de Jürgen (2026-12-09): lo que el
//  líder subió y ESTE teléfono borró antes del relevo sale del servidor también en las tablas de identidad SINTÉTICA
//  (movimientos, borradores, categorías semilla, favoritos y comercios), solo con testigo exacto —el `syncID` conservado
//  del borrado es el de la fila del servidor— y solo si la clave de linaje de esa fila es única en el servidor y no la
//  lleva ninguna fila viva de aquí.
//
//  Escena: el líder callado subió una cuenta y filas sintéticas; aquí llegaron por el espejo con su identidad y la persona
//  borró algunas. El relevo prueba el linaje (`checkForwardLineage` → `.proven`) y encola los tombstones. Tres stores en
//  disco: el historial es por CONTAINER. Dobles propios: los de los otros ficheros son `private`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - Dobles

@MainActor
private final class SinteticoSession: CloudSyncSessionProviding {
    var currentUserID: String? { "sub-1" }
    func accessToken() async -> String? { "jwt" }
    var canRenewSession: Bool { true }
    func attestToken() async throws -> String? { nil }
}

/// La enumeración del backend: sirve sus páginas y después una vacía, que agota la paginación. Una pregunta desde el
/// cursor 0 vuelve a empezar: así un reintento del relevo enumera otra vez lo mismo.
@MainActor
private final class SinteticoBackendSource: ReverseTombstoneSource {
    var pages: [PulledPage] = []
    private var index = 0
    func pullPage(since: Int64, limit: Int) async -> PullOutcome {
        if since == 0 { index = 0 }
        if index < pages.count { defer { index += 1 }; return .page(pages[index]) }
        return .page(PulledPage(deltas: [], maxServerSeq: 0))
    }
}

/// Merkle coherente con la enumeración y lease confirmado.
private final class SinteticoHTTP: SyncHTTPSession, @unchecked Sendable {
    var merkleBody = Data()
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let path = request.url?.path ?? ""
        let ok = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        if path.contains("sync/merkle") { return (merkleBody, ok) }
        if path.contains("account/migration") { return (Data("{\"ok\":true}".utf8), ok) }
        if path.contains("sync/pull") { return (Data("{\"deltas\":[],\"max_server_seq\":0}".utf8), ok) }
        return (Data(), HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!)
    }
}

// MARK: - Escena

@Suite("Relevo · lo borrado aquí en tablas sintéticas sale con su tombstone (opción C)", .serialized)
@MainActor
struct BorradoSinteticoRelevoTests {

    private let fixedNow = Date(timeIntervalSince1970: 1_700_000_000)
    private let workerURL = URL(string: "https://stub.yala.test")!

    private struct Escena {
        let dir: URL
        let context: ModelContext
        let executor: MigrationWorkExecutor
    }

    private struct Fila {
        let table: String
        let id: UUID
        var fields: [String: WireValue] = [:]
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "Sintetico-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "Sintetico-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "Sintetico-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func escena(backend rows: [Fila]) throws -> Escena {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("Sintetico-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let context = try makeContext(dir)
        let engine = CloudSyncEngine()
        let http = SinteticoHTTP()
        var counts: [String: Int] = [:]
        for row in rows { counts[row.table, default: 0] += 1 }
        var entities: [String: Any] = [:]
        for (table, count) in counts { entities[table] = ["count": count, "hash": "h"] }
        http.merkleBody = try JSONSerialization.data(withJSONObject: [
            "canon_version": "c1", "capability_set": "v1", "root": "r", "entities": entities,
        ])
        let source = SinteticoBackendSource()
        source.pages = [PulledPage(deltas: rows.enumerated().map {
            PulledDelta(entityType: $0.element.table, syncID: $0.element.id, op: .upsert, fields: $0.element.fields,
                        fieldHlcs: [:], hlc: "hlc", serverSeq: Int64($0.offset + 1), schemaVersion: 1, rawDelta: "{}")
        }, maxServerSeq: Int64(rows.count))]
        let token: () async -> String? = { "jwt" }
        let ledgerURL = dir.appendingPathComponent("relay-identity-ledger.json")
        engine.relayIdentityLedgerURL = ledgerURL
        let executor = MigrationWorkExecutor(
            engine: engine,
            pushClient: SyncPushClient(baseURL: workerURL, tokenProvider: token, attestProvider: { nil }, urlSession: http),
            pullClient: SyncPullClient(baseURL: workerURL, tokenProvider: token, urlSession: http),
            merkleClient: SyncMerkleClient(baseURL: workerURL, tokenProvider: token, urlSession: http),
            accountClient: CloudAccountClient(baseURL: workerURL, urlSession: http),
            session: SinteticoSession(), context: context,
            calendar: Calendar(identifier: .gregorian), now: { self.fixedNow },
            deviceID: "device-1", personalStoreURL: dir.appendingPathComponent("personal.sqlite"),
            storageDefaults: makeIsolatedDefaults(prefix: "sintetico.storage"),
            reverseTombstoneSource: source,
            relayIdentityLedgerURL: ledgerURL)
        return Escena(dir: dir, context: context, executor: executor)
    }

    // MARK: Filas del backend con su clave de linaje

    private static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private func created(_ table: String, _ id: UUID, _ date: Date) -> Fila {
        Fila(table: table, id: id, fields: ["created_at": .string(Self.iso(date))])
    }

    private func seedCategory(_ id: UUID, icon: String) -> Fila {
        Fila(table: "categories", id: id, fields: [
            "is_default_seed": .bool(true), "icon_name": .string(icon), "color_hex": .string("#111111"),
            "is_income": .bool(false),
        ])
    }

    private func merchant(_ id: UUID, _ canonical: String) -> Fila {
        Fila(table: "merchant_memory", id: id, fields: ["merchant_canonical": .string(canonical)])
    }

    // MARK: Filas de aquí

    /// Guarda como la importación del espejo de CloudKit: lo que BAJÓ del líder.
    private func saveAsImported(_ context: ModelContext) throws {
        context.author = "NSCloudKitMirroringDelegate.import"
        defer { context.author = nil }
        try context.save()
    }

    private func importAccount(_ id: UUID, in context: ModelContext) {
        let account = Account(name: "Compartida", currencyCode: "USD", colorHex: "#111111", iconName: "banknote",
                              type: "cash")
        account.shortcutID = id
        context.insert(account)
    }

    private func importTx(_ id: UUID?, _ date: Date, in context: ModelContext) -> TransactionItem {
        let tx = TransactionItem(date: date, amount: 10, currencyCode: "USD")
        tx.createdAt = date
        tx.syncID = id
        context.insert(tx)
        return tx
    }

    private func tombstones(_ context: ModelContext) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>()).filter { $0.opRaw == SyncOutboxOp.tombstone.rawValue }
    }

    private let t1 = Date(timeIntervalSince1970: 1_699_000_000.123)
    private let t2 = Date(timeIntervalSince1970: 1_699_000_100.456)
    private let t3 = Date(timeIntervalSince1970: 1_699_000_200.789)

    // MARK: - El caso del ticket

    /// La persona borró aquí un movimiento, un borrador, una categoría semilla, un favorito y un comercio que el líder ya
    /// había subido y que le llegaron con su identidad. Los cinco salen con su tombstone y su tipo; la cuenta compartida no.
    @Test("los cinco tipos sintéticos borrados aquí antes del relevo salen con su tombstone")
    func cincoSinteticas_salen() async throws {
        let shared = UUID(), tx = UUID(), draft = UUID(), cat = UUID(), fav = UUID(), memo = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared), created("tx_items", tx, t1), created("inbox_drafts", draft, t2),
            seedCategory(cat, icon: "cart"), created("favorite_payments", fav, t3), merchant(memo, "starbucks"),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let localTx = importTx(tx, t1, in: e.context)
        let localDraft = InboxDraft(note: "del líder")
        localDraft.createdAt = t2
        localDraft.syncID = draft
        e.context.insert(localDraft)
        let localCat = Category(name: "Compras", colorHex: "#111111", isIncome: false, isDefaultSeed: true, iconName: "cart")
        localCat.syncID = cat
        e.context.insert(localCat)
        let localFav = FavoritePayment(name: "Café")
        localFav.createdAt = t3
        localFav.syncID = fav
        e.context.insert(localFav)
        let localMemo = MerchantMemory(merchantCanonical: "starbucks")
        localMemo.syncID = memo
        e.context.insert(localMemo)
        try saveAsImported(e.context)
        for model in [localTx, localDraft, localCat, localFav, localMemo] as [any PersistentModel] {
            e.context.delete(model)
        }
        try e.context.save()                       // la persona: sin autor del espejo

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))

        let rows = try tombstones(e.context)
        #expect(Set(rows.map(\.syncID)) == [tx, draft, cat, fav, memo])
        let types = Dictionary(uniqueKeysWithValues: rows.map { ($0.syncID, $0.entityType) })
        #expect(types[tx] == SyncEntityType.transactionItem)
        #expect(types[draft] == SyncEntityType.inboxDraft)
        #expect(types[cat] == SyncEntityType.category)
        #expect(types[fav] == SyncEntityType.favoritePayment)
        #expect(types[memo] == SyncEntityType.merchantMemory)
    }

    /// Un reintento (el relevo vuelve a pasar tras un kill) no duplica el tombstone.
    @Test("repetir checkForwardLineage no duplica el tombstone de un movimiento")
    func reintento_noDuplica() async throws {
        let shared = UUID(), tx = UUID()
        let e = try escena(backend: [Fila(table: "accounts", id: shared), created("tx_items", tx, t1)])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let gone = importTx(tx, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).map(\.syncID) == [tx])
    }

    // MARK: - Controles que NO emiten

    /// Borrado por el ESPEJO: el borrado llegó de iCloud, no lo hizo la persona aquí.
    @Test("control: un movimiento que borró el espejo no sale")
    func borradoPorElEspejo_noSale() async throws {
        let shared = UUID(), tx = UUID()
        let e = try escena(backend: [Fila(table: "accounts", id: shared), created("tx_items", tx, t1)])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let gone = importTx(tx, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try saveAsImported(e.context)

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Borrado por el MOTOR (aplicó lo que mandó el servidor).
    @Test("control: un movimiento que borró el motor no sale")
    func borradoPorElMotor_noSale() async throws {
        let shared = UUID(), tx = UUID()
        let e = try escena(backend: [Fila(table: "accounts", id: shared), created("tx_items", tx, t1)])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let gone = importTx(tx, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        e.context.author = CloudSyncEngine.outboxSaveAuthor
        try e.context.save()
        e.context.author = nil

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// SIN testigo: el movimiento del servidor nunca estuvo aquí. Falla cerrado.
    @Test("control: un movimiento que falta sin su borrado en el historial no sale")
    func sinTestigo_noSale() async throws {
        let shared = UUID(), neverHere = UUID()
        let e = try escena(backend: [Fila(table: "accounts", id: shared), created("tx_items", neverHere, t1)])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        try saveAsImported(e.context)

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// El borrado se hizo antes de que llegara la identidad: el tombstone del historial lleva `syncID` nulo y la clave no
    /// se conserva al borrar. No hay nada con qué casar: no sale (el residual medido de la opción C).
    @Test("control: un movimiento borrado sin identidad no sale")
    func borradoSinIdentidad_noSale() async throws {
        let shared = UUID(), tx = UUID()
        let e = try escena(backend: [Fila(table: "accounts", id: shared), created("tx_items", tx, t1)])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let gone = importTx(nil, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Clave repetida en el servidor: dos movimientos del líder con el mismo milisegundo (una importación). Aunque el
    /// borrado de uno tiene testigo exacto, la clave no es única y no sale. La gemela no llegó aquí: si estuviera viva, el
    /// filtro de la fila viva local la cubriría y el caso no probaría la unicidad (medido con el mutante).
    @Test("control: con la clave repetida en el servidor no sale el movimiento borrado")
    func claveRepetidaEnElServidor_noSale() async throws {
        let shared = UUID(), gone = UUID(), twin = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared), created("tx_items", gone, t1), created("tx_items", twin, t1),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let deleted = importTx(gone, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(deleted)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Clave repetida entre los borrados: la persona borró aquí los dos movimientos del mismo milisegundo. Cada borrado
    /// casa con una fila distinta del servidor, así que dos borrados con la misma clave son dos filas del servidor con esa
    /// clave: ninguno sale.
    @Test("control: dos borrados con la misma clave no salen")
    func claveRepetidaEntreLosBorrados_noSale() async throws {
        let shared = UUID(), a = UUID(), b = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared), created("tx_items", a, t1), created("tx_items", b, t1),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let first = importTx(a, t1, in: e.context)
        let second = importTx(b, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(first)
        e.context.delete(second)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Una fila VIVA de aquí lleva la misma clave (aquí con la identidad de otra fila del servidor): puede ser la misma con
    /// otra identidad, y el borrado ya no prueba que la persona la quitara. No sale.
    @Test("control: con una fila viva de aquí con la misma clave no sale")
    func filaVivaLocalConLaMismaClave_noSale() async throws {
        let shared = UUID(), gone = UUID(), other = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared), created("tx_items", gone, t1), created("tx_items", other, t2),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let deleted = importTx(gone, t1, in: e.context)
        _ = importTx(other, t1, in: e.context)      // viva aquí, con la clave del borrado
        try saveAsImported(e.context)
        e.context.delete(deleted)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 2))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Una fila del servidor de la misma tabla con la clave ilegible podría repetir cualquier clave: apaga la tabla entera.
    @Test("control: una fila ilegible en la tabla del servidor apaga la opción C en esa tabla")
    func filaIlegibleEnLaTabla_noSale() async throws {
        let shared = UUID(), gone = UUID(), unreadable = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared), created("tx_items", gone, t1), Fila(table: "tx_items", id: unreadable),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let deleted = importTx(gone, t1, in: e.context)
        _ = importTx(unreadable, t2, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(deleted)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 2))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Una categoría del USUARIO no tiene clave por diseño (el nombre se renombra): borrada aquí con testigo exacto, no sale.
    @Test("control: una categoría del usuario borrada aquí no sale")
    func categoriaDelUsuario_noSale() async throws {
        let shared = UUID(), cat = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared),
            Fila(table: "categories", id: cat, fields: ["is_default_seed": .bool(false)]),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let local = Category(name: "Gym", colorHex: "#ABCDEF", isIncome: false, isDefaultSeed: false)
        local.syncID = cat
        e.context.insert(local)
        try saveAsImported(e.context)
        e.context.delete(local)
        try e.context.save()

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Con el historial ilegible no sale nada, y el relevo sigue probado.
    @Test("control: con el historial ilegible no sale nada y el relevo sigue")
    func historialIlegible_noSale() async throws {
        let shared = UUID(), tx = UUID()
        let e = try escena(backend: [Fila(table: "accounts", id: shared), created("tx_items", tx, t1)])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        let gone = importTx(tx, t1, in: e.context)
        try saveAsImported(e.context)
        e.context.delete(gone)
        try e.context.save()
        e.executor._testInventoryFetchThrows = { step, _ in step == "relief-witnessed-deletes" }

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).isEmpty)
    }

    /// Con las filas de aquí ilegibles no se puede descartar una gemela: el movimiento no sale, pero la cuenta borrada
    /// (identidad propia, opción B) sí, y el relevo sigue.
    @Test("control: con las filas de aquí ilegibles no sale el movimiento, pero sí la cuenta")
    func filasLocalesIlegibles_soloSaleLaPropia() async throws {
        let shared = UUID(), account = UUID(), tx = UUID()
        let e = try escena(backend: [
            Fila(table: "accounts", id: shared), Fila(table: "accounts", id: account), created("tx_items", tx, t1),
        ])
        defer { discardTestStoreDirectory(e.dir) }
        importAccount(shared, in: e.context)
        importAccount(account, in: e.context)
        let gone = importTx(tx, t1, in: e.context)
        try saveAsImported(e.context)
        let accountRow = try #require(try e.context.fetch(FetchDescriptor<Account>()).first { $0.shortcutID == account })
        e.context.delete(gone)
        e.context.delete(accountRow)
        try e.context.save()
        e.executor._testInventoryFetchThrows = { step, _ in step == "relief-synthetic-local-keys" }

        #expect(await e.executor.checkForwardLineage() == .proven(sharedRows: 1))
        #expect(try tombstones(e.context).map(\.syncID) == [account])
    }

    // MARK: - Lógica pura

    @Test("reliefSyntheticMissing: solo cuenta las cinco tablas sintéticas con clave")
    func syntheticMissing_soloLasCinco() {
        let tx = UUID(), draft = UUID(), cat = UUID(), fav = UUID(), memo = UUID(), rate = UUID(), account = UUID()
        let missing = MigrationWorkExecutor.reliefSyntheticMissing(
            inventory: [],
            liveByTable: ["tx_items": [tx], "inbox_drafts": [draft], "categories": [cat], "favorite_payments": [fav],
                          "merchant_memory": [memo], "exchange_rates": [rate], "accounts": [account]])
        #expect(missing == ["tx_items": [tx], "inbox_drafts": [draft], "categories": [cat], "favorite_payments": [fav],
                            "merchant_memory": [memo]])
    }

    @Test("reliefSyntheticEligible: clave única y legible, sin gemela viva aquí")
    func syntheticEligible_tabla() {
        let gone = UUID(), dup1 = UUID(), dup2 = UUID(), userCat = UUID(), seed = UUID()
        let live: [String: Set<UUID>] = ["tx_items": [gone, dup1, dup2], "categories": [userCat, seed]]
        let keys: [UUID: String] = [gone: "t:1", dup1: "t:2", dup2: "t:2", seed: "seed:cart|#1|false"]
        let missing: [String: Set<UUID>] = ["tx_items": [gone, dup1], "categories": [seed, userCat]]
        // La categoría del usuario no tiene clave por diseño: no apaga la tabla, pero tampoco sale.
        let out = MigrationWorkExecutor.reliefSyntheticEligible(
            missing: missing, liveByTable: live, liveKeys: keys, liveKeylessByDesign: [userCat], localKeys: [:])
        #expect(out == ["tx_items": [gone], "categories": [seed]])
        // Sin marcarla como «sin clave por diseño», la categoría del usuario es ilegible y apaga su tabla.
        let unreadable = MigrationWorkExecutor.reliefSyntheticEligible(
            missing: missing, liveByTable: live, liveKeys: keys, liveKeylessByDesign: [], localKeys: [:])
        #expect(unreadable == ["tx_items": [gone]])
        // Una fila viva aquí con la clave la deja fuera.
        let twinHere = MigrationWorkExecutor.reliefSyntheticEligible(
            missing: missing, liveByTable: live, liveKeys: keys, liveKeylessByDesign: [userCat],
            localKeys: ["tx_items": ["t:1"]])
        #expect(twinHere == ["categories": [seed]])
    }

    @Test("backendKeylessByDesign: solo la categoría del usuario legible")
    func keylessByDesign() {
        #expect(LineageTwinKey.backendKeylessByDesign(table: "categories", fields: ["is_default_seed": .bool(false)]))
        #expect(!LineageTwinKey.backendKeylessByDesign(table: "categories", fields: ["is_default_seed": .bool(true)]))
        #expect(!LineageTwinKey.backendKeylessByDesign(table: "categories", fields: [:]))
        #expect(!LineageTwinKey.backendKeylessByDesign(table: "tx_items", fields: ["is_default_seed": .bool(false)]))
    }
}
