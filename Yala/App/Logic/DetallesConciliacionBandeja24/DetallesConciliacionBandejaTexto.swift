//
//  DetallesConciliacionBandejaTexto.swift
//  Yala
//
//  Los textos del lote de detalles de la conciliación y de la Bandeja (card YAL-747). Tabla propia,
//  `DetallesConciliacionBandeja.strings`, en los 16 idiomas y leída con el idioma de la app.
//

import Foundation

enum DetallesConciliacionBandejaTexto {
    static let tabla = "DetallesConciliacionBandeja"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let completa = "detallesConciliacionBandeja.\(key)"
        var value = resolution.bundle.localizedString(forKey: completa, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: completa, value: sentinel, table: tabla)
        }
        return value == sentinel ? completa : value
    }

    private static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    /// «1 coincide · 0 con otro monto · 0 solo en Yala».
    static func resumenConUno(montoDistinto: Int, soloEnYala: Int) -> String {
        format("resumen.uno", 1, montoDistinto, soloEnYala)
    }

    /// «Registrar», sin número: no hay nada marcado.
    static var registrarNada: String { string("registrar.vacio") }

    /// El paso de las páginas ya leídas: «Leí las 3 páginas» o «Leí 2 de 3 páginas» si alguna falló o no entró.
    static func paginas(leidas: Int, de total: Int) -> String {
        leidas >= total ? MascotaEsperas1Texto.paginasLeidas(total) : format("paginas.leidas", leidas, total)
    }
}
