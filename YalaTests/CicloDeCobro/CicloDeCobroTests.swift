//
//  CicloDeCobroTests.swift
//  YalaTests
//
//  «Mi mes» (YAL-788): el mes que va del día en que te pagan al día anterior del mes siguiente. El ciclo y sus meses
//  cortos, las flechas, la comparación con el ciclo anterior, lo que se guarda y que las tarjetas siguen con lo suyo.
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

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}

/// Del inicio de un día al último segundo de otro.
private func days(_ from: Date, _ to: Date) -> DateInterval {
    DateInterval(start: from, end: calendar.date(byAdding: .day, value: 1, to: to)!.addingTimeInterval(-1))
}

private func withPayday<T>(_ day: Int, _ body: () throws -> T) rethrows -> T {
    try CicloDeCobroLogic.$testDay.withValue(day, operation: body)
}

// MARK: - El ciclo

@MainActor
@Suite("Mi mes · el ciclo")
struct CicloDeCobroCycleTests {

    @Test("Con cobro el 25, del 25 al 24")
    func payday25() {
        #expect(CicloDeCobroLogic.cycle(containing: date(2026, 12, 3, 15), day: 25, calendar: calendar)
            == days(date(2026, 11, 25), date(2026, 12, 24)))
    }

    @Test("El día del cobro, a medianoche, ya es el ciclo nuevo; el segundo anterior, el viejo")
    func boundary() {
        #expect(CicloDeCobroLogic.cycle(containing: date(2026, 11, 25), day: 25, calendar: calendar).start == date(2026, 11, 25))
        #expect(CicloDeCobroLogic.cycle(containing: date(2026, 11, 24, 23, 59, 59), day: 25, calendar: calendar).start
            == date(2026, 10, 25))
    }

    @Test("Cobro el 31: en los meses cortos empieza el último día")
    func shortMonths() {
        #expect(CicloDeCobroLogic.cycle(containing: date(2027, 2, 10), day: 31, calendar: calendar)
            == days(date(2027, 1, 31), date(2027, 2, 27)))
        #expect(CicloDeCobroLogic.cycle(containing: date(2027, 2, 28), day: 31, calendar: calendar)
            == days(date(2027, 2, 28), date(2027, 3, 30)))
        #expect(CicloDeCobroLogic.cycle(containing: date(2028, 3, 1), day: 30, calendar: calendar)
            == days(date(2028, 2, 29), date(2028, 3, 29)))
    }

    @Test("Con cualquier día, los ciclos cubren dos años sin huecos ni solapes", arguments: 1...31)
    func cyclesTile(_ payday: Int) {
        let anchor = date(2027, 1, 15)
        for offset in -12..<12 {
            let cycle = CicloDeCobroLogic.cycle(containing: anchor, offset: offset, day: payday, calendar: calendar)
            let next = CicloDeCobroLogic.cycle(containing: anchor, offset: offset + 1, day: payday, calendar: calendar)
            #expect(cycle.end.addingTimeInterval(1) == next.start)
            #expect(CicloDeCobroLogic.cycle(containing: cycle.start, day: payday, calendar: calendar) == cycle)
            #expect(CicloDeCobroLogic.cycle(containing: cycle.end, day: payday, calendar: calendar) == cycle)
        }
    }

    @Test("Con cobro el 1 es el mes de calendario")
    func payday1_isTheCalendarMonth() {
        #expect(CicloDeCobroLogic.cycle(containing: date(2026, 12, 27), day: 1, calendar: calendar)
            == days(date(2026, 12, 1), date(2026, 12, 31)))
    }
}

// MARK: - Los períodos

@MainActor
@Suite("Mi mes · los períodos")
struct CicloDeCobroPeriodTests {

    private let now = date(2026, 12, 3, 10)

