//
//  WeekdaySpendingCalculator.swift
//  Yala
//
//  Groups expenses by weekday (1=Sunday through 7=Saturday) and returns totals.
//

import Foundation

struct WeekdaySpending: Identifiable, Equatable {
    let weekday: Int        // 1=Sunday ... 7=Saturday (Calendar weekday)
    let total: Double
    let count: Int          // Number of transactions
    let dayOccurrences: Int // How many times this weekday appears in the period
    /// `Σ|parte convertida con una tasa dudosa|` de lo que forma `total`, en la misma unidad (lote L19, YAL-67). Es el
    /// numerador de `ApproximateMarkThreshold` para el promedio por día que pinta «Gasto promedio por día»
    /// (`[WeekdaySpending].weeklyAverageIsApproximate`). Las barras de cada día siguen sin marca.
    var approximateMagnitude: Double = 0

    var id: Int { weekday }

    /// Average spending per calendar day (e.g., per Monday), not per transaction
    var average: Double { dayOccurrences > 0 ? total / Double(dayOccurrences) : 0 }

    /// Localized short weekday name (Mon, Tue, etc.) — used by VoiceOver.
    var shortName: String {
        let symbols = Calendar.current.shortWeekdaySymbols
        guard weekday >= 1, weekday <= 7 else { return "" }
        return symbols[weekday - 1]
    }

    /// Two-letter axis label capitalised (Lu, Ma, Mi, Ju, Vi, Sá, Do) — disambiguates
    /// martes/miércoles that collapse to "M" with the system's one-letter symbols.
    var axisLabel: String {
        let symbols = Calendar.current.shortWeekdaySymbols
        guard weekday >= 1, weekday <= 7 else { return "" }
        return String(symbols[weekday - 1].prefix(2)).capitalized
    }

    /// Full weekday name capitalised (Lunes, Martes, ...) — used by the `.small`
    /// "priciest day" KPI.
    var weekdayLongName: String {
        let symbols = Calendar.current.weekdaySymbols
        guard weekday >= 1, weekday <= 7 else { return "" }
        return symbols[weekday - 1].capitalized
    }
}

extension Array where Element == WeekdaySpending {
    /// La suma de los promedios por día: la cifra «Gasto promedio por día» de `WeekdayBarPanelWidget`.
    var weeklyAverage: Double { reduce(0) { $0 + $1.average } }

    /// «≈» de `weeklyAverage` (lote L19, YAL-67): la parte dudosa de cada día, dividida como su promedio, contra la
    /// cifra que se pinta. Las barras de cada día no la llevan.
    var weeklyAverageIsApproximate: Bool {
        let approximate = reduce(0) { partial, day in
            partial + (day.dayOccurrences > 0 ? day.approximateMagnitude / Double(day.dayOccurrences) : 0)
        }
        return ApproximateMarkThreshold.marks(approximate: approximate, total: weeklyAverage)
    }
}

struct WeekdaySpendingCalculator {

    /// Groups expense transactions by weekday and returns totals in preferred currency.
    /// Average is computed per calendar day occurrence (e.g., per Monday in the period).
    static func calculate(
        transactions: [TransactionItem],
        interval: DateInterval,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> [WeekdaySpending] {
        let calendar = Calendar.current
        var totals: [Int: Double] = [:]
        var counts: [Int: Int] = [:]
        var approximates: [Int: Double] = [:]

        for tx in transactions {
            guard !adjustment.isSuppressed(tx) else { continue }
            guard !TransactionClassificationLogic.isIncome(tx) else { continue }
            guard tx.balanceAdjustmentType == nil else { continue }

            let weekday = calendar.component(.weekday, from: tx.date)

            // `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto). La regla de la app
            // (`CashFlowCalculator.resolvedAmount`): con ella viaja la parte dudosa de la conversión (lote L19).
            let resolved = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )

            totals[weekday, default: 0] += adjustment.magnitude(resolved.value, of: tx)
            approximates[weekday, default: 0] += resolved.approximateMagnitude
            counts[weekday, default: 0] += 1
        }

        // Count how many times each weekday occurs in the interval
        let occurrences = Self.weekdayOccurrences(in: interval)

        return (1...7).map { day in
            WeekdaySpending(
                weekday: day,
                total: totals[day, default: 0],
                count: counts[day, default: 0],
                dayOccurrences: occurrences[day, default: 0],
                approximateMagnitude: approximates[day, default: 0]
            )
        }
    }

