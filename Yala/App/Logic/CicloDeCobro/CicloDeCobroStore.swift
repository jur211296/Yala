//
//  CicloDeCobroStore.swift
//  Yala
//
//  El día en que te pagan (YAL-788) y si Presupuestos va por «Mi mes». Desde YAL-858 viajan por la sincronización de
//  preferencias (`PrefSyncKey.payCycleDay`, `.payCycleBudgets` y `.payCycleDefaultPeriod`): los otros teléfonos y la web usan
//  el mismo día.
//

import Foundation
import Observation

@MainActor
@Observable
final class CicloDeCobroStore {

    static let shared = CicloDeCobroStore()

    enum Keys {
        /// Toda clave del ciclo: «Vaciar datos» las borra (`DataWipeService.removeUserPreferenceKeys`).
        static let all = [CicloDeCobroLogic.dayKey, DefaultPeriodStorage.payCycleKey, budgets, uploaded]
        static let budgets = "cicloDeCobro.presupuestos"
        /// Lo elegido cuando se guardaba solo en este teléfono ya se subió, o no había nada.
        static let uploaded = "cicloDeCobro.subido"
    }

    private let defaults: UserDefaults
    /// Con un almacén de prueba no se encola ninguna preferencia (como `AppPreferences.publishesToSync`).
    private let publishesToSync: Bool

    /// `nil` hasta que la persona lo elige.
    private(set) var day: Int?

    /// Presupuestos enseña los mensuales por «Mi mes» y no por mes de calendario.
    private(set) var budgetsUsePayCycle: Bool

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        publishesToSync = defaults === UserDefaults.standard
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
        if publishesToSync {
            PreferenceSyncService.shared.set(bool: newValue, forKey: Keys.budgets)
        } else {
            defaults.set(newValue, forKey: Keys.budgets)
        }
        budgetsUsePayCycle = newValue
    }

    func save(day newDay: Int) {
        guard CicloDeCobroLogic.isValid(newDay) else { return }
        if publishesToSync {
            PreferenceSyncService.shared.set(int: newDay, forKey: CicloDeCobroLogic.dayKey)
            // Sin sesión en la nube no salió nada: `uploadLocalValuesOnce` lo sube cuando la haya.
            defaults.set(PreferenceSyncService.shared.canPublish, forKey: Keys.uploaded)
        } else {
            defaults.set(newDay, forKey: CicloDeCobroLogic.dayKey)
        }
        day = newDay
    }

    /// Vuelve a leer lo que dejó otro aparato. Devuelve si cambió el día. Solo asigna lo que cambia: una asignación igual
    /// repintaría en cada sincronización.
    @discardableResult
    func adoptRemoteValues() -> Bool {
        let newDay = CicloDeCobroLogic.savedDay(defaults)
        let dayChanged = newDay != day
        if dayChanged {
            day = newDay
            // Ya está en la cuenta: subirlo otra vez pisaría un cambio más nuevo.
            defaults.set(true, forKey: Keys.uploaded)
        }
        let newBudgets = Self.savedBudgets(defaults)
        if newBudgets != budgetsUsePayCycle { budgetsUsePayCycle = newBudgets }
        return dayChanged
    }

    /// Una vez por teléfono, al arrancar: sube lo que se eligió cuando se guardaba solo aquí. `publish` recibe cada clave con
    /// su valor. Sin destino a mano no marca nada y lo intenta en el siguiente arranque.
    static func uploadLocalValuesOnce(
        defaults: UserDefaults = .standard, canPublish: Bool, publish: (PrefSyncKey, PrefValue) -> Void
    ) {
        guard !defaults.bool(forKey: Keys.uploaded) else { return }
        if let day = CicloDeCobroLogic.savedDay(defaults) {
            guard canPublish else { return }
            publish(.payCycleDay, .int(day))
            if let period = defaults.string(forKey: DefaultPeriodStorage.payCycleKey), !period.isEmpty {
                publish(.payCycleDefaultPeriod, .string(period))
            }
            if defaults.bool(forKey: Keys.budgets) { publish(.payCycleBudgets, .bool(true)) }
        }
        defaults.set(true, forKey: Keys.uploaded)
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
/// parecido y el ciclo va en una clave propia, que solo vale mientras las dos digan lo mismo: si un aparato con una versión
/// anterior cambia el período, manda el suyo. Las dos viajan (YAL-858).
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
    /// `synced`: por el canal de preferencias. Ahí «ya no» viaja como "": una clave quitada no le llega a nadie.
    @MainActor
    static func writePayCycle(_ period: DetailPeriod, to defaults: UserDefaults, synced: Bool) {
        let value = period.isPayCycle ? period.rawValue : ""
        guard value != (defaults.string(forKey: payCycleKey) ?? "") else { return }
        if synced {
            PreferenceSyncService.shared.set(string: value, forKey: payCycleKey)
        } else {
            defaults.set(value, forKey: payCycleKey)
        }
    }
}
