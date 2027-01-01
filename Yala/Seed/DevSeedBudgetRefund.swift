//
//  DevSeedBudgetRefund.swift
//  Yala
//
//  Fixture de QA (`-uitest-seed-budget-refund`, YAL-915, 31-dic-2026): un presupuesto mensual de 1.000, «QA devolución»,
//  filtrado por su propia etiqueta, con 276 de otros gastos, uno de 100 y los 85 que devolvieron de él. Lleva 291; cuando
//  la devolución se sumaba decía 461. Aditivo al perfil de `-uitest-seed`: necesita una cuenta.
//  Con `-uitest-refund-linked` (YAL-927) los 85 llegan en tres devoluciones unidas a la cena: «mi parte» es 15.
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedBudgetRefund {

    static let name = "QA devolución"
    static let limit: Double = 1_000
    /// Nota, importe con su signo y subcategoría.
    static let records: [(note: String, amount: Double, subcategory: String)] = [
        ("Otros gastos", -276, L10n.Subcategory.publicTransport),
        ("Cena con amigos", -100, L10n.Subcategory.restaurants),
        ("Me devolvieron la cena", 85, L10n.Subcategory.restaurants),
    ]

    /// Las tres devoluciones unidas a «Cena con amigos».
    static let linkedRefunds: [(note: String, amount: Double)] = [
        ("Ana Torres", 30), ("Luis Paredes", 30), ("Marta Quispe", 25),
    ]
    private static var linksRefunds: Bool { ProcessInfo.processInfo.arguments.contains("-uitest-refund-linked") }

    @MainActor
    static func create(in context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        let accounts: [Account]
        let subcategories: [Subcategory]
        do {
            accounts = try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)]))
            subcategories = try context.fetch(FetchDescriptor<Subcategory>())
        } catch {
            print("DevSeedBudgetRefund: Error: \(error)")
            return
        }
        let preferred = CurrencyDefaults.currentPreferred
        guard let account = accounts.first(where: {
            !$0.isSystemAccount && !$0.excludeFromStatistics && $0.currencyCode == preferred
        }) else { return }

        let tag = Tag(name: name)
        context.insert(tag)
        context.insert(Budget(
            currencyCode: preferred, limitAmount: limit, name: name, periodType: "monthly", tags: [tag]))
        let date = max(calendar.startOfDay(for: now), now.addingTimeInterval(-60))
        let bag = linksRefunds ? "qa-refund-bag" : nil
        let rows = bag == nil ? records : records.filter { $0.amount < 0 }
            + linkedRefunds.map { ($0.note, $0.amount, L10n.Subcategory.restaurants) }
        for record in rows {
            let sub = subcategories.first { $0.name == record.subcategory && $0.category?.isIncome == false }
            let row = TransactionItem(
                date: date,
                amount: record.amount,
                currencyCode: account.currencyCode,
                note: record.note,
                category: sub?.category,
                subcategory: sub,
                account: account,
                tags: [tag],
                amountInPreferredCurrency: record.amount,
                preferredCurrencyCode: preferred,
                isExchangeRateProvisional: false
            )
            if record.subcategory == L10n.Subcategory.restaurants { row.refundBagID = bag }
            context.insert(row)
        }
        do {
            try context.save()
        } catch {
            print("DevSeedBudgetRefund: Error: \(error)")
        }
        SessionState.shared.incrementDataVersion()
    }
}
#endif
