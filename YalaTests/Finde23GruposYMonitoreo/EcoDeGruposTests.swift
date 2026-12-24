//
//  EcoDeGruposTests.swift
//  YalaTests / Finde23GruposYMonitoreo
//
//  Lote 4 de 2.3 · card «Grupos: el eco de lo que el teléfono sube a un grupo podría recalcular la app otra vez».
//
//  Se MIDE con el canal real (`drainOnce` → `pushPending` → `pullUntilExhausted`) contra un servidor falso que hace lo que
//  el gateway: guarda lo que recibe con un `server_seq` por grupo y lo devuelve en el pull a quien pida `server_seq > since`,
//  sin filtrar por origen (`gateway/src/groups/routes.ts`, `/groups/pull`).
//
//  Medido antes del arreglo: el pull del ciclo siguiente a guardar un gasto de grupo trae su eco (el gasto y sus repartos),
//  `pullUntilExhausted` lo cuenta como deltas aplicados y llama a `onRemoteChangesApplied` —el `incrementDataVersion` de
//  producción—: con el del formulario, DOS recálculos por gasto guardado. Y el gasto del eco se volvía a puentear.
//
//  Se fija:
//   1. el eco de lo propio no avisa a la app ni se vuelve a puentear, y los datos y el cursor quedan como deben;
//   2. lo que llega de otro aparato sí avisa: un gasto nuevo y la edición de uno que ya está aquí, y esa edición se puentea;
//   3. una página que mezcla eco y cambio ajeno avisa una vez;
//   4. un eco cuyo reparto cambió en la misma página se vuelve a puentear;
//   5. un eco que el puente no atendió (sin movimiento enlazado, o con `bridgePending`) se vuelve a puentear;
//   6. qué ecos vuelven al puente y la precisión de las fechas, en lógica pura.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote 4 · el eco de Grupos no recalcula la app otra vez", .serialized)
@MainActor
struct EcoDeGruposTests {

    private let zone = "SplitGroup-ECO"
    private let me = "sub-eco"

    // MARK: - Servidor falso con la semántica del gateway

    /// `POST /groups/push` guarda cada delta con un `server_seq` creciente; `GET /groups/pull` devuelve los de
    /// `server_seq > cursors[grupo]`, todos los grupos en `memberships`. Sin filtro de origen, como el gateway.
    final class EchoGroupsServer: SyncHTTPSession, @unchecked Sendable {
        struct Stored { var delta: [String: Any]; let seq: Int64 }
        private(set) var stored: [Stored] = []
        private var seq: Int64 = 0
        let memberships: [String]
        private(set) var pushes = 0
        private(set) var pulls = 0

        init(memberships: [String]) { self.memberships = memberships }

