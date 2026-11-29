//
//  EstadisticasPocosDatosTests.swift
//  YalaTests
//
//  Decisión 27 de la revisión 2.3 (Estadísticas con pocos datos, F2 + F1 + F4; lote 5 de 2.3): el umbral de cuatro
//  semanas de la tarjeta del día, los textos con poca historia y el cambio del saldo con la regla del Panel.
//

import Foundation
import Testing
@testable import Yala

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
    return calendar
}()

private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
}

/// Un gasto por día de la semana: `occurrences` veces cada día, con `totals` por día (1 = domingo … 7 = sábado).
private func spending(_ totals: [Int: Double], occurrences: [Int: Int]) -> [WeekdaySpending] {
    (1...7).map { weekday in
        WeekdaySpending(weekday: weekday, total: totals[weekday] ?? 0, count: totals[weekday] == nil ? 0 : 1,
                        dayOccurrences: occurrences[weekday] ?? 0)
    }
}

private func cashFlow(income: Double, expense: Double) -> CashFlowSummary {
    CashFlowSummary(
        totalIncome: income, totalExpense: expense, netFlow: income - expense, chartData: [], currencyCode: "PEN",
        incomeAmountsAreApproximate: false, expenseAmountsAreApproximate: false, amountsAreApproximate: false)
}

/// Siete días seguidos: cada día de la semana una vez (la primera semana de uso, o el día 7 de «Este mes»).
private func oneWeek(_ totals: [Int: Double]) -> [WeekdaySpending] {
    spending(totals, occurrences: Dictionary(uniqueKeysWithValues: (1...7).map { ($0, 1) }))
}

@Suite("Estadísticas · la tarjeta del día espera cuatro semanas (F1)")
struct WeekdayCardWaitsFourWeeksTests {

    @Test func firstDay_waits_andSaysTheDay27DaysLater() throws {
        let first = day(2026, 11, 1, hour: 9)
        let waiting = try #require(WeekdayDataSufficiency.waiting(firstRecordDate: first, today: day(2026, 11, 1),
                                                                   calendar: calendar))
        #expect(waiting.weeksSoFar == 0)
        #expect(calendar.isDate(waiting.readyDate, inSameDayAs: day(2026, 11, 28)),
                "Con el día 1 contado, la cuarta semana se completa el 28.")
    }

    @Test func dayThree_isWeekOne_afterSevenDays() throws {
        let first = day(2026, 11, 1)
        let afterSeven = try #require(WeekdayDataSufficiency.waiting(firstRecordDate: first, today: day(2026, 11, 7),
                                                                      calendar: calendar))
        #expect(afterSeven.weeksSoFar == 1, "El día 7 lleva 1 semana de 4.")
        let afterSix = try #require(WeekdayDataSufficiency.waiting(firstRecordDate: first, today: day(2026, 11, 6),
                                                                    calendar: calendar))
        #expect(afterSix.weeksSoFar == 0)
    }

    @Test func day27_stillWaits_day28_isReady() {
        let first = day(2026, 11, 1)
        let day27 = WeekdayDataSufficiency.waiting(firstRecordDate: first, today: day(2026, 11, 27), calendar: calendar)
        #expect(day27?.weeksSoFar == 3)
        #expect(WeekdayDataSufficiency.waiting(firstRecordDate: first, today: day(2026, 11, 28), calendar: calendar) == nil,
                "Con 28 días de historia la tarjeta sale.")
    }

    @Test func longHistory_neverWaits_evenEarlyInTheMonth() {
        // Es la historia lo que cuenta, no el período: el día 3 de «Este mes» con dos años de registros, la tarjeta sale.
        #expect(WeekdayDataSufficiency.waiting(firstRecordDate: day(2024, 11, 3), today: day(2026, 11, 3),
                                               calendar: calendar) == nil)
    }

    @Test func noRecords_doesNotWait() {
        // Sin registros la tarjeta no sale por falta de gasto; no hay nada que prometer.
        #expect(WeekdayDataSufficiency.waiting(firstRecordDate: nil, today: day(2026, 11, 3), calendar: calendar) == nil)
    }
}

@Suite("Estadísticas · textos honestos con poca historia (F2)")
struct EstadisticasHonestTextsTests {

