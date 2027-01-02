//
//  L10n+DevolucionesEEditarEliminarIphone.swift
//  Yala
//
//  Los textos de eliminar, editar y exportar gastos con devoluciones. Tabla `DevolucionesEEditarEliminarIphone.strings` en
//  los 16 idiomas, leída con el idioma de la app (variante → padre → main → la clave), como `DevolucionesEMiParteText`.
//

import Foundation

enum DevolucionesEEdicionText {
    static let tabla = "DevolucionesEEditarEliminarIphone"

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

    private static func s(_ key: String) -> String { string("devolucion.\(key)") }
    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    /// «Tiene 2 devoluciones. Ese dinero sí llegó a tu cuenta: si eliminas solo el gasto, queda como ingreso en «Reembolsos».»
    /// `enLote`: la pregunta es por varios registros elegidos. Sin `subcategoria`, queda como ingreso sin categoría.
    static func pregunta(_ cuantas: Int, subcategoria: String?, enLote: Bool) -> String {
        let p = enLote ? "eliminar.lote." : "eliminar."
        let tiene = cuantas == 1 ? s("\(p)una") : f("\(p)varias %d", cuantas)
        let queda = subcategoria.map { f("\(p)queda %@", $0) } ?? s("\(p)queda.sinCategoria")
        return "\(tiene) \(queda)"
    }
    static var soloGasto: String { s("eliminar.soloGasto") }
    static var soloElegidos: String { s("eliminar.soloElegidos") }
    static var todo: String { s("eliminar.todo") }

    /// La nota de la edición múltiple: «2 devoluciones conservan la categoría de su gasto.»
    static func conservan(_ n: Int) -> String { n == 1 ? s("editar.una") : f("editar.varias %d", n) }

    static var columna: String { s("csv.titulo") }
    static var columnaDetalle: String { s("csv.detalle") }
}
