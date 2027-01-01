//
//  L10n+DevolucionesEIngresoIphone.swift
//  Yala
//
//  Los textos de marcar un ingreso como devolución de un gasto. Tabla `DevolucionesEIngresoIphone.strings` en los 16
//  idiomas, leída con el idioma de la app (variante → padre → main → la clave), como `DevolucionesEBuscadorText`.
//

import Foundation

enum DevolucionesEIngresoText {
    static let tabla = "DevolucionesEIngresoIphone"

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

    private static func s(_ key: String) -> String { string("devolucion.ingreso.\(key)") }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var botonTitulo: String { s("boton.titulo") }
    static var botonTexto: String { s("boton.texto") }
    static var nombre: String { s("nombre") }
    /// «Devolución de gasto • Cena con amigos».
    static func nombre(de gasto: String) -> String { "\(nombre) • \(gasto)" }
    static var noCuenta: String { s("noCuenta") }
    static func cambiar(_ gasto: String) -> String { f("cambiar %@", gasto) }
    static func quitar(_ gasto: String) -> String { f("quitar %@", gasto) }
    static func parte(antes: String, despues: String) -> String { f("parte %1$@ %2$@", antes, despues) }
    static func deMas(_ monto: String) -> String { f("deMas %@", monto) }
    static var fallo: String { s("fallo") }
}
