//
//  InsightsVisibilityUpload.swift
//  Yala
//
//  Los interruptores de «Personalizar resumen» se guardaban solo en este teléfono. Desde YAL-875 viajan con las demás
//  preferencias, y lo que ya estaba cambiado sube una vez. Molde: `TagOrderUpload`. Cada uno lleva su cuenta: que llegue uno de
//  otro aparato no puede dejar sin subir los que solo se cambiaron aquí. Desde YAL-883 van también los cuatro de la mascota y
//  «Textos de ayuda».
//

import Foundation

enum InsightsVisibilityUpload {
    /// Los que ya se subieron, llegaron de la cuenta o no se habían tocado.
    nonisolated static let resolvedKey = "insightsShow.subidos"

    nonisolated static let keys: [PrefSyncKey] = [
        .insightsShowQuickStats, .insightsShowPendingPayments, .insightsShowSubscriptions, .insightsShowBudgetsAtRisk,
        .insightsShowWeekday, .insightsShowNature, .insightsShowTexts,
        .showWidgetHints, .mascotaVisible, .mascotaEnVacios, .mascotaEnPresupuestos, .mascotaEnGrupos,
    ]

    /// Al arrancar. Sin destino a mano no marca lo pendiente y lo intenta en el siguiente arranque.
    static func uploadOnce(defaults: UserDefaults = .standard, canPublish: Bool, publish: (PrefSyncKey, Bool) -> Void) {
        let resolved = Set(defaults.stringArray(forKey: resolvedKey) ?? [])
        for key in keys where !resolved.contains(key.rawValue) {
            if defaults.object(forKey: key.rawValue) != nil {
                guard canPublish else { continue }
                publish(key, defaults.bool(forKey: key.rawValue))
            }
            note(key, defaults: defaults, resolved: true)
        }
    }

    /// `resolved`: salió hacia la cuenta o llegó de ella; subirlo otra vez pisaría un cambio más nuevo.
    static func note(_ key: PrefSyncKey, defaults: UserDefaults, resolved: Bool) {
        guard keys.contains(key) else { return }
        var saved = Set(defaults.stringArray(forKey: resolvedKey) ?? [])
        let changed = resolved ? saved.insert(key.rawValue).inserted : saved.remove(key.rawValue) != nil
        // Se llama con cada preferencia que llega: solo escribe si cambia algo.
        if changed { defaults.set(saved.sorted(), forKey: resolvedKey) }
    }
}
