//
//  L10n+SoloGastosEstadisticas.swift
//  Yala
//
//  «Solo gastos» en Estadísticas sin gastos que enseñar (lote C de la auditoría «Solo gastos», 2026-12): «Sin gastos
//  aún» con el período en curso y «Sin gastos en este período» con uno cerrado. Tabla propia
//  (`SoloGastosEstadisticas.strings`), leída con el idioma de la app como `SankeySubcategoriasText`, para no tocar
//  `Localizable.strings`.
//

import Foundation

enum SoloGastosEstadisticasText {
    static let table = "SoloGastosEstadisticas"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "soloGastosEstadisticas.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Sin gastos aún»: el período está en curso.
    static var noExpensesYet: String { string("noExpensesYet") }
    /// «Sin gastos en este período»: el período está cerrado.
    static var noExpensesInPeriod: String { string("noExpensesInPeriod") }
}
