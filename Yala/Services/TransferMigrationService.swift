//
//  TransferMigrationService.swift
//  Yala
//
//  One-time migration to move positive transfers from Otros to Ingresos category.
//  This ensures incoming transfers appear correctly when filtering by income.
//

import Foundation
import SwiftData

/// Service to migrate existing positive transfers from Otros/Transferencia to Ingresos/Transferencia.
/// Reconoce la subcategoría de transferencia por su papel (`systemRole`), no por el nombre.
@MainActor struct TransferMigrationService {

    /// Key to track if migration has been performed
    private static let migrationCompletedKey = "TransferMigrationV1Completed"

    /// Migrates positive transfers from Otros to Ingresos category if not already done.
    /// Should be called once at app startup (e.g., in PanelView.onAppear).
    static func migratePositiveTransfersIfNeeded(in context: ModelContext) {
        // Check if migration already completed
        guard !UserDefaults.standard.bool(forKey: migrationCompletedKey) else {
            return
        }

        #if DEBUG
        print("[TransferMigration] Starting migration of positive transfers...")
        #endif

        // Primero lo que habría que mover: sin transferencias positivas en «Otros» no hay nada que migrar, y no hace falta
        // la subcategoría de destino. Antes se buscaba la subcategoría primero y, sin categoría «Ingresos» (una base sin
        // categorías o en otro idioma), la consola repetía el aviso en cada aparición del Panel sin marcar nunca la
        // migración (barrido del iPhone 14, 2.3).
        let otrosCategoryName = "Otros"
        let pending: [TransactionItem]
        do {
            var descriptor = FetchDescriptor<TransactionItem>()
            let transferType = TransactionItem.adjustmentTypeTransfer
            descriptor.predicate = #Predicate<TransactionItem> { $0.balanceAdjustmentType == transferType && $0.amount > 0 }
            pending = try context.fetch(descriptor).filter {
                $0.category?.name == otrosCategoryName && $0.subcategory?.systemRole == .transfer
            }
        } catch {
            #if DEBUG
            print("[TransferMigration] Error during migration: \(error)")
            #endif
            return
        }

        guard !pending.isEmpty else {
            #if DEBUG
            print("[TransferMigration] No positive transfers needed migration")
            #endif
            UserDefaults.standard.set(true, forKey: migrationCompletedKey)
            return
        }

        // Find the Income category and its transfer subcategory (por su papel, no por el nombre)
        guard let incomeTransferSubcategory = findOrCreateIncomeTransferSubcategory(
            in: context,
            categoryName: "Ingresos"
        ) else {
            #if DEBUG
            print("[TransferMigration] Could not find or create income transfer subcategory")
            #endif
            return
        }

        for transaction in pending {
            transaction.category = incomeTransferSubcategory.category
            transaction.subcategory = incomeTransferSubcategory
        }
        do {
            try context.save()
            #if DEBUG
            print("[TransferMigration] Migrated \(pending.count) positive transfer(s) to Ingresos")
            #endif
            UserDefaults.standard.set(true, forKey: migrationCompletedKey)
        } catch {
            #if DEBUG
            print("[TransferMigration] Error during migration: \(error)")
            #endif
        }
    }

    /// Finds or creates the Ingresos/Transferencia entre cuentas subcategory
    private static func findOrCreateIncomeTransferSubcategory(
        in context: ModelContext,
        categoryName: String
    ) -> Subcategory? {
        // Try to find existing subcategory
        let descriptor = FetchDescriptor<Subcategory>()
        let allSubcategories: [Subcategory]
        do {
            allSubcategories = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("[TransferMigration] Error fetching subcategories: \(error)")
            #endif
            return nil
        }

        for subcategory in allSubcategories {
            if subcategory.safeCategory.name == categoryName,
               subcategory.systemRole == .transfer {
                return subcategory
            }
        }

        // If not found, try to create it
        let catDescriptor = FetchDescriptor<Category>(
            predicate: #Predicate { $0.name == categoryName }
        )
        let fetchedCategoryResults: [Category]
        do {
            fetchedCategoryResults = try context.fetch(catDescriptor)
        } catch {
            #if DEBUG
            print("[TransferMigration] Error fetching income category: \(error)")
            #endif
            return nil
        }
        guard let incomeCategory = fetchedCategoryResults.first else {
            return nil
        }

        // Create the subcategory
        let subcategory = Subcategory(
            name: "Transferencia entre cuentas",
            colorHex: nil,
            natureRawValue: SubcategoryNeed.unclassified.rawValue,
            iconName: "arrow.left.arrow.right",
            systemRole: .transfer,
            category: incomeCategory
        )
        context.insert(subcategory)

        do {
            try context.save()
        } catch {
            #if DEBUG
            print("[TransferMigration] Warning: Could not save new subcategory: \(error)")
            #endif
        }

        return subcategory
    }
}
