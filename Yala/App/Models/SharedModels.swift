import Foundation
import SwiftData
import SwiftUI

// MARK: - User Calendar Preferences

/// Returns a Calendar configured with the user's preferred first day of week.
/// `defaults` is injectable for tests; production callers use the default `.standard`.
nonisolated func userConfiguredCalendar(defaults: UserDefaults = .standard) -> Calendar {
    var calendar = Calendar.current
    // 1 = Sunday, 2 = Monday (default to Monday if not set)
    let firstWeekday = defaults.integer(forKey: "firstWeekday")
    calendar.firstWeekday = firstWeekday > 0 ? firstWeekday : 2  // Default to Monday
    return calendar
}

/// Enum for first day of week selection
enum FirstWeekday: Int, CaseIterable, Identifiable {
    case sunday = 1
    case monday = 2

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .sunday: return L10n.Settings.sunday
        case .monday: return L10n.Settings.monday
        }
    }
}

/// Auto-focus target when opening a new transaction form.
enum AutoFocusField: String, CaseIterable, Identifiable {
    case none
    case amount
    case description

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return L10n.Settings.autoFocusNone
        case .amount: return L10n.Settings.autoFocusAmount
        case .description: return L10n.Settings.autoFocusNote
        }
    }
}

/// Naturaleza de subcategoría (esencial, prioritaria, opcional, sin clasificar)
nonisolated enum SubcategoryNeed: String, CaseIterable, Identifiable {
    case essential = "esencial"
    case priority = "prioritaria"
    case optional = "opcional"
    case unclassified = "sin_clasificacion"

    var id: String { rawValue }

    /// Nombre visible en la UI
    var displayName: String {
        switch self {
        case .essential: return L10n.Need.essential
        case .priority: return L10n.Need.priority
        case .optional: return L10n.Need.optional
        case .unclassified: return L10n.Need.unclassified
        }
    }

    /// Descripción corta para ayudar al usuario
    var description: String {
        switch self {
        case .essential: return L10n.Need.essentialDesc
        case .priority: return L10n.Need.priorityDesc
        case .optional: return L10n.Need.optionalDesc
        case .unclassified: return L10n.Need.unclassifiedDesc
        }
    }
}

/// Acceso cómodo a la naturaleza desde el modelo SwiftData
nonisolated extension Subcategory {
    var need: SubcategoryNeed {
        get {
            SubcategoryNeed(rawValue: natureRawValue ?? "") ?? .unclassified
        }
        set {
            natureRawValue = newValue.rawValue
        }
    }
}

enum TrendType: String, CaseIterable, Identifiable {
    case balance
    case income
    case expense

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .balance: return L10n.TrendType.balance
        case .income: return L10n.TrendType.income
        case .expense: return L10n.TrendType.expense
        }
    }

    var color: Color {
        switch self {
        case .balance: return .brandPrimary
        case .income: return .teal
        case .expense: return .hotPink
        }
    }

    var iconName: String {
        switch self {
        case .balance: return "arrow.left.arrow.right"
        case .income: return "arrow.up.right"
        case .expense: return "arrow.down.right"
        }
    }
}

/// Metric type for detailed trends view (includes Income)
enum TrendMetric: String, CaseIterable, Identifiable {
    case balance
    case income
    case expense

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .balance: return L10n.TrendType.balance
        case .income: return L10n.TrendType.income
        case .expense: return L10n.TrendType.expense
        }
    }

    /// Convert to TrendType for shared properties
    var toTrendType: TrendType {
        switch self {
        case .balance: return .balance
        case .income: return .income
        case .expense: return .expense
        }
    }

    /// Color - delegated to TrendType (single source of truth)
    var color: Color { toTrendType.color }

    /// Icon - delegated to TrendType (single source of truth)
    var iconName: String { toTrendType.iconName }
}

/// Period options for detail view (expanded from Panel's TrendPeriod)
enum DetailPeriod: String, CaseIterable, Identifiable {
    case thisWeek
    case last7Days
    case last30Days
    case thisMonth
    case lastMonth
    /// «Mi mes» (YAL-788): del día en que te pagan al día anterior del mes siguiente. Reglas en `CicloDeCobroLogic`.
    case payCycle
    case lastPayCycle
    case thisYear
    case lastYear
    case allTime
    case custom

