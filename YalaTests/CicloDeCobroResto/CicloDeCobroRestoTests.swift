//
//  CicloDeCobroRestoTests.swift
//  YalaTests
//
//  «Mi mes» en Presupuestos, en los avisos de Estadísticas y en Informes (YAL-27): con cobro el 25, los tres cuentan del 25
//  al 24, y sin elegirlo todo sigue por mes de calendario.
//

import Foundation
import Testing

@testable import Yala

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Lima")!
    calendar.firstWeekday = 2
    return calendar
}()

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

/// Del inicio de un día al último segundo de otro.
private func days(_ from: Date, _ to: Date) -> DateInterval {
    DateInterval(start: from, end: calendar.date(byAdding: .day, value: 1, to: to)!.addingTimeInterval(-1))
}

private func withPayday<T>(_ day: Int, _ body: () throws -> T) rethrows -> T {
    try CicloDeCobroLogic.$testDay.withValue(day, operation: body)
}

private let spanish = Locale(identifier: "es_PE")

private func budget(_ type: BudgetPeriodType = .monthly) -> Budget {
    Budget(currencyCode: "PEN", limitAmount: 1_000, name: "Comida", periodType: type.rawValue)
}

@MainActor
@Suite("Mi mes · Presupuestos")
struct CicloDeCobroBudgetTests {

    @Test("Con el ciclo, el presupuesto mensual va del 25 al 24; sin él, del 1 al 31")
    func monthlyInterval() {
        withPayday(25) {
            #expect(BudgetPeriodInterval.monthly(containing: date(2026, 12, 3), payCycle: true, calendar: calendar)
                == days(date(2026, 11, 25), date(2026, 12, 24)))
            #expect(BudgetPeriodInterval.monthly(containing: date(2026, 12, 3), payCycle: false, calendar: calendar)
                == days(date(2026, 12, 1), date(2026, 12, 31)))
        }
    }

    @Test("El ciclo solo cambia los mensuales")
    func otherTypesKeepTheCalendar() {
        withPayday(25) {
            for type in [BudgetPeriodType.weekly, .yearly] {
                let now = date(2026, 12, 3)
                #expect(BudgetPeriodInterval.current(for: budget(type), now: now, calendar: calendar, payCycle: true)
                    == BudgetPeriodInterval.current(for: budget(type), now: now, calendar: calendar))
            }
        }
    }

    @Test("Las flechas van de ciclo en ciclo sin saltarse días, también con cobro el 31")
    func steps() {
        withPayday(31) {
            var start = date(2026, 12, 31)
            for _ in 0..<14 {
                let current = BudgetPeriodInterval.monthly(containing: start, payCycle: true, calendar: calendar)
                let next = BudgetPeriodInterval.monthly(containing: start, offset: 1, payCycle: true, calendar: calendar)
                #expect(current.end.addingTimeInterval(1) == next.start)
                #expect(BudgetPeriodInterval.monthly(containing: next.start, offset: -1, payCycle: true, calendar: calendar) == current)
                start = next.start
            }
        }
    }

    @Test("El historial cuenta ciclos enteros y la carga llega al más antiguo")
    func history() {
        withPayday(25) {
            let interval = BudgetsViewModel.historyInterval(
                periodType: .monthly, offset: -5, selectedWeek: date(2026, 11, 30), selectedMonth: date(2026, 11, 25),
                selectedYear: 2026, payCycle: true, calendar: calendar)
            #expect(interval == days(date(2026, 6, 25), date(2026, 7, 24)))
            // Mirando un ciclo de hace dos años, la lectura empieza donde empieza ese ciclo, o antes.
            let start = BudgetsViewModel.transactionWindowStart(
                recurringTypes: [.monthly], uniqueStarts: [], selectedWeek: date(2026, 11, 30),
                selectedMonth: date(2024, 11, 25), selectedYear: 2026, requestedFloor: nil, payCycle: true,
                now: date(2026, 12, 3), calendar: calendar)
            #expect(start <= date(2024, 11, 25))
        }
    }

    @Test("La cabecera dice las fechas; un ciclo de otro año lleva el año; el mes de calendario, igual que antes")
    func title() {
        func title(_ month: Date, payCycle: Bool) -> String {
            BudgetPeriodTitleLogic.title(
                periodType: .monthly, week: month, month: month, year: 2026, uniqueStart: nil, uniqueEnd: nil,
                payCycle: payCycle, now: date(2026, 12, 3), calendar: calendar, locale: spanish)
        }
        withPayday(25) {
            let current = title(date(2026, 11, 25), payCycle: true)
            #expect(current.contains("25") && current.contains("24") && !current.contains("2026"), "\(current)")
            #expect(!title(date(2026, 12, 25), payCycle: true).contains("2027"), "el que viene va sin año")
            #expect(title(date(2025, 3, 25), payCycle: true).contains("2025"))
            #expect(title(date(2026, 12, 1), payCycle: false)
                == BudgetPeriodTitleLogic.monthYear(date(2026, 12, 1), calendar: calendar, locale: spanish))
        }
    }

    @Test("La rueda ofrece los ciclos, sin repetir ni dejar huecos, y nombra el actual")
    func wheel() throws {
        try withPayday(25) {
            let options = BudgetPeriodWheelSheet.payCycleOptions(
                from: date(2026, 1, 10), to: date(2027, 12, 3), now: date(2026, 12, 3), calendar: calendar, locale: spanish)
            #expect(options.first?.start == date(2025, 12, 25))
            #expect(options.last?.start == date(2027, 11, 25))
            #expect(options.count == 24)
            let current = try #require(options.first { $0.start == date(2026, 11, 25) })
            #expect(current.label.hasPrefix(CicloDeCobroText.name))
        }
    }

    private func spent(_ expenses: [TransactionItem], payCycle: Bool) -> Double {
        BudgetsViewModel.calculateSpending(
            budget: budget(), transactions: expenses,
            interval: BudgetPeriodInterval.current(
                for: budget(), now: date(2026, 12, 3, 15), calendar: calendar, payCycle: payCycle))
    }

    @Test("Un gasto del 28 de noviembre cuenta en «Mi mes» de diciembre y no en diciembre")
    func spending() {
        withPayday(25) {
            let account = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "bank")
            let food = YalaCategory(name: "Comida", colorHex: "#FF0000", isIncome: false)
            // Importes distintos: cada suma dice qué gastos entraron.
            let expenses = [(date(2026, 11, 28, 12), 100.0), (date(2026, 12, 3, 12), 10), (date(2026, 12, 26, 12), 1_000)].map {
                TransactionItem(date: $0.0, amount: -$0.1, currencyCode: "PEN", note: "x", category: food, account: account,
                                amountInPreferredCurrency: -$0.1, preferredCurrencyCode: "PEN")
            }
            #expect(spent(expenses, payCycle: true) == 110)
            // La medianoche del cobro es del ciclo que empieza, no del que acaba.
            let edges = [(date(2026, 11, 25), 1.0), (date(2026, 12, 25), 100)].map {
                TransactionItem(date: $0.0, amount: -$0.1, currencyCode: "PEN", note: "x", category: food, account: account,
                                amountInPreferredCurrency: -$0.1, preferredCurrencyCode: "PEN")
            }
            #expect(spent(edges, payCycle: true) == 1)
            #expect(spent(expenses, payCycle: false) == 1_010)
        }
    }
}

