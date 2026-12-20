//
//  L10n+MascotaBandeja.swift
//  Yala
//
//  Los textos de la mascota «Yala IA» en la Bandeja (pieza 11 de la construcción, card YAL-457): el (i) junto al título.
//  Tabla propia (`MascotaBandeja.strings`), leída con el idioma de la app como `MascotaText`, para no tocar
//  `Localizable.strings`, que editan a la vez otros lotes. El texto que explica la Bandeja es el de siempre
//  (`L10n.Inbox.explainer`).
//

import Foundation

enum MascotaBandejaText {
    static let table = "MascotaBandeja"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotaBandeja.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Qué es la Bandeja»: lo que lee VoiceOver en el (i) del título y el título de su globo.
    static var infoEtiqueta: String { string("info.etiqueta") }

    /// Lo que dice Yala IA en cada pestaña (pieza 4 de la revisión de la mascota, card YAL-623). Viven en esta tabla por
    /// el alcance de la pieza: la Bandeja es la que más dice, y así no se toca `Localizable.strings`.
    enum Pestanas {
        /// «Tu salud financiera está en 80.» (Panel).
        static func saludNota(_ nota: Int) -> String {
            String(format: string("pestanas.salud.nota"), locale: LanguageManager.resolved.locale, nota)
        }
        /// Sin nota todavía (Panel).
        static var saludSinNota: String { string("pestanas.salud.sinNota") }
        /// Los enlaces de «Para decidir hoy» (Estadísticas).
        static var verPresupuesto: String { string("pestanas.decidir.verPresupuesto") }
        static var verPagos: String { string("pestanas.decidir.verPagos") }
        static var verTendencias: String { string("pestanas.decidir.verTendencias") }
        /// El enlace de «Presupuestos para ti» (Planificación): con una propuesta concreta, o sin ella.
        static var verPropuesta: String { string("pestanas.paraTi.verPropuesta") }
        static var verSugerencias: String { string("pestanas.paraTi.verSugerencias") }
        /// Qué llega a la Bandeja, dicho por Yala IA.
        static var bandejaExplicacion: String { string("pestanas.bandeja.explicacion") }
        /// La Bandeja al día, dicho por Yala IA.
        static var bandejaVacio: String { string("pestanas.bandeja.vacio") }
    }
}
