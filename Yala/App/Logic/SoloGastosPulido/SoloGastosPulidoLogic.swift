//
//  SoloGastosPulidoLogic.swift
//  Yala
//
//  «Solo gastos», lote E de la auditoría 2.4 (pulido, 2026-12). Con el modo todo lo que se ve es gasto, así que un gasto
//  va sin signo menos: detalle de cuenta, filas y total del día de Registros, Bandeja y Pagos planificados. Es la misma
//  regla que el widget de flujo aplica desde 2.2 (`CashFlowWidget`, `forceSign: !entry.isExpensesOnly`). Lo que no es
//  gasto (un ingreso, una transferencia, un ajuste de saldo) conserva su signo, y sin el modo nada cambia.
//

import Foundation

enum SoloGastosPulidoLogic {

    /// El importe que se pinta: con el modo, un gasto sin signo; lo demás, tal cual.
    static func shownAmount(_ amount: Double, isExpense: Bool, isExpensesOnlyMode: Bool) -> Double {
        isExpensesOnlyMode && isExpense ? abs(amount) : amount
    }

    /// Un registro es «gasto» para el signo si no es ajuste ni transferencia y no es ingreso.
    static func isExpense(balanceAdjustmentType: String?, isIncome: Bool) -> Bool {
        balanceAdjustmentType == nil && !isIncome
    }

    /// El importe de un registro tal como se pinta, con el modo leído de la sesión.
    @MainActor
    static func shownAmount(_ record: TransactionItem) -> Double {
        shownAmount(
            record.amount,
            isExpense: isExpense(
                balanceAdjustmentType: record.balanceAdjustmentType,
                isIncome: TransactionClassificationLogic.isIncome(record)),
            isExpensesOnlyMode: SessionState.shared.isExpensesOnlyMode)
    }

    /// El prefijo de la fila de un pago planificado: «+» un ingreso; «-» un gasto, salvo con el modo.
    static func scheduledPrefix(isIncome: Bool, isExpensesOnlyMode: Bool) -> String {
        if isIncome { return "+" }
        return isExpensesOnlyMode ? "" : "-"
    }

    /// Lo que «Te falta pagar» deja fuera: con el modo no se habla de ingresos.
    static func scheduledHeroScope(isExpensesOnlyMode: Bool) -> String {
        isExpensesOnlyMode ? SoloGastosPulidoText.scheduledHeroScope : L10n.UXL10.heroScope
    }
}
