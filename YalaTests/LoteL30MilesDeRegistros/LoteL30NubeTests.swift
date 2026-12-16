//
//  LoteL30NubeTests.swift
//  YalaTests
//
//  Lote L30. `RelacionesEnLote` cambia el dueño desde la lista del dueño y no desde el registro. Esto fija que la cola de
//  subida de la nube ve lo mismo que fila a fila: cada registro movido sale con su `subcategory_ref` y su `tag_ids`
//  nuevos, y cada registro borrado sale como borrado, sin una subida intermedia con las relaciones vacías.
//
//  Store en disco con los tres stores: el historial que lee el drain es por contenedor y no existe en memoria.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote L30 · lo que sube a la nube tras mover y borrar en lote", .serialized)
@MainActor
struct LoteL30NubeTests {

    private func makeDiskContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration(
            "L30-Personal", schema: SwiftDataConfiguration.personalSchema,
            url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration(
            "L30-Groups", schema: SwiftDataConfiguration.groupsSchema,
            url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let syncMeta = ModelConfiguration(
            "L30-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
            url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(
            for: SwiftDataConfiguration.schema, configurations: personal, groups, syncMeta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func outbox(_ context: ModelContext, after baseline: Set<UUID>) throws -> [SyncOutbox] {
        try context.fetch(FetchDescriptor<SyncOutbox>()).filter { !baseline.contains($0.clientMutationID) }
    }

    @Test func moverYEtiquetarEnLote_subeLosDueñosNuevos_yBorrarSubeBorrados() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("L30Nube-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let context = try makeDiskContext(dir)
        let engine = CloudSyncEngine()

        let account = Account(name: "Banco L30", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "bank")
        let category = Yala.Category(name: "Comida L30", colorHex: "#22AA88", isIncome: false)
        let from = Subcategory(name: "Mercado L30", iconName: "cart", category: category)
        let to = Subcategory(name: "Restaurante L30", iconName: "fork.knife", category: category)
        let tag = Yala.Tag(name: "viaje-l30")
        context.insert(account)
        context.insert(category)
        context.insert(from)
        context.insert(to)
        context.insert(tag)
        var transactions: [TransactionItem] = []
        for index in 0..<6 {
            let tx = TransactionItem(
                date: Date(timeIntervalSince1970: 1_765_000_000 - Double(index) * 3_600), amount: -10,
                currencyCode: "PEN", category: category, subcategory: from, account: account)
            tx.syncID = UUID()
            context.insert(tx)
            transactions.append(tx)
        }
        try context.save()
        engine.drainOnce(context: context)
        let baseline = Set(try context.fetch(FetchDescriptor<SyncOutbox>()).map(\.clientMutationID))

        // Mover de subcategoría y añadir la etiqueta, desde la lista del dueño.
        RelacionesEnLote.reasignar(transactions, a: to, uno: \.subcategory, muchos: \.transactions)
        RelacionesEnLote.ponerEtiquetas(transactions.map { (registro: $0, etiquetas: [tag]) })
        try context.save()
        #expect(engine.drainOnce(context: context))
        let moved = try outbox(context, after: baseline)
        func mentions(_ row: SyncOutbox, _ id: UUID) -> Bool {
            row.fieldsJSON.localizedCaseInsensitiveContains(id.uuidString)
        }
        for tx in transactions {
            let syncID = try #require(tx.syncID)
            let rows = moved.filter { $0.syncID == syncID && $0.opRaw == SyncOutboxOp.upsert.rawValue }
            #expect(rows.contains { mentions($0, to.shortcutID) },
                    "el registro movido no sube su subcategoría nueva: \(rows.map(\.fieldsJSON))")
            #expect(rows.contains { mentions($0, tag.id) },
                    "el registro etiquetado no sube su etiqueta: \(rows.map(\.fieldsJSON))")
        }

        // Borrar soltándolos antes: sale un borrado por registro y ninguna subida intermedia.
        let afterMove = Set(try context.fetch(FetchDescriptor<SyncOutbox>()).map(\.clientMutationID))
        let deleted = Array(transactions.prefix(3))
        let deletedIDs = Set(deleted.compactMap(\.syncID))
        RelacionesEnLote.soltarAntesDeBorrar(deleted)
        deleted.forEach { context.delete($0) }
        try context.save()
        #expect(engine.drainOnce(context: context))
        let rows = try outbox(context, after: afterMove).filter { deletedIDs.contains($0.syncID) }
        #expect(Set(rows.filter { $0.opRaw == SyncOutboxOp.tombstone.rawValue }.map(\.syncID)) == deletedIDs)
        #expect(!rows.contains { $0.opRaw != SyncOutboxOp.tombstone.rawValue },
                "un registro borrado subió también como cambio: \(rows.map(\.opRaw))")
        #expect(to.transactions?.count == 3)
        #expect(tag.transactions?.count == 3)
    }
}
