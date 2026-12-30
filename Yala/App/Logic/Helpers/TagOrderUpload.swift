//
//  TagOrderUpload.swift
//  Yala
//
//  El orden de las etiquetas se guardaba solo en este teléfono. Desde YAL-871 viaja con las demás preferencias
//  (`PrefSyncKey.tagsSortOrderNames`), y lo que ya estaba ordenado sube una vez. Molde: `CicloDeCobroStore.uploadLocalValuesOnce`.
//

import Foundation

enum TagOrderUpload {
    /// Lo ordenado cuando se guardaba solo aquí ya se subió, llegó el de la cuenta o no había nada.
    nonisolated static let doneKey = "tagsSortOrder.subido"

    /// Una vez por teléfono, al arrancar. Sin destino a mano no marca nada y lo intenta en el siguiente arranque.
    static func uploadOnce(order: [String], defaults: UserDefaults = .standard, canPublish: Bool, publish: (String) -> Void) {
        guard !defaults.bool(forKey: doneKey) else { return }
        if !order.isEmpty {
            guard canPublish else { return }
            publish(order.joined(separator: "|"))
        }
        defaults.set(true, forKey: doneKey)
    }

    /// La persona las ordenó. `sent`: si salió hacia su cuenta.
    static func noteOrderSaved(defaults: UserDefaults, sent: Bool) {
        defaults.set(sent, forKey: doneKey)
    }

    /// Llegó el orden de la cuenta: subir el de este teléfono pisaría uno más nuevo.
    static func noteOrderArrived(defaults: UserDefaults) {
        defaults.set(true, forKey: doneKey)
    }
}