    /// El gasto por día de la semana de Estadísticas, con UNA entrada: lo leen «Día de más gasto» de Resumen
    /// (`InsightsCalculator`) y «Gasto por día de la semana» de Tendencias (`TrendsTabView`). Hasta el 2026-11-10 cada
    /// uno lo calculaba con sus propios filtros e intervalo, y podían nombrar días distintos (lote 02 de mejoras
    /// necesarias de 2.3): Tendencias no aplicaba «Compartidos / Personales» y, con «Todo», contaba hasta el último
    /// movimiento fechado (también los de mañana) en vez de hasta hoy.
    ///
    /// Los filtros de sesión mandan todos menos el chip Ingresos / Gastos (`selectedTransactionNatures`): este dato es
    /// siempre de gasto, y con «Ingresos» elegido Resumen lo escondía mientras Tendencias lo enseñaba.
    static func forStatistics(
        transactions: [TransactionItem],
        accounts: [Account],
        criteria: FilterCriteria,
        period: DetailPeriod,
        interval: DateInterval,
        currencyCode: String,
        includeBridgedGroupTx: Bool? = nil,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting = CurrencyConverter.shared,
        calendar: Calendar = .current
    ) -> [WeekdaySpending] {
        var criteria = criteria
        criteria.selectedTransactionNatures = []
        criteria.transactionTypeFilter = .all
        criteria.dateInterval = nil
        let filtered = FilterService.filterForTrends(
            transactions: transactions,
            accounts: accounts,
            criteria: criteria,
            includeBridgedGroupTx: includeBridgedGroupTx
        )
        let inPeriod = filtered.filter { interval.contains($0.date) }
        let counting = InsightsCalculator.countingInterval(
            for: period, interval: interval, transactions: transactions, calendar: calendar
        )
        return calculate(
            transactions: inPeriod,
            interval: counting,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )
    }

    /// Counts how many times each weekday (1=Sun..7=Sat) appears in a date interval.
    /// `calendar`: el del proceso por defecto, como siempre; un test que corta el intervalo en otra zona pasa la suya.
    static func weekdayOccurrences(in interval: DateInterval, calendar: Calendar = .current) -> [Int: Int] {
        var occurrences: [Int: Int] = [:]
        // Contado con el helper: sobre un período CERRADO (`.lastMonth`, `.lastYear`, un rango
        // personalizado) el intervalo llega con `-1 s` y `dateComponents` a pelo devolvía un día menos.
        // Aquí no es un promedio, es peor: `totalDays` decide `fullWeeks` y `remainder`, así que el
        // ÚLTIMO día del período no sumaba su día de la semana. En enero (31 días contados como 30) el
        // sábado recibía 4 ocurrencias en vez de 5 y su media salía inflada ~25 %, con lo que el KPI
        // «día más caro» podía señalar un día equivocado.
        let totalDays = DateIntervalDayCount.days(in: interval, calendar: calendar)
        let fullWeeks = totalDays / 7
        let remainder = totalDays % 7

        // Every weekday appears at least fullWeeks times
        for day in 1...7 {
            occurrences[day] = fullWeeks
        }

        // Add partial week
        var current = interval.start
        for _ in 0..<remainder {
            let weekday = calendar.component(.weekday, from: current)
            occurrences[weekday, default: 0] += 1
            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else { break }
            current = next
        }

        return occurrences
    }
}

// MARK: - Con pocos datos (decisión 27 de la revisión 2.3: F1 + F2)

