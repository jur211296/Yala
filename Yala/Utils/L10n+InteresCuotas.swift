//
//  L10n+InteresCuotas.swift
//  Yala
//
//  Compras en cuotas con intereses (card YAL-400). Tabla propia (`InteresCuotas.strings`), leída con el idioma de la app
//  como `BandejaIAAvisoText`, para no tocar `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum InteresCuotasText {
    static let table = "InteresCuotas"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "interesCuotas.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// Título del selector bajo «Con intereses»: con qué dato se calcula el interés.
    static var desde: String { string("editor.desde") }
    /// «TEA»: la tasa efectiva anual.
    static var desdeTEA: String { string("editor.desdeTEA") }
    /// «Cuota del banco»: la cuota de cada mes del estado de cuenta.
    static var desdeCuota: String { string("editor.desdeCuota") }
    /// Rótulo del campo de la cuota.
    static var cuota: String { string("editor.cuota") }
    /// Debajo del campo de la cuota: qué cuota escribir.
    static var cuotaFooter: String { string("editor.cuotaFooter") }
    /// «Equivale a una TEA de 45.2 %.»
    static func cuotaEquivale(_ porcentaje: String) -> String {
        String(format: string("editor.cuotaEquivale"), porcentaje)
    }
    /// La cuota es la compra repartida en partes iguales.
    static var cuotaSinIntereses: String { string("editor.cuotaSinIntereses") }
    /// La cuota no alcanza para pagar la compra.
    static func cuotaNoAlcanza(_ cuotas: Int) -> String {
        String(format: string("editor.cuotaNoAlcanza"), cuotas)
    }
    /// La cuota es demasiado alta.
    static func cuotaMuyAlta(_ cuotas: Int) -> String {
        String(format: string("editor.cuotaMuyAlta"), cuotas)
    }
    /// Falta el monto de la compra para calcular el interés.
    static var cuotaSinMonto: String { string("editor.cuotaSinMonto") }
    /// En el resumen, con intereses: qué hace Yala con el interés de cada cuota.
    static var seApunta: String { string("editor.seApunta") }
    /// La nota del gasto de interés: «Interés · Laptop, cuota 3 de 12».
    static func nota(_ titulo: String, cuota: Int, de total: Int) -> String {
        String(format: string("nota"), titulo, cuota, total)
    }
}
