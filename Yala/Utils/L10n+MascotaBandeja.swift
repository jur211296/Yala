//
//  L10n+MascotaBandeja.swift
//  Yala
//
//  Los textos de la mascota «Yala IA» en la Bandeja (pieza 11 de la construcción, card YAL-457): el (i) junto al título.
//  Tabla propia (`MascotaBandeja.strings`), leída con el idioma de la app como `MascotaText`, para no tocar
//  `Localizable.strings`, que editan a la vez otros lotes. El texto que explica la Bandeja es el de siempre
//  (`L10n.Inbox.explainer`).
//

import Foundation

enum MascotaBandejaText {
    static let table = "MascotaBandeja"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotaBandeja.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Qué es la Bandeja»: lo que lee VoiceOver en el (i) del título y el título de su globo.
    static var infoEtiqueta: String { string("info.etiqueta") }
}
