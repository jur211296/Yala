//
//  L10n+MascotaChat.swift
//  Yala
//
//  Los textos de la mascota «Yala IA» en el chat (pieza 2 de la construcción, card YAL-448). Tabla propia
//  (`MascotaChat.strings`), leída con el idioma de la app como `MascotaText`, para no tocar `Localizable.strings` ni la
//  tabla de la pieza 1, que editan a la vez otros lotes. Los textos de las sugerencias del chat se reusan tal cual.
//

import Foundation

enum MascotaChatText {
    static let table = "MascotaChat"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "mascotaChat.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    /// «Yala IA está preparando la respuesta»: lo que lee VoiceOver mientras la mascota piensa en el chat.
    static var pensando: String { string("pensando") }

    /// «Hola, soy Yala IA. Puedo ayudarte con esto:»: la presentación del chat vacío (5C, pieza 3, card YAL-622).
    static var presentacion: String { string("presentacion") }

    /// «Ahora no»: cierra un aviso que dice la Gota.
    static var ahoraNo: String { string("ahoraNo") }

    /// La Gota ofrece juntar los nombres parecidos de los gastos hormiga (4A).
    static var juntarNombresPropuesta: String { string("juntarNombres.propuesta") }

    /// Lo que dice la Gota tras juntarlos.
    static var juntarNombresHecho: String { string("juntarNombres.hecho") }

    /// El botón de esa oferta.
    static var juntarNombresAccion: String { string("juntarNombres.accion") }
}
