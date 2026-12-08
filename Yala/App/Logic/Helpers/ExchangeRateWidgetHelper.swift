//
//  ExchangeRateWidgetHelper.swift
//  Yala
//
//  Helper struct for exchange rate widget calculations.
//  Extracted from PanelViewModel to reduce God Class complexity.
//

import Foundation
import SwiftData

/// Pure calculation helper for exchange rate widget data.
/// Contains no state - all methods are static or pure functions.
struct ExchangeRateWidgetHelper {

    /// Converts exchange rates to be expressed relative to the preferred currency.
    ///
    /// - Parameters:
    ///   - preferredCurrency: The currency code to convert to (e.g., "PEN").
    ///   - targetCurrencies: List of currency codes to compare against.
    ///   - exchangeRate: The source exchange rate data (base USD).
    /// - Returns: A dictionary where keys are currency codes and values are the rate relative to preferred currency.
    ///
    /// Example: If preferred is PEN (3.72/USD) and target is USD (1.0/USD):
    /// Returns ["USD": 3.72] meaning 1 USD = 3.72 PEN.
    static func calculateRatesFromPreferred(
        preferredCurrency: String,
        targetCurrencies: [String],
        exchangeRate: ExchangeRate
    ) -> [String: Double] {
        ratesFromPreferred(
            preferredCurrency: preferredCurrency, targetCurrencies: targetCurrencies, rates: exchangeRate.decodedRates())
    }

    /// Lo mismo que `calculateRatesFromPreferred`, sobre las tasas ya leídas (las de un día con sus copias fundidas).
    /// Una tasa inservible (0, negativa, no finita) cuenta como ausente con la regla del converter,
    /// `CurrencyConverter.isUsableRate` (lote L18): así el widget y la conversión llaman «falta» a lo mismo.
    static func ratesFromPreferred(
        preferredCurrency: String,
        targetCurrencies: [String],
        rates: [String: Double]
    ) -> [String: Double] {

        // The stored rates are based on USD (e.g., USD=1, PEN=3.72, EUR=0.95)
        // This means: 1 USD = 3.72 PEN, 1 USD = 0.95 EUR
        // We need to express as: 1 targetCurrency = X preferredCurrency

        // Get the rate of the preferred currency (relative to USD)
        let preferredRate = rates[preferredCurrency] ?? (preferredCurrency == "USD" ? 1.0 : 0)

        guard CurrencyConverter.isUsableRate(preferredRate) else { return [:] }

        var result: [String: Double] = [:]
        for currency in targetCurrencies where currency != preferredCurrency {
            // Get the target currency rate (relative to USD)
            let targetRate = rates[currency] ?? (currency == "USD" ? 1.0 : 0)

            guard CurrencyConverter.isUsableRate(targetRate) else { continue }

            // Formula: 1 target = (preferredRate / targetRate) preferred
            // Example with preferred=PEN, target=USD:
            //   preferredRate = 3.72 (1 USD = 3.72 PEN)
            //   targetRate = 1.0 (1 USD = 1 USD)
            //   So: 1 USD = 3.72/1.0 = 3.72 PEN ✓
            // Example with preferred=PEN, target=EUR:
            //   preferredRate = 3.72
            //   targetRate = 0.95 (1 USD = 0.95 EUR)
            //   So: 1 EUR = 3.72/0.95 = 3.92 PEN ✓
            result[currency] = preferredRate / targetRate
        }
        return result
    }

