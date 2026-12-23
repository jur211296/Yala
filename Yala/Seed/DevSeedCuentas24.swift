//
//  DevSeedCuentas24.swift
//  Yala
//
//  Seed AISLADO para `-uitest-seed cuentas-24` (cuentas 2.4, decisión de Jürgen del 2026-12-09): 15 cuentas activas y
//  4 archivadas, para Ajustes › Cuentas con muchas filas, «Archivadas» con selección en lote y el aviso del plan gratis
//  al desarchivar, y el widget «Tu gasto del mes» con comercios y varias cuentas. Una de las activas es una tarjeta de
//  crédito con límite (para «% del límite») y otra está en dólares (para el equivalente).
//

#if DEBUG
import Foundation
import SwiftData

enum DevSeedCuentas24 {

    /// Los literales que el XCUITest busca. Viven aquí para que seed y test no diverjan.
    enum UITest {
        static let profile = "cuentas-24"
        static let activas = 15
        static let archivadas = ["Archivada QA 1", "Archivada QA 2", "Archivada QA 3", "Archivada QA 4"]
        /// La tarjeta con límite de 4.000 que debe 1.640: «41 % del límite».
        static let tarjeta = "Visa QA"
        static let tarjetaLimite: Double = 4_000
        static let tarjetaDeuda: Double = -1_640
        static let dolares = "Dólares QA"
    }

    @MainActor
    static func create(subcategoryLookup: [String: Subcategory], in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        // Dentro del mes en curso: el día 1 a mediodía o, si hoy es el día 1, hoy.
        let enElMes = calendar.date(byAdding: .hour, value: 12, to: calendar.dateInterval(of: .month, for: today)?.start ?? today)
            ?? today
        let expenseSub = subcategoryLookup.values.first { !$0.safeCategory.isIncome && !$0.isAnySystem }
        let incomeSub = subcategoryLookup.values.first { $0.safeCategory.isIncome && !$0.isAnySystem }

        func cuenta(_ name: String, _ type: AccountType, currency: String = "PEN", color: String, archived: Bool = false)
            -> Account {
            let account = Account(name: name, currencyCode: currency, colorHex: color,
                                  iconName: iconName(for: type), type: type.rawValue, isArchived: archived)
            context.insert(account)
            return account
        }
        func movimiento(_ note: String?, _ amount: Double, _ account: Account, income: Bool = false) {
            let sub = income ? incomeSub : expenseSub
            let tx = TransactionItem(
                date: enElMes, amount: amount, currencyCode: account.currencyCode, note: note,
                category: sub?.safeCategory, subcategory: sub, account: account)
            tx.createdAt = enElMes
            context.insert(tx)
            tx.recalculatePreferredCurrency(context: context)
        }

        let colores = ["#6366F1", "#4CB963", "#FF7F11", "#EC4899", "#14B8A6", "#F59E0B", "#8B5CF6", "#0EA5E9"]
        let sueldo = cuenta("Sueldo QA", .checking, color: colores[0])
        movimiento("Sueldo", 6_000, sueldo, income: true)
        movimiento("Wong", -320, sueldo)
        movimiento("Tottus", -180, sueldo)

        let visa = cuenta(UITest.tarjeta, .creditCard, color: colores[3])
        visa.creditLimit = UITest.tarjetaLimite
        movimiento("Wong", -900, visa)
        movimiento("Rappi", -740, visa)

        let dolares = cuenta(UITest.dolares, .savings, currency: "USD", color: colores[1])
        movimiento("Ahorro", 500, dolares, income: true)

        // Hasta 15 activas: cuentas sencillas, algunas con un gasto.
        let tipos: [AccountType] = [.cash, .savings, .checking, .general]
        for index in 4...UITest.activas {
            let account = cuenta("Cuenta QA \(index)", tipos[index % tipos.count], color: colores[index % colores.count])
            movimiento("Saldo inicial", 200, account, income: true)
            if index.isMultiple(of: 3) { movimiento("Plaza Vea", -45, account) }
        }

        for (index, name) in UITest.archivadas.enumerated() {
            _ = cuenta(name, .savings, color: colores[(index + 2) % colores.count], archived: true)
        }
    }
}
#endif
