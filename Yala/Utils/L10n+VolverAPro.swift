//
//  L10n+VolverAPro.swift
//  Yala
//
//  Lote P15 · «Volver a Pro» (opción A de Jürgen, 2-dic-2026: con el precio y sin prueba). Lo que ven en la página de Pro,
//  en la invitación del momento de la oferta y en los botones que llevan a Pro quienes ya tuvieron Yala Pro y hoy no lo
//  tienen. Tabla `VolverAPro.strings` en los 16 idiomas, leída con el idioma de la app (variante → padre → main → la
//  clave), como `VentasEnCuotas24Text`.
//

import Foundation

enum VolverAProText {
    static let tabla = "VolverAPro"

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

    /// «Vuelve a Yala Pro»
    static var headerTitle: String { string("volverAPro.header.title") }
    /// «Todo lo que usabas, otra vez sin límites»
    static var headerSubtitle: String { string("volverAPro.header.subtitle") }
    /// «Volver a Pro»
    static var cta: String { string("volverAPro.cta") }
}
