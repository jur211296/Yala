//
//  L10n+DevolucionesEBuscadorIphone.swift
//  Yala
//
//  Los textos de «Elige el gasto», el buscador de gastos para una devolución. Tabla `DevolucionesEBuscadorIphone.strings`
//  en los 16 idiomas, leída con el idioma de la app (variante → padre → main → la clave), como `Cuotas24Text`.
//

import Foundation

enum DevolucionesEBuscadorText {
    static let tabla = "DevolucionesEBuscadorIphone"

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

    private static func s(_ key: String) -> String { string("devolucion.buscador.\(key)") }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var titulo: String { s("titulo") }
    static var campo: String { s("campo") }
    static func para(_ monto: String) -> String { f("para.monto %@", monto) }
    static func para(_ nombre: String, _ monto: String) -> String { f("para.nombre %1$@ %2$@", nombre, monto) }
    static var sugeridosTitulo: String { s("sugeridos.titulo") }
    static func sugeridosTexto(_ monto: String) -> String { f("sugeridos.texto %@", monto) }
    static var todos: String { s("todos") }
    static var nadaTitulo: String { s("nada.titulo") }
    static func nadaTexto(_ texto: String) -> String { f("nada.texto %@", texto) }
    static var borrarTexto: String { s("nada.borrar") }
    static var sinGastosTitulo: String { s("vacio.titulo") }
    static var sinGastosTexto: String { s("vacio.texto") }
    static var pistaFila: String { s("fila.pista") }
}
