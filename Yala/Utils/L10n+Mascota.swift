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

/// Lo que dice la Gota dentro de las ayudas (pieza 2 de la revisión profunda, card YAL-621: vuelven los «?» y la Gota
/// explica dentro de la hoja).
enum MascotaAyudaText {
    /// «Te explico la diferencia entre %1$@ y %2$@ con un ejemplo.», la hoja de «Tu saldo hoy».
    static var saldo: String { MascotaText.string("ayuda.saldo") }
    /// «tu saldo», en negrita dentro de `saldo`.
    static var saldoTuSaldo: String { MascotaText.string("ayuda.saldo.tuSaldo") }
    /// «tu dinero», en negrita dentro de `saldo`.
    static var saldoTuDinero: String { MascotaText.string("ayuda.saldo.tuDinero") }
    /// «Te explico qué te muestra %@ y cómo leerlo.», la hoja de ayuda de un widget.
    static var widget: String { MascotaText.string("ayuda.widget") }
}
