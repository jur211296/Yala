//
//  YalaIASoloGastosTexto.swift
//  Yala
//
//  Hallazgo H1 del barrido de 2.3.1 (4-dic-2026): con «Solo gastos», el estilo «Equilibrado» de la presentación de
//  Yala IA decía «Mira tanto los gastos como los ingresos por igual» y su vista previa «Tus ingresos cubren los gastos
//  del mes». Con el modo, la persona no ve ingresos. Tabla propia (`YalaIASoloGastos.strings`), leída con el idioma de
//  la app como `SoloGastosPulidoText`, para no tocar `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum YalaIASoloGastosTexto {
    static let table = "YalaIASoloGastos"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "yalaIASoloGastos.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Equilibrado» con «Solo gastos»: lo que hace, sin ingresos.
    static var focusBalancedDescription: String { string("focusBalancedDescription") }
    /// Vista previa de «Equilibrado» con «Solo gastos»: un ejemplo con gastos, sin ingresos.
    static var focusBalancedQuote: String { string("focusBalancedQuote") }
}
