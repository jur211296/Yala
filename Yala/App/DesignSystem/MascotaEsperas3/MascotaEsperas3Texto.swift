//
//  MascotaEsperas3Texto.swift
//  Yala
//
//  Los textos nuevos de la Gota mientras Yala busca el aviso del banco (card YAL-727). Tabla propia,
//  `MascotaEsperas3.strings`, en los 16 idiomas y leída con el idioma de la app. Lo que ya decían esas pantallas («Buscando
//  el movimiento del banco…», «Escuchando…», «Leyendo tu foto…») sigue saliendo de sus tablas de siempre.
//

import Foundation

enum MascotaEsperas3Texto {
    static let tabla = "MascotaEsperas3"
    static let claves = ["aviso.llego.titulo", "aviso.llego.detalle", "aviso.noLlega.titulo"]

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let completa = "mascotaEsperas3.\(key)"
        var value = resolution.bundle.localizedString(forKey: completa, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        return value == sentinel ? completa : value
    }

    /// «¡Llegó!»
    static var avisoLlego: String { string("aviso.llego.titulo") }
    /// «Revísalo y guárdalo.»
    static var avisoRevisalo: String { string("aviso.llego.detalle") }
    /// «Todavía no llega»
    static var avisoTodaviaNo: String { string("aviso.noLlega.titulo") }

    /// Lo dicho, entre las comillas del idioma de la app.
    static func entreComillas(_ frase: String, locale: Locale = LanguageManager.resolved.locale) -> String {
        "\(locale.quotationBeginDelimiter ?? "“")\(frase)\(locale.quotationEndDelimiter ?? "”")"
    }
}
