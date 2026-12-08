//
//  CanarioFilasSinDuenoTests.swift
//  YalaTests
//
//  Decisión de Jürgen del 8-dic (punto 3, opción A; ticket `groups-outbox-rows-without-a-provable-owner-never-upload`).
//  Antes de decidir qué hacer con los cambios de grupo cuyo dueño no se puede probar, se mide cuántos teléfonos los tienen:
//  un canario que cuenta, justo después de `adoptOwnersForUnownedRows`, las filas de `GroupSyncOutbox` que siguen sin
//  dueño. Sin datos personales ni importes, y sin tocar «retener gana a reatribuir»: no sube nada.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Grupos 8-dic · canario de cambios de grupo sin dueño probado", .serialized)
@MainActor
struct CanarioFilasSinDuenoTests {

    private func makeContext() throws -> ModelContext {
        // Sin relaciones: el store en memoria no necesita disco (regla de `cloudKitDatabase: .none` explícito).
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Schema([GroupSyncOutbox.self]), configurations: config)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func row(owner: String?, schema: Int? = nil) -> GroupSyncOutbox {
        // El valor por defecto se lee aquí dentro: como argumento por defecto se evalúa fuera del actor principal.
        GroupSyncOutbox(syncID: UUID(), groupID: "zona", entityType: "SplitExpense", op: .upsert,
                        hlc: "hlc", fieldsJSON: "{}", author: "test",
                        schemaVersion: schema ?? CloudSyncSchemaVersions.groupSyncOutbox, ownerUserID: owner)
    }

    @Test("cuenta solo las filas sin dueño, de cualquier versión")
    func countsOnlyUnownedRows() throws {
        let context = try makeContext()
        #expect(try MetricsService.unownedGroupsOutboxRowCount(in: context) == 0)
        context.insert(row(owner: "sub-a"))
        context.insert(row(owner: nil))
        context.insert(row(owner: nil, schema: CloudSyncSchemaVersions.groupSyncOutboxBeforeOwners))
        context.insert(row(owner: "sub-b"))
        try context.save()
        #expect(try MetricsService.unownedGroupsOutboxRowCount(in: context) == 2)
    }

    @Test("el detalle es un tramo, nunca el número exacto ni nada de la fila")
    func bucketsTheCount() {
        #expect(MetricsService.unownedGroupsOutboxBucket(1) == "rows=1")
        #expect(MetricsService.unownedGroupsOutboxBucket(2) == "rows=2-5")
        #expect(MetricsService.unownedGroupsOutboxBucket(5) == "rows=2-5")
        #expect(MetricsService.unownedGroupsOutboxBucket(6) == "rows=6-20")
        #expect(MetricsService.unownedGroupsOutboxBucket(20) == "rows=6-20")
        #expect(MetricsService.unownedGroupsOutboxBucket(21) == "rows=21+")
        #expect(MetricsService.unownedGroupsOutboxBucket(400) == "rows=21+")
    }

    @Test("el drain cuenta justo después de buscar dueño, sin cambiar a quién se sube (cableado)")
    func drainCountsRightAfterAdoptingOwners() throws {
        let source = try String(contentsOfFile: sourcePath("Yala/Services/CloudSync/Groups/GroupsSyncClient.swift"),
                                encoding: .utf8)
        let lines = source.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let adopt = try #require(lines.firstIndex(of: "adoptOwnersForUnownedRows(context: context, log: signInLog)"),
                                 "el drain ya no busca dueño a las filas")
        #expect(lines[adopt + 1] == "MetricsService.groupsOutboxRowsWithoutProvenOwner(context: context)",
                "el canario no cuenta lo que queda sin dueño justo después de buscarlo")
        #expect(source.components(separatedBy: "groupsOutboxRowsWithoutProvenOwner(").count - 1 == 1)

        let metrics = try String(contentsOfFile: sourcePath("Yala/Services/Metrics/MetricsService.swift"), encoding: .utf8)
        #expect(metrics.contains("canaryOnce(.groupsOutboxRowsWithoutProvenOwner, key: \"drain\""),
                "sin dedupe, cada vuelta del drain mandaría otro evento")
        #expect(metrics.contains("guard count > 0 else { return }"), "mandaría un evento por cada teléfono sano")
    }

    private func sourcePath(_ relative: String) -> String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(relative).path
    }
}
