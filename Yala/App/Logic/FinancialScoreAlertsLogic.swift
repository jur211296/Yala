//
//  FinancialScoreAlertsLogic.swift
//  Yala
//
//  Decisión 9 de la revisión 2.3 (Panel, PN-2 · B): la nota de salud daba 99 y «¡Vas increíble!» con un presupuesto
//  pasado y una cuenta en −S/ 53,738.91 a la vista. La nota no cambia de fórmula; la tarjeta dice lo que va mal y ella
//  no ve, y el mensaje deja de felicitar con alertas. Aquí se decide qué es una alerta; los textos son de la vista.
//

import Foundation
import SwiftData

/// Lo que va mal HOY, para la nota de salud.
struct FinancialScoreAlerts: Equatable {

    /// Presupuestos activos cuyo período en curso ya se pasó del límite, por nombre. La nota ya los cuenta: desde el
    /// 22-nov-2026 un presupuesto cuenta desde el período en que se creó (`FinancialScoreCalculator.bucketIsValid`).
    var overBudgets: [String] = []
    /// Cuentas con saldo negativo, por nombre. Sin tarjetas de crédito: ahí el negativo es lo que debes, no un rojo.
    var negativeAccounts: [String] = []

    /// Lo que va mal y la nota no ve: las cuentas en negativo. Un presupuesto pasado ya no sale aquí, porque la nota
    /// lo cuenta. En «Solo gastos» no hay saldos que valgan (no se apuntan ingresos) y las cuentas no salen.
    func unseen(isExpensesOnlyMode: Bool) -> [Unseen] {
        isExpensesOnlyMode ? [] : negativeAccounts.map(Unseen.negativeAccount)
    }

    /// Hay algo que mirar: con eso la hoja no felicita aunque la nota sea alta.
    func hasAlerts(isExpensesOnlyMode: Bool) -> Bool {
        !overBudgets.isEmpty || (!isExpensesOnlyMode && !negativeAccounts.isEmpty)
    }

    enum Unseen: Equatable {
        case negativeAccount(String)
    }
}

enum FinancialScoreAlertsLogic {

