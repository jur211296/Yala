//
//  AccountSpendingLogic.swift
//  Yala
//
//  Lo gastado por una cuenta en un período: la regla única que leen la tarjeta de cuenta del Panel
//  (`PanelViewModel.calculateAccountPeriodExpenses`) y la vista de cuenta (`AccountDetailCalculator`), para que las dos
//  no puedan contradecirse.
//
//  - **Qué cuenta**: un registro normal (sin ajuste ni transferencia) que es gasto con la regla de toda la app
//    (`TransactionClassificationLogic`: la categoría manda; sin categoría, el signo). Hasta el 2026-10-23 un gasto sin
//    categoría no contaba aquí y sí en Registros.
//  - **Cuánto aporta**: su importe con el signo cambiado. Un gasto de −100 suma 100 y una devolución de +30 en una
//    categoría de gasto resta 30, como acumulan Registros y Tendencias (`TransactionClassificationLogic` + suma con
//    signo). Hasta el 2026-10-10 se sumaba el valor absoluto y la devolución SUBÍA lo gastado.
//  - El neto puede ser negativo si en el período se devolvió más de lo que se gastó: se enseña tal cual.
//

import Foundation

enum AccountSpendingLogic {

    /// `true` si el registro cuenta como gasto de su cuenta.
    nonisolated static func countsAsSpending(adjustmentType: String?, categoryIsIncome: Bool?, amount: Double) -> Bool {
        adjustmentType == nil
            && !TransactionClassificationLogic.isIncome(categoryIsIncome: categoryIsIncome, signedAmount: amount)
    }

    /// Lo que el registro aporta a lo gastado, o `nil` si no cuenta. Positivo para un gasto, negativo para una
    /// devolución. `adjusted` es lo que cuenta si no es su importe («mi parte» de un gasto con devoluciones): de qué lado cae
    /// lo decide siempre `amount`, o un gasto sin categoría al que devolvieron de más pasaría a ingreso.
    nonisolated static func spending(
        amount: Double, adjusted: Double? = nil, adjustmentType: String?, categoryIsIncome: Bool?
    ) -> Double? {
        guard countsAsSpending(adjustmentType: adjustmentType, categoryIsIncome: categoryIsIncome, amount: amount)
        else { return nil }
        return -(adjusted ?? amount)
    }

    /// Lo gastado por cada cuenta de `accounts` en `interval`, en la moneda de la cuenta. Es lo que enseña la tarjeta de
    /// cuenta del Panel en modo «solo gastos». Un gasto con devoluciones cuenta «mi parte» en su cuenta y en su fecha
    /// (`adjustment.refundsOnly`: los gastos de grupo siguen enteros aquí). `key` identifica la cuenta (en producción, su
    /// `persistentModelID`).
    static func spentByAccount<Key: Hashable>(
        _ transactions: [TransactionItem],
        accounts: [Key],
        in interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none,
        key: (Account) -> Key
    ) -> [Key: Double] {
        var result: [Key: Double] = [:]
        for account in accounts { result[account] = 0 }
        let refunds = adjustment.refundsOnly
        for transaction in transactions {
            guard let account = transaction.account else { continue }
            let accountKey = key(account)
            guard let previous = result[accountKey] else { continue }
            guard interval.contains(transaction.date), !refunds.isSuppressed(transaction) else { continue }
            guard let spent = spending(
                amount: transaction.amount,
                adjusted: refunds.amount(transaction),
                adjustmentType: transaction.balanceAdjustmentType,
                categoryIsIncome: transaction.category?.isIncome
            ) else { continue }
            result[accountKey] = previous + spent
        }
        return result
    }
}
