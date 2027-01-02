//
//  FilterService.swift
//  Yala
//
//  Unified filtering service for transactions across all ViewModels.
//  Eliminates code duplication between PanelViewModel, RecordsViewModel, and TrendsDetailViewModel.
//

import Foundation
import SwiftData
import SwiftUI

// MARK: - Shared Expense Filter

enum SharedExpenseFilter: String, CaseIterable, Hashable, Sendable {
    case all        // No filter
    case personal   // splitExpenseID == nil
    case shared     // splitExpenseID != nil
}

// MARK: - Filter Criteria

/// Unified filter criteria used across all views that filter transactions.
/// This eliminates the need for each ViewModel to define its own filter state separately.
struct FilterCriteria: Hashable, Sendable {

    // MARK: - Entity Filters

    /// Selected accounts for filtering (empty = all accounts)
    var selectedAccounts: Set<PersistentIdentifier> = []

    /// Selected categories for filtering (empty = all categories)
    var selectedCategories: Set<PersistentIdentifier> = []

    /// Selected subcategories for filtering (empty = all subcategories)
    var selectedSubcategories: Set<PersistentIdentifier> = []

    /// Selected tags for filtering (empty = all tags)
    var selectedTags: Set<PersistentIdentifier> = []

    /// CSV mirror equivalent of `selectedTags` — `Set<UUID>` of Tag.id values.
    /// Cuando está poblado, matchesCriteria lo compara contra `transaction.resolvedTagIDs()`
    /// (CSV-first), evitando el race CloudKit lazy nil donde la M2M `transaction.tags`
    /// está vacía pero el CSV está hidratado.
    /// Caller debe poblar SÓLO si tiene acceso al catálogo `[Tag]` para mapear.
    var selectedTagUUIDs: Set<UUID> = []

    /// Selected natures for filtering (empty = all natures)
    var selectedNeeds: Set<SubcategoryNeed> = []

    /// Selected transaction natures for filtering (empty = all, income/expense)
    var selectedTransactionNatures: Set<TransactionNature> = []

    /// Selected currencies for filtering (empty = all currencies)
    var selectedCurrencies: Set<CurrencyCode> = []

    // MARK: - Excluded (opción B, 2026-10-25)

    // Los `selected*` de arriba son los INCLUIDOS («solo estos»). Estos son los excluidos («todos menos estos») de cada
    // dimensión, y conviven con ellos: ya no hay un modo global que dé a todos los conjuntos un solo significado. La regla
    // de coincidencia es `EntityFilter.matches` (vía los `*Filter` de abajo).

    var excludedAccounts: Set<PersistentIdentifier> = []
    var excludedCategories: Set<PersistentIdentifier> = []
    var excludedSubcategories: Set<PersistentIdentifier> = []
    var excludedTags: Set<PersistentIdentifier> = []
    /// Espejo CSV de `excludedTags`, como `selectedTagUUIDs` lo es de `selectedTags`.
    var excludedTagUUIDs: Set<UUID> = []
    var excludedNeeds: Set<SubcategoryNeed> = []
    var excludedCurrencies: Set<CurrencyCode> = []

    // MARK: - Value Filters

    /// Transaction type filter (all, income, expense, transfer)
    var transactionTypeFilter: TransactionTypeFilter = .all

    /// Amount condition filter
    var amountCondition: AmountFilterCondition = .any

    /// Search text for note filtering
    var searchText: String = ""

    /// Shared/personal expense filter
    var sharedExpenseFilter: SharedExpenseFilter = .all

    // MARK: - Date Filters

    /// Optional date interval for filtering (nil = no date filter)
    var dateInterval: DateInterval?

    // MARK: - Computed Properties

    /// Whether transaction nature filter is active (exactly 1 selected)
    var hasTransactionNatureFilter: Bool {
        selectedTransactionNatures.count == 1
    }

