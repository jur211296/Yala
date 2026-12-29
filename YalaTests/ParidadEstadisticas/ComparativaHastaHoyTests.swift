//
//  ComparativaHastaHoyTests.swift
//  YalaTests
//
//  EST-03 (YAL-829): la Comparativa de Reportes compara un período en curso hasta el día equivalente a HOY, como Resumen,
//  Tendencias, Distribución y Yala web. Cortaba en el último día con registros: el 29 de diciembre, con el último gasto el
//  20, los S/ 500 del 25 de noviembre no entraban.
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Comparativa · el anterior llega hasta el día equivalente a hoy", .serialized)
struct ComparativaHastaHoyTests {

    private let account = Account(name: "Cash", currencyCode: "PEN", colorHex: "#000000", iconName: "banknote", type: "cash")
    private let food = YalaCategory(name: "Food", colorHex: "#000000", isIncome: false)

    private func date(_ y: Int, _ m: Int, _ d: Int) throws -> Date {
        try #require(userConfiguredCalendar().date(from: DateComponents(year: y, month: m, day: d, hour: 12)))
    }

    private func expense(_ amount: Double, on day: Date) -> TransactionItem {
        let tx = TransactionItem(
            date: day, amount: -amount, currencyCode: "PEN", note: "", category: food, account: account,
            amountInPreferredCurrency: -amount
        )
        tx.preferredCurrencyCode = "PEN"
        return tx
    }

    private func previousNet(_ period: DetailPeriod, now: Date, _ transactions: [TransactionItem]) throws -> Double {
        let session = SessionState.shared
        let saved = (session.selectedAccountIDs, session.selectedCategoryIDs, session.selectedSubcategoryIDs,
                     session.selectedNeeds, session.selectedTransactionNatures, session.selectedTags,
                     session.selectedCurrencies, session.amountCondition, session.searchText, session.excludedFilterSets)
        let defaults = UserDefaults.standard
        let weekday = defaults.object(forKey: "firstWeekday")
        defaults.set(2, forKey: "firstWeekday")
        defer {
            session.selectedAccountIDs = saved.0
            session.selectedCategoryIDs = saved.1
            session.selectedSubcategoryIDs = saved.2
            session.selectedNeeds = saved.3
            session.selectedTransactionNatures = saved.4
            session.selectedTags = saved.5
            session.selectedCurrencies = saved.6
            session.amountCondition = saved.7
            session.searchText = saved.8
            session.excludedFilterSets = saved.9
            if let weekday { defaults.set(weekday, forKey: "firstWeekday") } else { defaults.removeObject(forKey: "firstWeekday") }
        }
        let vm = FinancialReportViewModel()
        vm.clearFilters()
        vm.calculateReport(
            transactions: transactions, accounts: [account], preferredCurrency: "PEN", now: now, period: period,
            comparisonMode: .month, expensesOnly: false
        )
        return try #require(vm.netFlowPrevious)
    }

    /// El ejemplo del ticket, en los dos períodos de un mes («Mi mes» sin configurar empieza el 1).
    @Test("29 de diciembre, último registro el 20: los S/ 500 del 25 de noviembre entran", arguments: [DetailPeriod.thisMonth, .payCycle])
    func monthsReachToday(_ period: DetailPeriod) throws {
        let net = try previousNet(period, now: date(2026, 12, 29), [
            expense(80, on: date(2026, 12, 20)),
            expense(100, on: date(2026, 11, 10)),
            expense(500, on: date(2026, 11, 25)),
            expense(900, on: date(2026, 11, 30)), // después del día equivalente a hoy
        ])
        #expect(abs(net + 600) < 0.001)
    }

    @Test("Esta semana: el martes de la anterior entra aunque hoy, martes, no haya registros")
    func weekReachesToday() throws {
        let net = try previousNet(.thisWeek, now: date(2026, 12, 29), [
            expense(10, on: date(2026, 12, 28)),
            expense(30, on: date(2026, 12, 22)),
            expense(70, on: date(2026, 12, 23)),
        ])
        #expect(abs(net + 30) < 0.001)
    }

    @Test("Este año: lo del 25 de diciembre pasado entra; lo del 30, no")
    func yearReachesToday() throws {
        let net = try previousNet(.thisYear, now: date(2026, 12, 29), [
            expense(10, on: date(2026, 12, 20)),
            expense(40, on: date(2025, 12, 25)),
            expense(70, on: date(2025, 12, 30)),
        ])
        #expect(abs(net + 40) < 0.001)
    }

    @Test("Un mes cerrado se compara con el anterior entero")
    func closedMonthIsWhole() throws {
        let net = try previousNet(.lastMonth, now: date(2026, 12, 29), [
            expense(10, on: date(2026, 11, 5)),
            expense(25, on: date(2026, 10, 31)),
        ])
        #expect(abs(net + 25) < 0.001)
    }
}