@MainActor
@Suite("Mi mes · lo que recuerda Presupuestos")
struct CicloDeCobroBudgetChoiceTests {

    private func store(day: Int?) -> (CicloDeCobroStore, UserDefaults) {
        let defaults = makeIsolatedDefaults()
        let store = CicloDeCobroStore(defaults: defaults)
        if let day { store.save(day: day) }
        return (store, defaults)
    }

    @Test("Se recuerda al volver a abrir y se borra con «Vaciar datos»")
    func remembers() {
        let (store, defaults) = store(day: 25)
        store.setBudgetsUsePayCycle(true)
        #expect(CicloDeCobroStore(defaults: defaults).budgetsUsePayCycle)
        CicloDeCobroStore.Keys.all.forEach(defaults.removeObject(forKey:))
        store.reloadFromDisk()
        #expect(!store.budgetsUsePayCycle)
    }

    @Test("Sin día elegido no hay ciclo")
    func needsADay() {
        let (store, _) = store(day: nil)
        store.setBudgetsUsePayCycle(true)
        #expect(!store.budgetsUsePayCycle)
        let viewModel = BudgetsViewModel()
        #expect(!viewModel.visit(byPayCycle: true, store: store))
        #expect(!viewModel.monthlyUsesPayCycle)
    }

    @Test("Una visita abre su mes sin cambiar lo elegido, y al salir vuelve a lo elegido")
    func visit() {
        let (store, _) = store(day: 25)
        let viewModel = BudgetsViewModel()
        // Eligió «Mensual» y llega de un aviso con «Mi mes».
        #expect(viewModel.visit(byPayCycle: true, store: store))
        #expect(viewModel.monthlyUsesPayCycle)
        #expect(!store.budgetsUsePayCycle)
        #expect(!viewModel.applyPayCycleChoice(from: store), "volver de un detalle no cambia nada")
        #expect(viewModel.endPayCycleVisit(store: store))
        #expect(!viewModel.monthlyUsesPayCycle)
        // Eligió «Mi mes» y llega de una cifra de calendario.
        viewModel.chooseMonthly(byPayCycle: true, store: store)
        #expect(viewModel.visit(byPayCycle: false, store: store))
        #expect(!viewModel.monthlyUsesPayCycle)
        #expect(store.budgetsUsePayCycle)
        #expect(viewModel.endPayCycleVisit(store: store))
        #expect(viewModel.monthlyUsesPayCycle)
    }

    @Test("Con «Mi mes» guardado, una alerta en frío abre en «Mensual» aunque la lista aparezca después")
    func coldAlertStaysOnTheCalendar() {
        let (store, _) = store(day: 25)
        store.setBudgetsUsePayCycle(true)
        let viewModel = BudgetsViewModel()
        viewModel.visit(byPayCycle: false, store: store)
        #expect(!viewModel.applyPayCycleChoice(from: store))
        #expect(!viewModel.monthlyUsesPayCycle)
    }

