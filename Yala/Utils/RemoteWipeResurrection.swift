//
//  RemoteWipeResurrection.swift
//  Yala
//
//  **Lo que el receptor tardío de «Vaciar datos» re-crea para que nada de lo que se queda apunte a algo borrado**
//  (ticket `late-remote-wipe-survivors-can-point-at-rows-the-origin-deleted`, opción B de Jürgen del 2026-12-08:
//  resucitar).
//
//  El corte del receptor (`RemoteWipeCutLogic`) conserva lo creado después de la señal. Pero un gasto apuntado sin red
//  tras el vaciado puede usar una cuenta, una categoría o una etiqueta de ANTES: el origen ya las borró al vaciar, y ese
//  borrado llega por el espejo. Hasta este cambio el gasto se quedaba sin cuenta o sin categoría (todas las relaciones son
//  `.nullify`), y su etiqueta vieja se iba con el corte dejando el espejo CSV del gasto (`tagIDs`) apuntando a una etiqueta
//  borrada.
//
//  Ahora el receptor, en el mismo borrado y antes de tocar nada:
//   1. re-crea con identidad NUEVA lo viejo que usa algo que se queda —cuenta, categoría, subcategoría, etiqueta—;
//   2. re-apunta a la copia todo lo que se queda y lo usaba (movimientos, borradores, memorias, favoritos, pagos
//      programados, presupuestos, líneas del plan, metas, líneas de una tarjeta y subcategorías);
//   3. deja que el corte se lleve la vieja, que ya solo usa lo que se va.
//  La copia y los re-apuntes viajan por el espejo al origen: ahí reaparecen esa cuenta, esa categoría o esa etiqueta, con
//  el gasto que las usa. Es lo decidido: nada de lo que la persona apuntó después se pierde ni queda huérfano.
//
//  **Qué cuenta como «vieja»**, y es lo que no se puede equivocar: una copia de algo NUEVO lo duplicaría en el origen.
//   - Lo sin fecha (cuenta, categoría, subcategoría) es viejo solo con PRUEBA: lo usa algo que se va, o sea algo que
//     existía al vaciar (`RemoteWipeCutLogic.resurrectsUndated`). Lo que solo usa lo nuevo puede ser la cuenta nueva del
//     origen y se queda como estaba (residual con su ticket: una cuenta vieja sin un solo uso anterior).
//   - La etiqueta tiene fecha: es vieja si nació antes de la señal.
//   - Las filas de SISTEMA del puente de Grupos no se copian: el puente las busca por su papel y las crea si faltan.
//

import Foundation
import SwiftData

@MainActor
enum RemoteWipeResurrection {

    /// Lo viejo que se re-crea y lo que se queda que hay que re-apuntar. Lo arma `DataWipeService.rowsToWipe`, que es quien
    /// sabe qué se va y qué se queda.
    struct Plan {
        var accounts: [Account] = []
        var categories: [Category] = []
        var subcategories: [Subcategory] = []
        var tags: [Tag] = []

        var keptTransactions: [TransactionItem] = []
        var keptDrafts: [InboxDraft] = []
        var keptMemories: [MerchantMemory] = []
        var keptFavorites: [FavoritePayment] = []
        var keptScheduled: [ScheduledPayment] = []
        var keptBudgets: [Budget] = []
        var keptPlanLines: [CashFlowLine] = []
        var keptGoals: [SavingsGoal] = []
        var keptAccounts: [Account] = []
        var keptSubcategories: [Subcategory] = []
        /// Todas las etiquetas y cuentas y subcategorías del store, para reconstruir listas (etiquetas de un movimiento,
        /// filtros de un presupuesto) sin perder las que no se tocan.
        var allTags: [Tag] = []
        var allAccounts: [Account] = []
        var allSubcategories: [Subcategory] = []

        var isEmpty: Bool { accounts.isEmpty && categories.isEmpty && subcategories.isEmpty && tags.isEmpty }
    }

    /// Lo que se re-creó, por identidad vieja. Para los tests y el rastro.
    struct Outcome: Equatable {
        var accounts: [UUID: UUID] = [:]
        var subcategories: [UUID: UUID] = [:]
        var tags: [UUID: UUID] = [:]
        var categories = 0
    }

