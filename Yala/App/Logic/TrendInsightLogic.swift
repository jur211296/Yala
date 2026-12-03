//
//  TrendInsightLogic.swift
//  Yala
//
//  Pure-logic helper del Trend Insight Card (final de Tendencias).
//  Devuelve enums; la localización vive en el callsite UI
//  (TrendsTabView.findingText). Sin dependencias de L10n para permitir tests
//  deterministas sin Bundle lookup.
//
//  V2 (ticket trends-insight-card-v2-bullets): la card es un resumen en bullets,
//  uno por gráfica visible — Tendencia, Comparativa, Flujo de efectivo y Día de
//  la semana. Cada bullet es una `TrendInsightBullet`; las que no tienen dato se
//  omiten (D1: adaptativo, máximo 4).
//

import Foundation

enum TrendInsightFinding: Equatable {
    case onset
    case variationUp(percent: Int, metric: TrendMetric)
    case variationDown(percent: Int, metric: TrendMetric)
    case stable(metric: TrendMetric)
    // V2 — Tendencia (Rule TREND_SOSTENIDO): racha que termina en el último
    // período COMPLETO. `periods` = longitud de la racha (pasos para ingresos y
    // gastos; períodos con neto del mismo signo para balance).
    case sustainedUp(periods: Int, unit: TrendHistoryUnit, metric: TrendMetric)
    case sustainedDown(periods: Int, unit: TrendHistoryUnit, metric: TrendMetric)
    // V2 — Flujo de efectivo. `ratio` = ingresos / gastos en %.
    case cashFlowSurplus(ratio: Int)
    case cashFlowDeficit(ratio: Int)
    /// El período sigue en curso: «vas en positivo», no «cerraste en positivo» (decisión 27 de 2.3, F2).
    case cashFlowSurplusSoFar(ratio: Int)
    case cashFlowDeficitSoFar(ratio: Int)
    case cashFlowNoIncome
    // V2 — Día de la semana con mayor gasto promedio (1 = domingo … 7 = sábado).
    case weekdayPeak(weekday: Int, average: Double, currencyCode: String)
    /// Ese día salió una sola vez en el período: «El jueves gastaste más: S/ X. Fue un solo día» (F2).
    case weekdayPeakOnce(weekday: Int, amount: Double, currencyCode: String)
    /// Dos o tres veces: «… en promedio, de 3 días» (F2).
    case weekdayPeakFew(weekday: Int, average: Double, days: Int, currencyCode: String)
}

/// Un hallazgo + la gráfica de la que habla. El `id` fija el orden y el icono
/// contextual del bullet.
struct TrendInsightBullet: Equatable, Identifiable {
    enum Source: String, Equatable, CaseIterable {
        case trend, comparison, cashFlow, weekday
    }
    let id: Source
    let finding: TrendInsightFinding
}

enum TrendInsightLogic {

    /// Umbral de variación por debajo del cual el cambio se considera estable.
    static let stabilityThreshold = 0.05

    /// Longitud mínima de racha para que haya bullet de Tendencia.
    static let minimumStreak = 3

    /// Decide el hallazgo de Comparativa según los inputs disponibles.
    ///
    /// Prioridad:
    ///   1. ONSET → previousTotal == nil (sin historial comparable), o el anterior en 0 con algo ahora: decía «Tu gasto se
    ///      mantiene estable» la primera semana de uso (decisión 27 de 2.3, F2).
    ///   2. STABILITY → los dos en 0, o |variation| < 5%.
    ///   3. VARIATION significativa → up/down con porcentaje redondeado.
    static func finding(
        metric: TrendMetric,
        currentTotal: Double,
        previousTotal: Double?
    ) -> TrendInsightFinding {
        guard let prev = previousTotal else { return .onset }
        guard prev != 0 else { return currentTotal == 0 ? .stable(metric: metric) : .onset }

        let variation = (currentTotal - prev) / abs(prev)
        if abs(variation) < stabilityThreshold { return .stable(metric: metric) }

        let percent = Int((abs(variation) * 100).rounded())
        return variation > 0
            ? .variationUp(percent: percent, metric: metric)
            : .variationDown(percent: percent, metric: metric)
    }

    /// Rule TREND_SOSTENIDO sobre el histórico de períodos COMPLETOS (el actual
    /// queda fuera: va a mitad y compararlo con períodos enteros sesga a la baja).
    ///
    /// - Ingresos / gastos: cuenta los pasos consecutivos, desde el más reciente,
    ///   en los que el total sube (o baja) al menos un 5 %. Un paso desde 0 corta
    ///   la racha: no hay porcentaje.
    /// - Balance: cuenta los períodos consecutivos, desde el más reciente, con
    ///   neto del mismo signo — neto positivo es balance que crece.
    ///
    /// `history` va del más antiguo al más reciente. Devuelve `nil` sin unidad o
    /// si la racha no llega a `minimumStreak`.
    static func findingForTrend(
        metric: TrendMetric,
        history: [TrendHistoryPoint],
        unit: TrendHistoryUnit?
    ) -> TrendInsightFinding? {
        guard let unit else { return nil }

        switch metric {
        case .balance:
            let nets = history.map(\.net)
            guard let last = nets.last, last != 0 else { return nil }
            let positive = last > 0
            var streak = 0
            for net in nets.reversed() {
                guard net != 0, (net > 0) == positive else { break }
                streak += 1
            }
            guard streak >= minimumStreak else { return nil }
            return positive
                ? .sustainedUp(periods: streak, unit: unit, metric: metric)
                : .sustainedDown(periods: streak, unit: unit, metric: metric)

        case .expense, .income:
            let values = history.map { metric == .expense ? $0.expense : $0.income }
            guard values.count >= 2 else { return nil }
            var direction = 0   // +1 sube, -1 baja
            var streak = 0
            for index in stride(from: values.count - 1, to: 0, by: -1) {
                let current = values[index]
                let previous = values[index - 1]
                guard previous > 0 else { break }
                let variation = (current - previous) / previous
                let step: Int
                if variation >= stabilityThreshold {
                    step = 1
                } else if variation <= -stabilityThreshold {
                    step = -1
                } else {
                    break
                }
                if direction == 0 { direction = step }
                guard step == direction else { break }
                streak += 1
            }
            guard streak >= minimumStreak else { return nil }
            return direction > 0
                ? .sustainedUp(periods: streak, unit: unit, metric: metric)
                : .sustainedDown(periods: streak, unit: unit, metric: metric)
        }
    }

