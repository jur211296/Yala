//
//  MedicionCicloNubeTests.swift
//  YalaTests / CloudSync
//
//  La medición de Tirones 2.3.1 · 2 (2026-12-05), no una red: corre solo con `YALA_MEDIR_CICLO=1` en el entorno del runner
//  (`TEST_RUNNER_YALA_MEDIR_CICLO=1 xcodebuild test …`). Escenario: el volumen de Jürgen (3.100 movimientos, ya subidos),
//  la nube contra un servidor que devuelve lo subido, y un ciclo con N cambios locales (100 por defecto,
//  `YALA_MEDIR_CAMBIOS`) seguido de un ciclo sin cambios. Un latido de 5 ms en el main actor cuenta cada hueco: tiempo en
//  que la app no respondía. Imprime `MEDICION-CICLO|…`. Las redes de verdad son `CicloNubePorLoteTests`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · 2 · medición del ciclo de la nube", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["YALA_MEDIR_CICLO"] == "1"))
@MainActor
struct MedicionCicloNubeTests {

    private let historial = Int(ProcessInfo.processInfo.environment["YALA_MEDIR_HISTORIAL"] ?? "") ?? 3_100
    private let cambios = Int(ProcessInfo.processInfo.environment["YALA_MEDIR_CAMBIOS"] ?? "") ?? 100

    @Test func cicloConCambios_yCicloVacio_bloqueoDelHiloPrincipal() async throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MedicionCiclo-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }

        let personal = ModelConfiguration("MC-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("p.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("MC-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("g.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("MC-Meta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("m.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personal, groups, meta)
        let context = ModelContext(container)
        context.autosaveEnabled = false

        let account = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
        context.insert(account)
        let base = Date(timeIntervalSince1970: 1_763_700_000)
        var txs: [TransactionItem] = []
        for i in 0..<historial {
            let tx = TransactionItem(date: base.addingTimeInterval(-Double(i) * 1_800), amount: -Double(i % 300 + 1),
                                     currencyCode: "PEN", account: account)
            context.insert(tx)
            txs.append(tx)
        }
        try context.save()

        let server = MedicionCicloServer()
        let runtime = CloudSyncRuntime(
            engine: CloudSyncEngine(),
            pushClient: SyncPushClient(baseURL: medicionCicloStubBaseURL, tokenProvider: { "jwt" },
                                       urlSession: server, canRenewSession: { true }),
            pullClient: SyncPullClient(baseURL: medicionCicloStubBaseURL, tokenProvider: { "jwt" },
                                       urlSession: server, canRenewSession: { true }),
            merkleClient: SyncMerkleClient(baseURL: medicionCicloStubBaseURL, tokenProvider: { "jwt" },
                                           urlSession: server),
            mirror: nil,
            coordinator: SyncQuiescenceCoordinator(icloudQuiescent: { true }, modeProvider: { .icloud }),
            session: MedicionCicloSession(),
            onRemoteChangesApplied: {}
        )
        // La subida inicial (miles de filas) no es lo que se mide: varios ciclos hasta vaciar la cola.
        for _ in 0..<12 { _ = await runtime.syncCycle(context: context) }
        let pendientes = try context.fetch(FetchDescriptor<SyncOutbox>()).count
        print("MEDICION-CICLO-PREPARADO|pendientes=\(pendientes)|relojes=\(try context.fetchCount(FetchDescriptor<SyncUnitClock>()))")

        for (nombre, editar) in [("con-cambios", cambios), ("sin-cambios", 0), ("con-cambios-2", cambios)] {
            try await Task.sleep(for: .seconds(1))
            if editar > 0 {
                for (i, tx) in txs.prefix(editar).enumerated() { tx.amount = -Double(1_000 + i) - Double(nombre.count) }
                try context.save()
            }
            var gaps: [Double] = []
            let heart = Task { @MainActor in
                var last = ContinuousClock.now
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(5)) } catch { break }
                    let now = ContinuousClock.now
                    let gap = (now - last).milliseconds - 5
                    if gap > 5 { gaps.append(gap) }
                    last = now
                }
            }
            try await Task.sleep(for: .milliseconds(50))
            let t0 = ContinuousClock.now
            _ = await runtime.syncCycle(context: context)
            let total = (ContinuousClock.now - t0).milliseconds
            try await Task.sleep(for: .milliseconds(50))
            heart.cancel()
            _ = await heart.value
            let quedan = try context.fetch(FetchDescriptor<SyncOutbox>()).count
            print(String(format: "MEDICION-CICLO|escenario=%@|historial=%d|cambios=%d|ciclo_ms=%.0f|bloqueo_max_ms=%.0f|bloqueo_total_ms=%.0f|huecos_mas_50ms=%d|outbox_tras=%d|huecos=%@",
                         nombre, historial, editar, total, gaps.max() ?? 0, gaps.reduce(0, +),
                         gaps.filter { $0 > 50 }.count, quedan,
                         gaps.sorted(by: >).prefix(8).map { String(format: "%.0f", $0) }.joined(separator: ",")))
        }
    }
}

