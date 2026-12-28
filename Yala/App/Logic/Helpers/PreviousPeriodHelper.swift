//
//  PreviousPeriodHelper.swift
//  Yala
//
//  Helper for calculating previous period intervals and formatting comparison text.
//

import Foundation

// MARK: - Comparison Mode

/// Mode for comparing current period with a previous one
enum ComparisonMode: String, CaseIterable, Identifiable {
    case month  // Compare with immediate previous period (month ago, week ago, etc.)
    case year   // Compare with same period from previous year

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .month: return L10n.Comparison.month
        case .year: return L10n.Comparison.year
        }
    }
}

// MARK: - Previous Period Helper

enum PreviousPeriodHelper {

    /// Determines if the comparison mode selector should be visible for a given period
    /// - Parameter period: The current detail period
    /// - Returns: True if selector should be shown (both M and A are valid options)
    static func isSelectorVisible(for period: DetailPeriod) -> Bool {
        switch period {
        case .thisYear, .lastYear, .allTime:
            return false  // Only year comparison makes sense
        default:
            return true   // Both month and year comparison are valid
        }
    }

    /// Gets the default comparison mode for a period
    /// - Parameter period: The current detail period
    /// - Returns: The default comparison mode
    static func defaultMode(for period: DetailPeriod) -> ComparisonMode {
        switch period {
        case .thisYear, .lastYear, .allTime:
            return .year
        default:
            return .month
        }
    }

    /// Calculates the previous period interval based on comparison mode
    /// - Parameters:
    ///   - period: The current detail period
    ///   - mode: The comparison mode (month or year)
    ///   - customRange: Optional custom date range for .custom period
    ///   - calendar: Calendario con el que se cortan el período actual y el anterior. Por defecto el del usuario
    ///     (`userConfiguredCalendar()`, en la zona del proceso), el mismo que ya usaba `dateInterval`; las cuentas del
    ///     período anterior (sumar meses, semanas, días o años) no dependen de `firstWeekday`, así que el default da lo
    ///     mismo que el `Calendar.current` de antes. Inyectable para que un llamador que fija la zona (los nombres de
    ///     la comparativa, sus tests) no mezcle su zona con la del proceso.
    /// - Returns: The date interval for the previous period
    static func previousInterval(
        for period: DetailPeriod,
        mode: ComparisonMode,
        customRange: DateInterval? = nil,
        now: Date = .now,
        calendar: Calendar = userConfiguredCalendar()
    ) -> DateInterval {
        let currentInterval = period.dateInterval(customRange: customRange, now: now, calendar: calendar)

        switch mode {
        case .month:
            return previousPeriodInterval(currentInterval: currentInterval, period: period, calendar: calendar)
        case .year:
            return sameIntervalPreviousYear(currentInterval: currentInterval, calendar: calendar)
        }
    }

