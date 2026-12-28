//
//  OfertasProText.swift
//  Yala
//
//  Los textos de las ofertas de Yala Pro (YAL-42): la banda con fecha límite, el precio rebajado en el plan y en «Hoy pagas»,
//  el aviso del Panel, pasar al anual y «¿Tienes un código?». Tabla propia (`OfertasPro.strings`, 16 idiomas) leída con el
//  idioma de la app, como `VolverAProText`. El título de la campaña viene del servidor; los precios, de StoreKit.
//

import SwiftUI

@MainActor
enum OfertasProText {
    static let tabla = "OfertasPro"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "ofertasPro.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: tabla)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: tabla)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: tabla)
        }
        return value == sentinel ? fullKey : value
    }

    private static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: AppLocale.current, arguments: args)
    }

    // MARK: Piezas

    /// «6 meses», en el idioma de la app.
    static func duracion(_ precio: OfertaProPrecio, locale: Locale = AppLocale.current) -> String {
        var componentes = DateComponents()
        switch precio.unidad {
        case .dia: componentes.day = precio.duracion
        case .semana: componentes.weekOfMonth = precio.duracion
        case .mes: componentes.month = precio.duracion
        case .ano: componentes.year = precio.duracion
        }
        var calendario = Calendar(identifier: .gregorian)
        calendario.locale = locale
        let formato = DateComponentsFormatter()
        formato.calendar = calendario
        formato.unitsStyle = .full
        formato.allowedUnits = [.day, .weekOfMonth, .month, .year]
        return formato.string(from: componentes) ?? "\(precio.duracion)"
    }

    /// Lo que cuesta la oferta, para ir detrás de otra frase: «primer año a $19.99», «6 meses a $9.99».
    static func frase(_ precio: OfertaProPrecio) -> String {
        if precio.esPrimerAno { return format("frase.primerAno", precio.precio) }
        switch precio.modo {
        case .gratis: return format("frase.gratis", duracion(precio))
        case .pagoUnico: return format("frase.periodo", duracion(precio), precio.precio)
        case .cadaPeriodo: return format(precio.esAnual ? "frase.cadaAno" : "frase.cadaMes", precio.precio, duracion(precio))
        }
    }

    /// «Después, $29.99 al año»
    static func despues(_ precio: OfertaProPrecio) -> String {
        format(precio.esAnual ? "despues.anual" : "despues.mensual", precio.precioNormal)
    }

    /// Tacha `viejo` la primera vez que sale en `texto`.
    private static func tachando(_ viejo: String, en texto: String) -> AttributedString {
        var atribuido = AttributedString(texto)
        if let rango = atribuido.range(of: viejo) { atribuido[rango].strikethroughStyle = .single }
        return atribuido
    }

    // MARK: La banda y el aviso

    /// «Oferta de Año Nuevo · hasta el 6 de enero»
    static func chip(_ oferta: OfertaProVisible) -> String {
        format("chip", oferta.campana.titulo(idioma: AppLocale.current.identifier), ProPresentation.longDate(oferta.hasta))
    }

    /// «Hasta el 6 de enero»
    static func chipCorto(_ oferta: OfertaProVisible) -> String { format("chip.corto", ProPresentation.longDate(oferta.hasta)) }

    /// «Vuelve con tu primer año a $19.99», «Vuelve a Pro: 6 meses a $9.99» o «Pásate al plan anual».
    static func tituloDeBanda(_ oferta: OfertaProVisible) -> String {
        if oferta.publico == .loTiene { return string("anual.titulo") }
        return oferta.precio.esPrimerAno ? format("banda.primerAno", oferta.precio.precio) : tituloDeAviso(oferta)
    }

    static func tituloDeAviso(_ oferta: OfertaProVisible) -> String {
        format(oferta.publico == .loTiene ? "anual.aviso" : "vuelve", frase(oferta.precio))
    }

    /// «El plan anual pasa de $29.99 a $19.99 el primer año. Después, $29.99 al año.», con el precio de antes tachado.
    static func detalleDeBanda(_ precio: OfertaProPrecio) -> AttributedString {
        guard precio.esPrimerAno, precio.esAnual else { return AttributedString(despues(precio)) }
        return tachando(precio.precioNormal,
                        en: format("detalle.primerAno", precio.precioNormal, precio.precio, precio.precioNormal))
    }

    // MARK: El plan y «Hoy pagas»

    static var insignia: String { string("plan.insignia") }

    /// «$29.99 $19.99 el primer año», con el primero tachado.
    static func lineaDePlan(_ precio: OfertaProPrecio) -> AttributedString {
        guard precio.esPrimerAno else { return AttributedString(frase(precio)) }
        return tachando(precio.precioNormal, en: format("linea.primerAno", precio.precioNormal, precio.precio))
    }

    /// Lo mismo para VoiceOver, que no lee el tachado.
    static func lineaDePlanHablada(_ precio: OfertaProPrecio) -> String {
        precio.esPrimerAno ? format("linea.voz", precio.precioNormal, precio.precio) : frase(precio)
    }

    /// «Desde el 28 de diciembre de 2027»
    static func desde(_ fecha: Date) -> String {
        format("hoy.desde", fecha.formatted(.dateTime.day().month(.wide).year().locale(AppLocale.current)))
    }

    static var cancela: String { string("hoy.cancela") }

    // MARK: Pasar al anual, código y errores

    /// «Empieza hoy. Apple te devuelve lo que no usaste del plan mensual.»
    static var anualEmpiezaHoy: String { string("anual.hoy") }
    static var anualCTA: String { string("anual.cta") }
    static var verLaOferta: String { string("aviso.cta") }
    static var codigo: String { string("codigo") }

    enum Aviso {
        static var errorTitulo: String { OfertasProText.string("error.titulo") }
        static var errorTerminada: String { OfertasProText.string("error.terminada") }
        static var errorPasajero: String { OfertasProText.string("error.pasajero") }
    }
}