private extension Duration {
    var milliseconds: Double {
        let (s, atto) = components
        return Double(s) * 1_000 + Double(atto) / 1e15
    }
}

/// El gateway mínimo: devuelve en el pull lo que recibió en el push (ver `EcoDelGuardadoTests.EchoServer`).
private final class MedicionCicloServer: SyncHTTPSession, @unchecked Sendable {
    private var rows: [String: (seq: Int, delta: [String: Any])] = [:]
    private var nextSeq = 1

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let (url, response) = try medicionCicloStubResponse(for: request)
        let path = url.path
        if path.hasSuffix("sync/push") {
            var results: [String] = []
            if let body = request.httpBody,
               let json = try JSONSerialization.jsonObject(with: body) as? [String: Any],
               let deltas = json["deltas"] as? [[String: Any]] {
                for delta in deltas {
                    guard let table = delta["entity_type"] as? String, let sid = delta["sync_id"] as? String,
                          let cmid = delta["client_mutation_id"] as? String else { continue }
                    var kept = delta
                    kept.removeValue(forKey: "client_mutation_id")
                    rows["\(table)|\(sid.lowercased())"] = (nextSeq, kept)
                    nextSeq += 1
                    results.append("{\"sync_id\":\"\(sid)\",\"client_mutation_id\":\"\(cmid)\",\"status\":\"applied\"}")
                }
            }
            return (Data("{\"results\":[\(results.joined(separator: ","))]}".utf8), response)
        }
        if path.hasSuffix("sync/pull") {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let since = items.first { $0.name == "since" }?.value.flatMap { Int($0) } ?? 0
            let limit = items.first { $0.name == "limit" }?.value.flatMap { Int($0) } ?? 500
            let page = rows.values.filter { $0.seq > since }.sorted { $0.seq < $1.seq }.prefix(limit)
            let deltas: [[String: Any]] = page.map { row in
                var d = row.delta
                d["server_seq"] = row.seq
                if d["schema_version"] == nil { d["schema_version"] = 1 }
                if d["fields"] == nil { d["fields"] = [String: Any]() }
                if d["field_hlcs"] == nil { d["field_hlcs"] = [String: String]() }
                return d
            }
            let body: [String: Any] = ["deltas": deltas, "max_server_seq": page.last?.seq ?? since]
            return (try JSONSerialization.data(withJSONObject: body), response)
        }
        return (Data(#"{"deltas":[],"max_server_seq":0}"#.utf8), response)
    }
}

@MainActor
private final class MedicionCicloSession: CloudSyncSessionProviding {
    var currentUserID: String? { "u1" }
    func accessToken() async -> String? { "jwt" }
    var canRenewSession: Bool { true }
    func attestToken() async throws -> String? { nil }
}

/// Respuesta 200 del stub, sin `!`: una petición sin URL no la manda ningún cliente, y si llega, el test cae.
private func medicionCicloStubResponse(for request: URLRequest) throws -> (URL, HTTPURLResponse) {
    guard let url = request.url,
          let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
        throw URLError(.badURL)
    }
    return (url, response)
}

/// La base de los clientes del test; nunca se resuelve contra la red.
private let medicionCicloStubBaseURL = URL(fileURLWithPath: "/stub-gateway")
