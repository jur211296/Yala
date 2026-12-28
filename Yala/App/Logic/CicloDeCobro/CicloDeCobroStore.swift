//
//  CicloDeCobroStore.swift
//  Yala
//
//  El día en que te pagan (YAL-788). Vive en este dispositivo y no viaja por la sincronización de preferencias.
//

import Foundation
import Observation

@MainActor
@Observable
final class CicloDeCobroStore {

    static let shared = CicloDeCobroStore()

    enum Keys {
        /// Toda clave del ciclo: «Vaciar datos» las borra (`DataWipeService.removeUserPreferenceKeys`).
        static let all = [CicloDeCobroLogic.dayKey, DefaultPeriodStorage.payCycleKey, budgets]
        static let budgets = "cicloDeCobro.presupuestos"
    }

    private let defaults: UserDefaults

    /// `nil` hasta que la persona lo elige.
    private(set) var day: Int?

    /// Presupuestos enseña los mensuales por «Mi mes» y no por mes de calendario. Se recuerda en este teléfono.
    private(set) var budgetsUsePayCycle: Bool

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        day = CicloDeCobroLogic.savedDay(defaults)
        budgetsUsePayCycle = Self.savedBudgets(defaults)
    }

    /// Sin día elegido no hay ciclo que enseñar.
    private static func savedBudgets(_ defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: Keys.budgets) && CicloDeCobroLogic.savedDay(defaults) != nil
    }

    func setBudgetsUsePayCycle(_ value: Bool) {
        let newValue = value && day != nil
        guard newValue != budgetsUsePayCycle else { return }
        defaults.set(newValue, forKey: Keys.budgets)
        budgetsUsePayCycle = newValue
    }

    func save(day newDay: Int) {
        guard CicloDeCobroLogic.isValid(newDay) else { return }
        defaults.set(newDay, forKey: CicloDeCobroLogic.dayKey)
        day = newDay
    }

    /// Vuelve a leer del disco. La llama «Vaciar datos» tras borrar la clave, con la app aún abierta.
    func reloadFromDisk() {
        day = CicloDeCobroLogic.savedDay(defaults)
        budgetsUsePayCycle = Self.savedBudgets(defaults)
    }
}

/// «Período predeterminado» con «Mi mes», sin romper una versión anterior.
///
/// La clave de siempre (`defaultPeriod`) viaja entre dispositivos y la leen versiones que no conocen el ciclo: con un valor
/// desconocido abren en «Todo el tiempo» (`SessionState.init`). Por eso ahí se escribe el período de calendario más
/// parecido y el ciclo va en una clave propia de este teléfono, que solo vale mientras las dos digan lo mismo: si otro
/// dispositivo cambia el período, manda el suyo.
enum DefaultPeriodStorage {
    static let key = "defaultPeriod"
    static let payCycleKey = "cicloDeCobro.periodoPredeterminado"

    /// Lo que se escribe en la clave de siempre.
    static func compatible(_ period: DetailPeriod) -> DetailPeriod {
        switch period {
        case .payCycle: .thisMonth
        case .lastPayCycle: .lastMonth
        default: period
        }
    }

    static func read(_ defaults: UserDefaults) -> DetailPeriod? {
        guard let saved = defaults.string(forKey: key).flatMap(DetailPeriod.init(rawValue:)) else { return nil }
        guard let cycle = defaults.string(forKey: payCycleKey).flatMap(DetailPeriod.init(rawValue:)),
              cycle.isPayCycle, compatible(cycle) == saved,
              CicloDeCobroLogic.savedDay(defaults) != nil else { return saved }
        return cycle
    }

    /// La mitad propia del ciclo. La clave de siempre la escribe `AppPreferences`, que es quien la sincroniza.
    static func writePayCycle(_ period: DetailPeriod, to defaults: UserDefaults) {
        if period.isPayCycle {
            defaults.set(period.rawValue, forKey: payCycleKey)
        } else {
            defaults.removeObject(forKey: payCycleKey)
        }
    }
}