    /// Whether any filter is active (for UI indicator)
    var hasActiveFilters: Bool {
        !selectedAccounts.isEmpty
            || !selectedCategories.isEmpty
            || !selectedSubcategories.isEmpty
            || !selectedNeeds.isEmpty
            || !selectedTags.isEmpty
            || hasExcludedEntities
            || transactionTypeFilter != .all
            || amountCondition.isActive
            || !selectedCurrencies.isEmpty
            || !searchText.isEmpty
            || hasTransactionNatureFilter
            || sharedExpenseFilter != .all
    }

    /// Number of active filter types (for badge)
    var activeFilterCount: Int {
        var count = 0
        if !selectedAccounts.isEmpty { count += 1 }
        if !selectedCategories.isEmpty || !selectedSubcategories.isEmpty { count += 1 }
        if !selectedNeeds.isEmpty { count += 1 }
        if !selectedTags.isEmpty { count += 1 }
        // Lo oculto cuenta aparte y por valor: en la barra cada uno es su cápsula («Sin X») junto a «Solo Y», y con dos
        // cápsulas tiene que salir la ✕ de «borrar todo». Las cuentas, una vez: el conjunto lleva las líneas de una
        // tarjeta, que se pintan con ella.
        if !excludedAccounts.isEmpty { count += 1 }
        count += excludedCategories.count + excludedSubcategories.count
        count += excludedNeeds.count + excludedTags.count + excludedCurrencies.count
        if transactionTypeFilter != .all { count += 1 }
        if amountCondition.isActive { count += 1 }
        if !selectedCurrencies.isEmpty { count += 1 }
        if hasTransactionNatureFilter { count += 1 }
        if !searchText.isEmpty { count += 1 }
        if sharedExpenseFilter != .all { count += 1 }
        return count
    }

    /// Hay algo oculto en alguna dimensión.
    var hasExcludedEntities: Bool {
        !excludedAccounts.isEmpty || !excludedCategories.isEmpty || !excludedSubcategories.isEmpty
            || !excludedTags.isEmpty || !excludedNeeds.isEmpty || !excludedCurrencies.isEmpty
    }

    // MARK: - Filtro por dimensión

    var accountFilter: EntityFilter<PersistentIdentifier> {
        EntityFilter(included: selectedAccounts, excluded: excludedAccounts)
    }
    var categoryFilter: EntityFilter<PersistentIdentifier> {
        EntityFilter(included: selectedCategories, excluded: excludedCategories)
    }
    var subcategoryFilter: EntityFilter<PersistentIdentifier> {
        EntityFilter(included: selectedSubcategories, excluded: excludedSubcategories)
    }
    var tagUUIDFilter: EntityFilter<UUID> {
        EntityFilter(included: selectedTagUUIDs, excluded: excludedTagUUIDs)
    }
    var needFilter: EntityFilter<SubcategoryNeed> {
        EntityFilter(included: selectedNeeds, excluded: excludedNeeds)
    }
    var currencyFilter: EntityFilter<CurrencyCode> {
        EntityFilter(included: selectedCurrencies, excluded: excludedCurrencies)
    }

    // MARK: - Factory

    /// Empty filter criteria (no filters applied)
    nonisolated static let empty = FilterCriteria()

    // MARK: - Mutation

    /// Populate `selectedTagUUIDs` from the resolved Tag objects.
    /// SSOT for tag matching — readers prefer this CSV-aware set over the M2M-bound
    /// `selectedTags` (PersistentIdentifier) which can race with CloudKit lazy hydration.
    /// Callers que construyan FilterCriteria con tags MUST llamar esto.
    mutating func populateTagUUIDs(from tags: [Tag]) {
        selectedTagUUIDs = Set(tags.map(\.id))
    }

