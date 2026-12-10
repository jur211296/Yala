//
//  BudgetEditorViewModel.swift
//  Yala
//
//  ViewModel for BudgetEditorView - handles data loading and save/delete operations.
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class BudgetEditorViewModel {

    // MARK: - Dependencies

    private var modelContext: ModelContext?
    private var deletionService: EntityDeletionService?

    // MARK: - Data

    private(set) var categories: [Category] = []
    private(set) var allAccounts: [Account] = []
    private(set) var allTags: [Tag] = []
    private(set) var allSubcategories: [Subcategory] = []

    // MARK: - State

    private(set) var showSaveError = false

    /// ¿Cabe un presupuesto activo más con `currentCount` activos? El del plan gratis (`FeatureGateService`), inyectable
    /// en los tests: el editor no puede saltarse el límite al reactivar uno (lote 04 de mejoras necesarias 2.3).
    var canHaveAnotherActiveBudget: (_ currentCount: Int) -> Bool = { count in
        FeatureGateService.shared.canCreate(.budgets, currentCount: count)
    }

    // MARK: - Computed Properties

    /// A0-Bridge: excluye cuentas sistema de pickers manuales.
    var activeAccounts: [Account] {
        allAccounts.filter { !$0.isArchived && !$0.isSystemAccount }
    }

    var activeTags: [Tag] {
        allTags.filter { $0.isActive }
    }

    /// Las cuentas que ofrece el editor (tarjeta con varias divisas, entrega 3): cada tarjeta una vez, sin sus líneas, porque
    /// el presupuesto de la tarjeta ya cuenta sus gastos (`Budget.spendingAccountIDs`). Una línea que el presupuesto ya
    /// guarda sola sigue a la vista, detrás de su tarjeta, para poder quitarla.
    func budgetAccounts(selected: Set<PersistentIdentifier>) -> [Account] {
        let roles = AccountLineLogic.resolve(allAccounts.map { AccountLineNode($0) })
        let active = activeAccounts
        let heads = active.filter { !(roles[$0.shortcutID]?.isLine ?? false) }
        let kept = active.filter { (roles[$0.shortcutID]?.isLine ?? false) && selected.contains($0.persistentModelID) }
        guard !kept.isEmpty else { return heads }
        return AccountCardLogic.cards(heads + kept, roles: roles, id: \.shortcutID, currencyCode: \.currencyCode)
            .flatMap(\.members)
    }

    /// **Las categorías que ofrece «Elegir categorías»: solo las de gasto** (card dkq6, captura 23 del PR de la revisión del
    /// usuario nuevo). Lo gastado de un presupuesto solo suma gastos (`BudgetsViewModel.calculateSpending`), así que una
    /// categoría de ingreso elegida no sumaría nunca y el límite quedaría a cero para siempre. Una de ingreso sigue a la
    /// vista solo si el presupuesto ya guarda alguna de sus subcategorías, para poder quitarla (molde de
    /// `budgetAccounts(selected:)`). Las subcategorías son las de lo que se ofrece: «Seleccionar todo» del selector marca
    /// la lista que recibe, y con la de siempre marcaba también las de ingreso.
    func budgetCategoryChoices(selected: Set<PersistentIdentifier>) -> (categories: [Category], subcategories: [Subcategory]) {
        Self.budgetCategoryChoices(categories: categories, subcategories: allSubcategories, selected: selected)
    }

    static func budgetCategoryChoices(
        categories: [Category], subcategories: [Subcategory], selected: Set<PersistentIdentifier>
    ) -> (categories: [Category], subcategories: [Subcategory]) {
        let categoriesWithSelection = Set(subcategories
            .filter { selected.contains($0.persistentModelID) }
            .compactMap { $0.category?.persistentModelID })
        let offered = categories.filter { !$0.isIncome || categoriesWithSelection.contains($0.persistentModelID) }
        let offeredIDs = Set(offered.map(\.persistentModelID))
        let offeredSubcategories = subcategories.filter { subcategory in
            if selected.contains(subcategory.persistentModelID) { return true }
            guard let category = subcategory.category else { return false }
            return offeredIDs.contains(category.persistentModelID)
        }
        return (offered, offeredSubcategories)
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext, deletionService: EntityDeletionService) {
        self.modelContext = context
        self.deletionService = deletionService
        loadData()
    }

    // MARK: - Data Loading

    func loadData() {
        guard let context = modelContext else { return }

        // Load categories
        let categoryDescriptor = FetchDescriptor<Category>(sortBy: [SortDescriptor(\Category.name)])
        do {
            categories = try context.fetch(categoryDescriptor)
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error loading categories: \(error)")
            #endif
            categories = []
        }

        // Load accounts
        let accountDescriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            allAccounts = try context.fetch(accountDescriptor)
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error loading accounts: \(error)")
            #endif
            allAccounts = []
        }

        // Load tags
        let tagDescriptor = FetchDescriptor<Tag>(sortBy: [SortDescriptor(\Tag.name)])
        do {
            allTags = try context.fetch(tagDescriptor)
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error loading tags: \(error)")
            #endif
            allTags = []
        }

        // Load subcategories
        let subcategoryDescriptor = FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\Subcategory.sortOrder)])
        do {
            allSubcategories = try context.fetch(subcategoryDescriptor)
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error loading subcategories: \(error)")
            #endif
            allSubcategories = []
        }
    }

    // MARK: - Helper Methods

    func selectedCategoriesText(selectedSubcategories: Set<PersistentIdentifier>) -> String {
        let names = resolveNamesList(from: allSubcategories, ids: selectedSubcategories, name: \.name)
        guard let first = names.first else {
            return NSLocalizedString("filters.all", comment: "")
        }
        return names.count > 1 ? "\(first) +\(names.count - 1)" : first
    }

    func filterSummaryText(
        selectedAccounts: Set<PersistentIdentifier>,
        selectedSubcategories: Set<PersistentIdentifier>,
        selectedTags: Set<PersistentIdentifier>,
        selectedNeeds: Set<SubcategoryNeed>
    ) -> String? {
        guard !selectedAccounts.isEmpty || !selectedSubcategories.isEmpty
           || !selectedTags.isEmpty || !selectedNeeds.isEmpty else { return nil }

        var phrases: [String] = []

        let accountNames = resolveNamesList(from: activeAccounts, ids: selectedAccounts, name: \.name)
        if !accountNames.isEmpty {
            let list = naturalJoin(truncatedNames(accountNames))
            let key = accountNames.count == 1 ? "guide.budgetFilter.account" : "guide.budgetFilter.accounts"
            phrases.append(String(format: NSLocalizedString(key, comment: ""), list))
        }

        let subNames = resolveNamesList(from: allSubcategories, ids: selectedSubcategories, name: \.name)
        if !subNames.isEmpty {
            let list = naturalJoin(truncatedNames(subNames))
            let key = subNames.count == 1 ? "guide.budgetFilter.subcategory" : "guide.budgetFilter.subcategories"
            phrases.append(String(format: NSLocalizedString(key, comment: ""), list))
        }

        let needNames = selectedNeeds.sorted(by: { $0.rawValue < $1.rawValue }).map(\.displayName)
        if !needNames.isEmpty {
            let list = naturalJoin(truncatedNames(needNames))
            phrases.append(String(format: NSLocalizedString("guide.budgetFilter.needs", comment: ""), list))
        }

        let tagNames = resolveNamesList(from: activeTags, ids: selectedTags, name: \.name)
        if !tagNames.isEmpty {
            let list = naturalJoin(truncatedNames(tagNames))
            let key = tagNames.count == 1 ? "guide.budgetFilter.tag" : "guide.budgetFilter.tags"
            phrases.append(String(format: NSLocalizedString(key, comment: ""), list))
        }

        guard !phrases.isEmpty else { return nil }

        let prefix = NSLocalizedString("guide.budgetFilter.prefix", comment: "")
        return prefix + " " + phrases.joined(separator: ", ")
    }

    // MARK: - Filter Summary Helpers

    private func resolveNamesList<T: PersistentModel>(
        from collection: [T],
        ids: Set<PersistentIdentifier>,
        name keyPath: KeyPath<T, String>
    ) -> [String] {
        guard !ids.isEmpty else { return [] }
        return collection.filter { ids.contains($0.persistentModelID) }.map { $0[keyPath: keyPath] }
    }

    private func naturalJoin(_ items: [String]) -> String {
        let conj = NSLocalizedString("guide.budgetFilter.conjunction", comment: "")
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) \(conj) \(items[1])"
        default:
            guard let last = items.last else { return "" }
            return items.dropLast().joined(separator: ", ") + " \(conj) \(last)"
        }
    }

    private func truncatedNames(_ names: [String], max: Int = 4) -> [String] {
        guard names.count > max else { return names }
        let andMore = String(format: NSLocalizedString("guide.budgetFilter.andMore", comment: ""), names.count - 2)
        return Array(names.prefix(2)) + [andMore]
    }

    // MARK: - Límite del plan al reactivar

    /// Encender «Activo» en un presupuesto que estaba inactivo suma uno a los activos, igual que crear uno: con el
    /// límite del plan gratis lleno, no se deja. La persona elige cuál desactiva o pasa a Pro; el límite no se salta.
    /// Un presupuesto nuevo no pasa por aquí: «Nuevo presupuesto» ya abre el muro antes del editor.
    func activationExceedsPlanLimit(existing: Budget?, isActive: Bool) -> Bool {
        guard let existing, !existing.isActive, isActive, let context = modelContext else { return false }
        do {
            let active = try context.fetchCount(FetchDescriptor<Budget>(predicate: #Predicate { $0.isActive }))
            return !canHaveAnotherActiveBudget(active)
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error counting active budgets: \(error)")
            #endif
            // Sin recuento no se sabe si cabe: no se activa por encima de un límite que no se pudo medir.
            return true
        }
    }

    // MARK: - Save Operation

    func saveBudget(
        existing: Budget?,
        name: String,
        limitAmount: Double,
        currencyCode: String,
        periodType: BudgetPeriodType,
        startDate: Date,
        endDate: Date,
        isActive: Bool,
        selectedAccounts: Set<PersistentIdentifier>,
        selectedSubcategories: Set<PersistentIdentifier>,
        selectedTags: Set<PersistentIdentifier>,
        selectedNeeds: Set<SubcategoryNeed>,
        alertEnabled: Bool,
        alertThresholds: Set<Int>,
        includeSharedExpenses: Bool,
        limitRule: LimiteDelPresupuesto.Regla = .fijo,
        limitRulePercent: Double = 0
    ) -> PersistentIdentifier? {
        guard let context = modelContext else { return nil }
        // El editor ya lo frena al encender el interruptor; esto cubre cualquier otro camino al guardado.
        guard !activationExceedsPlanLimit(existing: existing, isActive: isActive) else { return nil }

        // Convert PersistentIdentifiers to model objects
        let accountsArray = activeAccounts.filter { selectedAccounts.contains($0.persistentModelID) }
        let subcategoriesArray = allSubcategories.filter { selectedSubcategories.contains($0.persistentModelID) }
        let tagsArray = activeTags.filter { selectedTags.contains($0.persistentModelID) }
        let naturesString = selectedNeeds.isEmpty ? nil : selectedNeeds.map { $0.rawValue }.joined(separator: ",")
        let thresholdsString = alertThresholds.isEmpty ? nil : alertThresholds.sorted().map { String($0) }.joined(separator: ",")
        // La regla del límite solo vale en mensuales (`LimiteDelPresupuesto.admiteRegla`); el porcentaje, solo con
        // «según lo que ganas». `limitAmount` sigue siendo el monto escrito: el respaldo sin datos.
        let rule = LimiteDelPresupuesto.admiteRegla(periodType: periodType.rawValue) ? limitRule : .fijo
        let rulePercent = rule == .segunIngresos ? LimiteDelPresupuesto.acotado(limitRulePercent) : 0

        var savedBudgetID: PersistentIdentifier?
        var newBudgetUUID: UUID?

        if let existingBudget = existing {
            // Update existing budget
            existingBudget.name = name
            existingBudget.limitAmount = limitAmount
            existingBudget.currencyCode = currencyCode
            existingBudget.periodType = periodType.rawValue
            existingBudget.isActive = isActive
            existingBudget.startDate = periodType == .unique ? startDate : nil
            existingBudget.endDate = periodType == .unique ? endDate : nil
            // Dual-write: setFilters keeps M2M + CSV mirror in sync.
            existingBudget.setFilters(
                accounts: accountsArray,
                subcategories: subcategoriesArray,
                tags: tagsArray
            )
            existingBudget.natures = naturesString
            existingBudget.alertEnabled = alertEnabled
            existingBudget.alertThresholds = thresholdsString
            existingBudget.includeSharedExpenses = includeSharedExpenses
            if existingBudget.limitRule != rule.rawValue { existingBudget.limitRule = rule.rawValue }
            if existingBudget.limitRulePercent != rulePercent { existingBudget.limitRulePercent = rulePercent }
        } else {
            // Create new budget (init populates M2M; setFilters then mirrors to CSV).
            let newBudget = Budget(
                currencyCode: currencyCode,
                limitAmount: limitAmount,
                name: name,
                periodType: periodType.rawValue,
                startDate: periodType == .unique ? startDate : nil,
                endDate: periodType == .unique ? endDate : nil,
                accounts: accountsArray,
                subcategories: subcategoriesArray,
                tags: tagsArray,
                natures: naturesString,
                isActive: isActive,
                alertEnabled: alertEnabled,
                alertThresholds: thresholdsString,
                includeSharedExpenses: includeSharedExpenses
            )
            newBudget.setFilters(
                accounts: accountsArray,
                subcategories: subcategoriesArray,
                tags: tagsArray
            )
            newBudget.limitRule = rule.rawValue
            newBudget.limitRulePercent = rulePercent
            context.insert(newBudget)
            newBudgetUUID = newBudget.id
        }

        do {
            try context.save()

            // Re-fetch persistent ID by UUID after save (pre-save IDs may not match)
            if let uuid = newBudgetUUID {
                let descriptor = FetchDescriptor<Budget>(predicate: #Predicate { $0.id == uuid })
                savedBudgetID = try context.fetch(descriptor).first?.persistentModelID
                #if DEBUG
                if savedBudgetID == nil {
                    print("BudgetEditorViewModel: Budget not found after save for UUID: \(uuid)")
                }
                #endif
            }

            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            // Telemetría del usuario nuevo (card 4b7h): el primer presupuesto, si se queda.
            if newBudgetUUID != nil { NewUserMetrics.created(.firstBudget) }

            return savedBudgetID ?? existing?.persistentModelID
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error saving budget: \(error)")
            #endif
            DS.Haptic.error()
            showSaveError = true
            return nil
        }
    }

    // MARK: - Vista previa de la regla del límite

    /// El límite que daría la regla con lo que hay en el formulario, sin guardar nada: un presupuesto que NO entra al
    /// almacén (solo los espejos CSV de los filtros, sin relaciones) y la misma función que las pantallas
    /// (`LimiteDelPresupuesto.delPeriodo`) sobre el mes en curso.
    func vistaPreviaDelLimite(
        regla: LimiteDelPresupuesto.Regla,
        porcentaje: Double,
        limiteFijo: Double,
        currencyCode: String,
        selectedAccounts: Set<PersistentIdentifier>,
        selectedSubcategories: Set<PersistentIdentifier>,
        selectedTags: Set<PersistentIdentifier>,
        selectedNeeds: Set<SubcategoryNeed>,
        includeSharedExpenses: Bool,
        now: Date = .now
    ) -> LimiteDelPresupuesto.Resultado? {
        guard let context = modelContext, regla != .fijo else { return nil }
        let accounts = activeAccounts.filter { selectedAccounts.contains($0.persistentModelID) }.map(\.shortcutID)
        let subcategories = allSubcategories.filter { selectedSubcategories.contains($0.persistentModelID) }.map(\.shortcutID)
        let tags = activeTags.filter { selectedTags.contains($0.persistentModelID) }.map(\.id)
        let borrador = Budget(
            currencyCode: currencyCode,
            limitAmount: limiteFijo,
            periodType: BudgetPeriodType.monthly.rawValue,
            natures: selectedNeeds.isEmpty ? nil : selectedNeeds.map(\.rawValue).sorted().joined(separator: ","),
            includeSharedExpenses: includeSharedExpenses,
            subcategoryIDs: CSVMirrorCodec.encode(subcategories),
            accountIDs: CSVMirrorCodec.encode(accounts),
            tagIDs: CSVMirrorCodec.encode(tags)
        )
        borrador.limitRule = regla.rawValue
        borrador.limitRulePercent = porcentaje
        let calendar = userConfiguredCalendar()
        return LimiteDelPresupuesto.delPeriodo(
            borrador, intervalo: BudgetPeriodInterval.current(for: borrador, now: now, calendar: calendar),
            ahora: now, contexto: context, calendar: calendar
        )
    }

    // MARK: - Delete Operation

    func deleteBudget(_ budget: Budget) -> Bool {
        guard let context = modelContext, let service = deletionService else { return false }

        service.setContext(context)
        do {
            try service.deleteBudget(budget)
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            return true
        } catch {
            #if DEBUG
            print("BudgetEditorViewModel: Error deleting budget: \(error)")
            #endif
            DS.Haptic.error()
            showSaveError = true
            return false
        }
    }

    func dismissSaveError() {
        showSaveError = false
    }
}
