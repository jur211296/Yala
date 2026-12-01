//
//  SmartAxisHelper.swift
//  Yala
//
//  Shared smart axis logic for bar charts (CashFlowWidget, NeedTrendWidget)
//  Replicates the dynamic axis spacing from TrendChartView
//

import Foundation
import SwiftUI

/// Helper for calculating smart axis dates and labels for charts
@MainActor
enum SmartAxisHelper {

    private static var formatterCache: [String: DateFormatter] = [:]

    private static func cachedFormatter(format: String, locale requested: Locale? = nil) -> DateFormatter {
        let locale = requested ?? AppLocale.current
        let key = "\(format)_\(locale.identifier)"
        if let f = formatterCache[key] { return f }
        let f = DateFormatter()
        f.locale = locale
        // Plantilla, no formato fijo: el orden de día y mes es el de cada idioma («Oct 13» en en-US; lote 12.4).
        f.setLocalizedDateFormatFromTemplate(format)
        formatterCache[key] = f
        return f
    }

    /// Maximum number of axis labels to show (to avoid crowding)
    nonisolated static let maxAxisLabels = 5

    /// Minimum visible bars for a reasonable chart appearance
    /// When data has fewer points, we extend the domain to simulate this many slots
    nonisolated static let minVisibleSlots = 5

    /// Calculate smart axis dates aligned with actual data grouping
    /// Use this for BAR charts where labels must match data points (no duplicates)
    /// - Parameters:
    ///   - actualDataDates: The actual dates from data points (already grouped)
    ///   - grouping: Calendar component used for grouping (.day, .weekOfYear, .month)
    ///   - maxLabels: Maximum labels to show (default 5)
    /// - Returns: Array of dates to use as axis marks (subset of actual data dates)
    static func calculateSmartAxisDates(
        forDataDates actualDataDates: [Date],
        grouping: Calendar.Component,
        maxLabels: Int = maxAxisLabels
    ) -> [Date] {
        guard !actualDataDates.isEmpty else { return [] }

        // Single point: return just that date
        if actualDataDates.count == 1 {
            return actualDataDates
        }

        // For month/week grouping: use actual data dates (not linear interpolation)
        // This prevents duplicate labels like "ene", "ene", "feb", "mar"
        if grouping == .month || grouping == .weekOfYear || grouping == .year {
            let dataCount = actualDataDates.count

            if dataCount <= maxLabels {
                return actualDataDates  // Show all data points as labels
            }

            // More data than labels: select evenly spaced indices
            var indices: Set<Int> = [0, dataCount - 1]  // Always include first and last
            let step = Double(dataCount - 1) / Double(maxLabels - 1)
            for i in 1..<(maxLabels - 1) {
                indices.insert(Int(round(step * Double(i))))
            }
            return indices.sorted().map { actualDataDates[$0] }
        }

        // For day grouping: delegate to linear interpolation (existing behavior)
        guard let first = actualDataDates.first,
              let last = actualDataDates.last else { return [] }
        return calculateSmartAxisDates(from: first, to: last, maxLabels: maxLabels)
    }

    /// Calculate smart axis dates evenly distributed across the data range (LINEAR)
    /// Use this for LINE charts where smooth distribution is preferred
    /// - Parameters:
    ///   - startDate: First date in data
    ///   - endDate: Last date in data
    ///   - maxLabels: Maximum labels to show (default 5)
    /// - Returns: Array of dates to use as axis marks
    static func calculateSmartAxisDates(
        from startDate: Date,
        to endDate: Date,
        maxLabels: Int = maxAxisLabels
    ) -> [Date] {
        // If same date, return just that date
        if startDate == endDate {
            return [startDate]
        }

        let calendar = Calendar.current
        let span = endDate.timeIntervalSince(startDate)

        // Always include first and last dates
        var dates: [Date] = [startDate]

        // Calculate how many middle labels we can fit
        let middleLabelsCount = maxLabels - 2  // minus first and last

        if middleLabelsCount > 0 && span > 86400 {  // More than 1 day
            // Calculate step based on data range
            let step = span / Double(maxLabels - 1)

            for i in 1..<(maxLabels - 1) {
                let middleDate = startDate.addingTimeInterval(step * Double(i))

                // Normalize to start of day for cleaner alignment
                let normalizedDate = calendar.startOfDay(for: middleDate)

                // Avoid duplicate if too close to first or last
                if normalizedDate > startDate && normalizedDate < endDate {
                    dates.append(normalizedDate)
                }
            }
        }

        dates.append(endDate)

        // Sort and remove duplicates
        return Array(Set(dates)).sorted()
    }