        /// Lo que haría otro miembro: escribe en el servidor sin pasar por este teléfono.
        func inject(_ delta: [String: Any]) {
            seq += 1
            stored.append(Stored(delta: delta, seq: seq))
        }

        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            let url = try #require(request.url)
            let body: Data
            if url.path.hasSuffix("groups/push") {
                pushes += 1
                let json = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
                let deltas = json?["deltas"] as? [[String: Any]] ?? []
                var results: [[String: Any]] = []
                for delta in deltas {
                    inject(delta)
                    results.append([
                        "sync_id": delta["sync_id"] as? String ?? "",
                        "client_mutation_id": delta["client_mutation_id"] as? String ?? "",
                        "status": "applied",
                    ])
                }
                body = try JSONSerialization.data(withJSONObject: ["results": results])
            } else {
                pulls += 1
                let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first { $0.name == "cursors" }?.value ?? "{}"
                let cursors = (try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any]) ?? [:]
                var out: [[String: Any]] = []
                var outCursors: [String: Int64] = [:]
                for row in stored {
                    let group = row.delta["group_id"] as? String ?? ""
                    let since = (cursors[group] as? NSNumber)?.int64Value ?? 0
                    guard row.seq > since else { continue }
                    var delta = row.delta
                    delta.removeValue(forKey: "client_mutation_id")
                    delta["server_seq"] = row.seq
                    out.append(delta)
                    outCursors[group] = max(outCursors[group] ?? 0, row.seq)
                }
                body = try JSONSerialization.data(withJSONObject: [
                    "deltas": out, "cursors": outCursors, "memberships": memberships,
                ])
            }
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (body, response)
        }
    }

    final class Counter { var count = 0 }

    // MARK: - Infra

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("EcoGrupos-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration("EGR-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("EGR-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("EGR-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personal, groups, meta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func makeClient(_ server: EchoGroupsServer, bumps: Counter) -> GroupsSyncClient {
        let me = self.me
        return GroupsSyncClient(
            tokenProvider: { "jwt" }, urlSession: server,
            sessionCheck: { true },
            currentUserIDProvider: { me },
            signInLogProvider: { SessionSignInLog(entries: [.init(sub: me, at: .distantPast)]) },
            onRemoteChangesApplied: { bumps.count += 1 },
            onRemoteChanges: { _ in })
    }

    /// Aísla lo que el apply toca fuera de SwiftData. El puente se queda SIN contexto a propósito: así la intención que arma
    /// la página (`armBridgeIntent`) es el testigo de qué se habría puenteado, sin que un puente real la cumpla y la borre.
    private func isolateWorld() -> () -> Void {
        let previousDefaults = GroupsPendingBridgeIntent.defaults
        GroupsPendingBridgeIntent.defaults = makeIsolatedDefaults(prefix: "eco-grupos")
        GroupTransactionBridge.shared._testClearContext()
        return { GroupsPendingBridgeIntent.defaults = previousDefaults }
    }

    /// La hora fija de los gastos del fixture (30-nov-2026, 12:00 UTC, en un milisegundo exacto). Con el reloj, la fracción
    /// de milisegundo salía al azar y la prueba del eco caía 1 vez de cada ~100 (lote de pruebas inestables 2.3).
    nonisolated static let fixedInstant = Date(timeIntervalSince1970: 1_795_003_200.250)

    /// Un gasto de grupo con sus dos repartos, guardado como lo guarda el formulario (autor normal, el drain lo captura).
    @discardableResult
    private func saveGroupExpense(_ context: ModelContext, amount: Double = 40,
                                  at instant: Date = EcoDeGruposTests.fixedInstant) throws -> SplitExpense {
        if try context.fetchCount(FetchDescriptor<SplitGroup>()) == 0 {
            let group = SplitGroup(name: "Viaje")
            group.cloudKitZoneID = zone
            group.isBackendGroup = true
            context.insert(group)
        }
        let expense = SplitExpense(groupZoneID: zone, amount: amount, currencyCode: "PEN",
                                   expenseDescription: "Cena", paidByMemberID: me)
        expense.date = instant
        expense.createdAt = instant
        context.insert(expense)
        context.insert(SplitShare(expenseID: expense.id, memberID: me, amount: amount / 2, groupZoneID: zone))
        context.insert(SplitShare(expenseID: expense.id, memberID: "otro", amount: amount / 2, groupZoneID: zone))
        try context.save()
        return expense
    }

    /// Lo que deja el puente local al guardar el gasto (`GroupExpenseService` → `bridgeExpense`): un movimiento personal
    /// enlazado. Es lo que hace que el eco ya no necesite puente.
    private func bridgeLocally(_ expense: SplitExpense, _ context: ModelContext) throws {
        let account = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
        context.insert(account)
        let tx = TransactionItem(date: expense.date, amount: -expense.amount / 2, currencyCode: "PEN", account: account)
        tx.splitExpenseID = expense.id.uuidString
        context.insert(tx)
        try context.save()
    }

    /// El ciclo de subida del teléfono: captura lo guardado y lo sube.
    private func upload(_ client: GroupsSyncClient, _ context: ModelContext) async {
        client.drainOnce(context: context)
        _ = await client.pushPending(context: context)
    }

    private func cursor(_ client: GroupsSyncClient, _ context: ModelContext) throws -> [String: Int64] {
        let raw = try client.loadOrCreateCursor(context).groupCursorsJSON
        return try JSONDecoder().decode([String: Int64].self, from: Data(raw.utf8))
    }

    /// Lo que haría otro miembro al editar el importe de un gasto que ya está en el servidor.
    private func editedByAnotherDevice(_ server: EchoGroupsServer, expenseID: UUID, amount: Double) throws {
        let original = try #require(server.stored.last {
            ($0.delta["entity_type"] as? String) == GroupEntityEmissionMap.splitExpense.table
                && ($0.delta["sync_id"] as? String) == expenseID.uuidString.lowercased()
        })
        var delta = original.delta
        var fields = delta["fields"] as? [String: Any] ?? [:]
        fields["amount"] = String(amount)
        delta["fields"] = fields
        delta["hlc"] = "2026-11-28T20:00:00.000Z-0000-00000000000000ee"
        server.inject(delta)
    }

    private func pendingBridge() -> Set<UUID> { GroupsPendingBridgeIntent.pending.expenseIDs }

    // MARK: - (1) El eco de lo propio: se aplica, no avisa, no se vuelve a puentear

    @Test func echoOfAnOwnExpense_isApplied_butNeitherNotifiesNorBridgesAgain() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context)
        try bridgeLocally(expense, context)
        await upload(client, context)
        #expect(server.stored.count == 3, "el servidor falso no recibió el gasto y sus dos repartos")

        let outcome = await client.pullUntilExhausted(context: context)
        guard case .completed(_, let applied) = outcome else {
            Issue.record("el pull no terminó: \(outcome)"); return
        }
        // La medición: el eco BAJA (tres deltas aplicados), pero no avisa.
        #expect(applied == 3, "el servidor no devolvió el eco: la medición no mide nada")
        #expect(bumps.count == 0, "el eco de un gasto propio volvió a recalcular la app")
        #expect(!pendingBridge().contains(expense.id), "el eco volvió a puentear un gasto que no cambió")
        // El eco se sigue aplicando: el cursor avanza y los datos no cambian.
        #expect(try cursor(client, context)[zone] == 3)
        #expect(expense.amount == 40)
        #expect(try context.fetchCount(FetchDescriptor<SplitExpense>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<SplitShare>()) == 2)
    }

    /// Lote de pruebas inestables 2.3: la causa del rojo 1 de 4. Una hora local en el último 1 % de su milisegundo
    /// (aquí, 0,995 ms) viaja truncada; el eco baja con ese milisegundo y tiene que seguir siendo el eco.
    @Test(arguments: [0.000_995, 0.000_999_9, 0.000_5, 0.0])
    func echoOfAnOwnExpense_atTheEdgeOfAMillisecond_isStillTheEcho(fraction: Double) async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context, at: Self.fixedInstant.addingTimeInterval(fraction))
        try bridgeLocally(expense, context)
        await upload(client, context)
        let outcome = await client.pullUntilExhausted(context: context)
        guard case .completed(_, let applied) = outcome else {
            Issue.record("el pull no terminó: \(outcome)"); return
        }
        #expect(applied == 3, "el servidor no devolvió el eco: la medición no mide nada")
        #expect(bumps.count == 0, "el eco de un gasto propio volvió a recalcular la app (fracción \(fraction))")
        #expect(!pendingBridge().contains(expense.id), "el eco volvió a puentear un gasto que no cambió")
    }

    // MARK: - (2) Lo de otro aparato sí avisa, y la edición se puentea

    @Test func changesFromAnotherDevice_notify_andTheEditIsBridged() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context)
        try bridgeLocally(expense, context)
        await upload(client, context)
        _ = await client.pullUntilExhausted(context: context)   // el eco: sin aviso
        #expect(bumps.count == 0)

        // Otro miembro edita el importe.
        try editedByAnotherDevice(server, expenseID: expense.id, amount: 55)
        _ = await client.pullUntilExhausted(context: context)
        #expect(bumps.count == 1, "una edición ajena no avisó a la app")
        #expect(expense.amount == 55)
        #expect(pendingBridge().contains(expense.id), "la edición ajena no se puenteó")

        // Otro miembro crea un gasto nuevo (un teléfono vacío que lo baja entero lo hace igual).
        let other = UUID()
        server.inject([
            "entity_type": GroupEntityEmissionMap.splitExpense.table, "group_id": zone,
            "sync_id": other.uuidString.lowercased(), "op": "upsert",
            "fields": ["expense_description": "Taxi", "amount": "12", "currency_code": "PEN",
                       "paid_by_member_key": "otro", "split_type": "equal",
                       "date": "2026-11-28T15:00:00.000Z", "created_at": "2026-11-28T15:00:00.000Z"],
            "hlc": "2026-11-28T20:01:00.000Z-0000-00000000000000ee", "schema_version": 1,
        ])
        _ = await client.pullUntilExhausted(context: context)
        #expect(bumps.count == 2, "un gasto nuevo de otro miembro no avisó a la app")
    }

    // MARK: - (3) Página mixta: eco + cambio ajeno avisa una vez

    @Test func pageMixingEchoAndAForeignChange_notifiesOnce() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let first = try saveGroupExpense(context)
        try bridgeLocally(first, context)
        await upload(client, context)
        _ = await client.pullUntilExhausted(context: context)
        #expect(bumps.count == 0)
        try editedByAnotherDevice(server, expenseID: first.id, amount: 70)   // ajeno
        let second = try saveGroupExpense(context, amount: 10)               // propio, su eco baja en la misma página
        try bridgeLocally(second, context)
        await upload(client, context)

        let outcome = await client.pullUntilExhausted(context: context)
        #expect(bumps.count == 1, "avisos: \(bumps.count) · pull: \(outcome) · servidor: \(server.stored.count) filas")
    }

    // MARK: - (4) Eco con un reparto que cambió: el gasto se vuelve a puentear

    @Test func echoWhoseShareChangedInThePage_isBridgedAgain() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context)
        await upload(client, context)
        // Antes de bajar el eco, otro miembro cambia MI reparto (el gasto en sí, idéntico).
        let share = try #require(server.stored.last {
            ($0.delta["entity_type"] as? String) == GroupEntityEmissionMap.splitShare.table
        })
        var delta = share.delta
        var fields = delta["fields"] as? [String: Any] ?? [:]
        fields["amount"] = "33"
        delta["fields"] = fields
        delta["hlc"] = "2026-11-28T20:02:00.000Z-0000-00000000000000ee"
        server.inject(delta)

        _ = await client.pullUntilExhausted(context: context)
        #expect(bumps.count == 1)
        #expect(pendingBridge().contains(expense.id), "el reparto cambió y el gasto no se volvió a puentear")
    }

    /// Con dos ediciones a la vez pueden bajar solo los repartos, sin su gasto (YAL-740): el registro personal sigue al
    /// reparto. Y un reparto sin gasto aquí no pide un puente que no puede atenderse.
    @Test func changedShareWithoutItsExpenseInThePage_isBridgedAgain() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context)
        try bridgeLocally(expense, context)
        await upload(client, context)
        _ = await client.pullUntilExhausted(context: context)
        #expect(pendingBridge().isEmpty)

        let share = try #require(server.stored.last {
            ($0.delta["entity_type"] as? String) == GroupEntityEmissionMap.splitShare.table
        })
        var delta = share.delta
        var fields = delta["fields"] as? [String: Any] ?? [:]
        fields["amount"] = "33"
        delta["fields"] = fields
        delta["hlc"] = "2026-11-28T20:02:00.000Z-0000-00000000000000ee"
        server.inject(delta)
        let orphan = UUID()
        fields["expense_id"] = orphan.uuidString.lowercased()
        delta["fields"] = fields
        delta["sync_id"] = UUID().uuidString.lowercased()
        server.inject(delta)

        _ = await client.pullUntilExhausted(context: context)
        #expect(pendingBridge() == [expense.id])
    }

    // MARK: - (5) El eco que el puente no ha atendido vuelve al puente (revisor del gate)

    /// Escenario B del revisor: el puente no estaba listo al guardar y no dejó ninguna marca. El eco de la subida era lo que
    /// lo puenteaba en la misma sesión, y lo sigue siendo.
    @Test func echoOfAnExpenseNeverBridged_isBridgedAgain_andNotifies() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context)   // sin `bridgeLocally`: ningún movimiento enlazado
        await upload(client, context)
        _ = await client.pullUntilExhausted(context: context)
        #expect(pendingBridge().contains(expense.id), "el eco de un gasto sin puente no lo volvió a puentear")
        // Volver a puentear escribe movimientos personales: la app tiene que enterarse (revisor del gate, ronda 2).
        #expect(bumps.count == 1, "un eco que vuelve al puente no avisó a la app")
    }

    /// Escenario A del revisor: el puente local lanzó y dejó `bridgePending`. Tiene un movimiento enlazado a medias, así que
    /// la marca es lo único que lo distingue de uno ya atendido.
    @Test func echoOfAnExpenseWithAFailedLocalBridge_isBridgedAgain() async throws {
        let restore = isolateWorld(); defer { restore() }
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let server = EchoGroupsServer(memberships: [zone])
        let bumps = Counter()
        let client = makeClient(server, bumps: bumps)

        let expense = try saveGroupExpense(context)
        try bridgeLocally(expense, context)
        expense.bridgePending = true
        try context.save()
        await upload(client, context)
        _ = await client.pullUntilExhausted(context: context)
        #expect(pendingBridge().contains(expense.id), "el eco de un puente fallido no lo volvió a puentear")
        #expect(bumps.count == 1, "un eco que vuelve al puente no avisó a la app")
    }

    // MARK: - (6) Qué ecos vuelven al puente (lógica pura)

    @Test func addBackStillNeeded_returnsOnlyEchoesWithAChangedShareOrAPendingBridge() {
        let plain = UUID(), withShare = UUID(), pendingExpense = UUID(), pendingSettlement = UUID(), plainSettlement = UUID()
        var tally = GroupPageEchoTally()
        tally.unchangedExpenseIDs = [plain, withShare, pendingExpense]
        tally.unchangedSettlementIDs = [pendingSettlement, plainSettlement]
        tally.changedShareExpenseIDs = [withShare]
        var pending = GroupsPendingBridgeIntent.Pending()
        pending.expenseIDs = [pendingExpense]
        pending.settlementIDs = [pendingSettlement]

        var expenses: [UUID] = []
        var settlements: [UUID] = []
        #expect(tally.addBackStillNeeded(to: &expenses, settlements: &settlements, pending: pending))
        #expect(Set(expenses) == [withShare, pendingExpense])
        #expect(settlements == [pendingSettlement])

        // Sin atender por el puente: vuelve. Borrado en la misma página: no vuelve aunque lo pida otra regla.
        var e2: [UUID] = []
        var s2: [UUID] = []
        tally.addBackStillNeeded(to: &e2, settlements: &s2, pending: pending,
                                 unbridged: ([plain], [plainSettlement]), removedInPage: ([withShare], []))
        #expect(Set(e2) == [plain, pendingExpense])
        #expect(Set(s2) == [pendingSettlement, plainSettlement])

        // Idempotente: lo que ya estaba en la lista no se duplica, y no cuenta como devuelto.
        #expect(!tally.addBackStillNeeded(to: &expenses, settlements: &settlements, pending: pending))
        #expect(expenses.count == 2)
        #expect(settlements.count == 1)
    }

    /// Las fechas del wire llevan milisegundos: una fecha local con más precisión no hace «distinto» al eco.
    @Test func snapshot_comparesDatesAtWirePrecision() {
        let base = Date(timeIntervalSince1970: 1_795_000_000.123)
        let a = SplitExpense(groupZoneID: "z", amount: 1, currencyCode: "PEN", expenseDescription: "x", paidByMemberID: "m")
        let b = SplitExpense(groupZoneID: "z", amount: 1, currencyCode: "PEN", expenseDescription: "x", paidByMemberID: "m")
        a.date = base.addingTimeInterval(0.000_4); b.date = base
        a.createdAt = base; b.createdAt = base.addingTimeInterval(0.000_3)
        #expect(GroupExpenseEchoSnapshot(a) == GroupExpenseEchoSnapshot(b))
        // La fecha local con más de medio milisegundo contra la que bajó truncada por el wire (el caso que redondeando fallaba).
        let local = Date(timeIntervalSince1970: 1_795_000_000.123_8)
        let wire = Date(timeIntervalSince1970: Double(CanonicalTime.physicalMillis(from: local)) / 1000)
        a.date = local; b.date = wire
        #expect(GroupExpenseEchoSnapshot(a) == GroupExpenseEchoSnapshot(b))
        b.amount = 2
        #expect(GroupExpenseEchoSnapshot(a) != GroupExpenseEchoSnapshot(b))
    }

    /// Lote de pruebas inestables 2.3. La fecha que se compara es la que viaja: la local se trunca como al subir
    /// (`CanonicalTime.physicalMillis`), y la que bajó vuelve a su milisegundo aunque, leída como `Double`, quede un pelo por
    /// debajo (pasa en ~4 % de las fechas de 1975-2000 o de 2035-2045; medido sobre 30 millones).
    @Test func millis_isTheMillisecondThatTravels_bothWays() {
        // Local en el último 1 % del milisegundo: el margen de antes la subía al siguiente.
        for fraction in [0.000_99, 0.000_995, 0.000_999_9] {
            let local = Date(timeIntervalSince1970: 1_795_003_200.123 + fraction)
            #expect(GroupPageEchoTally.millis(local) == CanonicalTime.physicalMillis(from: local),
                    "fracción \(fraction): la comparación no usa el milisegundo que subió")
        }
        // Lo que baja: cada milisegundo vuelve a sí mismo, también donde la coma flotante lo deja por debajo.
        var cayeronDebajo = 0
        var noVuelven: [Int64] = []
        for start: Int64 in [189_302_400_000, 1_795_003_200_000, 2_082_758_400_000] {   // 1976, 2026, 2036
            for m in start..<(start + 20_000) {
                let bajada = Date(timeIntervalSince1970: Double(m) / 1000)
                if CanonicalTime.physicalMillis(from: bajada) != m { cayeronDebajo += 1 }
                if GroupPageEchoTally.millis(bajada) != m { noVuelven.append(m) }
            }
        }
        #expect(noVuelven.isEmpty, "\(noVuelven.count) fechas bajadas no vuelven a su milisegundo, p. ej. \(noVuelven.prefix(3))")
        #expect(cayeronDebajo > 0, "control: ninguna fecha cayó por debajo, el caso de la coma flotante no se ejerce")
    }
}