    /// Las alertas de hoy. Vacías si el período de la nota no incluye hoy: una alerta de hoy bajo «Mes pasado» hablaría
    /// de otra cosa que la nota. Recorre los movimientos de una vez con `AlertasPorTramos`, el mismo cuerpo que la nota
    /// del Panel recorre por tramos.
    static func alerts(
        transactions: [TransactionItem],
        budgets: [Budget],
        accounts: [Account],
        periodInterval: DateInterval,
        now: Date,
        calendar: Calendar,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> FinancialScoreAlerts {
        var enCurso = AlertasPorTramos(
            transactions: transactions, budgets: budgets, accounts: accounts, periodInterval: periodInterval,
            now: now, calendar: calendar, adjustment: adjustment, converter: converter, movimientosEn: movimientosEn
        )
        if enCurso.sumaMovimientos {
            for tx in transactions { enCurso.sumar(tx) }
        }
        return enCurso.resultado()
    }

    /// Las alertas, con las cuentas en rojo sumadas fila a fila (lote 9 de eficiencia, 28-nov-2026). Con 16.004
    /// movimientos en el iPhone 14 los saldos por cuenta de la nota eran un tramo de ~140 ms sin ceder: el Panel suma por
    /// tramos y cede entre uno y otro (`FinancialScoreCalculator.plan`). Los presupuestos pasados se calculan al empezar:
    /// buscan por intervalo (`movimientosEn`) y no recorren el historial entero.
    struct AlertasPorTramos {
        /// `nil` si el período no incluye hoy: no hay alertas.
        private let overBudgets: [String]?
        private var cuentasEnRojo: SumaCuentasEnRojo?

        init(
            transactions: [TransactionItem],
            budgets: [Budget],
            accounts: [Account],
            periodInterval: DateInterval,
            now: Date,
            calendar: Calendar,
            adjustment: GroupBridgeStatsAdjustment,
            converter: CurrencyConverting,
            movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
        ) {
            guard periodInterval.contains(now) else {
                overBudgets = nil
                cuentasEnRojo = nil
                return
            }
            overBudgets = FinancialScoreAlertsLogic.overBudgets(
                transactions: transactions, budgets: budgets, now: now, calendar: calendar,
                adjustment: adjustment, converter: converter, movimientosEn: movimientosEn
            )
            cuentasEnRojo = SumaCuentasEnRojo(accounts: accounts, now: now, converter: converter)
        }

        /// Si hace falta recorrer los movimientos: sin cuentas que mirar, no.
        var sumaMovimientos: Bool { cuentasEnRojo != nil }

        mutating func sumar(_ tx: TransactionItem) {
            cuentasEnRojo?.sumar(tx)
        }

        func resultado() -> FinancialScoreAlerts {
            guard let overBudgets else { return FinancialScoreAlerts() }
            return FinancialScoreAlerts(overBudgets: overBudgets, negativeAccounts: cuentasEnRojo?.nombres() ?? [])
        }
    }

    /// Lo gastado con la cuenta de Planificación (`BudgetsViewModel.calculateSpending`) en el período EN CURSO de cada
    /// presupuesto (`BudgetPeriodInterval.current`), y «pasado» con la regla de la fila (`BudgetRemainingLogic.isOver`).
    ///
    /// `movimientosEn` (lote 4 de eficiencia) da los movimientos de un intervalo sin recorrer los 16 mil por presupuesto
    /// (`IndiceFechasMovimientos`, en el orden original): `calculateSpending` filtra igual por dentro, así que la cifra es
    /// la misma.
    static func overBudgets(
        transactions: [TransactionItem],
        budgets: [Budget],
        now: Date,
        calendar: Calendar,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting,
        movimientosEn: ((DateInterval) -> [TransactionItem])? = nil
    ) -> [String] {
        budgets
            .filter(\.isActive)
            .compactMap { budget -> String? in
                let current = BudgetPeriodInterval.current(for: budget, now: now, calendar: calendar)
                guard current.contains(now) else { return nil }
                // El límite que se ve en Planificación: con una regla («20 % de lo que ganas») no es `limitAmount`
                // (YAL-61, 14-dic-2026).
                let limit = LimiteDelPresupuesto.delPeriodo(budget, intervalo: current, ahora: now, calendar: calendar).limite
                guard limit > 0 else { return nil }
                let spent = BudgetsViewModel.calculateSpending(
                    budget: budget, transactions: movimientosEn?(current) ?? transactions, interval: current,
                    adjustment: adjustment, converter: converter
                )
                guard BudgetRemainingLogic.isOver(limit: limit, spent: spent) else { return nil }
                return budget.name
            }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// El saldo de hoy de cada cuenta, el de su tarjeta en el carrusel (`AccountBalanceCalculator`). Fuera: tarjetas de
    /// crédito y sus líneas (el negativo es la deuda), cuentas de Grupos y las que no suman en un saldo
    /// (`Account.sumsInBalance`: excluidas de las estadísticas o archivadas, decisión 6 de 2.3).
    static func negativeAccounts(
        accounts: [Account],
        transactions: [TransactionItem],
        now: Date,
        converter: CurrencyConverting
    ) -> [String] {
        guard var suma = SumaCuentasEnRojo(accounts: accounts, now: now, converter: converter) else { return [] }
        for tx in transactions { suma.sumar(tx) }
        return suma.nombres()
    }

    /// Las cuentas en rojo, fila a fila: la regla entera de `negativeAccounts`. Los saldos son los de
    /// `AccountBalanceCalculator.SumaSaldosPorCuenta`, la misma suma de la tarjeta de cada cuenta. `nil` si no hay
    /// ninguna cuenta que mirar.
    struct SumaCuentasEnRojo {
        private let watched: [Account]
        private var saldos: AccountBalanceCalculator.SumaSaldosPorCuenta

        init?(accounts: [Account], now: Date, converter: CurrencyConverting) {
            let watched = accounts.filter { FinancialScoreAlertsLogic.isWatched($0) }
            guard !watched.isEmpty else { return nil }
            self.watched = watched
            saldos = AccountBalanceCalculator.SumaSaldosPorCuenta(accounts: watched, asOf: now, converter: converter)
        }

        mutating func sumar(_ tx: TransactionItem) {
            saldos.sumar(tx)
        }

        func nombres() -> [String] {
            let balances = saldos.saldos
            return watched
                .filter { account in
                    let value = ((balances[account.persistentModelID] ?? 0) as NSDecimalNumber).doubleValue
                    return value < 0 && !CurrencyFormattingHelper.isShownAsZero(value)
                }
                .map(\.name)
                .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        }
    }

    static func isWatched(_ account: Account) -> Bool {
        account.sumsInBalance
            && !account.isSystemAccount
            && account.parentAccountID == nil
            && AccountType(rawValue: account.type) != .creditCard
    }
}
