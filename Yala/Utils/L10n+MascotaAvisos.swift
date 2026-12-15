//
//  L10n+MascotaAvisos.swift
//  Yala
//
//  Los textos de la mascota «Yala IA» en los avisos y los tutoriales (pieza 4 de la construcción, card YAL-450): la hoja
//  que sale antes del permiso de avisos de iOS y la cabecera de cada tutorial. Tabla propia (`MascotaAvisos.strings`),
//  leída con el idioma de la app como `MascotaText`, para no tocar `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum MascotaAvisosText {
    static let table = "MascotaAvisos"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotaAvisos.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// La hoja de Yala IA antes del permiso de avisos de iOS (punto 3 de las maquetas).
    enum Permiso {
        /// «¿Te aviso cuando importe?»
        static var titulo: String { string("permiso.titulo") }
        /// «Te aviso cuando un presupuesto se acerque al límite o llegue un gasto del banco. Nada de publicidad.»
        static var cuerpo: String { string("permiso.cuerpo") }
        /// «Ahora no»
        static var ahoraNo: String { string("permiso.ahoraNo") }
        /// «Activar avisos»: solo este botón saca el diálogo de iOS.
        static var activar: String { string("permiso.activar") }
    }

    /// La línea de la cabecera de un tutorial: qué hace Yala y qué no hace (punto 4 de las maquetas).
    static func cabecera(_ tema: MascotaCabeceraTema) -> String {
        string("cabecera.\(tema.rawValue)")
    }
}