    @Test("«Mi mes» cuenta desde el cobro hasta hoy, y «Mi mes pasado» el ciclo entero")
    func intervals() {
        withPayday(25) {
            #expect(DetailPeriod.payCycle.dateInterval(now: now, calendar: calendar) == days(date(2026, 11, 25), date(2026, 12, 3)))
            #expect(DetailPeriod.lastPayCycle.dateInterval(now: now, calendar: calendar)
                == days(date(2026, 10, 25), date(2026, 11, 24)))
        }
    }

    @Test("El último día, «Mi mes» cubre del 25 al 24")
    func lastDay_coversTheWholeCycle() {
        withPayday(25) {
            #expect(DetailPeriod.payCycle.dateInterval(now: date(2026, 12, 24, 9), calendar: calendar)
                == days(date(2026, 11, 25), date(2026, 12, 24)))
        }
    }

    @Test("«Este mes» y «Mes pasado» siguen siendo los de calendario con el ciclo puesto")
    func calendarMonths_doNotMove() {
        withPayday(25) {
            #expect(DetailPeriod.thisMonth.dateInterval(now: now, calendar: calendar) == days(date(2026, 12, 1), date(2026, 12, 3)))
            #expect(DetailPeriod.lastMonth.dateInterval(now: now, calendar: calendar) == days(date(2026, 11, 1), date(2026, 11, 30)))
            #expect(PreviousPeriodHelper.previousInterval(for: .thisMonth, mode: .month, now: now, calendar: calendar)
                == days(date(2026, 11, 1), date(2026, 11, 30)))
        }
    }

    @Test("Lo pendiente y lo proyectado llegan al último día del ciclo, no al fin de mes")
    func whatIsAhead_reachesTheCycleEnd() {
        withPayday(25) {
            let whole = days(date(2026, 11, 25), date(2026, 12, 24))
            let interval = DetailPeriod.payCycle.dateInterval(now: now, calendar: calendar)
            #expect(DetailPeriod.payCycle.plannedInterval(calendar: calendar, now: now) == whole)
            #expect(FinancialScoreCalculator.commitmentsInterval(
                period: .payCycle, fallback: interval, now: now, calendar: calendar) == whole)
            #expect(ProjectedFlowCalculator.horizon(for: .payCycle, interval: interval, calendar: calendar) == whole)
            #expect(DetailPeriod.lastPayCycle.plannedInterval(calendar: calendar, now: now) == nil)
        }
    }

    @Test("«Mi mes pasado» ya cerró; «Mi mes» no")
    func tense() {
        withPayday(25) {
            #expect(PeriodTenseLogic.isClosed(period: .lastPayCycle, customRange: nil, now: now, calendar: calendar))
            #expect(!PeriodTenseLogic.isClosed(period: .payCycle, customRange: nil, now: now, calendar: calendar))
        }
    }
}

// MARK: - Las flechas

@MainActor
@Suite("Mi mes · las flechas van de ciclo en ciclo")
struct CicloDeCobroStepTests {

    private let now = date(2026, 12, 3, 10)

    private func step(
        _ selection: PeriodStepLogic.Selection, _ direction: PeriodStepLogic.Direction
    ) -> PeriodStepLogic.Selection? {
        PeriodStepLogic.step(selection, direction, now: now, calendar: calendar)
    }

    @Test("Atrás tres veces y de vuelta, también sin recordar el paso", arguments: [25, 31, 15])
    func backAndForth(_ payday: Int) throws {
        try withPayday(payday) {
            let current = PeriodStepLogic.Selection(period: .payCycle, customRange: nil)
            let last = try #require(step(current, .previous))
            #expect(last == .init(period: .lastPayCycle, customRange: nil))
            let older = try #require(step(last, .previous))
            #expect(older.period == .custom)
            #expect(older.customRange == CicloDeCobroLogic.cycle(containing: now, offset: -2, calendar: calendar))
            let oldest = try #require(step(older, .previous))
            #expect(oldest.customRange == CicloDeCobroLogic.cycle(containing: now, offset: -3, calendar: calendar))
            #expect(step(oldest, .next) == older)
            #expect(step(older, .next) == last)
            #expect(step(last, .next) == current)
            #expect(step(current, .next) == nil)
        }
    }

    @Test("Desde «Este mes» las flechas siguen yendo por meses de calendario")
    func calendarMonth_stepsAsBefore() {
        withPayday(25) {
            let last = step(.init(period: .thisMonth, customRange: nil), .previous)
            #expect(last == .init(period: .lastMonth, customRange: nil))
            #expect(last.flatMap { step($0, .previous) }?.customRange == days(date(2026, 10, 1), date(2026, 10, 31)))
        }
    }
}

// MARK: - La comparación

@MainActor
@Suite("Mi mes · se compara con el ciclo anterior")
struct CicloDeCobroComparisonTests {

    private let now = date(2026, 12, 3, 10)

