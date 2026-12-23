//
//  MascotaPreguntaTexto.swift
//  Yala
//
//  Los textos propios de «La Gota pregunta», de la tabla `MascotaPregunta` con el idioma de la app (variante → padre →
//  main → la clave). Las preguntas y las respuestas son de cada asistente.
//

import Foundation

enum MascotaPreguntaTexto {
    static let tabla = "MascotaPregunta"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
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

    /// «2 de 4».
    static func deTotal(_ avance: MascotaPreguntaAvance) -> String {
        String(format: string("mascotaPregunta.stepOf"), locale: LanguageManager.resolved.locale, avance.actual, avance.total)
    }

    /// «¡Listo! Tu préstamo está creado.»: lo que dice la Gota al crear un préstamo.
    static var prestamoListo: String { string("mascotaPregunta.done.loan") }
}
