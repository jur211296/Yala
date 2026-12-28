//
//  CicloDeCobroLogic.swift
//  Yala
//
//  «Mi mes» (YAL-788, opción A de YAL-27): un mes que va del día en que te pagan al día anterior del mes siguiente. Con el
//  25: del 25 nov al 24 dic. Si el mes no tiene ese día (29 a 31), empieza el último.
//
//  Es un solo día, elegido por la persona. No lee ni cambia el día de corte ni el de pago de ninguna tarjeta de crédito:
//  ésos viven en cada cuenta (`CreditCardStatementLogic`).
//
//  Lógica pura. El día se lee de las preferencias, como `userConfiguredCalendar` lee el primer día de la semana.
//

import Foundation

enum CicloDeCobroLogic {

    static let dayKey = "cicloDeCobro.dia"

    /// El día de una prueba, sin escribir en las preferencias del proceso (los tests corren en paralelo).
    @TaskLocal static var testDay: Int?

    /// El día en que te pagan, de 1 a 31, o `nil` si no se ha elegido.
    static func savedDay(_ defaults: UserDefaults = .standard) -> Int? {
        if let testDay { return testDay }
        let day = defaults.integer(forKey: dayKey)
        return isValid(day) ? day : nil
    }

    static func isValid(_ day: Int) -> Bool { (1...31).contains(day) }

    // MARK: - El ciclo

    /// El ciclo entero que contiene `date`, o el que está `offset` ciclos más allá. Cierra a las 23:59:59 del día anterior
    /// al siguiente cobro (`DateInterval` es cerrado). Sin día elegido, el mes de calendario.
    static func cycle(
        containing date: Date, offset: Int = 0, day: Int? = nil, calendar: Calendar
    ) -> DateInterval {
        let payday = day ?? savedDay() ?? 1
        let month = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? calendar.startOfDay(for: date)
        // El mes en que empieza el ciclo: el de la fecha, o el anterior si ese mes todavía no ha llegado el cobro.
        let first = date < start(inMonth: month, monthsAhead: 0, day: payday, calendar: calendar) ? offset - 1 : offset
        let start = start(inMonth: month, monthsAhead: first, day: payday, calendar: calendar)
        let next = self.start(inMonth: month, monthsAhead: first + 1, day: payday, calendar: calendar)
        return DateInterval(start: start, end: max(start, next.addingTimeInterval(-1)))
    }

    private static func start(inMonth month: Date, monthsAhead: Int, day: Int, calendar: Calendar) -> Date {
        let target = calendar.date(byAdding: .month, value: monthsAhead, to: month) ?? month
        let lastDay = calendar.range(of: .day, in: .month, for: target)?.count ?? 28
        return calendar.date(byAdding: .day, value: min(day, lastDay) - 1, to: target) ?? target
    }

    /// Si un rango propio es uno de los ciclos (los que dejan las flechas al ir más atrás del pasado). Sin día elegido, no.
    static func isCycle(_ range: DateInterval, calendar: Calendar) -> Bool {
        guard savedDay() != nil else { return false }
        let cycle = cycle(containing: range.start, calendar: calendar)
        return cycle.start == range.start
            && calendar.isDate(PeriodStepLogic.displayEnd(of: range, calendar: calendar), inSameDayAs: cycle.end)
    }

    /// Los `count` ciclos enteros que acaban antes de `anchor`, del más antiguo al más reciente.
    static func previousCycles(before anchor: Date, count: Int, calendar: Calendar) -> [DateInterval] {
        stride(from: count, through: 1, by: -1).map { cycle(containing: anchor, offset: -$0, calendar: calendar) }
    }

    /// El mismo día en el ciclo anterior (3 dic → 3 nov), a medianoche y sin salirse de él: con cobro el 31, el 31 mar abre
    /// su ciclo y le toca el 28 feb, que abre el anterior. `startOfDay` al final: donde el reloj salta a medianoche
    /// (Santiago), un día empieza a la 01:00 y restar meses arrastraba esa hora.
    static func dayInPreviousCycle(of date: Date, previousStart: Date, calendar: Calendar) -> Date {
        let shifted = calendar.date(byAdding: .month, value: -1, to: calendar.startOfDay(for: date)) ?? date
        let lastDay = cycle(containing: previousStart, calendar: calendar).end
        return calendar.startOfDay(for: min(max(shifted, previousStart), lastDay))
    }