    /// Format axis label based on data span
    /// - Parameters:
    ///   - date: Date to format
    ///   - startDate: First date in data (for span calculation)
    ///   - endDate: Last date in data (for span calculation)
    ///   - forceGrouping: Optional grouping to force format (overrides span-based logic)
    ///   - locale: El idioma de la etiqueta; por defecto, el de la app (los tests lo fijan).
    /// - Returns: Formatted string for axis label
    static func formatAxisLabel(
        for date: Date,
        startDate: Date,
        endDate: Date,
        forceGrouping: Calendar.Component? = nil,
        locale requested: Locale? = nil
    ) -> String {
        let locale = requested ?? AppLocale.current
        let calendar = Calendar.current
        let span = endDate.timeIntervalSince(startDate)
        let days = span / 86400

        let firstYear = calendar.component(.year, from: startDate)
        let lastYear = calendar.component(.year, from: endDate)
        let multipleYears = firstYear != lastYear

        let dateFormat: String

        if forceGrouping == .year || days > yearsOnlyAxisMinDays {
            // Barras por año, o más de tres años en el eje: solo el año («2016 · 2021 · 2026»). Con mes y año,
            // «nov 2016 · nov 2021» repetía el mes en cada marca sin decir nada (G2 de la decisión 28).
            dateFormat = "yyyy"
        } else if let grouping = forceGrouping {
            switch grouping {
            case .month:
                // El año con cuatro cifras: «nov 24» se leía como el día 24 (decisión 11 de la revisión 2.3).
                dateFormat = multipleYears ? "MMMyyyy" : "MMM"
            case .weekOfYear:
                dateFormat = "dMMM"
            default:
                dateFormat = spanBasedFormat(days: days, multipleYears: multipleYears, isSinglePoint: startDate == endDate)
            }
        } else {
            dateFormat = spanBasedFormat(days: days, multipleYears: multipleYears, isSinglePoint: startDate == endDate)
        }

        return chartDateCased(cachedFormatter(format: dateFormat, locale: locale).string(from: date), locale: locale)
    }

    /// Una fecha corta de gráfica (eje o globo): en minúscula y sin puntos («oct 2024»), salvo en inglés, donde el mes
    /// va con mayúscula como lo escribe el sistema («Oct 2024»; pulido del 1-dic-2026). Los demás idiomas, como antes.
    nonisolated static func chartDateCased(_ text: String, locale: Locale) -> String {
        let cased = locale.language.languageCode == .english ? text : text.lowercased()
        return cased.replacing(".", with: "")
    }

    /// A partir de cuántos días de eje las marcas dicen solo el año: tres años (G2 de la decisión 28).
    nonisolated static let yearsOnlyAxisMinDays: Double = 3 * 365

    private static func spanBasedFormat(days: Double, multipleYears: Bool, isSinglePoint: Bool) -> String {
        if isSinglePoint || days == 0 {
            return multipleYears ? "dMMMyyyy" : "dMMM"
        } else if days > 60 {
            return multipleYears ? "MMMyyyy" : "MMM"
        } else if days > 14 {
            return "dMMM"
        } else {
            return "d"
        }
    }

    // MARK: - Axis Label Deduplication

    /// Remove axis dates whose formatted label duplicates another, keeping first and last always.
    /// Use after `calculateSmartAxisDates` to prevent repeated labels like "ene", "ene", "feb".
    static func deduplicatedAxisDates(
        _ rawDates: [Date],
        firstDate: Date,
        lastDate: Date,
        forceGrouping: Calendar.Component?
    ) -> [Date] {
        guard rawDates.count > 1 else { return rawDates }

        let formatLabel = { (date: Date) in
            formatAxisLabel(for: date, startDate: firstDate, endDate: lastDate, forceGrouping: forceGrouping)
        }
        guard let firstRaw = rawDates.first, let lastRaw = rawDates.last else { return rawDates }
        var seen: Set<String> = [formatLabel(firstRaw), formatLabel(lastRaw)]
        return rawDates.enumerated().filter { i, date in
            if i == 0 || i == rawDates.count - 1 { return true }
            return seen.insert(formatLabel(date)).inserted
        }
        .map(\.1)
    }

