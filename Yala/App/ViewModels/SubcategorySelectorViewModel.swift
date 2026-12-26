//
//  SubcategorySelectorViewModel.swift
//  Yala
//
//  ViewModel for SubcategorySelectorSheet - handles subcategory loading and grouping.
//  Fase D: Arquitectura - @Query → ViewModels
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class SubcategorySelectorViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?

    // MARK: - Configuration

    var transactionType: TransactionType = .expense

    // MARK: - Data

    private(set) var allSubcategories: [Subcategory] = []
    private(set) var recentTransactions: [TransactionItem] = []

    // MARK: - Computed Properties

    /// Last 8 unique subcategories used in recent transactions (2 rows)
    var recentSubcategories: [Subcategory] {
        var seen = Set<PersistentIdentifier>()
        var result: [Subcategory] = []

        for transaction in recentTransactions {
            guard let subcategory = transaction.subcategory else { continue }
            // Misma regla que la rejilla: sin ella, el saldo inicial («Ajustes de saldo») salía el
            // primero en Recientes al terminar el onboarding (lote 2, B6).
            guard ManualSubcategoryPickerLogic.isPickable(subcategory, for: transactionType) else { continue }

            let id = subcategory.persistentModelID
            if !seen.contains(id) {
                seen.insert(id)
                result.append(subcategory)
                if result.count >= 8 { break }
            }
        }

        return result
    }

    /// Groups subcategories by their parent category, filtered by transaction type.
    /// A0-Bridge: excluye subcategorías sistema (`isAnySystem`) — solo el bridge
    /// puede asignarlas, nunca el usuario en pickers manuales.
    var groupedSubcategories: [(category: Category, subcategories: [Subcategory])] {
        let filtered = allSubcategories.filter { subcategory in
            ManualSubcategoryPickerLogic.isPickable(subcategory, for: transactionType)
        }

        // Agrupa por el identificador, no por `Category`: en builds incrementales el compilador pierde a
        // veces la conformidad `Hashable` que le da `@Model`, y el CI cae aquí sin que nadie lo toque.
        let subcategoriesByCategoryID: [PersistentIdentifier: [Subcategory]] = Dictionary(grouping: filtered) {
            $0.safeCategory.persistentModelID
        }

        // Sort by category sortOrder, subcategories alphabetically A-Z
        var groups: [(category: Category, subcategories: [Subcategory])] = []
        for subcategories in subcategoriesByCategoryID.values {
            guard let category = subcategories.first?.safeCategory else { continue }
            let sortedSubcategories: [Subcategory] = subcategories.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            groups.append((category: category, subcategories: sortedSubcategories))
        }
        return groups.sorted { $0.category.sortOrder < $1.category.sortOrder }
    }

    var isEmpty: Bool {
        groupedSubcategories.isEmpty
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext, transactionType: TransactionType) {
        self.modelContext = context
        self.transactionType = transactionType
        loadData()
    }

    // MARK: - Data Loading

    func loadData() {
        loadSubcategories()
        loadRecentTransactions()
    }

    private func loadSubcategories() {
        guard let context = modelContext else { return }
        let descriptor = FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\Subcategory.sortOrder)])
        do {
            allSubcategories = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("SubcategorySelectorViewModel: Error loading subcategories: \(error)")
            #endif
            allSubcategories = []
        }
    }

    private func loadRecentTransactions() {
        guard let context = modelContext else { return }
        var descriptor = FetchDescriptor<TransactionItem>(
            sortBy: [
                SortDescriptor(\TransactionItem.date, order: .reverse),
                SortDescriptor(\TransactionItem.createdAt, order: .reverse)
            ]
        )
        descriptor.fetchLimit = 200 // Perf: only need ~8 unique subcategories from recent transactions
        do {
            recentTransactions = try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("SubcategorySelectorViewModel: Error loading transactions: \(error)")
            #endif
            recentTransactions = []
        }
    }
}
