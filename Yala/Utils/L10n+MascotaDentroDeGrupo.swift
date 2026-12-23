//
//  L10n+MascotaDentroDeGrupo.swift
//  Yala
//
//  Lo que dice la Gota dentro de un grupo (build 7 · lote 3, card YAL-679). Tabla propia
//  (`MascotaDentroDeGrupo.strings`), con la misma búsqueda que `MascotaGruposText`. Las cifras van detrás de dos puntos:
//  así ningún idioma necesita plural.
//

import Foundation

enum MascotaDentroDeGrupoText {
    static let table = "MascotaDentroDeGrupo"
    static let claves = ["gastos", "pagos", "aldia", "categoria", "periodovacio"]

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotadentro.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    private static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: AppLocale.current, arguments: args)
    }

    /// «Gastos apuntados: 8. Yo llevo la cuenta.»
    static func gastos(_ n: Int) -> String { format("gastos", n) }
    /// «Pagos que faltan para quedar a mano: 2.»
    static func pagosPendientes(_ n: Int) -> String { format("pagos", n) }
    /// «Por ahora no hay nada que saldar.»
    static var saldosAlDia: String { string("aldia") }
    /// «La categoría con más gasto: Restaurantes (45 %).» `porcentaje`, de 0 a 100.
    static func categoriaTop(nombre: String, porcentaje: Double) -> String {
        let parte = (porcentaje / 100).formatted(.percent.precision(.fractionLength(0)).locale(AppLocale.current))
        return format("categoria", nombre, parte)
    }
    /// «En este período aún no hay gastos.»
    static var periodoSinGastos: String { string("periodovacio") }
}
