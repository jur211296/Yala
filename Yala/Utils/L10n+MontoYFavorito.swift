//
//  L10n+MontoYFavorito.swift
//  Yala
//
//  Los textos de sumar y restar en el monto y de registrar un favorito deslizando. Tabla `MontoYFavorito.strings` en los
//  16 idiomas, leída con el idioma de la app (variante → padre → main → la clave), como `DevolucionesEIngresoText`.
//

import Foundation

enum MontoYFavoritoText {
    static let tabla = "MontoYFavorito"

    static func string(_ key: String) -> String {
        let resolution = LanguageManager.resolved
        let sentinel = "__YALA_MISSING__"
        var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
        }
        return value == sentinel ? key : value
    }

    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var sumar: String { string("monto.sumar") }
    static var restar: String { string("monto.restar") }
    static func resultado(_ monto: String) -> String { f("monto.resultado %@", monto) }
    static var noPositivo: String { string("monto.noPositivo") }
    static var noSeEntiende: String { string("monto.noSeEntiende") }

    static var registrar: String { string("favorito.registrar") }
    /// «Pasaje, S/ 2.50 registrado».
    static func registrado(_ favorito: String, _ monto: String) -> String {
        f("favorito.registrado %1$@ %2$@", favorito, monto)
    }
    static var pista: String { string("favorito.pista") }
}