    var id: String { rawValue }

    // Use localized display name
    var displayName: String {
        switch self {
        case .thisWeek: return L10n.Period.thisWeek
        case .last7Days: return L10n.Period.last7Days
        case .last30Days: return L10n.Period.last30Days
        case .thisMonth: return L10n.Period.thisMonth
        case .lastMonth: return L10n.Period.lastMonth
        // Con sus fechas: «Mi mes» a secas no se entiende. La píldora y el menú usan `shortName` y las ponen al lado.
        case .payCycle, .lastPayCycle: return CicloDeCobroText.nameWithDates(self)
        case .thisYear: return L10n.Period.thisYear
        case .lastYear: return L10n.Period.lastYear
        case .allTime: return L10n.Period.allTime
        case .custom: return L10n.Period.custom
        }
    }

    /// Calendar icon for the selector
    var iconName: String { "calendar" }

    /// Get the date interval for this period
    /// - Parameters:
    ///   - customRange: Optional custom date range for .custom period
    ///   - now: Fecha de referencia (por defecto `.now`); inyectable para tests.
    ///   - calendar: Calendario con el que se cortan los límites (por defecto el del usuario,
    ///     `userConfiguredCalendar()`, en la zona del proceso). Inyectable para que un test fije
    ///     zona y `firstWeekday` y no dependa de la zona horaria del runner.
    func dateInterval(
        customRange: DateInterval? = nil,
        now: Date = .now,
        calendar: Calendar = userConfiguredCalendar()
    ) -> DateInterval {
        let startOfToday = calendar.startOfDay(for: now)

        // Fin de hoy: el último segundo, 23:59:59. `DateInterval` es CERRADO, así que acabar en la medianoche de mañana
        // contaba en «Este mes» (y en todos los períodos en curso) lo fechado mañana a las 00:00, la hora que guarda el
        // selector de fecha, mientras el saldo de hoy ya lo dejaba fuera (ticket
        // `period-totals-count-a-row-dated-at-tomorrows-midnight`). Igual que ya cierran los períodos cerrados. Espejo:
        // `WidgetPeriod.dateInterval()`.
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        let endOfToday = calendar.date(byAdding: .second, value: -1, to: startOfTomorrow) ?? startOfTomorrow

        switch self {
        case .thisWeek:
            let startOfWeek = calendar.date(
                from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) ?? startOfToday
            return DateInterval(start: startOfWeek, end: endOfToday)

        // «Últimos 7 días» son hoy y los seis anteriores: siete días, no ocho. Antes arrancaba en
        // `startOfToday − 7` y contaba ocho (y «Últimos 30 días», treinta y uno), en totales, promedios y
        // comparativas de Estadísticas, Panel y widgets. Espejo: `WidgetPeriod.dateInterval()`.
        case .last7Days:
            let start = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday
            return DateInterval(start: start, end: endOfToday)

        case .last30Days:
            let start = calendar.date(byAdding: .day, value: -29, to: startOfToday) ?? startOfToday
            return DateInterval(start: start, end: endOfToday)

        case .thisMonth:
            let startOfMonth = calendar.date(
                from: calendar.dateComponents([.year, .month], from: now)) ?? startOfToday
            return DateInterval(start: startOfMonth, end: endOfToday)

        case .lastMonth:
            let startOfThisMonth = calendar.date(
                from: calendar.dateComponents([.year, .month], from: now)) ?? startOfToday
            let startOfLastMonth = calendar.date(byAdding: .month, value: -1, to: startOfThisMonth) ?? startOfToday
            let endOfLastMonth = calendar.date(byAdding: .second, value: -1, to: startOfThisMonth) ?? startOfThisMonth
            return DateInterval(start: startOfLastMonth, end: endOfLastMonth)

        // En curso, hasta hoy, como «Este mes»; las fechas que se enseñan son las del ciclo entero (`wholePayCycle`).
        case .payCycle:
            let cycle = CicloDeCobroLogic.cycle(containing: now, calendar: calendar)
            return DateInterval(start: cycle.start, end: endOfToday)

        case .lastPayCycle:
            return CicloDeCobroLogic.cycle(containing: now, offset: -1, calendar: calendar)

        case .thisYear:
            let startOfYear = calendar.date(from: calendar.dateComponents([.year], from: now)) ?? startOfToday
            return DateInterval(start: startOfYear, end: endOfToday)

        case .lastYear:
            let startOfThisYear = calendar.date(from: calendar.dateComponents([.year], from: now)) ?? startOfToday
            let startOfLastYear = calendar.date(byAdding: .year, value: -1, to: startOfThisYear) ?? startOfToday
            let endOfLastYear = calendar.date(byAdding: .second, value: -1, to: startOfThisYear) ?? startOfThisYear
            return DateInterval(start: startOfLastYear, end: endOfLastYear)

        case .allTime:
            // Diez años hasta el fin de hoy. El inicio se ancla al inicio del día, no a `now`: anclado a `now` avanzaba
            // en cada evaluación, la clave del Sankey de Distribución (`sankeyInputKey`) no se repetía nunca y el Sankey
            // se recalculaba en cada repintado (ticket `distribution-sankey-recomputes-on-every-render-with-all-time`).
            // Espejo: `WidgetPeriod.dateInterval()`.
            let start = calendar.date(byAdding: .year, value: -10, to: startOfToday) ?? startOfToday
            return DateInterval(start: start, end: endOfToday)

        case .custom:
            // Use provided custom range or fallback to this month
            if let customRange {
                return customRange
            } else {
                let startOfMonth = calendar.date(
                    from: calendar.dateComponents([.year, .month], from: now)) ?? startOfToday
                // Hasta el fin de hoy, como los períodos en curso: con `end: now` la clave del Sankey también cambiaba en
                // cada repintado.
                return DateInterval(start: startOfMonth, end: endOfToday)
            }
        }
    }