    @Test("Un aviso abre el ciclo de ahora aunque Presupuestos estuviera en uno anterior")
    func visitReturnsToTheCurrentCycle() {
        let (store, _) = store(day: 25)
        let viewModel = BudgetsViewModel()
        viewModel.chooseMonthly(byPayCycle: true, store: store)
        let current = viewModel.selectedMonth
        viewModel.previousPeriod()
        #expect(viewModel.selectedMonth < current)
        #expect(viewModel.visit(byPayCycle: true, store: store))
        #expect(viewModel.selectedMonth == current)
    }

    @Test("Elegir en el menú termina la visita")
    func choosingEndsTheVisit() {
        let (store, _) = store(day: 25)
        let viewModel = BudgetsViewModel()
        viewModel.visit(byPayCycle: true, store: store)
        viewModel.chooseMonthly(byPayCycle: true, store: store)
        #expect(!viewModel.endPayCycleVisit(store: store))
        #expect(viewModel.monthlyUsesPayCycle)
        #expect(store.budgetsUsePayCycle)
    }

    @Test("Cambiar el día rehace el ciclo que se ve")
    func dayChange() {
        let (store, _) = store(day: 25)
        let viewModel = BudgetsViewModel()
        viewModel.chooseMonthly(byPayCycle: true, store: store)
        store.save(day: 10)
        #expect(viewModel.applyPayCycleChoice(from: store))
    }

    @Test("Un ViewModel que nadie sincroniza sigue por mes de calendario")
    func widgetSettingsKeepTheCalendar() {
        let calendar = userConfiguredCalendar()
        let interval = withPayday(25) { BudgetsViewModel().getBudgetDateInterval(budget: budget()) }
        #expect(interval.start == calendar.startOfMonth(for: .now))
    }
}

@MainActor
@Suite("Mi mes · avisos de Estadísticas e Informes")
struct CicloDeCobroStatisticsTests {

    private func commitments(_ period: DetailPeriod, customRange: DateInterval? = nil) -> Commitments {
        InsightsCalculator.calculate(
            transactions: [], accounts: [], categories: [], budgets: [budget()], scheduledPayments: [], period: period,
            criteria: FilterCriteria(), currencyCode: "PEN", customRange: customRange
        ).commitments
    }

    @Test("El aviso de un presupuesto cierra cuando cierra el ciclo; con «Este mes», a fin de mes")
    func budgetNoticeEnd() {
        let calendar = userConfiguredCalendar()
        withPayday(25) {
            let cycle = CicloDeCobroLogic.cycle(containing: .now, calendar: calendar)
            #expect(commitments(.payCycle).budgets.first?.periodEnd == cycle.end)
            let month = BudgetPeriodInterval.month(startingAt: calendar.startOfMonth(for: .now), calendar: calendar)
            #expect(commitments(.thisMonth).budgets.first?.periodEnd == month.end)
            // Dos ciclos atrás con las flechas: guardado como rango, sigue siendo «Mi mes».
            let older = CicloDeCobroLogic.cycle(containing: .now, offset: -2, calendar: calendar)
            #expect(commitments(.custom, customRange: older).budgets.first?.periodEnd == cycle.end)
        }
    }

    @Test("El ritmo de gastos hormiga cierra con los días del ciclo")
    func antPace() {
        withPayday(25) {
            // Del 25 nov al 3 dic van 9 días de 30.
            #expect(AntExpensesPaceLogic.pace(
                total: 90, period: .payCycle, countedDays: 9, now: date(2026, 12, 3, 12), calendar: calendar)
                == .closesMonth(300))
            // Ciclo de 31 días, del 25 dic al 24 ene.
            #expect(AntExpensesPaceLogic.pace(
                total: 100, period: .payCycle, countedDays: 10, now: date(2027, 1, 3, 12), calendar: calendar)
                == .closesMonth(310))
            #expect(AntExpensesPaceLogic.pace(
                total: 90, period: .thisMonth, countedDays: 9, now: date(2026, 12, 9, 12), calendar: calendar)
                == .closesMonth(310))
        }
    }

    @Test("Informes nombra el ciclo por sus fechas y lo compara con el anterior")
    func reportNames() throws {
        try withPayday(25) {
            let now = date(2026, 12, 3, 12)
            let current = ComparativeLabelsLogic.currentName(
                period: .lastPayCycle, customRange: nil, now: now, calendar: calendar, locale: spanish)
            #expect(current.isDayRange)
            #expect(current.column.contains("25") && current.column.contains("24"), "\(current.column)")
            let compared = try #require(ComparativeLabelsLogic.comparedName(
                period: .payCycle, mode: .month, customRange: nil, dataEnd: nil, now: now, calendar: calendar, locale: spanish))
            #expect(compared.column.contains("25"), "\(compared.column)")
            #expect(DetailPeriod.payCycle.dateInterval(customRange: nil, now: now, calendar: calendar).start == date(2026, 11, 25))
        }
    }
}