    @Test func oneWeekPeriod_isShort_andCountsWhatWasSpent() {
        let week = oneWeek([5: 2_200, 2: 300, 6: 500])
        #expect(WeekdayDataSufficiency.shortPeriodDays(week) == 7, "«En estos 7 días gastaste».")
        #expect(WeekdayDataSufficiency.periodTotal(week) == 3_000, "La cifra es lo gastado, no una «semana tipo».")
    }

    @Test func fourWeeks_isNotShort() {
        let month = spending([5: 800], occurrences: Dictionary(uniqueKeysWithValues: (1...7).map { ($0, 4) }))
        #expect(WeekdayDataSufficiency.shortPeriodDays(month) == nil)
    }

    @Test func priciestOnASingleThursday_saysItWasOneDay() {
        #expect(WeekdayDataSufficiency.priciest(oneWeek([5: 2_314, 2: 100])) == .once(weekday: 5, amount: 2_314),
                "Un solo jueves: «El jueves gastaste más: S/ 2,314. Fue un solo día».")
    }

    @Test func priciestOnThreeThursdays_saysHowMany() {
        let tenDays = spending([5: 900, 2: 100], occurrences: [1: 2, 2: 2, 3: 2, 4: 2, 5: 3, 6: 2, 7: 2])
        #expect(WeekdayDataSufficiency.priciest(tenDays) == .few(weekday: 5, average: 300, days: 3))
    }

    @Test func priciestWithFourOrMore_isTheUsualSentence() {
        let month = spending([5: 4_000], occurrences: Dictionary(uniqueKeysWithValues: (1...7).map { ($0, 4) }))
        #expect(WeekdayDataSufficiency.priciest(month) == .usual(weekday: 5))
    }

    @Test func noPreviousPeriod_isOnset_notStable() {
        // Antes: «Tu gasto se mantiene estable» la primera semana de uso, con el período anterior en 0.
        #expect(TrendInsightLogic.finding(metric: .expense, currentTotal: 3_507, previousTotal: 0) == .onset)
        #expect(TrendInsightLogic.finding(metric: .expense, currentTotal: 0, previousTotal: 0) == .stable(metric: .expense))
    }

    @Test func cashFlowInProgress_saysSoFar() {
        let summary = cashFlow(income: 8_500, expense: 3_507)
        #expect(TrendInsightLogic.findingForCashFlow(summary: summary, periodInProgress: true)
                == .cashFlowSurplusSoFar(ratio: 242), "«vas en positivo», no «cerraste».")
        #expect(TrendInsightLogic.findingForCashFlow(summary: summary) == .cashFlowSurplus(ratio: 242),
                "Un período cerrado sigue con «cerraste».")
        let deficit = cashFlow(income: 600, expense: 1_000)
        #expect(TrendInsightLogic.findingForCashFlow(summary: deficit, periodInProgress: true)
                == .cashFlowDeficitSoFar(ratio: 60))
    }

    @Test func weekdayBullet_onASingleThursday_saysItWasOneDay() {
        #expect(TrendInsightLogic.findingForWeekday(spending: oneWeek([5: 2_314]), currencyCode: "PEN")
                == .weekdayPeakOnce(weekday: 5, amount: 2_314, currencyCode: "PEN"))
    }

    @Test func weekdayBullet_leavesWhileTheCardWaits() {
        let bullets = TrendInsightLogic.bullets(
            metric: .expense, currentTotal: 3_507, previousTotal: nil, comparisonAvailable: true, history: [],
            historyUnit: .months, cashFlowSummary: nil, weekdaySpending: oneWeek([5: 2_314]), currencyCode: "PEN",
            weekdayCardShown: false)
        #expect(!bullets.contains { $0.id == .weekday }, "Uno por gráfica visible: la tarjeta espera, su frase también.")
    }

    @Test func aStreak_silencesAStableComparison() {
        // «Tu saldo viene creciendo desde hace 3 meses» y «Tu saldo se mantiene estable» en la misma tarjeta.
        let history = (0..<4).map { TrendHistoryPoint(start: day(2026, 7 + $0, 1), income: 1_000, expense: 500) }
        let bullets = TrendInsightLogic.bullets(
            metric: .balance, currentTotal: 102, previousTotal: 100, comparisonAvailable: true, history: history,
            historyUnit: .months, cashFlowSummary: nil, weekdaySpending: [], currencyCode: "PEN")
        #expect(bullets.map(\.id) == [.trend], "Con la racha a la vista, la comparación estable se calla.")

        let noStreak = TrendInsightLogic.bullets(
            metric: .balance, currentTotal: 102, previousTotal: 100, comparisonAvailable: true, history: [],
            historyUnit: .months, cashFlowSummary: nil, weekdaySpending: [], currencyCode: "PEN")
        #expect(noStreak.map(\.id) == [.comparison], "Sin racha, la comparación estable sigue saliendo.")
    }

    @Test func highestDayOfResumen_carriesHowManyTimesItHappened() {
        let info = HighestAvgWeekdayInfo(weekdayName: "jueves", average: 2_314, dayOccurrences: 1, total: 2_314)
        #expect(info.dayOccurrences == 1)
        let legacy = HighestAvgWeekdayInfo(weekdayName: "jueves", average: 500)
        #expect(legacy.dayOccurrences == 4, "Construido sin el dato, se lee como hasta ahora.")
    }
}

