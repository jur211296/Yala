//
//  AIConsentAccountSync.swift
//  Yala
//
//  El permiso de Yala IA viaja con la CUENTA (YAL-861). Decisión de Jürgen del 2026-12-29: la web pide permiso antes de usar Yala IA
//  «con el mismo permiso guardado en la cuenta». Hasta entonces vivía solo en el teléfono, así que quitarlo aquí no se notaba allí.
//
//  Un consentimiento no es una preferencia, y por eso no entra en `PrefSyncKey`: ese canal también escribe en iCloud, que es del
//  Apple ID y no de la persona. Esto usa las mismas filas de la cuenta (`/prefs`) con cuatro reglas propias:
//
//   1. Solo con el almacenamiento en la cuenta (`.cloud`) y siempre atado a su dueño: lo aceptado por una persona nunca sube a la
//      cuenta de otra.
//   2. La primera vez que este teléfono habla con una cuenta, el «no» gana, esté en el teléfono o en la cuenta. Un permiso que falta
//      en un lado no es un «no»: vale el del otro.
//   3. Después gana el último cambio, salvo que choquen dos sin sincronizar: entonces gana el «no».
//   4. Lo que falta en el teléfono (cierre de sesión, vaciar datos) no sube: que falte no es haberlo quitado.
//
//  `plan` y `revocations` son puras; quien lee, escribe y encola es `CloudSyncRuntime.syncPrefsOnce`.
//

import Foundation

nonisolated enum AIConsentAccountSync {

    /// Los nombres son los de `AppPreferences.Keys` y los de la web (`permisosIA.ts`): no se renombran.
    enum Key: String, CaseIterable {
        case capture = "aiDataConsentAccepted"
        case captureVersion = "aiDataConsentVersion"
        case chat = "aiChatConsentAccepted"
        case cloudExplore = "aiCloudExploreConsent"
        case insights = "aiInsightsConsentAccepted"
        case insightsVersion = "aiInsightsConsentVersion"

        var isVersion: Bool { self == .captureVersion || self == .insightsVersion }

        /// El valor que significa «la persona dijo que no». Una versión no tiene.
        var refusal: String? {
            switch self {
            case .capture, .chat, .insights: "false"
            case .cloudExplore: YalaIACloudExploreConsent.declined.rawValue
            case .captureVersion, .insightsVersion: nil
            }
        }

        func isValid(_ value: String) -> Bool {
            switch self {
            case .capture, .chat, .insights: value == "true" || value == "false"
            case .cloudExplore: YalaIACloudExploreConsent(rawValue: value) != nil
            case .captureVersion, .insightsVersion: Int(value).map { (0...999).contains($0) } ?? false
            }
        }
    }

    typealias Values = [Key: String]

    // MARK: - Decisión (pura)

    struct Plan: Equatable {
        /// Lo que cambia en el teléfono.
        var write: Values = [:]
        /// Lo que la cuenta todavía no tiene.
        var upload: Values = [:]
        /// En qué queda cada uno: es lo que se recuerda para notar el cambio siguiente.
        var agreed: Values = [:]
    }

    /// - Parameters:
    ///   - agreed: lo último en que coincidieron el teléfono y esta cuenta; `nil` si es la primera vez.
    ///   - remote: lo que bajó de la cuenta. La primera vez, todo lo que tiene.
    ///   - pending: lo cambiado aquí que aún no se confirmó subido.
    static func plan(local: Values, agreed: Values?, remote: Values, pending: Set<Key> = []) -> Plan {
        var plan = Plan(agreed: agreed ?? [:])
        for key in Key.allCases {
            let mine = local[key]
            let theirs = remote[key].flatMap { key.isValid($0) ? $0 : nil }
            let result: String?
            if let theirs, let mine, mine != theirs {
                let changedHere = agreed == nil || mine != agreed?[key] || pending.contains(key)
                result = changedHere ? conflict(key, mine, theirs) : theirs
            } else {
                result = theirs ?? mine
            }
            guard let result else { continue }
            if result != mine { plan.write[key] = result }
            if result != theirs ?? agreed?[key] { plan.upload[key] = result }
            plan.agreed[key] = result
        }
        return plan
    }

    /// Los permisos que la persona quitó en este teléfono y su cuenta aún no sabe. Suben al empezar el ciclo, antes de bajar nada.
    static func revocations(local: Values, agreed: Values?) -> Values {
        guard let agreed else { return [:] }
        return local.filter { key, value in value == key.refusal && agreed[key] != value }
    }

    private static func conflict(_ key: Key, _ mine: String, _ theirs: String) -> String {
        if key.isVersion { return (Int(mine) ?? 0) >= (Int(theirs) ?? 0) ? mine : theirs }
        return theirs == key.refusal ? theirs : mine
    }

    // MARK: - Teléfono

    /// Lo que hay guardado. Un permiso que nadie contestó no aparece.
    static func read(_ defaults: UserDefaults) -> Values {
        var out: Values = [:]
        for key in Key.allCases where defaults.object(forKey: key.rawValue) != nil {
            switch key {
            case .capture, .chat, .insights: out[key] = defaults.bool(forKey: key.rawValue) ? "true" : "false"
            case .cloudExplore: out[key] = YalaIACloudExploreConsentStore.read(defaults)?.rawValue
            case .captureVersion, .insightsVersion: out[key] = String(defaults.integer(forKey: key.rawValue))
            }
        }
        return out
    }

    /// `AppPreferences` se entera por el aviso de `UserDefaults`, y cargar no vuelve a escribir.
    static func write(_ values: Values, _ defaults: UserDefaults) {
        for (key, value) in values {
            switch key {
            case .capture, .chat, .insights: defaults.set(value == "true", forKey: key.rawValue)
            case .cloudExplore: YalaIACloudExploreConsentStore.write(YalaIACloudExploreConsent(rawValue: value), defaults)
            case .captureVersion, .insightsVersion: defaults.set(Int(value) ?? 0, forKey: key.rawValue)
            }
        }
    }

    // MARK: - Lo acordado con la cuenta

    /// Lo retira `DataWipeService.removeUserPreferenceKeys` con los permisos: la vez siguiente es otra vez la primera.
    static let agreedKey = "aiConsentAccountAgreed"
    private static let ownerField = "owner"

    static func agreed(owner: String, _ defaults: UserDefaults) -> Values? {
        guard let raw = defaults.dictionary(forKey: agreedKey) as? [String: String], raw[ownerField] == owner else { return nil }
        return values(fromWire: raw)
    }

    static func remember(_ values: Values, owner: String, _ defaults: UserDefaults) {
        var raw = Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) })
        raw[ownerField] = owner
        defaults.set(raw, forKey: agreedKey)
    }

    static func values(fromWire wire: [String: String]) -> Values {
        wire.reduce(into: [:]) { out, item in
            if let key = Key(rawValue: item.key) { out[key] = item.value }
        }
    }
}
