//
//  L10n+DevolucionesEFiltrosIphone.swift
//  Yala
//
//  Los textos de los filtros de «Elige el gasto». Tabla `DevolucionesEFiltrosIphone.strings` en los 16 idiomas, leída con
//  el idioma de la app (variante → padre → main → la clave), como `DevolucionesEBuscadorText`. Los nombres que ya existen
//  (Cuenta, Categoría, Período, «Mayor a»…) salen de sus claves de siempre.
//

import Foundation

enum DevolucionesEFiltrosText {
    static let tabla = "DevolucionesEFiltrosIphone"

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

    private static func s(_ key: String) -> String { string("devolucion.filtros.\(key)") }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    static var todos: String { s("todos") }
    static func puestos(_ n: Int) -> String { f("puestos %d", n) }
    static func ver(_ n: Int) -> String {
        switch n {
        case 0: s("ver.nada")
        case 1: s("ver.uno")
        default: f("ver.varios %d", n)
        }
    }
    static var limpiar: String { s("limpiar") }
    static var limpiarTodo: String { s("limpiarTodo") }

    static func quitarFiltros(_ n: Int) -> String { s(n == 1 ? "nada.quitar.uno" : "nada.quitar.varios") }
    static var menosFiltros: String { s("nada.menos") }
    static func nadaTexto(_ texto: String, filtros n: Int) -> String {
        n == 1 ? f("nada.texto.uno %@", texto) : f("nada.texto.varios %1$@ %2$d", texto, n)
    }

    static var unMes: String { s("periodo.unMes") }
    static var otroMes: String { s("periodo.otroMes") }
    static var fechas: String { s("periodo.fechas") }
    static var desde: String { s("desde") }
    static var hasta: String { s("hasta") }
    static var elegirFecha: String { s("periodo.elegirFecha") }
    static var quitarFecha: String { s("periodo.quitarFecha") }
    static func desde(_ valor: String) -> String { f("desde.valor %@", valor) }
    static func hasta(_ valor: String) -> String { f("hasta.valor %@", valor) }
    static func rango(_ desde: String, _ hasta: String) -> String { f("rango.valor %1$@ %2$@", desde, hasta) }

    static var cerca: String { s("monto.cerca") }
    static func cerca(_ monto: String) -> String { f("monto.cerca.valor %@", monto) }
    static func mayor(_ monto: String) -> String { f("monto.mayor.valor %@", monto) }
    static func menor(_ monto: String) -> String { f("monto.menor.valor %@", monto) }
    static var cualquierMonto: String { s("monto.cualquiera") }
    static var faltaMonto: String { s("monto.falta") }
    static func cercaNota(_ desde: String, _ hasta: String) -> String { f("monto.cerca.nota %1$@ %2$@", desde, hasta) }

    static func subcategorias(de categoria: String) -> String { f("subcategorias %@", categoria) }
    static var subcategoriasNota: String { s("subcategorias.nota") }
}