    @Test("El anterior es el ciclo anterior entero, también para uno más antiguo")
    func previousIsThePreviousCycle() {
        withPayday(25) {
            @MainActor func previous(_ period: DetailPeriod, _ range: DateInterval? = nil) -> DateInterval {
                PreviousPeriodHelper.previousInterval(for: period, mode: .month, customRange: range, now: now, calendar: calendar)
            }
            #expect(previous(.payCycle) == days(date(2026, 10, 25), date(2026, 11, 24)))
            #expect(previous(.lastPayCycle) == days(date(2026, 9, 25), date(2026, 10, 24)))
            #expect(previous(.custom, days(date(2026, 9, 25), date(2026, 10, 24))) == days(date(2026, 8, 25), date(2026, 9, 24)))
            // Un rango propio que no es un ciclo sigue contra sus mismos días antes.
            #expect(previous(.custom, days(date(2026, 9, 5), date(2026, 9, 10))) == days(date(2026, 8, 30), date(2026, 9, 4)))
        }
    }

    @Test("A mitad de ciclo se corta en el mismo punto: 3 dic contra 3 nov")
    func partialCycle_isCutAtTheSameDay() {
        withPayday(25) {
            #expect(aligned(now) == days(date(2026, 10, 25), date(2026, 11, 3)))
            #expect(aligned(date(2026, 11, 25, 9)) == days(date(2026, 10, 25), date(2026, 10, 25)))
            #expect(aligned(date(2026, 12, 24, 9)) == days(date(2026, 10, 25), date(2026, 11, 24)))
        }
    }

    @Test("Cobro el 31: el día equivalente no se sale del ciclo de al lado")
    func equivalentDay_staysInsideTheCycle() {
        withPayday(31) {
            // El 28 feb abre su ciclo: le toca el 31 mar, que abre el siguiente.
            @MainActor func inCurrent(_ day: Date) -> Date {
                CicloDeCobroLogic.dayInCurrentCycle(
                    of: day, currentStart: date(2027, 3, 31), previousStart: date(2027, 2, 28), calendar: calendar)
            }
            #expect(inCurrent(date(2027, 2, 28)) == date(2027, 3, 31))
            #expect(inCurrent(date(2027, 3, 1)) == date(2027, 4, 1))
            // El 30 mar no tiene pareja en un ciclo que acaba el 29 abr: cae fuera.
            #expect(inCurrent(date(2027, 3, 30)) == date(2027, 4, 30))
            #expect(aligned(date(2027, 3, 31, 9)) == days(date(2027, 2, 28), date(2027, 2, 28)))
        }
    }

    /// El Panel lleva cada gasto anterior a su día del ciclo actual; Estadísticas corta el intervalo anterior. Si no son la
    /// misma cuenta, las dos pantallas dan variaciones distintas (revisión del 27-dic: con cobro el 25, el 30 nov el Panel
    /// contaba el 31 oct y Estadísticas no).
    @Test("El Panel y Estadísticas cortan el ciclo anterior en el mismo día, dos años seguidos", arguments: [1, 15, 25, 28, 29, 30, 31])
    func bothScreens_cutAtTheSameDay(_ payday: Int) throws {
        try withPayday(payday) {
            var today = date(2027, 1, 1)
            while today < date(2029, 1, 1) {
                let current = DetailPeriod.payCycle.dateInterval(now: today, calendar: calendar)
                let previous = PreviousPeriodHelper.previousInterval(for: .payCycle, mode: .month, now: today, calendar: calendar)
                let cut = aligned(today)
                var day = previous.start
                while day <= previous.end {
                    let mapped = CicloDeCobroLogic.dayInCurrentCycle(
                        of: day, currentStart: current.start, previousStart: previous.start, calendar: calendar)
                    #expect((mapped <= today) == cut.contains(day), "hoy \(today), día \(day), cobro \(payday)")
                    day = try #require(calendar.date(byAdding: .day, value: 1, to: day))
                }
                today = try #require(calendar.date(byAdding: .day, value: 1, to: today))
            }
        }
    }

    @Test("Donde el reloj salta a medianoche, el corte no cuenta el día siguiente",
          arguments: [(9, 6, 8, 6), (10, 6, 9, 6)])
    func clockChangeAtMidnight(_ month: Int, _ day: Int, _ previousMonth: Int, _ previousDay: Int) throws {
        var santiago = Calendar(identifier: .gregorian)
        santiago.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        let now = try #require(santiago.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
        let nextDay = try #require(santiago.date(from: DateComponents(year: 2026, month: previousMonth, day: previousDay + 1)))
        withPayday(25) {
            let cut = DateAlignmentHelper.alignedPreviousInterval(
                currentInterval: DetailPeriod.payCycle.dateInterval(now: now, calendar: santiago),
                previousInterval: PreviousPeriodHelper.previousInterval(for: .payCycle, mode: .month, now: now, calendar: santiago),
                asOf: now, period: .payCycle, comparisonMode: .month, calendar: santiago)
            #expect(cut.end == nextDay.addingTimeInterval(-1))
        }
    }

