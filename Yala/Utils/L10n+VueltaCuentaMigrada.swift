//
//  L10n+VueltaCuentaMigrada.swift
//  Yala
//
//  La pregunta de «Volver a tu iCloud» en una cuenta MIGRADA (card YAL-26, opción A de Jürgen del 14-dic-2026): lo que
//  la sonda encuentra ahí lo escribió otro dispositivo con el mismo Apple ID después de la migración, y el texto lo dice.
//  Tabla propia (`VueltaCuentaMigrada.strings`), leída con el idioma de la app como `BandejaIAAvisoText`, para no tocar
//  `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum VueltaCuentaMigradaText {
    static let table = "VueltaCuentaMigrada"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "vueltaCuentaMigrada.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Otro dispositivo escribió en tu iCloud»: el título de la fase de elegir.
    static var title: String { string("title") }

    /// La línea con las cifras de lo que escribió el otro dispositivo.
    static func body(_ summary: String) -> String { String(format: string("body"), summary) }

    /// La misma línea sin cifras.
    static var bodyNoCount: String { string("bodyNoCount") }

    /// La nota de la pregunta que vuelve a salir al retomar la vuelta: por qué se pregunta otra vez.
    static var reaskNote: String { string("reaskNote") }

    /// Bajo «Empezar sin ellos»: qué borra y que el otro dispositivo también lo pierde.
    static var discardDetail: String { string("discardDetail") }

    /// La confirmación de borrar, con cifras y sin ellas.
    static func confirmDiscard(_ summary: String) -> String { String(format: string("confirmDiscard"), summary) }
    static var confirmDiscardNoCount: String { string("confirmDiscardNoCount") }

    /// El título de la confirmación cuando la vuelta ya está en curso.
    static var reaskConfirmTitle: String { string("reaskConfirmTitle") }

    /// Los botones que retoman la vuelta tras volver a preguntar.
    static var reaskMergeButton: String { string("reaskMergeButton") }
    static var reaskDiscardButton: String { string("reaskDiscardButton") }
}
