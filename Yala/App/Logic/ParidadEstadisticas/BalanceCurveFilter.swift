//
//  BalanceCurveFilter.swift
//  Yala
//
//  La curva de saldo de Estadísticas › Tendencias es siempre el saldo de las cuentas, en el iPhone y en Yala web: solo la
//  cambia el filtro de cuentas (decisión de Jürgen del 29-dic-2026, YAL-829). Un saldo con etiqueta no es un saldo: con
//  «Viaje» puesta, la curva dibujaba solo los S/ 300 de esa etiqueta y la cifra de arriba decía S/ 8,000.
//

import Foundation

enum BalanceCurveFilter {

    /// Los mismos criterios con solo sus cuentas y sus fechas.
    static func onlyAccounts(_ criteria: FilterCriteria) -> FilterCriteria {
        FilterCriteria(
            selectedAccounts: criteria.selectedAccounts,
            excludedAccounts: criteria.excludedAccounts,
            dateInterval: criteria.dateInterval
        )
    }

    /// ¿Lleva algún filtro que el saldo no sigue (etiqueta, categoría, necesidad, divisa, importe o texto)?
    static func ignoresFilters(_ criteria: FilterCriteria) -> Bool {
        criteria != onlyAccounts(criteria)
    }
}

/// El aviso de la tarjeta, en su tabla propia (`SaldoSoloCuentas.strings`) y con la misma cadena de idiomas que `ls()`.
enum BalanceCurveFilterText {
    static let table = "SaldoSoloCuentas"
    static let noticeKey = "saldoSoloCuentas.notice"

    /// «Tu saldo no cambia con este filtro».
    static var notice: String { string(noticeKey) }

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: key, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: key, value: sentinel, table: table)
        }
        return value == sentinel ? key : value
    }
}