    /// Las tasas del día para la leyenda del widget, y cuáles salen de una fila ANTERIOR.
    ///
    /// **La divisa que falta en la fila más reciente no desaparece** (lote L18, ticket `fx-widget-drops-missing-currency`).
    /// La fila del día puede existir sin traer una divisa (llegó parcial de un dispositivo, o el proveedor no la dio ese
    /// día), y `calculateRatesFromPreferred` la omitía: la persona veía que su divisa se iba del widget sin explicación.
    /// Ahora se busca en las filas anteriores, de la más reciente hacia atrás, la última que dé la tasa, y esa divisa se
    /// marca como arrastrada para que la leyenda la pinte con «≈». Nunca se inventa un 1:1: sin ninguna fila que la traiga,
    /// la divisa sigue fuera.
    ///
    /// Las copias de un mismo día (dos dispositivos pueden escribir la fila del día) se funden con la regla del converter
    /// (`ExchangeRateDuplicateLogic.mergedDayRates`): si una copia parcial y otra completa conviven, la divisa no se da
    /// por ausente ni se arrastra de ayer mientras la conversión usa la de hoy.
    ///
    /// - Parameters:
    ///   - latest: las copias del día más reciente (al menos una).
    ///   - previous: filas anteriores a ese día, de la más reciente a la más vieja. Solo se recorren si falta algo.
    static func currentRates(
        preferredCurrency: String,
        targetCurrencies: [String],
        latest: [ExchangeRate],
        previous: () -> [ExchangeRate]
    ) -> (rates: [String: Double], carried: Set<String>) {
        var rates = ratesFromPreferred(
            preferredCurrency: preferredCurrency, targetCurrencies: targetCurrencies, rates: mergedDayRates(latest))
        let wanted = targetCurrencies.filter { $0 != preferredCurrency }
        var missing = wanted.filter { rates[$0] == nil }
        guard !missing.isEmpty else { return (rates, []) }

        var carried: Set<String> = []
        for day in groupedByDay(previous()) where !missing.isEmpty {
            let older = ratesFromPreferred(
                preferredCurrency: preferredCurrency, targetCurrencies: missing, rates: mergedDayRates(day))
            for (code, rate) in older {
                rates[code] = rate
                carried.insert(code)
            }
            missing.removeAll { older[$0] != nil }
        }
        return (rates, carried)
    }

    /// Las tasas de un día con sus copias fundidas (la regla del converter).
    private static func mergedDayRates(_ copies: [ExchangeRate]) -> [String: Double] {
        ExchangeRateDuplicateLogic.mergedDayRates(copies.map {
            .init(syncID: $0.syncID?.uuidString.lowercased(), timestamp: $0.timestamp, rates: $0.decodedRates())
        })
    }

    /// Agrupa filas ya ordenadas por día (de la más reciente hacia atrás) en sus días, sin cambiar el orden.
    private static func groupedByDay(_ rows: [ExchangeRate]) -> [[ExchangeRate]] {
        var days: [[ExchangeRate]] = []
        for row in rows {
            if let last = days.last?.first, last.dateKey == row.dateKey {
                days[days.count - 1].append(row)
            } else {
                days.append([row])
            }
        }
        return days
    }

