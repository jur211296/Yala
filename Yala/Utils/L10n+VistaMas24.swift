//
//  L10n+VistaMas24.swift
//  Yala
//
//  Los textos nuevos de la vista Más 2.4 (opción B): el bloque «Arriba, en grande» de Personalizar. Tabla
//  `VistaMas24.strings` en los 16 idiomas, leída con el idioma de la app (variante → padre → main → la clave), como
//  `Cuotas24Text`. Los títulos de los accesos y de las secciones son los de siempre.
//

import Foundation

enum VistaMas24Text {
    static let tabla = "VistaMas24"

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

    /// Cabecera del bloque del editor.
    static var editorTopHeader: String { string("vistamas.editor.top.header") }
    /// Pie del bloque: cómo se eligen los dos.
    static var editorTopFooter: String { string("vistamas.editor.top.footer") }
}