@Suite("Estadísticas · la gráfica de saldo dice cuánto cambió (F4)")
struct EstadisticasSaldoCambioTests {

    private func point(_ date: Date, _ value: Double) -> BarPoint {
        BarPoint(date: date, value: value)
    }

    @Test func aWeekOfBalance_saysTheRealSizeOfTheChange() throws {
        // El caso de la revisión: de S/ 76,099 a S/ 73,356 en 7 días, −3.6 %, que en el eje parecía un desplome.
        let points = (1...7).map { point(day(2026, 11, $0), 76_099 - Double($0 - 1) * 457.17) }
        let live = point(day(2026, 11, 7), 73_356)
        let summary = try #require(PanelTrendSummaryLogic.startEnd(
            rawPoints: points, liveAnchor: live, today: day(2026, 11, 7), calendar: calendar))
        #expect(summary.startValue == 76_099)
        #expect(summary.endValue == 73_356)
        #expect(summary.endIsToday)
        let variation = try #require(summary.variation)
        #expect(abs(variation - (-3.6)) < 0.05)
    }

    @Test func aSingleDay_hasNothingToSay() {
        let only = point(day(2026, 11, 1), 1_000)
        #expect(PanelTrendSummaryLogic.startEnd(rawPoints: [only], liveAnchor: only, today: day(2026, 11, 1),
                                                calendar: calendar) == nil)
    }
}

@Suite("Estadísticas · cableado de la decisión 27 (source-scan)")
struct EstadisticasPocosDatosWiringTests {

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func noVariationChipSaysNA() throws {
        // Las filas de Distribución, Necesidades y los tops del Panel pintan este chip: «N/A» no sale en ninguna.
        let chip = try source("Yala/App/Views/Shared/VariationChip.swift")
        #expect(!chip.contains("Text(\"N/A\")"), "El chip vuelve a pintar «N/A».")
        #expect(chip.contains("} else if showNAWhenNil && size == .small {"), "Una fila sin anterior dice «Nueva».")
        #expect(chip.contains("wordChip(L10n.Finde23.variationNew)"))
    }

    @Test func trends_wiresTheWaitingCard_theBullets_andTheBalanceRow() throws {
        let trends = try source("Yala/App/Views/Statistics/TrendsTabView.swift")
        #expect(!trends.contains("showNAWhenNil: true"))
        #expect(trends.contains("WeekdayWaitingCard(waiting: waiting)"))
        #expect(trends.contains("weekdayCardShown: weekdayWaiting == nil"))
        #expect(trends.contains("periodInProgress: trendsViewModel.panelDateInterval.contains(.now)"))
        #expect(trends.contains("balanceStartEndRow"))
        #expect(trends.contains("endIsApproximate: trendsViewModel.trendFinalBalanceIsApproximate"),
                "La marca «≈» del final es la del número pintado también en un período cerrado (como el Panel).")
        #expect(trends.contains("firstRecordDate = saved.firstRecordDate"),
                "Volver a la pestaña restaura también el primer registro (`StatisticsPageMemory`).")
    }
}