    /// Rellena los espejos CSV de las etiquetas incluidas Y excluidas desde el catálogo. Es la forma segura: cada
    /// builder que antes llamaba `populateTagUUIDs(from: catálogo filtrado por selectedTags)` debe poblar también las
    /// excluidas, o el filtro de ocultar etiquetas no recortaría nada.
    mutating func populateTagUUIDs(fromCatalog allTags: [Tag]) {
        selectedTagUUIDs = Set(allTags.filter { selectedTags.contains($0.persistentModelID) }.map(\.id))
        excludedTagUUIDs = Set(allTags.filter { excludedTags.contains($0.persistentModelID) }.map(\.id))
    }

    /// Clear all filters
    mutating func clearAll() {
        selectedAccounts.removeAll()
        selectedCategories.removeAll()
        selectedSubcategories.removeAll()
        selectedNeeds.removeAll()
        selectedTransactionNatures.removeAll()
        selectedTags.removeAll()
        selectedTagUUIDs.removeAll()
        selectedCurrencies.removeAll()
        transactionTypeFilter = .all
        excludedAccounts.removeAll()
        excludedCategories.removeAll()
        excludedSubcategories.removeAll()
        excludedTags.removeAll()
        excludedTagUUIDs.removeAll()
        excludedNeeds.removeAll()
        excludedCurrencies.removeAll()
        amountCondition = .any
        searchText = ""
        sharedExpenseFilter = .all
        // Note: dateInterval is NOT cleared as it's typically controlled by period selector
    }
}

// MARK: - Filter Service

/// Centralized service for filtering transactions.
/// Provides a single implementation of filtering logic used by all ViewModels.
struct FilterService {

    // MARK: - Main Filtering

    /// Filters transactions based on the provided criteria.
    ///
    /// - Parameters:
    ///   - transactions: All transactions to filter
    ///   - criteria: Filter criteria to apply
    /// - Returns: Filtered array of transactions
    static func filter(
        transactions: [TransactionItem],
        criteria: FilterCriteria
    ) -> [TransactionItem] {
        transactions.filter { transaction in
            matchesCriteria(transaction, criteria: criteria)
        }
    }

    /// Filters transactions and groups them by date (descending).
    ///
    /// - Parameters:
    ///   - transactions: All transactions to filter
    ///   - criteria: Filter criteria to apply
    /// - Returns: Array of tuples (date, records) sorted by date descending
    static func filterAndGroup(
        transactions: [TransactionItem],
        criteria: FilterCriteria
    ) -> [(date: Date, records: [TransactionItem])] {
        let filtered = filter(transactions: transactions, criteria: criteria)
        return groupByDate(filtered)
    }

    /// Groups transactions by date.
    ///
    /// - Parameter transactions: Transactions to group
    /// - Returns: Array of tuples (date, records) sorted by date descending
    static func groupByDate(
        _ transactions: [TransactionItem]
    ) -> [(date: Date, records: [TransactionItem])] {
        let calendar = Calendar.current

        let grouped = Dictionary(grouping: transactions) { transaction in
            calendar.startOfDay(for: transaction.date)
        }

        return
            grouped
            .map { (date: $0.key, records: $0.value.sorted {
                return $0.createdAt > $1.createdAt
            }) }
            .sorted { $0.date > $1.date }
    }

    // MARK: - Individual Matching

