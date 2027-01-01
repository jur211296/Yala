//
//  DevSeedParidad4Registros.swift
//  Yala
//
//  Fixture de QA (`-uitest-seed-paridad4-registros`, YAL-887): lo que los filtros y el detalle de un registro no enseñaban
//  y Yala web sí. Aditivo a `-uitest-seed`.
//
//  - «Tarjeta vieja», archivada, con un gasto; una transferencia entre ella y la cuenta principal.
//  - «Comida de oficina», subcategoría oculta en la primera categoría de gasto, y «Mudanza», categoría oculta.
//  - «Viaje 2024», etiqueta inactiva.
//  - «Gimnasio», cobrado hoy por un pago planificado desde la cuenta de la meta «Vacaciones»; «Cajero», sin categoría;
//    «Mercado», de solo fecha (medianoche), sin hora que enseñar.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedParidad4Registros {

    static let argumento = "-uitest-seed-paridad4-registros"

    static var pedido: Bool {
        UITestHooks.isActive && ProcessInfo.processInfo.arguments.contains(argumento)
    }

    @MainActor
    static func create(in context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        let accounts: [Account]
        let categories: [Category]
        do {
            accounts = try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)]))
            categories = try context.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))
        } catch {
            print("DevSeedParidad4Registros: Error: \(error)")
            return
        }
        let preferred = CurrencyDefaults.currentPreferred
        guard let main = accounts.first(where: {
            !$0.isSystemAccount && !$0.excludeFromStatistics && $0.currencyCode == preferred
        }), let food = categories.first(where: { !$0.isIncome && !$0.isSystem && $0.isVisible }) else { return }

        let old = Account(
            name: "Tarjeta vieja", currencyCode: preferred, colorHex: "#64748B", iconName: "creditcard", type: main.type,
            isArchived: true)
        context.insert(old)
        let hidden = Subcategory(name: "Comida de oficina", isDefaultSeed: false, isVisible: false, sortOrder: 99, category: food)
        context.insert(hidden)
        let moving = Category(name: "Mudanza", colorHex: "#64748B", isIncome: false, isDefaultSeed: false, isVisible: false, sortOrder: 99)
        context.insert(moving)
        let boxes = Subcategory(name: "Cajas", isDefaultSeed: false, category: moving)
        context.insert(boxes)
        let tag = Tag(name: "Viaje 2024", isActive: false)
        context.insert(tag)
        let gym = ScheduledPayment(name: "Gimnasio", amount: 120, currencyCode: preferred, account: main, nextDueDate: now)
        context.insert(gym)
        context.insert(SavingsGoal(name: "Vacaciones", targetAmount: 3000, currencyCode: preferred, accountIDs: [main.shortcutID]))

        let today = calendar.startOfDay(for: now)
        func add(
            _ note: String, _ amount: Double, at date: Date, account: Account, subcategory: Subcategory? = nil,
            tags: [Tag] = [], pair: String? = nil
        ) -> TransactionItem {
            let item = TransactionItem(
                date: date, amount: amount, currencyCode: preferred, note: note, category: subcategory?.category,
                subcategory: subcategory, account: account, tags: tags, amountInPreferredCurrency: amount,
                preferredCurrencyCode: preferred)
            item.createdAt = date
            if let pair {
                item.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer
                item.transferPairID = pair
            }
            context.insert(item)
            return item
        }
        // Antes de las 7:45 vale la hora de ahora: nada queda en el futuro.
        let morning = min(now, today.addingTimeInterval(7.75 * 3600))
        add("Gimnasio", -120, at: morning, account: main, subcategory: hidden).scheduledPaymentID = gym.id.uuidString
        _ = add("Cajero", -50, at: morning, account: main)
        _ = add("Mercado", -64, at: today, account: main, subcategory: hidden, tags: [tag])
        _ = add("Cajas grandes", -90, at: today, account: old, subcategory: boxes)
        let pair = UUID().uuidString
        _ = add("Paso a la otra cuenta", -200, at: morning, account: main, pair: pair)
        _ = add("Paso a la otra cuenta", 200, at: morning, account: old, pair: pair)
        do {
            try context.save()
        } catch {
            print("DevSeedParidad4Registros: Error: \(error)")
        }
        SessionState.shared.incrementDataVersion()
    }
}
#endif