    /// El camino de vuelta (3 nov → 3 dic): el primer día del ciclo actual que ya cuenta ese día del anterior. Sale de la
    /// función de arriba para que las dos corten igual: con un mes corto, el 31 oct no cabe en el 30 nov y pasa al 1 dic. Un
    /// día sin pareja (el ciclo anterior es más largo) cae después del último.
    static func dayInCurrentCycle(
        of date: Date, currentStart: Date, previousStart: Date, calendar: Calendar
    ) -> Date {
        let target = calendar.startOfDay(for: date)
        let shifted = calendar.date(byAdding: .month, value: 1, to: target) ?? target
        var day = calendar.startOfDay(for: max(shifted, currentStart))
        let end = cycle(containing: currentStart, calendar: calendar).end
        while day <= end, dayInPreviousCycle(of: day, previousStart: previousStart, calendar: calendar) < target {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = calendar.startOfDay(for: next)
        }
        return day
    }

    // MARK: - Las fechas en texto

    /// «25 nov – 24 dic». Sin año aunque el ciclo cruce de un año a otro: es siempre el de ahora o el anterior, y con los
    /// dos años el texto no cabe en el menú ni bajo la píldora.
    static func datesText(_ cycle: DateInterval, calendar: Calendar, locale: Locale) -> String {
        guard calendar.component(.year, from: cycle.start) != calendar.component(.year, from: cycle.end) else {
            let formatter = DateIntervalFormatter()
            formatter.locale = locale
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateTemplate = "dMMM"
            return formatter.string(from: cycle.start, to: cycle.end)
        }
        // `DateIntervalFormatter` añade los dos años por su cuenta cuando son distintos.
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        // Con los espacios finos de `DateIntervalFormatter`: en Presupuestos los dos casos se ven uno tras otro.
        return "\(formatter.string(from: cycle.start))\u{2009}–\u{2009}\(formatter.string(from: cycle.end))"
    }
}

// MARK: - En los períodos

extension DetailPeriod {
    /// «Mi mes» o «Mi mes pasado».
    var isPayCycle: Bool { self == .payCycle || self == .lastPayCycle }

    /// «Mi mes», «Mi mes pasado» o un ciclo más antiguo al que llevaron las flechas (guardado como rango propio).
    func followsPayCycle(customRange: DateInterval?, calendar: Calendar = userConfiguredCalendar()) -> Bool {
        if self == .custom, let customRange { return CicloDeCobroLogic.isCycle(customRange, calendar: calendar) }
        return isPayCycle
    }

    /// El ciclo entero de «Mi mes» o «Mi mes pasado», hasta su último día aunque el actual vaya a medias; `nil` en los demás.
    func wholePayCycle(now: Date = .now, calendar: Calendar = userConfiguredCalendar()) -> DateInterval? {
        switch self {
        case .payCycle: CicloDeCobroLogic.cycle(containing: now, calendar: calendar)
        case .lastPayCycle: CicloDeCobroLogic.cycle(containing: now, offset: -1, calendar: calendar)
        default: nil
        }
    }

    /// Las fechas del ciclo entero, «25 nov – 24 dic»; `nil` en los demás períodos y sin día elegido.
    func payCycleDates(
        now: Date = .now, calendar: Calendar = userConfiguredCalendar(), locale: Locale = AppLocale.current
    ) -> String? {
        guard CicloDeCobroLogic.savedDay() != nil, let cycle = wholePayCycle(now: now, calendar: calendar) else { return nil }
        return CicloDeCobroLogic.datesText(cycle, calendar: calendar, locale: locale)
    }

    /// El nombre corto, para la píldora y el menú, que ponen las fechas al lado. En los demás sitios, `displayName`.
    var shortName: String {
        switch self {
        case .payCycle: CicloDeCobroText.name
        case .lastPayCycle: CicloDeCobroText.lastName
        default: displayName
        }
    }
}