    /// El corte de los demás períodos no cambia con «Mi mes»: el de «Este año» por proporción no cae en medianoche, y
    /// bajarlo al inicio del día perdía el 1 nov entero.
    @Test("«Este año» con cambio de hora sigue contando su día equivalente")
    func thisYear_keepsItsDay() throws {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let now = try #require(newYork.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 12)))
        let expense = try #require(newYork.date(from: DateComponents(year: 2025, month: 11, day: 1)))
        let cut = DateAlignmentHelper.alignedPreviousInterval(
            currentInterval: DetailPeriod.thisYear.dateInterval(now: now, calendar: newYork),
            previousInterval: PreviousPeriodHelper.previousInterval(for: .thisYear, mode: .month, now: now, calendar: newYork),
            asOf: now, period: .thisYear, comparisonMode: .month, calendar: newYork)
        #expect(cut.contains(expense))
    }

    @Test("El histórico son los ciclos anteriores, uno detrás de otro")
    func history() {
        withPayday(31) {
            let anchor = date(2027, 2, 28)
            #expect(TrendHistoryLogic.previousIntervals(for: .payCycle, anchor: anchor, count: 2, calendar: calendar)
                == [days(date(2026, 12, 31), date(2027, 1, 30)), days(date(2027, 1, 31), date(2027, 2, 27))])
        }
    }

    private func aligned(_ now: Date) -> DateInterval {
        DateAlignmentHelper.alignedPreviousInterval(
            currentInterval: DetailPeriod.payCycle.dateInterval(now: now, calendar: calendar),
            previousInterval: PreviousPeriodHelper.previousInterval(for: .payCycle, mode: .month, now: now, calendar: calendar),
            asOf: now, period: .payCycle, comparisonMode: .month, calendar: calendar)
    }
}

// MARK: - Lo que se lee

@MainActor
@Suite("Mi mes · nunca a secas")
struct CicloDeCobroTextTests {

    private let locale = Locale(identifier: "es-419")

    @Test("Las fechas son las del ciclo entero aunque vaya a medias")
    func dates_areTheWholeCycle() {
        withPayday(25) {
            let text = PeriodStepLogic.rangeText(
                period: .payCycle, customRange: nil, now: date(2026, 12, 3), calendar: calendar, locale: locale)
            #expect(text?.contains("25") == true && text?.contains("24") == true)
        }
    }

    @Test("Un ciclo que cruza de año no escribe los años")
    func newYear_hasNoYears() throws {
        try withPayday(25) {
            let text = try #require(DetailPeriod.payCycle.payCycleDates(now: date(2026, 12, 27), calendar: calendar, locale: locale))
            #expect(!text.contains("2026") && !text.contains("2027") && !text.contains("26"))
            #expect(text.contains("25") && text.contains("24"))
        }
    }

    @Test("Fuera de la píldora y del menú, el nombre lleva sus fechas")
    func displayName_carriesDates() throws {
        try withPayday(25) {
            for period in [DetailPeriod.payCycle, .lastPayCycle] {
                let dates = try #require(period.payCycleDates())
                #expect(period.displayName.contains(dates))
                #expect(period.displayName.hasPrefix(period.shortName))
            }
        }
        #expect(DetailPeriod.thisMonth.shortName == DetailPeriod.thisMonth.displayName)
    }

    @Test("Los textos están en los 16 idiomas, con su hueco")
    func everyLanguageHasTheTexts() throws {
        let keys = ["name", "lastName", "what", "whatWithDates", "day.row", "day.title", "day.explanation",
                    "day.shortMonths", "day.cards", "day.option"]
        let languages = Bundle.main.localizations.filter { $0 != "Base" }
        #expect(languages.count >= 16)
        for language in languages {
            let path = try #require(Bundle.main.path(forResource: "CicloDeCobro", ofType: "strings", inDirectory: nil, forLocalization: language))
            let table = try #require(NSDictionary(contentsOfFile: path) as? [String: String])
            for key in keys {
                let value = table["cicloDeCobro.\(key)"] ?? ""
                #expect(!value.isEmpty, "\(language): falta \(key)")
                #expect(value.contains("%@") == ["whatWithDates", "day.row", "day.option"].contains(key), "\(language): \(key)")
            }
        }
    }
}

// MARK: - Lo que se guarda

@MainActor
@Suite("Mi mes · lo que se guarda")
struct CicloDeCobroStorageTests {