    /// Re-crea y re-apunta. **No guarda**: lo guarda el primer `save()` del borrado, con todo lo demás.
    ///
    /// `bornAt`: la fecha de las etiquetas nuevas. Va DESPUÉS de la señal (`signaledAt + 1 ms` como mínimo, molde de
    /// `DataWipeService.recreateKeptRemindersAfterSignal`): una copia fechada antes la cortaría un receptor con el corte de
    /// la misma señal.
    @discardableResult
    static func apply(_ plan: Plan, in context: ModelContext, bornAt: Date) -> Outcome {
        var outcome = Outcome()
        guard !plan.isEmpty else { return outcome }

        // 1. Copias. Las categorías primero: la copia de una subcategoría cuelga de la copia de su categoría.
        var categoryCopy: [PersistentIdentifier: Category] = [:]
        for old in plan.categories {
            let copy = Category(name: old.name, colorHex: old.colorHex, isIncome: old.isIncome,
                                isDefaultSeed: old.isDefaultSeed, isVisible: old.isVisible, sortOrder: old.sortOrder,
                                iconName: old.iconName, isSystem: false)
            context.insert(copy)
            categoryCopy[old.persistentModelID] = copy
        }
        outcome.categories = categoryCopy.count
        func mappedCategory(_ category: Category?) -> Category? {
            guard let category else { return nil }
            return categoryCopy[category.persistentModelID] ?? category
        }

        var subcategoryCopy: [PersistentIdentifier: Subcategory] = [:]
        for old in plan.subcategories {
            let copy = Subcategory(name: old.name, colorHex: old.colorHex, isDefaultSeed: old.isDefaultSeed,
                                   isVisible: old.isVisible, sortOrder: old.sortOrder, natureRawValue: old.natureRawValue,
                                   iconName: old.iconName, isSystem: false, systemRole: nil,
                                   category: mappedCategory(old.category))
            copy.shortcutID = UUID()
            context.insert(copy)
            subcategoryCopy[old.persistentModelID] = copy
            outcome.subcategories[old.shortcutID] = copy.shortcutID
        }
        func mappedSubcategory(_ subcategory: Subcategory?) -> Subcategory? {
            guard let subcategory else { return nil }
            return subcategoryCopy[subcategory.persistentModelID] ?? subcategory
        }

        var accountCopy: [PersistentIdentifier: Account] = [:]
        for old in plan.accounts {
            let copy = Account(name: old.name, currencyCode: old.currencyCode, colorHex: old.colorHex,
                               iconName: old.iconName, type: old.type, accountNumber: old.accountNumber,
                               adjustmentMode: old.adjustmentMode, excludeFromStatistics: old.excludeFromStatistics,
                               isArchived: old.isArchived, isSystemAccount: false)
            copy.shortcutID = UUID()
            copy.creditCardPaymentReminder = old.creditCardPaymentReminder
            copy.creditCardPaymentDay = old.creditCardPaymentDay
            copy.creditCardStatementDay = old.creditCardStatementDay
            copy.creditCardReminderDaysBefore = old.creditCardReminderDaysBefore
            copy.creditLimit = old.creditLimit
            copy.parentAccountID = old.parentAccountID
            copy.captureRulesRaw = old.captureRulesRaw
            copy.annualYieldRate = old.annualYieldRate
            copy.termDepositMaturity = old.termDepositMaturity
            context.insert(copy)
            accountCopy[old.persistentModelID] = copy
            outcome.accounts[old.shortcutID] = copy.shortcutID
        }
        func mappedAccount(_ account: Account?) -> Account? {
            guard let account else { return nil }
            return accountCopy[account.persistentModelID] ?? account
        }
        func mappedShortcut(_ id: UUID?) -> UUID? {
            guard let id else { return nil }
            return outcome.accounts[id] ?? id
        }
        // El enlace de una línea de tarjeta es el `shortcutID` crudo de su principal: se sigue a la copia.
        for copy in accountCopy.values { copy.parentAccountID = mappedShortcut(copy.parentAccountID) }

        var tagCopy: [UUID: Tag] = [:]
        for old in plan.tags {
            let copy = Tag(id: UUID(), name: old.name, colorHex: old.colorHex, iconName: old.iconName,
                           isActive: old.isActive, createdAt: bornAt)
            context.insert(copy)
            tagCopy[old.id] = copy
            outcome.tags[old.id] = copy.id
        }
        let tagByID = Dictionary(plan.allTags.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        /// Las etiquetas nuevas de una fila, o `nil` si no usa ninguna resucitada (y entonces no se escribe).
        func remappedTags(_ ids: Set<UUID>?) -> [Tag]? {
            guard let ids, !ids.isDisjoint(with: tagCopy.keys) else { return nil }
            return ids.sorted { $0.uuidString < $1.uuidString }.compactMap { tagCopy[$0] ?? tagByID[$0] }
        }

        // 2. Re-apuntar lo que se queda. Solo se escribe lo que cambia: una escritura idéntica no viaja, pero ensucia.
        func repoint<T: AnyObject, V: AnyObject>(_ row: T, _ keyPath: ReferenceWritableKeyPath<T, V?>,
                                                  _ map: (V?) -> V?) {
            let current = row[keyPath: keyPath]
            let mapped = map(current)
            if mapped !== current { row[keyPath: keyPath] = mapped }
        }

        for tx in plan.keptTransactions {
            repoint(tx, \.account, mappedAccount)
            repoint(tx, \.category, mappedCategory)
            repoint(tx, \.subcategory, mappedSubcategory)
            if let fromGroup = tx.subcategoryFromGroupID, let old = UUID(uuidString: fromGroup),
               let new = outcome.subcategories[old] {
                tx.subcategoryFromGroupID = new.uuidString
            }
            if let tags = remappedTags(tx.resolvedTagIDs()) { tx.setTags(from: tags) }
        }
        for draft in plan.keptDrafts {
            repoint(draft, \.account, mappedAccount)
            repoint(draft, \.subcategory, mappedSubcategory)
            if let tags = remappedTags(draft.resolvedTagIDs()) { draft.setTags(from: tags) }
        }
        for memory in plan.keptMemories {
            repoint(memory, \.subcategory, mappedSubcategory)
        }
        for favorite in plan.keptFavorites {
            repoint(favorite, \.account, mappedAccount)
            repoint(favorite, \.destinationAccount, mappedAccount)
            repoint(favorite, \.subcategory, mappedSubcategory)
            if let tags = remappedTags(favorite.resolvedTagIDs()) { favorite.setTags(from: tags) }
        }
        for payment in plan.keptScheduled {
            repoint(payment, \.account, mappedAccount)
            repoint(payment, \.subcategory, mappedSubcategory)
            if let tags = remappedTags(payment.resolvedTagIDs()) { payment.setTags(from: tags) }
        }
        let accountByShortcut = Dictionary((plan.allAccounts + accountCopy.values).map { ($0.shortcutID, $0) },
                                           uniquingKeysWith: { first, _ in first })
        let subcategoryByShortcut = Dictionary(
            (plan.allSubcategories + subcategoryCopy.values).map { ($0.shortcutID, $0) },
            uniquingKeysWith: { first, _ in first })
        for budget in plan.keptBudgets {
            repoint(budget, \.category, mappedCategory)
            let accountIDs = budget.resolvedAccountIDs() ?? []
            let subcategoryIDs = budget.resolvedSubcategoryIDs() ?? []
            let tagIDs = budget.resolvedTagIDs() ?? []
            let touchesAccounts = !accountIDs.isDisjoint(with: outcome.accounts.keys)
            let touchesSubcategories = !subcategoryIDs.isDisjoint(with: outcome.subcategories.keys)
            let touchesTags = !tagIDs.isDisjoint(with: tagCopy.keys)
            guard touchesAccounts || touchesSubcategories || touchesTags else { continue }
            func sorted(_ ids: Set<UUID>) -> [UUID] { ids.sorted { $0.uuidString < $1.uuidString } }
            budget.setFilters(
                accounts: sorted(accountIDs).compactMap { accountByShortcut[outcome.accounts[$0] ?? $0] },
                subcategories: sorted(subcategoryIDs).compactMap {
                    subcategoryByShortcut[outcome.subcategories[$0] ?? $0]
                },
                tags: sorted(tagIDs).compactMap { tagCopy[$0] ?? tagByID[$0] })
        }
        for line in plan.keptPlanLines {
            repoint(line, \.category, mappedCategory)
            repoint(line, \.subcategory, mappedSubcategory)
        }
        for goal in plan.keptGoals {
            // Las metas nombran sus cuentas por `shortcutID` en texto: lista, reparto inicial y movimientos.
            for (old, new) in outcome.accounts {
                for form in [old.uuidString, old.uuidString.lowercased()] {
                    let target = form == old.uuidString ? new.uuidString : new.uuidString.lowercased()
                    if goal.accountIDsRaw.contains(form) {
                        goal.accountIDsRaw = goal.accountIDsRaw.replacingOccurrences(of: form, with: target)
                    }
                    if goal.initialAllocationsRaw.contains(form) {
                        goal.initialAllocationsRaw = goal.initialAllocationsRaw.replacingOccurrences(of: form, with: target)
                    }
                    if goal.movementsRaw.contains(form) {
                        goal.movementsRaw = goal.movementsRaw.replacingOccurrences(of: form, with: target)
                    }
                }
            }
        }
        for account in plan.keptAccounts {
            let mapped = mappedShortcut(account.parentAccountID)
            if mapped != account.parentAccountID { account.parentAccountID = mapped }
        }
        for subcategory in plan.keptSubcategories {
            repoint(subcategory, \.category, mappedCategory)
        }
        return outcome
    }
}
