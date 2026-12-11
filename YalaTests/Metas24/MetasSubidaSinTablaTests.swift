//
//  MetasSubidaSinTablaTests.swift
//  YalaTests
//
//  Metas 2.4 · la subida de la ida contra un Worker que aún no conoce `savings_goals` (nivel 16): las metas no suben,
//  se apuntan para la reemisión al subir de versión, y si no se pueden leer la página corta como avería local en vez
//  de darse por subida (`lectura-fallida-no-es-vacio`, revisor con checklist del 10-dic-2026).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

/// Contesta `applied` a cada delta del push.
private final class AplicaTodoStub: SyncHTTPSession, @unchecked Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        var results: [[String: Any]] = []
        let body = request.httpBody ?? Data()
        do {
            if let json = try JSONSerialization.jsonObject(with: body) as? [String: Any],
               let deltas = json["deltas"] as? [[String: Any]] {
                results = deltas.map {
                    ["sync_id": $0["sync_id"] as? String ?? "", "client_mutation_id": $0["client_mutation_id"] as? String ?? "",
                     "status": "applied"]
                }
            }
        } catch {
            Issue.record("Body del push ilegible: \(error)")
        }
        let data = try JSONSerialization.data(withJSONObject: ["results": results])
        let url = try #require(request.url)
        let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
        return (data, response)
    }
}

@Suite("Metas 2.4 · la subida con un Worker sin savings_goals", .serialized)
@MainActor
struct MetasSubidaSinTablaTests {

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personalCfg = ModelConfiguration(
            "MST-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groupsCfg = ModelConfiguration(
            "MST-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMetaCfg = ModelConfiguration(
            "MST-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema,
                                           configurations: personalCfg, groupsCfg, syncMetaCfg)
        return ModelContext(container)
    }

    private func uploader(_ context: ModelContext) throws -> MigrationSnapshotUploader {
        let push = SyncPushClient(baseURL: try #require(URL(string: "https://stub.yala.test")), tokenProvider: { "jwt" },
                                  urlSession: AplicaTodoStub(), pushChunkSize: 50)
        return MigrationSnapshotUploader(engine: CloudSyncEngine(), pushClient: push, context: context,
                                         calendar: Calendar(identifier: .gregorian),
                                         now: { Date(timeIntervalSince1970: 1_700_000_000) }, pageSize: 10,
                                         canRenewSession: { false }, leaseStillConfirmed: { true })
    }

    /// Recorre la pasada entera; devuelve el desenlace que la cortó (o `.completed`).
    private func recorrer(_ uploader: MigrationSnapshotUploader) async -> SnapshotStepOutcome {
        var cursor: String?
        for _ in 0..<100 {
            let outcome = await uploader.uploadPage(cursor: cursor)
            guard case let .pageConfirmed(next) = outcome else { return outcome }
            cursor = next
        }
        Issue.record("la pasada no terminó")
        return .transient
    }

    @Test func conElWorkerEn16_lasMetasNoSuben_seApuntan_yUnaLecturaFallidaCorta() async throws {
        let previous = SyncCapability.defaults
        SyncCapability.defaults = try #require(testDefaults(suiteName: "test.metasSubida.\(UUID().uuidString)"))
        defer { SyncCapability.defaults = previous }
        SyncCapability.defaults.set(16, forKey: SyncCapability.backendManifestVersionKey)
        #expect(SyncCapability.declaredLevel == 16, "control del escenario: el Worker no conoce la tabla")

        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MetasSubida-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let goal = SavingsGoal(name: "Viaje", targetAmount: 1_000)
        context.insert(goal)
        try context.save()

        let enferma = try uploader(context)
        enferma._testThrowOnInventoryFetchOf = ["SavingsGoal"]
        #expect(await recorrer(enferma) == .blocked(.localFailure),
                "sin poder apuntarlas, la pasada no se da por subida")
        #expect(SyncCapability.suppressedSavingsGoals.isEmpty)

        // Control: legible, la pasada cierra y la meta queda apuntada para la reemisión.
        #expect(await recorrer(try uploader(context)) == .completed)
        #expect(SyncCapability.suppressedSavingsGoals == [goal.id])
    }
}