    @Test("El día sigue al reabrir, y un valor imposible no se guarda")
    func day_survivesRelaunch() {
        let defaults = makeIsolatedDefaults(prefix: "cicloDeCobro")
        #expect(CicloDeCobroStore(defaults: defaults).day == nil)
        CicloDeCobroStore(defaults: defaults).save(day: 25)
        CicloDeCobroStore(defaults: defaults).save(day: 32)
        #expect(CicloDeCobroStore(defaults: defaults).day == 25)
    }

    @Test("«Mi mes» como predeterminado: una versión anterior lee «Este mes» y ésta, «Mi mes»",
          arguments: [(DetailPeriod.payCycle, "thisMonth"), (.lastPayCycle, "lastMonth")])
    func defaultPeriod_isReadableByOlderVersions(_ period: DetailPeriod, _ legacy: String) {
        let defaults = makeIsolatedDefaults(prefix: "cicloDeCobro")
        CicloDeCobroStore(defaults: defaults).save(day: 25)
        AppPreferences(defaults: defaults).defaultPeriod = period
        #expect(defaults.string(forKey: "defaultPeriod") == legacy)
        #expect(DefaultPeriodStorage.read(defaults) == period)
        #expect(AppPreferences(defaults: defaults).defaultPeriod == period)
    }

    @Test("Manda el período que otro dispositivo cambió, y elegir otro aquí suelta el ciclo")
    func otherPeriods_win() {
        let defaults = makeIsolatedDefaults(prefix: "cicloDeCobro")
        CicloDeCobroStore(defaults: defaults).save(day: 25)
        let preferences = AppPreferences(defaults: defaults)
        preferences.defaultPeriod = .payCycle
        defaults.set("thisYear", forKey: "defaultPeriod")
        #expect(DefaultPeriodStorage.read(defaults) == .thisYear)
        defaults.set("thisMonth", forKey: "defaultPeriod")
        #expect(DefaultPeriodStorage.read(defaults) == .payCycle)
        preferences.defaultPeriod = .thisMonth
        #expect(DefaultPeriodStorage.read(defaults) == .thisMonth)
    }

    @Test("«Vaciar datos» borra el día y el predeterminado")
    func wipe_forgetsEverything() {
        let defaults = makeIsolatedDefaults(prefix: "cicloDeCobro")
        CicloDeCobroStore(defaults: defaults).save(day: 25)
        AppPreferences(defaults: defaults).defaultPeriod = .payCycle
        DataWipeService.removeUserPreferenceKeys(from: defaults)
        #expect(CicloDeCobroStore.Keys.all.allSatisfy { defaults.object(forKey: $0) == nil })
        #expect(DefaultPeriodStorage.read(defaults) == nil)
    }
}

// MARK: - Las tarjetas de crédito

@MainActor
@Suite("Mi mes · las tarjetas siguen con sus días")
struct CicloDeCobroCreditCardsTests {

    @Test("Dos tarjetas con cortes distintos dan el mismo estado de cuenta con y sin «Mi mes»")
    func statements_doNotChange() throws {
        let now = date(2026, 12, 3, 10)
        let entries = [
            CreditCardStatementLogic.Entry(date: date(2026, 11, 8), amount: -100, isBalanceAdjustment: false),
            CreditCardStatementLogic.Entry(date: date(2026, 11, 15), amount: -40, isBalanceAdjustment: false),
            CreditCardStatementLogic.Entry(date: date(2026, 12, 1), amount: -7, isBalanceAdjustment: false),
        ]
        func statements() throws -> [CreditCardStatementLogic.Statement] {
            try [(10, 28), (20, 5)].map { statementDay, paymentDay in
                let cycle = try #require(CreditCardStatementLogic.cycle(
                    statementDay: statementDay, paymentDay: paymentDay, now: now, calendar: calendar))
                return CreditCardStatementLogic.statement(entries: entries, cycle: cycle, now: now, calendar: calendar)
            }
        }
        let without = try statements()
        #expect(without[0] != without[1], "Los dos cortes tienen que separar algo, o la prueba no dice nada.")
        #expect(try withPayday(25) { try statements() } == without)
        #expect(try withPayday(10) { try statements() } == without)
    }

    @Test("Guardar el día no escribe nada fuera de su clave")
    func savingTheDay_onlyWritesItsKey() {
        let defaults = makeIsolatedDefaults(prefix: "cicloDeCobro")
        let before = Set(defaults.dictionaryRepresentation().keys)
        CicloDeCobroStore(defaults: defaults).save(day: 25)
        #expect(Set(defaults.dictionaryRepresentation().keys).subtracting(before) == [CicloDeCobroLogic.dayKey])
    }
}
