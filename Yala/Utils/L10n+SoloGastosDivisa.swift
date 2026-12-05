//
//  L10n+SoloGastosDivisa.swift
//  Yala
//
//  «Solo gastos»: el aviso de cambio de moneda de una cuenta habla de los gastos y no del saldo (opción A de Jürgen del
//  4-dic-2026). Tabla propia (`SoloGastosDivisa.strings`), leída con el idioma de la app como `SoloGastosPulidoText`.
//

import Foundation

enum SoloGastosDivisaText {
    static let table = "SoloGastosDivisa"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "soloGastosDivisa.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Los gastos de esta cuenta se verán en USD.»: la primera línea del aviso con el modo, en lugar del saldo.
    static func expensesLine(_ currencyCode: String) -> String {
        String(format: string("expensesLine"), locale: AppLocale.current, currencyCode)
    }
}
