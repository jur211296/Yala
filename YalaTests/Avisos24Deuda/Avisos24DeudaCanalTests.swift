//
//  Avisos24DeudaCanalTests.swift
//  YalaTests / Avisos24Deuda
//
//  Notificaciones 2.4, parte 3 (g43_01, manifest v5): cuándo se editó un gasto y cuándo se registró una liquidación
//  viajan por el canal de Grupos. Lo que se fija aquí es el criterio «un teléfono con la versión anterior sigue
//  sincronizando sin errores» visto desde el teléfono NUEVO:
//   · las columnas son de la v5: contra un Worker v4 no viajan ni se hashean;
//   · con la key, manda el servidor, también su NULL (una fila de antes de la columna);
//   · sin la key (Worker o nivel anteriores), lo local se queda; y una liquidación NACIDA en el pull sin la key queda en
//     nil, no con la hora del pull: tras una restauración todas las deudas parecerían recién movidas.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Avisos 2.4 · deuda · las fechas del sistema viajan por el canal de Grupos (g43_01)", .serialized)
@MainActor
struct Avisos24DeudaCanalTests {

    private let zone = "SplitGroup-Reloj"
    private let hlc = "2026-12-09T12:00:00.000Z-0000-00000000000000ab"
    private let me = "MEMBER-JURGEN"
    private let ana = "MEMBER-ANA"
    private let stamp = "2026-12-09T10:30:00.000Z"

    private func freshDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("Avisos24DeudaCanal-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "A24D-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "A24D-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "A24D-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func delta(_ table: String, id: UUID, seq: Int64, fields: [String: WireValue]) -> GroupPulledDelta {
        GroupPulledDelta(entityType: table, groupID: zone, rawSyncID: id.uuidString, syncID: id, op: .upsert,
                         fields: fields, fieldHlcs: [:], hlc: hlc, serverSeq: seq, schemaVersion: 1)
    }

    private func apply(_ d: GroupPulledDelta, client: GroupsSyncClient, context: ModelContext) throws {
        let cursor = try client.loadOrCreateCursor(context)
        let page = GroupPulledPage(deltas: [d], cursors: [zone: d.serverSeq], memberships: [zone])
        #expect(client.applyPulledPage(page, cursor: cursor, context: context))
    }

    private func expenseFields(editedAt: WireValue?) -> [String: WireValue] {
        var f: [String: WireValue] = [
            "expense_description": .string("Cena"), "amount": .string("50.0000"), "currency_code": .string("PEN"),
            "date": .string("2026-10-01T20:00:00.000Z"), "created_at": .string("2026-10-01T20:00:00.000Z"),
            "paid_by_member_key": .string(ana), "split_type": .string("equal"), "is_settled": .bool(false),
        ]
        if let editedAt { f["edited_at"] = editedAt }
        return f
    }

    private func settlementFields(recordedAt: WireValue?) -> [String: WireValue] {
        var f: [String: WireValue] = [
            "from_member_key": .string(me), "to_member_key": .string(ana), "amount": .string("10.0000"),
            "currency_code": .string("PEN"), "date": .string("2026-10-25T20:00:00.000Z"), "is_confirmed": .bool(true),
        ]
        if let recordedAt { f["recorded_at"] = recordedAt }
        return f
    }

    // MARK: - Versión

    @Test("las dos columnas son de la v5: contra un Worker v4 no viajan ni se hashean")
    func columnsAreVersionFive() {
        #expect(GroupsSyncCapability.clientManifestVersion == 5)
        #expect(GroupsSyncCapability.since(table: "split_expenses", column: "edited_at") == 5)
        #expect(GroupsSyncCapability.since(table: "split_settlements", column: "recorded_at") == 5)
        #expect(!GroupsSyncCapability.keptColumns(of: GroupEntityEmissionMap.splitExpense, level: 4).contains("edited_at"))
        #expect(!GroupsSyncCapability.keptColumns(of: GroupEntityEmissionMap.splitSettlement, level: 4)
            .contains("recorded_at"))
        #expect(GroupEntityEmissionMap.splitExpense.columnKeyPaths[\SplitExpense.editedAt] == ["edited_at"])
        #expect(GroupEntityEmissionMap.splitSettlement.columnKeyPaths[\SplitSettlement.recordedAt] == ["recorded_at"])
    }

    // MARK: - Aplicar

    @Test("gasto: con la key manda el servidor, también su NULL; sin la key no se toca")
    func apply_expenseEditedAt() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let client = GroupsSyncClient()
        let id = UUID()

        try apply(delta("split_expenses", id: id, seq: 1, fields: expenseFields(editedAt: .string(stamp))),
                  client: client, context: context)
        let expected = WireValueDecoder.date(.string(stamp))
        #expect(try context.fetch(FetchDescriptor<SplitExpense>()).first?.editedAt == expected)

        try apply(delta("split_expenses", id: id, seq: 2, fields: expenseFields(editedAt: nil)),
                  client: client, context: context)
        #expect(try context.fetch(FetchDescriptor<SplitExpense>()).first?.editedAt == expected)

        try apply(delta("split_expenses", id: id, seq: 3, fields: expenseFields(editedAt: .null)),
                  client: client, context: context)
        #expect(try context.fetch(FetchDescriptor<SplitExpense>()).first?.editedAt == nil)
    }

    @Test("liquidación nacida en el pull SIN la key: nil, no la hora del pull (control: con la key, la del servidor)")
    func apply_settlementBornRemote_withoutKey_isNil() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let client = GroupsSyncClient()

        let old = UUID()
        try apply(delta("split_settlements", id: old, seq: 1, fields: settlementFields(recordedAt: nil)),
                  client: client, context: context)
        let withKey = UUID()
        try apply(delta("split_settlements", id: withKey, seq: 2, fields: settlementFields(recordedAt: .string(stamp))),
                  client: client, context: context)

        let rows = try context.fetch(FetchDescriptor<SplitSettlement>())
        #expect(rows.first { $0.id == old }?.recordedAt == nil)
        #expect(rows.first { $0.id == withKey }?.recordedAt == WireValueDecoder.date(.string(stamp)))
    }

    @Test("liquidación que ya existe: sin la key conserva la suya; con NULL, manda el servidor")
    func apply_existingSettlement() throws {
        let dir = try freshDir(); defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let client = GroupsSyncClient()
        let id = UUID()

        try apply(delta("split_settlements", id: id, seq: 1, fields: settlementFields(recordedAt: .string(stamp))),
                  client: client, context: context)
        try apply(delta("split_settlements", id: id, seq: 2, fields: settlementFields(recordedAt: nil)),
                  client: client, context: context)
        #expect(try context.fetch(FetchDescriptor<SplitSettlement>()).first?.recordedAt
                == WireValueDecoder.date(.string(stamp)))

        try apply(delta("split_settlements", id: id, seq: 3, fields: settlementFields(recordedAt: .null)),
                  client: client, context: context)
        #expect(try context.fetch(FetchDescriptor<SplitSettlement>()).first?.recordedAt == nil)
    }
}
