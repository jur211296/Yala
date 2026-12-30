//
//  MiMesEnLaCuentaTests.swift
//  YalaTests
//
//  «Mi mes» en la app y en la web (YAL-858, EST-05). El ejemplo del ticket, con los números de
//  `webapp/test/paridad2-mi-mes/ciclo.test.ts`, y lo que viaja: el día en que te pagan, «Mi mes» como período predeterminado y
//  Presupuestos por «Mi mes».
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

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

/// Del inicio de un día al último segundo de otro.
private func days(_ from: Date, _ to: Date) -> DateInterval {
    DateInterval(start: from, end: calendar.date(byAdding: .day, value: 1, to: to)!.addingTimeInterval(-1))
}

@MainActor
@Suite("Mi mes en la cuenta · el ejemplo")
struct MiMesExampleTests {

    private let now = date(2026, 12, 29, 12)

    @Test("Te pagan el 25: el 29 de diciembre, «Mi mes» va del 25 dic al 24 ene y el alquiler del 5 no entra")
    func example() {
        CicloDeCobroLogic.$testDay.withValue(25) {
            #expect(DetailPeriod.payCycle.wholePayCycle(now: now, calendar: calendar) == days(date(2026, 12, 25), date(2027, 1, 24)))
            let mine = DetailPeriod.payCycle.dateInterval(now: now, calendar: calendar)
            let calendarMonth = DetailPeriod.thisMonth.dateInterval(now: now, calendar: calendar)
            #expect(mine == days(date(2026, 12, 25), date(2026, 12, 29)))
            let rent = date(2026, 12, 5)
            #expect(calendarMonth.contains(rent))
            #expect(!mine.contains(rent))
        }
    }

    @Test("Se compara con el ciclo anterior hasta el mismo día: 25 al 29 de noviembre")
    func comparison() {
        CicloDeCobroLogic.$testDay.withValue(25) {
            let current = DetailPeriod.payCycle.dateInterval(now: now, calendar: calendar)
            let previous = PreviousPeriodHelper.previousInterval(for: .payCycle, mode: .month, now: now, calendar: calendar)
            #expect(DateAlignmentHelper.alignedPreviousInterval(
                currentInterval: current, previousInterval: previous, asOf: now, period: .payCycle, comparisonMode: .month,
                calendar: calendar) == days(date(2026, 11, 25), date(2026, 11, 29)))
        }
    }
}

@MainActor
@Suite("Mi mes en la cuenta · lo que viaja")
struct MiMesSyncTests {

    @Test("Las tres claves son las que ya usaba el teléfono y las que lee la web")
    func keys() {
        #expect(PrefSyncKey.payCycleDay.rawValue == CicloDeCobroLogic.dayKey)
        #expect(PrefSyncKey.payCycleDefaultPeriod.rawValue == DefaultPeriodStorage.payCycleKey)
        #expect(PrefSyncKey.payCycleBudgets.rawValue == CicloDeCobroStore.Keys.budgets)
        #expect(PrefSyncKey.payCycleDay.family == .intPresence)
        #expect(PrefSyncKey.payCycleDefaultPeriod.family == .panelPresenceEmptyValid)
        #expect(PrefSyncKey.payCycleBudgets.family == .boolPresence)
    }

    @Test("El texto de la web llega como lo escribe el teléfono")
    func wireText() {
        #expect(PrefValueCodec.encode(.int(25)) == "25")
        #expect(PrefValueCodec.decode("25", as: PrefSyncKey.payCycleDay.kind) == .int(25))
        #expect(PrefValueCodec.decode("true", as: PrefSyncKey.payCycleBudgets.kind) == .bool(true))
        #expect(PrefValueCodec.decode("payCycle", as: PrefSyncKey.payCycleDefaultPeriod.kind) == .string("payCycle"))
    }

