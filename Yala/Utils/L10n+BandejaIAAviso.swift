//
//  L10n+BandejaIAAviso.swift
//  Yala
//
//  Aviso de la Bandeja para aceptar el permiso de IA (opción A de Jürgen del 4-dic-2026). Tabla propia
//  (`BandejaIAAviso.strings`), leída con el idioma de la app como `SoloGastosPulidoText`, para no tocar
//  `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum BandejaIAAvisoText {
    static let table = "BandejaIAAviso"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "bandejaIAAviso.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «La IA puede ordenar estos cargos por ti»: el título del aviso.
    static var title: String { string("title") }

    /// Qué hace la IA con los cargos que llegan y por qué hoy no lo hace.
    static var message: String { string("message") }

    /// «Activar la IA»: abre el permiso de IA con su texto vigente.
    static var activate: String { string("activate") }

    /// Nombre para VoiceOver de la X que cierra el aviso.
    static var dismiss: String { string("dismiss") }
}