    /// Checks if a single transaction matches all criteria.
    ///
    /// - Parameters:
    ///   - transaction: Transaction to check
    ///   - criteria: Criteria to match against
    /// - Returns: True if transaction matches all criteria
    static func matchesCriteria(
        _ transaction: TransactionItem,
        criteria: FilterCriteria
    ) -> Bool {
        // Date filter
        if let interval = criteria.dateInterval {
            guard interval.contains(transaction.date) else { return false }
        }

        // Entity filters (account, category, subcategory, nature, currency): incluidos y excluidos a la vez.
        if !criteria.accountFilter.matches(transaction.account?.persistentModelID) { return false }
        if !criteria.categoryFilter.matches(transaction.category?.persistentModelID) { return false }
        if !matchesSubcategory(transaction, filter: criteria.subcategoryFilter) { return false }
        // La puesta a mano manda; sin ella, la de la subcategoría, y sin subcategoría `.unclassified` (YAL-567, como
        // el Panel). Lo espeja el filtro de Registros de la web (`webapp/src/worker/lecturas/registros.ts`).
        if !criteria.needFilter.matches(transaction.effectiveNeed) { return false }

        // Tags filter (ANY match semantics). CSV-mirror SSOT vía `selectedTagUUIDs` / `excludedTagUUIDs`
        // (poblados por `FilterCriteria.populateTagUUIDs(fromCatalog:)` en cada builder).
        let tagFilter = criteria.tagUUIDFilter
        if tagFilter.isActive {
            let txTagUUIDs = transaction.resolvedTagIDs(scheduleBackfill: true) ?? []
            guard tagFilter.matchesAny(txTagUUIDs) else { return false }
        }

        // Ingreso o gasto con la regla de toda la app (`TransactionClassificationLogic`). Hasta el 2026-10-23 un
        // movimiento sin categoría no pasaba ni «Ingresos» ni «Gastos»: estaba en la lista sin filtro y desaparecía al
        // filtrar, sin que ningún filtro dijera que lo escondía (decisión de Jürgen del 2026-09-06).
        let isIncome = TransactionClassificationLogic.isIncome(transaction)

        // Transaction type filter (no tiene «ocultar»)
        switch criteria.transactionTypeFilter {
        case .all:
            break
        case .income:
            guard isIncome, !isInternalMovement(transaction) else { return false }
        case .expense:
            guard !isIncome, !isInternalMovement(transaction) else { return false }
        case .expenseAndIncome:
            guard !isInternalMovement(transaction) else { return false }
        case .transfer:
            // «Transferencia» se suma a lo elegido en Ingreso y Gasto (REG-25, 30-dic-2026), como en Yala web: sola, solo
            // transferencias; con «Gasto», transferencias y gastos. Una transferencia no mira la naturaleza de abajo.
            if isTransfer(transaction) { break }
            // Las dos naturalezas en la sesión (marcadas desde otra pestaña) son «ninguna», como las lee la hoja.
            guard criteria.selectedTransactionNatures.count == 1 else { return false }
        }

        // Transaction nature filter (income/expense chips)
        // Always "include" semantics — el tipo de movimiento no tiene «ocultar»
        // Empty = all, both selected = all, exactly 1 = filter
        let passesAsTransfer = criteria.transactionTypeFilter == .transfer && isTransfer(transaction)
        if criteria.selectedTransactionNatures.count == 1, !passesAsTransfer {
            guard !isInternalMovement(transaction) else { return false }
            if criteria.selectedTransactionNatures.contains(.income) {
                guard isIncome else { return false }
            } else if criteria.selectedTransactionNatures.contains(.expense) {
                guard !isIncome else { return false }
            }
        }

        // Amount filter (absolute value) — no tiene «ocultar». La regla vive en `AmountFilterCondition.matches(signedAmount:)`.
        guard criteria.amountCondition.matches(signedAmount: transaction.amount) else { return false }

        // Currency filter
        if !criteria.currencyFilter.matches(CurrencyCode(rawValue: transaction.currencyCode)) { return false }

        // Search text filter (note only — GlobalSearchView handles broad multi-field search)
        if !criteria.searchText.isEmpty {
            guard noteMatches(transaction.note, searchText: criteria.searchText) else {
                return false
            }
        }

        // Shared expense filter
        switch criteria.sharedExpenseFilter {
        case .all: break
        case .personal:
            guard transaction.splitExpenseID == nil else { return false }
        case .shared:
            guard transaction.splitExpenseID != nil else { return false }
        }

        return true
    }

    /// Una transferencia, un ajuste, un saldo inicial o lo que te deben de una venta de grupo: ni gasto ni ingreso. Con «Gastos», «Ingresos» o «Solo gastos» no
    /// sale en la lista (REG-24, 30-dic-2026); antes salía del lado de su signo, sin sumar. Yala web tiene la misma regla
    /// (`deSuTipo` en `webapp/src/worker/lecturas/registros.ts`).
    static func isInternalMovement(_ transaction: TransactionItem) -> Bool {
        transaction.balanceAdjustmentType != nil || transaction.transferPairID != nil
    }