    /// Grouping for chart display
    var chartGrouping: TrendGrouping {
        switch self {
        case .thisWeek, .last7Days:
            return .day
        case .last30Days, .thisMonth, .lastMonth, .payCycle, .lastPayCycle:
            return .day
        case .thisYear, .lastYear, .allTime, .custom:
            return .day  // Use day for data, but smooth visually
        }
    }

    /// Interval used to project pending scheduled payments in the Sankey "Planificados" branch.
    /// Returns nil for closed/retrospective periods (no planned branch shown).
    /// For active periods, extends from the period start to min(period_end, end_of_current_month).
    /// `now` is injectable for deterministic tests.
    func plannedInterval(
        customRange: DateInterval? = nil,
        calendar: Calendar = userConfiguredCalendar(),
        now: Date = .now
    ) -> DateInterval? {
        let endOfMonth = calendar.endOfMonth(for: now)
        // El fin de semana y de mes de `Calendar` es la medianoche siguiente, y `DateInterval` es cerrado: un pago del
        // lunes siguiente o del día 1 del mes siguiente contaba como planificado de este período (y del siguiente). Un fin
        // en medianoche se queda en 23:59:59; un rango propio que ya cierra así no se toca.
        func closed(_ start: Date, _ end: Date) -> DateInterval {
            let last = calendar.startOfDay(for: end) == end ? end.addingTimeInterval(-1) : end
            return DateInterval(start: start, end: max(start, last))
        }

        switch self {
        case .thisWeek:
            let startOfWeek = calendar.startOfWeek(for: now)
            let endOfWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfWeek) ?? endOfMonth
            return closed(startOfWeek, min(endOfWeek, endOfMonth))

        case .thisMonth:
            return closed(calendar.startOfMonth(for: now), endOfMonth)

        case .payCycle:
            // Hasta el próximo cobro, aunque caiga en el mes siguiente: es el final del período.
            return CicloDeCobroLogic.cycle(containing: now, calendar: calendar)

        case .thisYear:
            return closed(calendar.startOfYear(for: now), endOfMonth)

        case .custom:
            let startOfToday = calendar.startOfDay(for: now)
            guard let range = customRange, range.end > startOfToday else { return nil }
            return closed(range.start, min(range.end, endOfMonth))

        case .last7Days, .last30Days, .lastMonth, .lastPayCycle, .lastYear, .allTime:
            return nil
        }
    }

    /// True when the planned interval is truncated to end-of-current-month
    /// (i.e. the period extends beyond the current month). Drives the hint shown
    /// below the Sankey to clarify why we don't project further.
    func shouldShowPlannedHint(
        customRange: DateInterval? = nil,
        calendar: Calendar = userConfiguredCalendar(),
        now: Date = .now
    ) -> Bool {
        switch self {
        case .thisYear:
            return true
        case .custom:
            guard let range = customRange else { return false }
            return range.end > calendar.endOfMonth(for: now)
        default:
            return false
        }
    }
}