    /// Quita las fechas intermedias cuyas etiquetas se pisarían (UX 2.2 · L3-17: «abr 26oct 26»). `labelWidthFraction` es
    /// lo que ocupa una etiqueta respecto al ancho del eje. Entre dos etiquetas centradas, 1,3 anchos; junto a la primera y
    /// la última, que se anclan a su borde y crecen hacia dentro, dos. El margen de más cubre el relleno del dominio: el
    /// tramo de fechas no llena el eje entero (medido: con 1,7 «abr 26» seguía a 53 pt de «oct 26»).
    /// La primera y la última se quedan siempre.
    static func droppingCrowdedNeighbors(_ dates: [Date], labelWidthFraction: Double = 0.12) -> [Date] {
        guard dates.count > 2, let first = dates.first, let last = dates.last else { return dates }
        let span = last.timeIntervalSince(first)
        guard span > 0 else { return dates }
        let interiorGap = span * labelWidthFraction * 1.3
        let edgeGap = span * labelWidthFraction * 2.0
        var kept: [Date] = [first]
        for date in dates.dropFirst().dropLast() {
            guard let previous = kept.last else { continue }
            let minFromPrevious = previous == first ? edgeGap : interiorGap
            if date.timeIntervalSince(previous) >= minFromPrevious, last.timeIntervalSince(date) >= edgeGap {
                kept.append(date)
            }
        }
        kept.append(last)
        return kept
    }

    // MARK: - Calendar Unit Centering

    /// Center a date within its calendar unit for axis alignment with BarMark(unit:)
    /// BarMark with `unit:` spans the entire calendar unit, so the bar's visual center
    /// is at the midpoint. Axis labels must also be centered to align properly.
    static func centerInCalendarUnit(_ date: Date, unit: Calendar.Component) -> Date {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: unit, for: date) else { return date }
        return interval.start.addingTimeInterval(interval.duration / 2)
    }

    /// Center an array of dates within their calendar units
    static func centerDatesInCalendarUnit(_ dates: [Date], unit: Calendar.Component) -> [Date] {
        dates.map { centerInCalendarUnit($0, unit: unit) }
    }

    // MARK: - Bar Chart Domain Helpers

    /// Calculate extended X domain for bar charts to prevent overly wide bars with few data points
    /// - Parameters:
    ///   - dataPoints: Number of actual data points
    ///   - firstDate: First date in data
    ///   - lastDate: Last date in data
    ///   - grouping: Calendar component used for grouping (.day or .month)
    /// - Returns: Extended domain range that ensures reasonable bar widths
    static func extendedXDomain(
        dataPoints: Int,
        firstDate: Date,
        lastDate: Date,
        grouping: Calendar.Component
    ) -> ClosedRange<Date> {
        let calendar = Calendar.current

        // Determine unit duration based on grouping
        let unitDays: Int = {
            switch grouping {
            case .year: return 365
            case .month: return 30
            case .weekOfYear: return 7
            default: return 1  // day
            }
        }()

        // If we have enough data points, use minimal padding
        if dataPoints >= minVisibleSlots {
            // Standard asymmetric padding (less on left, more on right for Y-axis)
            let startPadding = unitDays / 2
            let endPadding = unitDays
            let paddedStart = calendar.date(byAdding: .day, value: -startPadding, to: firstDate) ?? firstDate
            let paddedEnd = calendar.date(byAdding: .day, value: endPadding, to: lastDate) ?? lastDate
            return paddedStart...paddedEnd
        }

        // Few data points: extend domain to simulate minVisibleSlots slots
        // This makes bars narrower and better looking
        let slotsToAdd = minVisibleSlots - dataPoints

        // Distribute extra slots: more on the right (where Y-axis is)
        let leftSlots = slotsToAdd / 3
        let rightSlots = slotsToAdd - leftSlots

        let paddedStart = calendar.date(byAdding: .day, value: -(leftSlots * unitDays + unitDays / 2), to: firstDate) ?? firstDate
        let paddedEnd = calendar.date(byAdding: .day, value: rightSlots * unitDays + unitDays, to: lastDate) ?? lastDate

        return paddedStart...paddedEnd
    }

    /// Determine the anchor point for axis labels based on position and data count
    /// - Parameters:
    ///   - date: The date being labeled
    ///   - allDates: All axis dates
    ///   - dataPointCount: Number of actual data points (not axis marks)
    /// - Returns: Anchor point for the label
    static func axisLabelAnchor(
        for date: Date,
        in allDates: [Date],
        dataPointCount: Int
    ) -> UnitPoint {
        // With few data points, center all labels for better alignment with bars
        if dataPointCount <= 2 {
            return .top
        }

        // Standard behavior for more data
        let isFirst = date == allDates.first
        let isLast = date == allDates.last

        if isLast {
            return .topTrailing
        } else if isFirst {
            return .topLeading
        } else {
            return .top
        }
    }
}
