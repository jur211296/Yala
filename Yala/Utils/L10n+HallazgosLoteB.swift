//
//  L10n+HallazgosLoteB.swift
//  Yala
//
//  Lote B de hallazgos de 2.3.1 (3-dic-2026): textos que habían quedado desfasados con «Solo gastos» y con la nota de
//  salud. Tabla propia (`HallazgosLoteB.strings`), leída con el idioma de la app como `SoloGastosPulidoText`, para no
//  tocar `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum HallazgosLoteBText {
    static let table = "HallazgosLoteB"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "hallazgosLoteB.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «El recorrido de tu gasto del período…»: la ayuda del «Flujo del dinero» con «Solo gastos», sin «por dónde entra
    /// (ingresos)», que el modo no enseña.
    static var sankeyWhatExpensesOnly: String { string("sankeyWhatExpensesOnly") }

    /// «Ninguno de tus presupuestos cubre este período…»: la hoja de la parte «Presupuestos» con presupuestos que no
    /// cuentan en el período elegido. Sustituye a «Tu presupuesto empieza a contar el mes que viene», que ya no era cierto:
    /// un presupuesto cuenta desde el período en que se creó.
    static var budgetHeadlineNotThisPeriod: String { string("budgetHeadlineNotThisPeriod") }
}