    /// Calculates the immediate previous period (M mode)
    private static func previousPeriodInterval(
        currentInterval: DateInterval,
        period: DetailPeriod,
        calendar: Calendar
    ) -> DateInterval {
        switch period {
        case .thisWeek:
            // Semana calendario anterior completa (lun→lun). El recorte MTD
            // (lun→hoy vs lun→mismo weekday) lo hace DateAlignmentHelper.
            // No es una ventana trailing: esa vaciaba el «vs» al alinear por weekday.
            let startOfPreviousWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: currentInterval.start) ?? currentInterval.start
            // DateInterval + FilterService.contains: sin -1s, una TX a medianoche
            // del primer día de esta semana cae en ambos periodos.
            let endOfPreviousWeek = calendar.date(byAdding: .second, value: -1, to: currentInterval.start) ?? currentInterval.start
            return DateInterval(start: startOfPreviousWeek, end: endOfPreviousWeek)

        case .last7Days:
            // Siete días de calendario antes (`previousStartByDays`): con el fin de hoy en 23:59:59, restar la duración arrancaba a
            // las 00:00:01 y dejaba fuera lo fechado a medianoche de su primer día.
            let previousStart = previousStartByDays(of: currentInterval, calendar: calendar)
            let previousEnd = calendar.date(byAdding: .second, value: -1, to: currentInterval.start) ?? currentInterval.start
            return DateInterval(start: previousStart, end: previousEnd)

        case .thisMonth:
            // Previous month
            let startOfPreviousMonth = calendar.date(byAdding: .month, value: -1, to: currentInterval.start) ?? currentInterval.start
            // `DateInterval` es CERRADO: sin el -1s, `currentInterval.start` cae en el
            // periodo actual Y en el previo, y una TX del dia 1 a medianoche (lo que
            // dejan el DatePicker de solo-fecha y los pagos programados) se cuenta dos
            // veces. Era la UNICA de las cinco ramas de este switch sin el ajuste.
            let endOfPreviousMonth = calendar.date(byAdding: .second, value: -1, to: currentInterval.start) ?? currentInterval.start
            return DateInterval(start: startOfPreviousMonth, end: endOfPreviousMonth)

        case .lastMonth:
            // Two months ago — anclado en currentInterval.start (medianoche exacta,
            // no afectado por el -1s del fix de boundary) en vez de .end.
            let startOfTwoMonthsAgo = calendar.date(byAdding: .month, value: -1, to: currentInterval.start) ?? currentInterval.start
            let endOfTwoMonthsAgo = calendar.date(byAdding: .second, value: -1, to: currentInterval.start) ?? currentInterval.start
            return DateInterval(start: startOfTwoMonthsAgo, end: endOfTwoMonthsAgo)

        case .payCycle, .lastPayCycle:
            // El ciclo anterior entero, del cobro al día antes del siguiente. Cierra en 23:59:59.
            return CicloDeCobroLogic.cycle(containing: currentInterval.start, offset: -1, calendar: calendar)

        case .last30Days:
            // Treinta días de calendario antes, como en `.last7Days`.
            let previousStart = previousStartByDays(of: currentInterval, calendar: calendar)
            let previousEnd = calendar.date(byAdding: .second, value: -1, to: currentInterval.start) ?? currentInterval.start
            return DateInterval(start: previousStart, end: previousEnd)

        case .thisYear, .lastYear:
            // For year periods, M mode doesn't make sense - fall back to year comparison
            return sameIntervalPreviousYear(currentInterval: currentInterval, calendar: calendar)

        case .allTime:
            // No previous period for all time
            return currentInterval

        case .custom:
            // Un ciclo de cobro más antiguo, al que llevan las flechas: también contra el ciclo anterior.
            if CicloDeCobroLogic.isCycle(currentInterval, calendar: calendar) {
                return CicloDeCobroLogic.cycle(containing: currentInterval.start, offset: -1, calendar: calendar)
            }
            // Los mismos días de calendario antes (`previousStartByDays`), con el último entero si el rango cierra en 23:59:59.
            let previousStart = previousStartByDays(of: currentInterval, calendar: calendar)
            let previousEnd = calendar.date(byAdding: .second, value: -1, to: currentInterval.start) ?? currentInterval.start
            return DateInterval(start: previousStart, end: previousEnd)
        }
    }

    /// El inicio del período anterior de un tramo de días (7, 30 o un rango propio): tantos días de calendario antes como
    /// días tiene el actual, contando entero el último aunque cierre en 23:59:59 (`DateIntervalDayCount`). Por días y no
    /// por segundos: restar la duración arrancaba a las 00:00:01 con el fin de hoy en 23:59:59, y con un cambio de hora
    /// dentro de los dos tramos arrancaba una hora antes o después de la medianoche (lo que guarda el selector de fecha).
    private static func previousStartByDays(of interval: DateInterval, calendar: Calendar) -> Date {
        let days = DateIntervalDayCount.days(in: interval, calendar: calendar)
        guard days > 0 else { return interval.start.addingTimeInterval(-interval.duration) }
        return calendar.date(byAdding: .day, value: -days, to: interval.start)
            ?? interval.start.addingTimeInterval(-interval.duration)
    }

    /// Calculates the same interval but from the previous year (A mode)
    private static func sameIntervalPreviousYear(
        currentInterval: DateInterval,
        calendar: Calendar
    ) -> DateInterval {
        let previousYearStart = calendar.date(byAdding: .year, value: -1, to: currentInterval.start) ?? currentInterval.start
        let shiftedEnd = calendar.date(byAdding: .year, value: -1, to: currentInterval.end) ?? currentInterval.end
        // Un intervalo que cierre en medianoche (un rango propio; los períodos en curso cierran en 23:59:59 desde el
        // 2026-10-25), desplazado un año, el 31-dic coincide con `currentInterval.start` y la TX del 1-ene se cuenta en
        // los dos lados. Se le resta 1s SOLO en ese caso: los que ya cierran en 23:59:59 perderían un instante real
        // (medido: los 730 dias).
        let previousYearEnd = calendar.startOfDay(for: shiftedEnd) == shiftedEnd
            ? (calendar.date(byAdding: .second, value: -1, to: shiftedEnd) ?? shiftedEnd)
            : shiftedEnd
        return DateInterval(start: previousYearStart, end: previousYearEnd)
    }

    /// Formats the comparison period text for display (e.g., "vs Dic 25", "vs 2025")
    /// - Parameters:
    ///   - previousInterval: The previous period interval
    ///   - period: The current detail period
    ///   - mode: The comparison mode
    /// - Returns: Formatted string like "vs Dic 25"
    static func formatComparisonText(
        previousInterval: DateInterval,
        period: DetailPeriod,
        mode: ComparisonMode
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current

        switch period {
        case .thisYear, .lastYear:
            // "vs 2025"
            formatter.dateFormat = "yyyy"
            return "vs \(formatter.string(from: previousInterval.start))"

        case .thisMonth, .lastMonth:
            // "vs Sept 2026". Con el año en dos cifras («vs Set 26») se leía como «el 26 de septiembre» (UX 2.2 · L11-4).
            formatter.dateFormat = "MMM yyyy"
            return "vs \(formatter.string(from: previousInterval.start).capitalized.replacing(".", with: ""))"

        case .thisWeek, .last7Days:
            if mode == .year {
                // Compact: "vs 5-11ene25"
                formatter.dateFormat = "d"
                let startDay = formatter.string(from: previousInterval.start)
                formatter.dateFormat = "dMMMyy"
                let endDate = formatter.string(from: previousInterval.end).lowercased().replacing(".", with: "")
                return "vs \(startDay)-\(endDate)"
            } else {
                // Compact: "vs 29dic-4ene"
                formatter.dateFormat = "dMMM"
                let startDate = formatter.string(from: previousInterval.start).lowercased().replacing(".", with: "")
                let endDate = formatter.string(from: previousInterval.end).lowercased().replacing(".", with: "")
                return "vs \(startDate)-\(endDate)"
            }

        case .last30Days, .payCycle, .lastPayCycle:
            if mode == .year {
                // Compact: "vs 17dic24-15ene25"
                formatter.dateFormat = "dMMMyy"
                let startDate = formatter.string(from: previousInterval.start).lowercased().replacing(".", with: "")
                let endDate = formatter.string(from: previousInterval.end).lowercased().replacing(".", with: "")
                return "vs \(startDate)-\(endDate)"
            } else {
                // Compact: "vs 17dic-15ene"
                formatter.dateFormat = "dMMM"
                let startDate = formatter.string(from: previousInterval.start).lowercased().replacing(".", with: "")
                let endDate = formatter.string(from: previousInterval.end).lowercased().replacing(".", with: "")
                return "vs \(startDate)-\(endDate)"
            }

        case .custom:
            // Compact: "vs 11dic25-31dic25"
            formatter.dateFormat = "dMMMyy"
            let startDate = formatter.string(from: previousInterval.start).lowercased().replacing(".", with: "")
            let endDate = formatter.string(from: previousInterval.end).lowercased().replacing(".", with: "")
            return "vs \(startDate)-\(endDate)"

        case .allTime:
            return ""
        }
    }

    /// Calculates the percentage variation between current and previous amounts
    /// - Parameters:
    ///   - currentAmount: The current period amount
    ///   - previousAmount: The previous period amount
    /// - Returns: The percentage variation (positive or negative), or nil if previous is zero
    /// - Note: Uses abs(previousAmount) to correctly handle negative balances
    static func calculateVariation(currentAmount: Double, previousAmount: Double) -> Double? {
        guard previousAmount != 0 else { return nil }
        return ((currentAmount - previousAmount) / abs(previousAmount)) * 100
    }

    /// Formats the variation percentage for display
    /// - Parameter variation: The variation percentage
    /// - Returns: Formatted string with sign and 1 decimal max (e.g., "+12.5%", "-3.2%")
    static func formatVariation(_ variation: Double?) -> String {
        guard let variation = variation else { return "N/A" }
        return formatVariationValue(variation)
    }

    /// Formats a non-nil variation percentage for display
    /// - Parameter variation: The variation percentage (non-optional)
    /// - Returns: Formatted string with sign and 1 decimal max (e.g., "+12.5%", "-3.2%")
    static func formatVariationValue(_ variation: Double) -> String {
        let formatter = variationFormatter()
        // El signo se decide con el valor YA redondeado (pulido 2.3.1): 0,04 se pinta «0» y no
        // puede llevar «+»; −0,04 tampoco puede salir «-0». El formateador redondea a la par
        // (0,05 → «0»), así que se relee lo que de verdad pinta en vez de comparar con un umbral.
        let formatted = formatter.string(from: NSNumber(value: variation)) ?? "0"
        if displaysAsZero(variation, formatter: formatter, formatted: formatted) {
            return "\(formatter.string(from: 0) ?? "0")%"
        }
        let sign = variation > 0 ? "+" : ""
        return "\(sign)\(formatted)%"
    }

    /// `true` si la variación se pinta «0 %» a un decimal: ahí no hay subida ni bajada que enseñar
    /// (sin «+», sin «-0», chip «sin cambio»). La misma frontera que el texto, para que el chip no
    /// diga «=» con «+0,1 %» ni «Aumento 0 %».
    static func displaysAsZero(_ variation: Double) -> Bool {
        let formatter = variationFormatter()
        let formatted = formatter.string(from: NSNumber(value: variation)) ?? "0"
        return displaysAsZero(variation, formatter: formatter, formatted: formatted)
    }

    private static func displaysAsZero(_ variation: Double, formatter: NumberFormatter, formatted: String) -> Bool {
        guard variation.isFinite else { return false }
        return (formatter.number(from: formatted)?.doubleValue ?? variation) == 0
    }

    private static func variationFormatter() -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 1
        formatter.minimumFractionDigits = 0
        return formatter
    }
}
