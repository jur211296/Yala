//
//  MascotaEsperas4Texto.swift
//  Yala
//
//  Lo que se dice de nuevo en las esperas de la cuenta, iCloud, la nube, la divisa y la invitación (card YAL-728). Tabla
//  propia, `MascotaEsperas4.strings`, en los 16 idiomas y leída con el idioma de la app. Lo demás sale de sus tablas.
//

import Foundation

enum MascotaEsperas4Texto {
    static let tabla = "MascotaEsperas4"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let completa = "mascotaEsperas4.\(key)"
        var value = resolution.bundle.localizedString(forKey: completa, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        return value == sentinel ? completa : value
    }

    /// Restaurar desde iCloud, al terminar con datos.
    static var tusDatosVolvieron: String { string("restaurar.volvieron") }
}