/// Navigation tabs for detail views
enum DetailViewTab: String, CaseIterable, Identifiable {
    case insights = "Insights"
    case trends = "Tendencias"
    case categories = "Categorías"
    case records = "Registros"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .insights: return L10n.Insights.title
        case .trends: return L10n.Statistics.trends
        case .categories: return L10n.Statistics.categories
        case .records: return L10n.Statistics.records
        }
    }

    var icon: String {
        switch self {
        case .insights: return "sparkles"
        case .trends: return "chart.line.uptrend.xyaxis"
        case .categories: return "chart.pie"
        case .records: return "list.bullet.rectangle"
        }
    }
}

enum TrendGrouping: String, CaseIterable, Identifiable {
    case day = "Día"
    case week = "Semana"
    case month = "Mes"
    /// Una barra o un punto por año: Estadísticas con datos de más de tres años (G2 de la decisión 28).
    case year = "Año"

    var id: String { rawValue }

    /// Returns the calendar component for date stride operations
    var calendarComponent: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }

    /// Returns the calendar component for axis label formatting (nil for day = span-based logic)
    var forceAxisGrouping: Calendar.Component? {
        switch self {
        case .day: return nil
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }

    /// El año de un punto agrupado por año, para el eje y el globo: «2024». Cuatro cifras, como pide la decisión 11.
    static func yearLabel(for date: Date) -> String {
        yearFormatter.string(from: date)
    }

    private static let yearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = AppLocale.current
        formatter.setLocalizedDateFormatFromTemplate("yyyy")
        return formatter
    }()

    /// Returns the start date of the bucket containing the given date
    func dateKey(for date: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .day:
            return calendar.startOfDay(for: date)
        case .week:
            return calendar.dateInterval(of: .weekOfYear, for: date)?.start
                ?? calendar.startOfDay(for: date)
        case .month:
            return calendar.dateInterval(of: .month, for: date)?.start
                ?? calendar.startOfDay(for: date)
        case .year:
            return calendar.dateInterval(of: .year, for: date)?.start
                ?? calendar.startOfDay(for: date)
        }
    }
}

struct ChartTransaction: Identifiable {
    let id: UUID
    let date: Date
    let income: Double
    let expense: Double
    let balance: Double
}

struct CategorySpendingSummary: Identifiable, Equatable {
    /// `nil` es el trozo «Sin categoría»: los movimientos sin categoría del lado que dice su signo, para que el desglose
    /// sume el total del período (decisión A de Jürgen, 2026-10-23). No se puede seleccionar como filtro.
    let category: Category?
    /// Con el signo de su lado: negativo si devolvieron más de lo que se gastó (`BreakdownSide`).
    let amount: Double
    /// Entre 0 y 100, sobre los trozos que suman; 0 si `amount` es negativo.
    let percentage: Double
    var previousAmount: Double? = nil  // For period comparison
    /// «≈» de ESTA fila (lote L19, YAL-69): su parte convertida con una tasa dudosa contra su propio importe
    /// (`TopSpendingCategoriesCalculator`). No hereda la marca del total del desglose.
    var isApproximate: Bool = false