    /// Flujo de efectivo: dirección del neto + cobertura ingresos/gastos.
    /// Sin gasto no hay bullet (no hay cobertura que contar).
    /// `periodInProgress`: el período llega a hoy y aún no se cerró, así que la frase habla de lo que «llevas».
    static func findingForCashFlow(summary: CashFlowSummary, periodInProgress: Bool = false) -> TrendInsightFinding? {
        guard summary.totalExpense > 0 else { return nil }
        guard summary.totalIncome > 0 else { return .cashFlowNoIncome }
        let coverage = summary.totalIncome / summary.totalExpense * 100
        // En déficit se trunca: 996 de 1000 no puede decir «cubrieron el 100 %».
        let surplus = Int(coverage.rounded())
        let deficit = min(99, Int(coverage.rounded(.down)))
        if periodInProgress {
            return summary.netFlow >= 0 ? .cashFlowSurplusSoFar(ratio: surplus) : .cashFlowDeficitSoFar(ratio: deficit)
        }
        return summary.netFlow >= 0 ? .cashFlowSurplus(ratio: surplus) : .cashFlowDeficit(ratio: deficit)
    }

    /// Día de la semana con mayor gasto promedio — el mismo `topDay` que pinta
    /// la gráfica de días (TrendsTabView.weekdayCardBody).
    /// Con menos de cuatro apariciones de ese día en el período, la frase dice cuántas hubo
    /// (`WeekdayDataSufficiency.priciest`, la misma regla que la tarjeta).
    static func findingForWeekday(
        spending: [WeekdaySpending],
        currencyCode: String
    ) -> TrendInsightFinding? {
        guard let top = spending.filter({ $0.average > 0 })
            .max(by: { $0.average < $1.average }) else { return nil }
        switch WeekdayDataSufficiency.priciest(spending) {
        case .once(let weekday, let amount):
            return .weekdayPeakOnce(weekday: weekday, amount: amount, currencyCode: currencyCode)
        case .few(let weekday, let average, let days):
            return .weekdayPeakFew(weekday: weekday, average: average, days: days, currencyCode: currencyCode)
        case .usual, nil:
            return .weekdayPeak(weekday: top.weekday, average: top.average, currencyCode: currencyCode)
        }
    }

    /// Lista adaptativa de la card (D1). Orden fijo: tendencia, comparativa,
    /// flujo, día. Lo que no tiene dato se omite.
    ///
    /// - Parameter comparisonAvailable: `false` en «Todo el tiempo», donde la
    ///   gráfica de Comparativa no se muestra y su bullet tampoco.
    /// - Parameter weekdayCardShown: `false` mientras la tarjeta del día espera sus cuatro semanas (F1): «uno por gráfica
    ///   visible», así que su frase tampoco sale.
    /// - Parameter periodInProgress: el período llega a hoy; el flujo habla de lo que «llevas» (F2).
    /// - Parameter expensesOnly: «Solo gastos»: sin la frase del flujo (ingresos frente a gastos).
    ///
    /// Sin frases que se contradicen (F2): con una racha («Tu saldo viene creciendo desde hace 3 meses»), la comparación
    /// «se mantiene estable» se calla. Las dos eran ciertas (períodos completos frente al actual) y juntas se leían como
    /// una contradicción.
    static func bullets(
        metric: TrendMetric,
        currentTotal: Double,
        previousTotal: Double?,
        comparisonAvailable: Bool,
        history: [TrendHistoryPoint],
        historyUnit: TrendHistoryUnit?,
        cashFlowSummary: CashFlowSummary?,
        weekdaySpending: [WeekdaySpending],
        currencyCode: String,
        weekdayCardShown: Bool = true,
        periodInProgress: Bool = false,
        expensesOnly: Bool = false
    ) -> [TrendInsightBullet] {
        var result: [TrendInsightBullet] = []
        let trend = findingForTrend(metric: metric, history: history, unit: historyUnit)
        if let trend {
            result.append(.init(id: .trend, finding: trend))
        }
        if comparisonAvailable {
            let comparison = finding(metric: metric, currentTotal: currentTotal, previousTotal: previousTotal)
            if !(trend != nil && comparison == .stable(metric: metric)) {
                result.append(.init(id: .comparison, finding: comparison))
            }
        }
        // «Solo gastos» (lote B de la auditoría del 2026-12): sin ingresos que registrar, «Tus ingresos cubren el X %» y
        // «no registraste ningún ingreso» hablan de dinero que la persona no lleva en Yala. Se calla la frase entera.
        if !expensesOnly,
           let summary = cashFlowSummary,
           let cashFlow = findingForCashFlow(summary: summary, periodInProgress: periodInProgress) {
            result.append(.init(id: .cashFlow, finding: cashFlow))
        }
        if weekdayCardShown, let weekday = findingForWeekday(spending: weekdaySpending, currencyCode: currencyCode) {
            result.append(.init(id: .weekday, finding: weekday))
        }
        return result
    }
}
