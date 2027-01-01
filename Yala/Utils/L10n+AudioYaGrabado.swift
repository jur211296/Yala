//
//  L10n+AudioYaGrabado.swift
//  Yala
//
//  Los textos de «Elegir un audio» y de las notas de voz compartidas (card YAL-941). Tabla propia
//  (`AudioYaGrabado.strings`), leída con el idioma de la app, para no tocar `Localizable.strings`.
//

import Foundation

enum AudioYaGrabadoTexto {
    static let tabla = "AudioYaGrabado"

    static func texto(_ clave: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let falta = "__YALA_MISSING__"
        let completa = "audioYaGrabado.\(clave)"
        var valor = resolution.bundle.localizedString(forKey: completa, value: falta, table: tabla)
        if valor == falta, let padre = resolution.parentBundle {
            valor = padre.localizedString(forKey: completa, value: falta, table: tabla)
        }
        if valor == falta {
            valor = Bundle.main.localizedString(forKey: completa, value: falta, table: tabla)
        }
        return valor == falta ? completa : valor
    }

    static var elegir: String { texto("elegir") }
    static var elegirOtro: String { texto("elegirOtro") }
    static var grabar: String { texto("grabar") }

    /// «Leyendo «Nota de voz.ogg»».
    static func leyendo(_ nombre: String) -> String {
        String(format: texto("leyendo"), locale: LanguageManager.resolved.locale, AudioCompartidoLogic.nombreCorto(nombre))
    }

    static var noSeLeeTitulo: String { texto("noSeLee.titulo") }
    static var noSeLeeMensaje: String { texto("noSeLee.mensaje") }
    static var muyLargoTitulo: String { texto("muyLargo.titulo") }
    static var muyLargoMensaje: String {
        String(format: texto("muyLargo.mensaje"), locale: LanguageManager.resolved.locale,
               Int(AudioCompartidoLogic.duracionMaxima / 60))
    }
}
