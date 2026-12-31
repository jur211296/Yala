//
//  DevolucionesEModeloMigracionTests.swift
//  YalaTests
//
//  `TransactionItem.refundBagID` es un campo nuevo del almacén personal (card YAL-920). Aquí se abre con el modelo de ahora una
//  base creada sin ese campo —el modelo de hoy menos `refundBagID`— y se comprueba que los registros siguen igual, que el
//  campo nace vacío y que la unión sobrevive a guardar y volver a abrir. Molde: `BandejaUnirMigracion22Tests`.
//

import CoreData
import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Devoluciones de un gasto · una base anterior abre igual y guarda la unión", .serialized)
@MainActor
struct DevolucionesEModeloMigracionTests {

    private static let personalTypes: [any PersistentModel.Type] = [
        Category.self, Subcategory.self, Tag.self, Account.self, TransactionItem.self, Budget.self, ExchangeRate.self,
        FavoritePayment.self, ScheduledPayment.self, InboxDraft.self, MerchantMemory.self, NotificationItem.self,
        CashFlowPlan.self, CashFlowLine.self, CashFlowOverride.self, GroupBridgePreference.self, CloudMigrationMarker.self,
        SavingsGoal.self,
    ]

    private func open(_ url: URL) throws -> ModelContext {
        let configuration = ModelConfiguration(
            "DEM-Migracion", schema: SwiftDataConfiguration.personalSchema, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.personalSchema, configurations: configuration)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    @Test func unaBaseSinElCampo_abreConSusRegistros_yLaUnionSobreviveAReabrir() throws {
        let current = try #require(NSManagedObjectModel.makeManagedObjectModel(for: Self.personalTypes))
        let old = try #require(current.copy() as? NSManagedObjectModel)
        let entity = try #require(old.entitiesByName["TransactionItem"])
        #expect(entity.attributesByName["refundBagID"] != nil, "control: el modelo de hoy tiene el campo")
        entity.properties = entity.properties.filter { $0.name != "refundBagID" }
        #expect(entity.attributesByName["refundBagID"] == nil, "control: el modelo anterior no lo tiene")

        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DevolucionesEModelo-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        retireTestStoreDirectoryLater(dir)
        let url = dir.appendingPathComponent("personal.sqlite")
        let day = Date(timeIntervalSince1970: 1_790_000_000)

        // 1 · La base anterior, con un gasto y un yape recibido.
        do {
            let coordinator = NSPersistentStoreCoordinator(managedObjectModel: old)
            let store = try coordinator.addPersistentStore(type: .sqlite, at: url)
            let context = NSManagedObjectContext(.mainQueue)
            context.persistentStoreCoordinator = coordinator
            for (note, amount) in [("PRUEBA-Cena", -120.0), ("PRUEBA-Yape de Ana", 40.0)] {
                let row = NSEntityDescription.insertNewObject(forEntityName: "TransactionItem", into: context)
                row.setValue(note, forKey: "note")
                row.setValue(amount, forKey: "amount")
                row.setValue("PEN", forKey: "currencyCode")
                row.setValue(day, forKey: "date")
                row.setValue(day, forKey: "createdAt")
            }
            try context.save()
            try coordinator.remove(store)
        }

        // 2 · La app de hoy la abre: mismos registros, sin unión.
        let bag = UUID().uuidString
        do {
            let context = try open(url)
            let rows = try context.fetch(FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.amount)]))
            #expect(rows.map(\.note) == ["PRUEBA-Cena", "PRUEBA-Yape de Ana"], "ningún registro se pierde")
            #expect(rows.map(\.amount) == [-120, 40])
            #expect(rows.allSatisfy { $0.refundBagID == nil && $0.date == day }, "el campo nuevo nace vacío")
            for row in rows { row.refundBagID = bag }
            try context.save()
        }

        // 3 · Y al volver a abrirla, la unión sigue ahí.
        let rows = try open(url).fetch(FetchDescriptor<TransactionItem>())
        #expect(rows.count == 2)
        #expect(rows.allSatisfy { $0.refundBagID == bag })
    }
}
