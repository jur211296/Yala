//
//  LoteChicoConciliacionBandejaTexto.swift
//  Yala
//
//  Los textos del lote chico de conciliación y Bandeja (card YAL-732): el aviso de signos al revés y el nombre de una
//  transferencia que llega sin él. Tabla propia, `LoteChicoConciliacionBandeja.strings`, en los 16 idiomas y leída con el
//  idioma de la app.
//

import Foundation

enum LoteChicoConciliacionBandejaTexto {
    static let tabla = "LoteChicoConciliacionBandeja"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let completa = "loteChicoConciliacionBandeja.\(key)"
        var value = resolution.bundle.localizedString(forKey: completa, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        return value == sentinel ? completa : value
    }

    static var signosTitulo: String { string("signos.titulo") }
    static var signosTexto: String { string("signos.texto") }
    static var transferencia: String { string("transferencia") }
}
