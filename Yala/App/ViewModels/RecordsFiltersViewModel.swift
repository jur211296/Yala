//
//  RecordsFiltersViewModel.swift
//  Yala
//
//  ViewModel for RecordsFiltersView - handles data loading for filter options.
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class RecordsFiltersViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?

    // MARK: - Data

    private(set) var allAccounts: [Account] = []
    private(set) var allCategories: [Category] = []
    private(set) var allTags: [Tag] = []
    private(set) var allSubcategories: [Subcategory] = []
    private(set) var currenciesWithTransactions: [CurrencyCode] = []

    // MARK: - Computed Properties

    var activeAccounts: [Account] {
        allAccounts.filter { !$0.isArchived }
    }

    /// Las cuentas que ofrece el filtro (tarjeta con varias divisas, entrega 3): cada tarjeta una vez, sin sus líneas, que
    /// entran solas al elegirla (`SessionState.selectedAccountIDs`). Una línea elegida SOLA —un presupuesto anterior al
    /// enlace— se sigue enseñando, detrás de su tarjeta, para que se pueda quitar.
    ///
    /// Las archivadas van al final: conservan su historial, así que también se puede filtrar por ellas, como en Yala web
    /// (REG-26, 30-dic-2026).
    func filterAccounts(selected: Set<PersistentIdentifier>) -> [Account] {
        activeFilterAccounts(selected: selected) + Self.archivedFilterAccounts(allAccounts, selected: selected)
    }

    /// Las archivadas que ofrecen los filtros, cada tarjeta una vez. Una línea archivada solo sale si ya está elegida.
    static func archivedFilterAccounts(_ accounts: [Account], selected: Set<PersistentIdentifier>) -> [Account] {
        let archived = accounts.filter(\.isArchived)
        guard !archived.isEmpty else { return [] }
        let roles = AccountLineLogic.resolve(accounts.map { AccountLineNode($0) })
        return archived.filter {
            !(roles[$0.shortcutID]?.isLine ?? false) || selected.contains($0.persistentModelID)
        }
    }

    private func activeFilterAccounts(selected: Set<PersistentIdentifier>) -> [Account] {
        let roles = AccountLineLogic.resolve(allAccounts.map { AccountLineNode($0) })
        let active = activeAccounts
        let heads = active.filter { !(roles[$0.shortcutID]?.isLine ?? false) }
        let loneLines = active.filter { (roles[$0.shortcutID]?.isLine ?? false) && selected.contains($0.persistentModelID) }
        guard !loneLines.isEmpty else { return heads }
        return AccountCardLogic.cards(
            heads + loneLines, roles: roles, id: \.shortcutID, currencyCode: \.currencyCode
        ).flatMap(\.members)
    }

    /// Las etiquetas que ofrece el filtro: las activas y, al final, las inactivas, que siguen en sus registros (REG-26).
    var filterTags: [Tag] {
        allTags.filter(\.isActive) + allTags.filter { !$0.isActive }
    }

    /// Las categorías que ofrece el filtro: las visibles y, al final, las ocultas (REG-26).
    var filterCategories: [Category] {
        allCategories.filter(\.isVisible) + allCategories.filter { !$0.isVisible }
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext) {
        self.modelContext = context
        loadData()
    }

    // MARK: - Data Loading

    func loadData() {
        guard let context = modelContext else { return }

        // Load accounts
        let accountDescriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            allAccounts = try context.fetch(accountDescriptor)
        } catch {
            #if DEBUG
            print("RecordsFiltersViewModel: Error loading accounts: \(error)")
            #endif
            allAccounts = []
        }

        // Load categories
        let categoryDescriptor = FetchDescriptor<Category>(sortBy: [SortDescriptor(\Category.sortOrder)])
        do {
            allCategories = try context.fetch(categoryDescriptor)
        } catch {
            #if DEBUG
            print("RecordsFiltersViewModel: Error loading categories: \(error)")
            #endif
            allCategories = []
        }

        // Load tags
        let tagDescriptor = FetchDescriptor<Tag>(sortBy: [SortDescriptor(\Tag.name)])
        do {
            allTags = try context.fetch(tagDescriptor)
        } catch {
            #if DEBUG
            print("RecordsFiltersViewModel: Error loading tags: \(error)")
            #endif
            allTags = []
        }

        // Load subcategories
        let subcategoryDescriptor = FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\Subcategory.sortOrder)])
        do {
            allSubcategories = try context.fetch(subcategoryDescriptor)
        } catch {
            #if DEBUG
            print("RecordsFiltersViewModel: Error loading subcategories: \(error)")
            #endif
            allSubcategories = []
        }

        // Load currencies with transactions
        loadCurrenciesWithTransactions()
    }

    private func loadCurrenciesWithTransactions() {
        guard let context = modelContext else { return }
        // La misma cuenta que la guarda del monto de `SessionState` (`CurrenciesWithRecords`).
        currenciesWithTransactions = CurrenciesWithRecords.load(
            accountCurrencyCodes: Set(allAccounts.map { $0.currencyCode }), in: context
        ).currencies
    }

    // MARK: - Helper Methods

    // Sin nada marcado cada sección dice lo suyo («Todas las cuentas», «Ninguna oculta»): antes era «(Todos)» y
    // «(Nada)» en todas (UX 2.2 · L8-16). El texto lo decide `RecordsFiltersSection.emptyStatus`.

    func selectedAccountsText(selectedAccounts: Set<PersistentIdentifier>, isExcludeMode: Bool = false) -> String {
        let empty = RecordsFiltersSection.accounts.emptyStatus(isExcludeMode: isExcludeMode)
        if selectedAccounts.isEmpty {
            return empty
        }
        // Se cuentan tarjetas: con la tarjeta elegida, sus líneas van en el conjunto pero no son otra cuenta (entrega 3).
        // Cuenta las filas que se ven marcadas: así cuadra con la lista también con una línea elegida sola y su tarjeta.
        let offered = filterAccounts(selected: selectedAccounts)
        let marked = offered.filter { selectedAccounts.contains($0.persistentModelID) }.count
        if !isExcludeMode && marked == offered.count {
            return empty
        }
        return "\(marked)/\(offered.count)"
    }

    func selectedCategoriesText(selectedSubcategories: Set<PersistentIdentifier>, isExcludeMode: Bool = false) -> String {
        let subCount = selectedSubcategories.count
        let empty = RecordsFiltersSection.categories.emptyStatus(isExcludeMode: isExcludeMode)

        if subCount == 0 {
            return empty
        }

        let allIDs = Set(allSubcategories.map { $0.persistentModelID })
        if !isExcludeMode && selectedSubcategories == allIDs {
            return empty
        }

        let selectedSubs = allSubcategories.filter {
            selectedSubcategories.contains($0.persistentModelID)
        }
        if selectedSubs.isEmpty {
            return empty
        }

        // Por grupo, como lo eligió la persona: «Alimentación» si están todas sus subcategorías, y no «Delivery +3»
        // (revisión 2.3, decisión 15, F3). Una subcategoría oculta elegida sola no tiene grupo que la nombre: va por su
        // nombre.
        let names = CategoryFilterSummaryLogic.names(selected: selectedSubcategories, categories: categorySummaryEntries)
        let named = names.isEmpty ? selectedSubs.map(\.name).sorted() : names
        return CategoryFilterSummaryLogic.text(names: named) ?? empty
    }

    /// Las categorías con sus subcategorías, en el orden en que se pintan: lo que lee el resumen.
    var categorySummaryEntries: [CategoryFilterSummaryLogic.CategoryEntry<PersistentIdentifier>] {
        filterCategories.map { category in
            CategoryFilterSummaryLogic.CategoryEntry(
                name: category.name,
                subcategories: subcategories(for: category).map { (id: $0.persistentModelID, name: $0.name) }
            )
        }
    }

    /// Las categorías que se pueden elegir, con sus subcategorías: lo que decide si al aplicar se guarda la categoría entera
    /// (`RecordsQuickCategorySelectionLogic`). Las ocultas van con las demás, y no en `hidden`, porque esta hoja las enseña:
    /// quitar una la deja fuera (REG-26). En los chips rápidos no se ven y siguen entrando solas.
    var categoryEntries: [RecordsQuickCategorySelectionLogic.Entry<PersistentIdentifier, PersistentIdentifier>] {
        allCategories.compactMap { category in
            let own = subcategories(for: category).map(\.persistentModelID)
            return own.isEmpty ? nil : .init(id: category.persistentModelID, subcategories: own)
        }
    }

    func selectedTagsText(selectedTags: Set<PersistentIdentifier>, isExcludeMode: Bool = false) -> String {
        let empty = RecordsFiltersSection.tags.emptyStatus(isExcludeMode: isExcludeMode)
        if selectedTags.isEmpty {
            return empty
        }
        if !isExcludeMode && selectedTags.count == filterTags.count {
            return empty
        }
        return "\(selectedTags.count)/\(filterTags.count)"
    }

    /// Las visibles y, al final, las ocultas.
    func subcategories(for category: Category) -> [Subcategory] {
        let own = allSubcategories.filter { $0.category == category }
        return own.filter(\.isVisible) + own.filter { !$0.isVisible }
    }

    func subcategorySelectionSummary(for category: Category, selectedSubcategories: Set<PersistentIdentifier>) -> String {
        let subs = subcategories(for: category)
        let total = subs.count
        let selectedCount = subs.count(where: { selectedSubcategories.contains($0.persistentModelID) })

        if total == 0 {
            return L10n.Filters.noSubcategories
        }

        if selectedCount == 0 {
            return L10n.Filters.noneSelected
        }

        if selectedCount == total {
            return L10n.Filters.allSubcategories
        }

        return "\(selectedCount) / \(total)"
    }
}