    @Test("El día de otro aparato se aplica y avisa; el mismo día, no; y quitar «Mi mes» también llega")
    func merge() {
        #expect(PreferenceMergeLogic.decide(key: .payCycleDay, remote: .int(25), local: .int(0))
            == PrefMergeDecision(write: .set(.int(25)), signal: .payCycle))
        #expect(PreferenceMergeLogic.decide(key: .payCycleDay, remote: .int(25), local: .int(25)) == .skip)
        #expect(PreferenceMergeLogic.decide(key: .payCycleDay, remote: nil, local: .int(25)) == .skip)
        #expect(PreferenceMergeLogic.decide(key: .payCycleDefaultPeriod, remote: .string(""), local: .string("payCycle"))
            == PrefMergeDecision(write: .set(.string("")), signal: nil))
    }

    @Test("Lo que dejó otro aparato se lee al momento, y solo avisa si cambió el día")
    func adoptsRemoteValues() {
        let defaults = makeIsolatedDefaults(prefix: "miMes")
        let store = CicloDeCobroStore(defaults: defaults)
        #expect(!store.adoptRemoteValues())
        defaults.set(25, forKey: CicloDeCobroLogic.dayKey)
        defaults.set(true, forKey: CicloDeCobroStore.Keys.budgets)
        #expect(store.adoptRemoteValues())
        #expect(store.day == 25)
        #expect(store.budgetsUsePayCycle)
        #expect(!store.adoptRemoteValues())
        defaults.set(0, forKey: CicloDeCobroLogic.dayKey)
        #expect(store.adoptRemoteValues())
        #expect(store.day == nil)
        #expect(!store.budgetsUsePayCycle)
    }

    @Test("«Mi mes» predeterminado desde la web: las dos claves, y quitarlo es un texto vacío")
    func defaultPeriodFromTheWeb() {
        let defaults = makeIsolatedDefaults(prefix: "miMes")
        defaults.set(25, forKey: CicloDeCobroLogic.dayKey)
        defaults.set("thisMonth", forKey: DefaultPeriodStorage.key)
        defaults.set("payCycle", forKey: DefaultPeriodStorage.payCycleKey)
        #expect(DefaultPeriodStorage.read(defaults) == .payCycle)
        defaults.set("", forKey: DefaultPeriodStorage.payCycleKey)
        #expect(DefaultPeriodStorage.read(defaults) == .thisMonth)
    }

    @Test("Sin ciclo guardado, elegir otro período no escribe su clave")
    func defaultPeriod_leavesTheCycleKeyAlone() {
        let defaults = makeIsolatedDefaults(prefix: "miMes")
        AppPreferences(defaults: defaults).defaultPeriod = .thisYear
        #expect(defaults.object(forKey: DefaultPeriodStorage.payCycleKey) == nil)
    }
}

@MainActor
@Suite("Mi mes en la cuenta · subir lo que solo estaba en el teléfono")
struct MiMesUploadOnceTests {

    private func upload(_ defaults: UserDefaults, canPublish: Bool = true) -> [String: PrefValue] {
        var published: [String: PrefValue] = [:]
        CicloDeCobroStore.uploadLocalValuesOnce(defaults: defaults, canPublish: canPublish) { published[$0.rawValue] = $1 }
        return published
    }

    @Test("Sube el día y lo elegido con él, una sola vez")
    func once() {
        let defaults = makeIsolatedDefaults(prefix: "miMes")
        let store = CicloDeCobroStore(defaults: defaults)
        store.save(day: 25)
        store.setBudgetsUsePayCycle(true)
        AppPreferences(defaults: defaults).defaultPeriod = .payCycle
        #expect(upload(defaults) == [
            "cicloDeCobro.dia": .int(25), "cicloDeCobro.presupuestos": .bool(true),
            "cicloDeCobro.periodoPredeterminado": .string("payCycle"),
        ])
        #expect(upload(defaults).isEmpty)
    }

    @Test("Sin sesión no se pierde: lo intenta en el siguiente arranque")
    func waitsForTheSession() {
        let defaults = makeIsolatedDefaults(prefix: "miMes")
        CicloDeCobroStore(defaults: defaults).save(day: 25)
        #expect(upload(defaults, canPublish: false).isEmpty)
        #expect(upload(defaults) == ["cicloDeCobro.dia": .int(25)])
    }

    @Test("Sin nada elegido queda hecho, y un día que llega de otro aparato no se vuelve a subir")
    func nothingToUpload() {
        let empty = makeIsolatedDefaults(prefix: "miMes")
        #expect(upload(empty).isEmpty)
        CicloDeCobroStore(defaults: empty).save(day: 10)
        #expect(upload(empty).isEmpty)

        let received = makeIsolatedDefaults(prefix: "miMes")
        let store = CicloDeCobroStore(defaults: received)
        received.set(25, forKey: CicloDeCobroLogic.dayKey)
        store.adoptRemoteValues()
        #expect(upload(received).isEmpty)
    }
}
