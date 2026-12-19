//
//  L10n+Mascota.swift
//  Yala
//
//  Los textos de la mascota «Yala IA» (pieza 1 de la construcción, card YAL-447). Tabla propia (`Mascota.strings`),
//  leída con el idioma de la app como `BandejaIAAvisoText`, para no tocar `Localizable.strings`, que editan a la vez
//  otros lotes. Las demás piezas de la mascota añaden aquí sus claves, en su propio bloque.
//

import Foundation

enum MascotaText {
    static let table = "Mascota"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascota.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Yala IA»: el nombre de la mascota y de la IA. No se traduce y no se puede cambiar (decisión de Jürgen, 14-dic).
    static var nombre: String { string("nombre") }

    /// «Lo preparó Yala IA»: lo que lee VoiceOver en la chispa.
    static var chispa: String { string("chispa") }

    /// «Yala IA: …»: lo que lee VoiceOver en la Gota que habla (card YAL-620).
    static func dice(quien: String, texto: String) -> String {
        String(format: string("dice"), quien, texto)
    }
}