    /// `nil` para «Sin categoría». Es también la clave con la que se casa el período anterior.
    var id: PersistentIdentifier? { category?.persistentModelID }

    var isUncategorized: Bool { category == nil }
    var name: String { category?.name ?? L10n.Report.uncategorized }
    var colorHex: String { category?.colorHex ?? AppConstants.uncategorizedColorHex }
    var iconName: String? { category == nil ? AppConstants.uncategorizedIconName : category?.iconName }

    /// Si está en un conjunto de categorías elegidas. «Sin categoría» no se puede elegir: nunca lo está.
    func isSelected(in selectedIDs: Set<PersistentIdentifier>) -> Bool {
        guard let id else { return false }
        return selectedIDs.contains(id)
    }

    /// Variation percentage vs previous period
    var variation: Double? {
        PreviousPeriodHelper.calculateVariation(currentAmount: amount, previousAmount: previousAmount ?? 0)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
            && lhs.amount == rhs.amount
            && lhs.percentage == rhs.percentage
            && lhs.previousAmount == rhs.previousAmount
            && lhs.isApproximate == rhs.isApproximate
    }
}

struct TagSpendingSummary: Identifiable, Equatable {
    let tag: Tag
    let amount: Double
    let percentage: Double
    var previousAmount: Double? = nil  // For period comparison

    var id: PersistentIdentifier { tag.persistentModelID }

    /// Variation percentage vs previous period
    var variation: Double? {
        PreviousPeriodHelper.calculateVariation(currentAmount: amount, previousAmount: previousAmount ?? 0)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.tag.persistentModelID == rhs.tag.persistentModelID
            && lhs.amount == rhs.amount
            && lhs.percentage == rhs.percentage
            && lhs.previousAmount == rhs.previousAmount
    }
}

struct SubcategorySpendingSummary: Identifiable, Equatable {
    let subcategoryName: String
    let colorHex: String?
    /// Con el signo de su lado, como `CategorySpendingSummary.amount`.
    let amount: Double
    let percentageOfTotal: Double
    let percentageOfCategory: Double
    var previousAmount: Double? = nil  // For period comparison

    var id: String { subcategoryName }

    // Optional reference to actual model if it exists
    let subcategory: Subcategory?
    // Optional reference to parent category
    let category: Category?

    /// PersistentIdentifier for filtering (nil for "No Subcategory" case)
    var persistentID: PersistentIdentifier? {
        subcategory?.persistentModelID
    }

    /// La fila «Sin categoría» (decisión A de Jürgen, 2026-10-23): la única sin categoría padre.
    var isUncategorized: Bool { category == nil }

    /// El icono de la fila: el de la subcategoría, el de su categoría o, en «Sin categoría», el del trozo.
    var iconName: String? {
        isUncategorized ? AppConstants.uncategorizedIconName : (subcategory?.iconName ?? category?.iconName)
    }

    /// Variation percentage vs previous period
    var variation: Double? {
        PreviousPeriodHelper.calculateVariation(currentAmount: amount, previousAmount: previousAmount ?? 0)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.subcategoryName == rhs.subcategoryName
            && lhs.amount == rhs.amount
            && lhs.percentageOfTotal == rhs.percentageOfTotal
            && lhs.percentageOfCategory == rhs.percentageOfCategory
            && lhs.previousAmount == rhs.previousAmount
    }
}

struct NeedTrendPoint: Identifiable, Equatable {
    let id: UUID = UUID()
    let date: Date  // X axis
    // Amounts per need
    let essential: Double
    let priority: Double
    let optional: Double
    let unclassified: Double

    var total: Double { essential + priority + optional + unclassified }

    func amount(for need: SubcategoryNeed) -> Double {
        switch need {
        case .essential: return essential
        case .priority: return priority
        case .optional: return optional
        case .unclassified: return unclassified
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.date == rhs.date
            && lhs.essential == rhs.essential
            && lhs.priority == rhs.priority
            && lhs.optional == rhs.optional
            && lhs.unclassified == rhs.unclassified
    }
}

enum BalanceStatus {
    case normal
    case good
    case critical
    case unknown
}
