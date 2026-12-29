//
//  NeedTrendHelper.swift
//  Yala
//
//  Helper struct for need trend calculations.
//  Extracted from PanelViewModel to reduce God Class complexity.
//

import Foundation

/// Pure calculation helper for need trend widget data.
/// Contains no state - all methods are static.
struct NeedTrendHelper {

    /// Calculates need trend points by grouping transactions by date bucket.
    /// Categorizes expenses into essential, priority, optional, and unclassified.
    ///
    /// - Parameters:
    ///   - transactions: List of transactions to process (should be filtered for current view).
    ///   - grouping: The trend grouping (day, week, month).
    ///   - interval: The total date interval for the chart.
    ///   - preferredCurrency: The user's preferred currency.
    ///   - context: SwiftData context.
    /// - Returns: An array of `NeedTrendPoint` sorted by date.
    static func calculateTrend(
        transactions: [TransactionItem],
        grouping: TrendGrouping,
        interval: DateInterval,
        preferredCurrency: CurrencyCode,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> [NeedTrendPoint] {
        // Group transactions by Date bucket
        var grouped: [Date: [TransactionItem]] = [:]
        let calendar = Calendar.current

        for tx in transactions {
            // Strict Filter:
            // 1. Exclude balance adjustments and transfers
            // 2. Solo gastos, con la regla de toda la app (la categoría manda; sin categoría, el signo). Un gasto sin
            //    categoría no tiene necesidad y cae en «Sin clasificar» (decisión A de Jürgen, 2026-10-23): hasta
            //    entonces se quedaba fuera y la gráfica sumaba menos que el gasto del período.
            // 3. Excluir patas de préstamo derivadas del bridge (préstamo a grupos).
            guard !adjustment.isSuppressed(tx) else { continue }
            guard tx.balanceAdjustmentType == nil else { continue }
            guard !TransactionClassificationLogic.isIncome(tx) else { continue }

            // Use TrendGrouping extension for consistent date bucketing
            let dateKey = grouping.dateKey(for: tx.date, calendar: calendar)

            grouped[dateKey, default: []].append(tx)
        }

        var points: [NeedTrendPoint] = []
        for (date, txs) in grouped {
            var essential: Double = 0
            var priority: Double = 0
            var optional: Double = 0
            var unclassified: Double = 0

            for tx in txs {
                // Convert amount to preferred currency
                let currencyCode = preferredCurrency.rawValue
                let doubleAmount: Double

                // `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto).
                if CashFlowCalculator.readsStoredAmount(tx, currencyCode: currencyCode, adjustment: adjustment) {
                    // Use signed amount
                    doubleAmount = adjustment.amountInPreferredCurrency(tx)
                } else {
                    let sourceCurrency =
                        CurrencyCode(rawValue: normalizeCurrencyCode(tx.currencyCode))
                        ?? preferredCurrency

                    let convertedDecimal = converter.convert(
                        Decimal(abs(adjustment.amount(tx))),
                        from: sourceCurrency.rawValue,
                        to: currencyCode,
                        on: tx.date
                    )
                    // Restore sign from the ADJUSTED amount
                    let magnitude = (convertedDecimal as NSDecimalNumber).doubleValue
                    doubleAmount = (adjustment.amount(tx) < 0) ? -magnitude : magnitude
                }

                // Accumulate signed amount (Expenses usually negative, Refunds positive)
                let amount = doubleAmount

                // La puesta a mano manda (YAL-567, como la Comparativa); sin ella, la de la subcategoría.
                let need: SubcategoryNeed = tx.needOverride == nil && tx.category == nil ? .unclassified : tx.effectiveNeed

                switch need {
                case .essential: essential += amount
                case .priority: priority += amount
                case .optional: optional += amount
                case .unclassified: unclassified += amount
                }
            }

            // El neto del día hacia el lado del gasto: una devolución sin otros gastos queda en negativo y así resta del
            // período (EST-08, 29-dic-2026). Con el valor absoluto aquí, una devolución suelta se sumaba. El valor absoluto
            // queda solo para el alto de la barra (`NeedTrendChartView`).
            points.append(
                NeedTrendPoint(
                    date: date,
                    essential: 0 - essential,
                    priority: 0 - priority,
                    optional: 0 - optional,
                    unclassified: 0 - unclassified
                ))
        }

        return points.sorted { $0.date < $1.date }
    }

    /// Lo gastado en una necesidad en todo el período, con las devoluciones restadas. Negativo si devolvieron más.
    static func netAmount(of need: SubcategoryNeed, in points: [NeedTrendPoint]) -> Double {
        BreakdownSide.amount(signed: 0 - points.reduce(0) { $0 + $1.amount(for: need) }, isIncome: false)
    }
}
