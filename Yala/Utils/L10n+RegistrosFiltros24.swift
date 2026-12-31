//
//  L10n+RegistrosFiltros24.swift
//  Yala
//
//  Las marcas de los filtros de Registros (YAL-887): «Oculta» e «Inactiva», en singular. «Archivada» ya existía
//  (`L10n.Account.archived`). Tabla propia (`RegistrosFiltros24.strings`), leída con el idioma de la app como
//  `HallazgosLoteBText`.
//

import Foundation

enum RegistrosFiltros24Text {
    static let table = "RegistrosFiltros24"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "registrosFiltros24.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    static var hidden: String { string("hidden") }
    static var inactive: String { string("inactive") }
}
