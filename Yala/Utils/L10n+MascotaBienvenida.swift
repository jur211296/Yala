//
//  L10n+MascotaBienvenida.swift
//  Yala
//
//  Lo que dice Yala IA en la bienvenida, en Primeros pasos y al guardar el primer registro (pieza 5 de la construcción
//  de la mascota, card YAL-451). Tabla propia (`MascotaBienvenida.strings`), con la misma búsqueda que `MascotaText`,
//  para no tocar `Localizable.strings`.
//
//  Una línea por sitio, nunca un párrafo, y sin cifras (con «Ocultar montos» no hay nada que esconder).
//

import Foundation

enum MascotaBienvenidaText {
    static let table = "MascotaBienvenida"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotabienvenida.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// Punto 1 · bienvenida: «¡Hola! Soy Yala IA.», en el sitio de «¡Hola! Soy Yala.».
    static var hola: String { string("hola") }

    /// Punto 7 · primer registro: «Tu primer registro quedó guardado», en el sitio de «Gasto guardado».
    static var primerRegistro: String { string("primerRegistro") }

    /// Punto 2 · la línea de Yala IA para cada paso del mazo de Primeros pasos. `nil` para lo que no es un paso del mazo
    /// (las prácticas de voz y foto).
    static func linea(paso: SetupStepID) -> String? {
        claveDeLinea(paso: paso).map { string($0) }
    }

    /// La clave de la línea de cada paso del mazo. Separada para que las pruebas comprueben que los siete tienen la suya.
    static func claveDeLinea(paso: SetupStepID) -> String? {
        switch paso {
        case .firstAccount: return "paso.cuenta"
        case .firstExpense: return "paso.registrar"
        case .firstBudget: return "paso.presupuesto"
        case .scheduledPayment: return "paso.pagos"
        case .groups: return "paso.grupos"
        case .whereMoneyGoes: return "paso.dineroVa"
        case .homeScreen: return "paso.inicio"
        case .tryVoiceInput, .tryImageInput: return nil
        }
    }

    /// Todas las claves de la tabla, para la prueba de los 16 idiomas.
    static let claves: [String] = [
        "hola", "primerRegistro",
        "paso.cuenta", "paso.registrar", "paso.presupuesto", "paso.pagos", "paso.grupos", "paso.dineroVa", "paso.inicio",
    ]
}