/// Lo que la tarjeta «Gasto por día de la semana» puede afirmar con los datos que hay. Con una semana de registros decía
/// «Los jueves son tu día más caro» sobre un solo jueves (el del alquiler).
///
/// - F1: la tarjeta espera a que la persona lleve 4 semanas registrando y, hasta entonces, dice cuándo estará. Mira la
///   HISTORIA (primer registro → hoy), no el período: con «Este mes» se escondería del 1 al 27 de cada mes.
/// - F2: con historia de sobra pero un período corto (el día 7 de «Este mes»), los textos dicen cuánto hay detrás:
///   «En estos 7 días gastaste» y «El jueves gastaste más: S/ X. Fue un solo día».
enum WeekdayDataSufficiency {
    /// Cuatro semanas: cada día de la semana aparece al menos cuatro veces.
    static let requiredDays = 28

    /// La tarjeta todavía espera: cuándo estará y cuántas semanas lleva la persona.
    struct Waiting: Equatable {
        let readyDate: Date
        let weeksSoFar: Int
    }

    /// `nil` si la tarjeta ya puede salir (o si no hay registros: entonces no sale por falta de gasto).
    /// `firstRecordDate` es el primer registro de la persona, sin filtros. Cuenta días de calendario con el de hoy.
    static func waiting(firstRecordDate: Date?, today: Date, calendar: Calendar = .current) -> Waiting? {
        guard let firstRecordDate else { return nil }
        let start = calendar.startOfDay(for: firstRecordDate)
        let todayStart = calendar.startOfDay(for: today)
        let elapsed = calendar.dateComponents([.day], from: start, to: todayStart).day ?? 0
        let daysSoFar = max(0, elapsed + 1)
        guard daysSoFar < requiredDays,
              let ready = calendar.date(byAdding: .day, value: requiredDays - 1, to: start) else { return nil }
        return Waiting(readyDate: max(ready, todayStart), weeksSoFar: min(3, daysSoFar / 7))
    }

    /// Los días del período que cuentan, si son menos de cuatro semanas: los textos pasan a «en estos N días». `nil` con
    /// cuatro semanas o más (el promedio por día de la semana ya tiene cuatro muestras de cada uno).
    static func shortPeriodDays(_ spending: [WeekdaySpending]) -> Int? {
        let days = spending.reduce(0) { $0 + $1.dayOccurrences }
        guard days > 0, days < requiredDays else { return nil }
        return days
    }

    /// El total del período corto: lo que se gastó en esos días (con un período corto no hay «semana tipo»).
    static func periodTotal(_ spending: [WeekdaySpending]) -> Double {
        spending.reduce(0) { $0 + $1.total }
    }

    /// «≈» del total del período corto (lote L19): su parte dudosa contra lo que se gastó en esos días.
    static func periodTotalIsApproximate(_ spending: [WeekdaySpending]) -> Bool {
        ApproximateMarkThreshold.marks(
            approximate: spending.reduce(0) { $0 + $1.approximateMagnitude }, total: abs(periodTotal(spending))
        )
    }

    /// Cómo se nombra el día que más se gastó.
    enum Priciest: Equatable {
        /// Cuatro apariciones o más: «Los jueves son tu día más caro».
        case usual(weekday: Int)
        /// Una sola: «El jueves gastaste más: S/ X. Fue un solo día».
        case once(weekday: Int, amount: Double)
        /// Dos o tres: «El jueves gastaste más: S/ X en promedio, de 3 días».
        case few(weekday: Int, average: Double, days: Int)
    }

    /// El mismo día que pinta la gráfica (el de mayor promedio).
    static func priciest(_ spending: [WeekdaySpending]) -> Priciest? {
        guard let top = spending.filter({ $0.average > 0 }).max(by: { $0.average < $1.average }) else { return nil }
        switch top.dayOccurrences {
        case ..<1: return nil
        case 1: return .once(weekday: top.weekday, amount: top.total)
        case 2..<4: return .few(weekday: top.weekday, average: top.average, days: top.dayOccurrences)
        default: return .usual(weekday: top.weekday)
        }
    }
}
