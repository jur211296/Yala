//
//  L10n+SoloGastosPulido.swift
//  Yala
//
//  «Solo gastos», lote E de la auditoría 2.4 (pulido, 2026-12): textos que cambian con el modo. Tabla propia
//  (`SoloGastosPulido.strings`), leída con el idioma de la app como `SoloGastosEstadisticasText`, para no tocar
//  `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum SoloGastosPulidoText {
    static let table = "SoloGastosPulido"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "soloGastosPulido.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Sin pagos pausados»: lo que deja fuera «Te falta pagar» cuando el modo no enseña ingresos.
    static var scheduledHeroScope: String { string("scheduledHeroScope") }

    /// «Tendencia de gastos»: el nombre del «?» de la tarjeta de tendencia con el modo.
    static var trendInfoTitle: String { string("trendInfoTitle") }
}
