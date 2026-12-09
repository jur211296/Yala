//
//  PrimerUsoMarcas.swift
//  Yala
//
//  Lote L07 · primer uso sin tropiezos (2-dic-2026). Dos marcas locales que hacen que lo que la persona eligió en su
//  primera entrada sobreviva a lo que la app hace después por su cuenta:
//
//   · `LanguageChosenAtEntryMark` — el idioma elegido en el selector del primer arranque. El reinicio de preferencias de
//     las altas solo-grupos (`GroupsOnlySignUpPreferenceReset`) retira el idioma porque no distingue el que aplicó el
//     arranque neutro desde el iCloud-KV del dueño del que acaba de elegir la persona; con esta marca lo distingue
//     (ticket `groups-only-sign-up-drops-a-language-chosen-just-before-it`, opción 1).
//   · `GroupsOrganizerRelaunchIntent` — quien venía a crear su primer grupo y firmó con una cuenta de Yala completo.
//     Si el adopt pide relanzar, la intención vivía en memoria y se perdía; aquí sobrevive al relanzamiento y el arranque
//     la retoma (ticket `groups-organizer-intent-is-lost-on-relaunch`).
//
//  Las dos son de ESTE teléfono: van en `UserDefaults.standard`, no viajan al iCloud-KV ni al outbox de preferencias,
//  y caducan solas a las 24 h para no actuar semanas después.
//

import Foundation

// MARK: - El idioma elegido al entrar

nonisolated enum LanguageChosenAtEntryMark {
    static let codeKey = "primerUso.languageChosenAtEntry.code"
    static let dateKey = "primerUso.languageChosenAtEntry.at"
    /// Lo que dura la marca: una entrada nueva cabe de sobra; un idioma de un dueño anterior no la tiene.
    static let lifetime: TimeInterval = 24 * 3600

    /// El selector del primer arranque acaba de elegir `code`.
    static func record(_ code: String, defaults: UserDefaults = .standard, now: Date = .now) {
        defaults.set(code, forKey: codeKey)
        defaults.set(now, forKey: dateKey)
    }

    /// ¿El idioma puesto es el que la persona eligió en el selector hace menos de 24 h? Solo entonces el reinicio de
    /// preferencias lo conserva. Un idioma distinto al marcado es de otro (el del dueño del Apple ID): se retira.
    static func protects(override: String?, defaults: UserDefaults = .standard, now: Date = .now) -> Bool {
        guard let override, !override.isEmpty,
              let chosen = defaults.string(forKey: codeKey), chosen == override,
              let at = defaults.object(forKey: dateKey) as? Date else { return false }
        let age = now.timeIntervalSince(at)
        return age >= 0 && age < lifetime
    }
}

// MARK: - Venía a crear su primer grupo

nonisolated enum GroupsOrganizerRelaunchIntent {
    static let dateKey = "primerUso.groupsOrganizerIntent.at"
    static let lifetime: TimeInterval = 24 * 3600

    /// La puerta del organizador entrega a la persona al adopt de su cuenta completa.
    static func record(defaults: UserDefaults = .standard, now: Date = .now) {
        defaults.set(now, forKey: dateKey)
    }

    /// El adopt terminó en este mismo proceso (o se abandonó): no hay relanzamiento que retomar.
    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: dateKey)
    }

    /// El arranque de quien ya tiene la app montada: ¿venía a crear su primer grupo? Se consume siempre (también
    /// caducada), así que solo actúa una vez.
    static func consume(defaults: UserDefaults = .standard, now: Date = .now) -> Bool {
        guard let at = defaults.object(forKey: dateKey) as? Date else { return false }
        defaults.removeObject(forKey: dateKey)
        let age = now.timeIntervalSince(at)
        return age >= 0 && age < lifetime
    }
}

// MARK: - En la frontera de persona

nonisolated enum PrimerUsoMarcas {
    /// Los borrados que reinician las preferencias (cierre de sesión, «Empezar de cero», «Vaciar datos») retiran las dos
    /// marcas: si no, quien entra después heredaría el idioma o el formulario de grupo de quien se fue (review del lote
    /// L07). La vuelta al neutro de la puerta de Grupos del Welcome las conserva: la hace la misma persona que acaba de
    /// elegir el idioma, y su arranque siguiente es el que las necesita. Se reconoce por el destino que esa puerta deja
    /// armado (`SignOutRelaunchDoneLine`), que este barrido no toca.
    static func forgetForNextPerson(_ defaults: UserDefaults) {
        guard SignOutRelaunchDoneLine.kind(after: WelcomePendingDestinationStore.peek(defaults)) == .signedOut else { return }
        defaults.removeObject(forKey: LanguageChosenAtEntryMark.codeKey)
        defaults.removeObject(forKey: LanguageChosenAtEntryMark.dateKey)
        defaults.removeObject(forKey: GroupsOrganizerRelaunchIntent.dateKey)
    }
}
