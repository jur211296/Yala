//
//  ComoPedir24Texto.swift
//  Yala
//
//  Los textos de «Cómo pedirle cosas a Yala IA» (tutoriales 2.4, parte 3): `comoPedir24.*` en `ComoPedir24.strings`, los
//  16 idiomas, leídos con el idioma de la app como `L10n.Tutoriales24`. «¿Tienes problemas?» y su hoja son los de los
//  tutoriales y las guías de Integraciones: el mismo texto.
//

import Foundation

extension L10n {
    enum ComoPedir24 {
        static let tabla = "ComoPedir24"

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

        static func s(_ key: String) -> String { string("comoPedir24.\(key)") }

        /// Las claves que no son ejemplos (sin el prefijo), para la paridad de los 16 idiomas.
        static let clavesFijas = [
            "title", "button", "subtitle.chat", "subtitle.library", "subtitle.noPro", "offline",
            "tab.anotar", "tab.preguntar", "tab.crear", "section.good", "section.avoid", "anotar.tip",
            "example.hint.chat", "example.hint.library", "example.hint.noPro", "avoid.label", "done", "quoted",
        ]

        // MARK: - La hoja

        static var title: String { s("title") }
        /// La etiqueta de VoiceOver del «?» del chat.
        static var button: String { s("button") }
        static func subtitle(_ origen: ComoPedir24Origen, tienePro: Bool) -> String {
            guard tienePro else { return s("subtitle.noPro") }
            return origen == .chat ? s("subtitle.chat") : s("subtitle.library")
        }
        static var offline: String { s("offline") }
        static func tab(_ pestana: ComoPedir24Pestana) -> String { s("tab.\(pestana.rawValue)") }
        static var sectionGood: String { s("section.good") }
        static var sectionAvoid: String { s("section.avoid") }
        static var anotarTip: String { s("anotar.tip") }
        static func exampleHint(_ origen: ComoPedir24Origen, tienePro: Bool) -> String {
            guard tienePro else { return s("example.hint.noPro") }
            return origen == .chat ? s("example.hint.chat") : s("example.hint.library")
        }
        /// Lo que VoiceOver dice delante de un ejemplo de «Mejor evita».
        static var avoidLabel: String { s("avoid.label") }
        static var done: String { s("done") }
        /// Un ejemplo entre las comillas de cada idioma («…», “…”, „…“, 「…」).
        static func quoted(_ texto: String) -> String {
            String(format: s("quoted"), locale: LanguageManager.resolved.locale, texto)
        }
    }
}
