//
//  L10n+DevolucionesEMiParteIphone.swift
//  Yala
//
//  Los textos de «Mi parte» en un gasto con devoluciones. Tabla `DevolucionesEMiParteIphone.strings` en los 16 idiomas,
//  leída con el idioma de la app (variante → padre → main → la clave), como `DevolucionesEIngresoText`.
//

import Foundation

enum DevolucionesEMiParteText {
    static let tabla = "DevolucionesEMiParteIphone"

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

    private static func s(_ key: String) -> String { string("devolucion.miParte.\(key)") }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var titulo: String { s("titulo") }
    /// «Mi parte S/ 15.00».
    static func monto(_ monto: String) -> String { f("monto %@", monto) }
    /// «Total pagado con Visa»; sin cuenta, «Total pagado».
    static func pagado(con cuenta: String?) -> String { cuenta.map { f("pagadoCon %@", $0) } ?? s("pagado") }
    static var devuelto: String { s("devuelto") }
    static func cuantas(_ n: Int) -> String { n == 1 ? s("una") : f("varias %d", n) }
    static func deMas(_ monto: String) -> String { f("deMas %@", monto) }
    /// «Tu parte es lo que cuenta en Restaurantes (diciembre de 2026).»
    static func cuentaEn(_ categoria: String, mes: String) -> String { f("cuentaEn %1$@ %2$@", categoria, mes) }
    static var delGasto: String { s("delGasto") }
    static func baja(mes: String) -> String { f("baja %@", mes) }
    static var quitar: String { s("quitar") }
    static var quitarPregunta: String { s("quitar.pregunta") }
    static func quitarMensaje(_ subcategoria: String) -> String { f("quitar.mensaje %@", subcategoria) }
    static var quitarBoton: String { s("quitar.boton") }
    static var fallo: String { s("fallo") }
    /// «de Cena con amigos».
    static func de(_ gasto: String) -> String { f("de %@", gasto) }
    static var otra: String { s("otra") }
    static var tipo: String { s("tipo") }
}