    /// Una de las dos patas de una transferencia entre cuentas. Un ajuste o un saldo inicial no lo son.
    static func isTransfer(_ transaction: TransactionItem) -> Bool {
        transaction.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer || transaction.transferPairID != nil
    }

    /// La subcategoría pasa el filtro. Un registro con categoría y sin subcategoría pasa un «Solo» cuando están elegidas TODAS
    /// las de su categoría, ocultas incluidas: eso es la categoría entera, que en la web trae todo lo suyo (REG-05). Así
    /// queda guardada una categoría entera elegida junto a otra a medias (`RecordsQuickCategorySelectionLogic.committed`).
    private static func matchesSubcategory(
        _ transaction: TransactionItem, filter: EntityFilter<PersistentIdentifier>
    ) -> Bool {
        if filter.matches(transaction.subcategory?.persistentModelID) { return true }
        guard transaction.subcategory == nil, !filter.included.isEmpty,
              let siblings = transaction.category?.subcategories, !siblings.isEmpty else { return false }
        return siblings.allSatisfy { filter.included.contains($0.persistentModelID) }
    }

    /// «Nota contiene…», sin distinguir mayúsculas ni tildes, como Buscar: «cafe» encuentra «Café». Con el texto vacío pasa todo.
    static func noteMatches(_ note: String?, searchText: String) -> Bool {
        searchText.isEmpty || (note ?? "").localizedStandardContains(searchText)
    }

    // MARK: - Filter for Trends (Accounts Pre-filtering)

    /// Filters transactions for trend calculations, considering account eligibility.
    ///
    /// - Parameters:
    ///   - transactions: All transactions
    ///   - accounts: All accounts (used to filter by `Account.keepsHistory`)
    ///   - criteria: Filter criteria
    /// - Returns: Filtered transactions for trend calculation
    static func filterForTrends(
        transactions: [TransactionItem],
        accounts: [Account],
        criteria: FilterCriteria,
        includeBridgedGroupTx: Bool? = nil
    ) -> [TransactionItem] {
        // Si caller no pasa flag explícito, lee toggle global desde UserDefaults
        // (default true cuando key ausente). Esto evita cablear 15 callsites stats
        // manualmente; cada VM recibe la decisión correcta sin cambios.
        let includeFlag = includeBridgedGroupTx
            ?? (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool)
            ?? true
        // Las cuentas cuyos movimientos se ven: las archivadas siempre, las activas si no están excluidas
        // (`Account.keepsHistory`, decisión 6 de 2.3).
        let accountFilter = criteria.accountFilter
        let eligibleAccounts = accounts.filter { account in
            guard account.keepsHistory else { return false }
            return accountFilter.matches(account.persistentModelID)
        }
        let eligibleAccountIDs = Set(eligibleAccounts.map { $0.persistentModelID })

        // La fecha primero (YAL-912): es la condición que más descarta y la única que no sigue ninguna relación. Todas se
        // suman con «y», así que el orden no cambia qué movimientos pasan.
        let interval = criteria.dateInterval
        return transactions.filter { transaction in
            if let interval, !interval.contains(transaction.date) { return false }

            // Then check account eligibility
            guard let account = transaction.account,
                eligibleAccountIDs.contains(account.persistentModelID)
            else { return false }

            // Opt-out: cuando bridged group TX excluidas, filtrar antes de criteria.
            guard BridgedTransactionFilter.shouldInclude(
                splitExpenseID: transaction.splitExpenseID,
                splitSettlementID: transaction.splitSettlementID,
                includeGroupsToggle: includeFlag
            ) else { return false }

            // Then apply remaining filters
            return matchesCriteria(transaction, criteria: criteria)
        }
    }
}