    /// Todas las copias guardadas del día de `row` (él incluido). Si la lectura falla, la propia fila.
    static func dayCopies(of row: ExchangeRate, context: ModelContext) -> [ExchangeRate] {
        let dateKey = row.dateKey
        let descriptor = FetchDescriptor<ExchangeRate>(predicate: #Predicate { $0.dateKey == dateKey })
        do {
            let copies = try context.fetch(descriptor)
            return copies.isEmpty ? [row] : copies
        } catch {
            #if DEBUG
            print("ExchangeRateWidgetHelper: Error fetching same-day rates: \(error)")
            #endif
            return [row]
        }
    }

    /// Las filas guardadas ANTES de `dateKey`, de la más reciente hacia atrás, como mucho `limit`. Para
    /// `currentRates(previous:)`: 30 filas cubren un mes de huecos sin leer el histórico entero.
    static func rows(before dateKey: String, limit: Int = 30, context: ModelContext) -> [ExchangeRate] {
        var descriptor = FetchDescriptor<ExchangeRate>(
            predicate: #Predicate { $0.dateKey < dateKey },
            sortBy: [SortDescriptor(\ExchangeRate.dateKey, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        do {
            return try context.fetch(descriptor)
        } catch {
            #if DEBUG
            print("ExchangeRateWidgetHelper: Error fetching previous rates: \(error)")
            #endif
            return []
        }
    }

    /// Builds the chart points for the exchange rate trend graph.
    ///
    /// - Parameters:
    ///   - interval: The date interval to cover.
    ///   - grouping: The granularity of data points (day, week, month).
    ///   - preferredCurrency: The user's preferred currency code.
    ///   - targetCurrencies: List of currencies to display in the chart.
    ///   - context: SwiftData context for fetching rates.
    /// - Returns: An array of `ExchangeRateChartPoint` ready for charting.
    static func buildChartPoints(
        interval: DateInterval,
        grouping: TrendGrouping,
        preferredCurrency: String,
        targetCurrencies: [String],
        context: ModelContext
    ) -> [ExchangeRateChartPoint] {
        let calendar = Calendar.current
        var points: [ExchangeRateChartPoint] = []

        // Generate date buckets based on grouping
        var currentDate = interval.start

        while currentDate <= interval.end {
            let bucketEnd: Date
            switch grouping {
            case .day:
                bucketEnd = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
            case .week:
                bucketEnd =
                    calendar.date(byAdding: .weekOfYear, value: 1, to: currentDate) ?? currentDate
            case .month:
                bucketEnd =
                    calendar.date(byAdding: .month, value: 1, to: currentDate) ?? currentDate
            case .year:
                bucketEnd =
                    calendar.date(byAdding: .year, value: 1, to: currentDate) ?? currentDate
            }

            // Get rates for this bucket (average if multiple days)
            let bucketRates = getAverageRatesForBucket(
                start: currentDate,
                end: min(bucketEnd, interval.end),
                preferredCurrency: preferredCurrency,
                targetCurrencies: targetCurrencies,
                context: context
            )

            if !bucketRates.isEmpty {
                points.append(ExchangeRateChartPoint(date: currentDate, rates: bucketRates))
            }

            currentDate = bucketEnd
        }

        return points
    }

    /// Gets average exchange rates for a date bucket.
    static func getAverageRatesForBucket(
        start: Date,
        end: Date,
        preferredCurrency: String,
        targetCurrencies: [String],
        context: ModelContext
    ) -> [String: Double] {
        let calendar = Calendar.current
        var allRates: [[String: Double]] = []

        // Use <= to include the end date when start == end (edge case for last bucket)
        let effectiveEnd = max(end, calendar.date(byAdding: .day, value: 1, to: start) ?? start)

        var currentDate = start
        while currentDate < effectiveEnd {
            // Try to get rate for this specific date
            if let rate = ExchangeRateService.shared.getRate(for: currentDate, context: context) {
                let convertedRates = calculateRatesFromPreferred(
                    preferredCurrency: preferredCurrency,
                    targetCurrencies: targetCurrencies,
                    exchangeRate: rate
                )
                if !convertedRates.isEmpty {
                    allRates.append(convertedRates)
                }
            } else if let fallbackRate = ExchangeRateService.shared.getMostRecentRate(
                onOrBefore: currentDate, context: context)
            {
                // Use fallback rate
                let convertedRates = calculateRatesFromPreferred(
                    preferredCurrency: preferredCurrency,
                    targetCurrencies: targetCurrencies,
                    exchangeRate: fallbackRate
                )
                if !convertedRates.isEmpty {
                    allRates.append(convertedRates)
                }
            }

            currentDate =
                calendar.date(byAdding: .day, value: 1, to: currentDate)
                ?? currentDate.addingTimeInterval(86400)
        }

        // Calculate averages
        guard !allRates.isEmpty else { return [:] }

        var averages: [String: Double] = [:]
        for currency in targetCurrencies {
            let values = allRates.compactMap { $0[currency] }
            if !values.isEmpty {
                averages[currency] = values.reduce(0, +) / Double(values.count)
            }
        }

        return averages
    }
}
