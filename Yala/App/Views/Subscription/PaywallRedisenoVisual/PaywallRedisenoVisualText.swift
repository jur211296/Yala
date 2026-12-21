//
//  PaywallRedisenoVisualText.swift
//  Yala
//
//  Los textos del rediseño visual del paywall (card YAL-637, aprobado por Jürgen el 20-dic-2026): «Hoy pagas», el botón
//  único, la línea de tiempo en orden de calendario y la vitrina de funciones con Yala IA. Tabla propia
//  (`PaywallRedisenoVisual.strings`, 16 idiomas) leída con el idioma de la app como `VolverAProText`, para no tocar
//  `Localizable.strings`.
//

import Foundation

enum PaywallRedisenoVisualText {
    static let tabla = "PaywallRedisenoVisual"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "paywallRV.\(key)"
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

    /// Todas las claves, para la prueba de paridad de los 16 idiomas.
    static let claves = [
        "cta.mesGratis", "cta.diasGratis",
        "hoy.titulo", "hoy.primerCobro", "hoy.aviso", "hoy.cancelaGratis", "hoy.renuevaAnual", "hoy.renuevaMensual",
        "plan.anualEquivalenteAhorro",
        "linea.cancelaHasta",
        "vitrina.voz.titulo", "vitrina.foto.titulo", "vitrina.ia.titulo", "vitrina.limites.titulo",
        "vitrina.ejemplo.almuerzo", "vitrina.ejemplo.super", "vitrina.ia.pregunta", "vitrina.ia.respuesta",
        "vitrina.ejemplo.ahorros", "vitrina.ejemplo.tarjeta", "vitrina.ejemplo.viajes",
    ]

    enum CTA {
        /// «Empezar mi mes gratis»: el botón con la prueba de un mes.
        static var mesGratis: String { string("cta.mesGratis") }
        /// «Empezar mis 7 días gratis»: con una prueba que no es de un mes.
        static func diasGratis(_ dias: Int) -> String { format("cta.diasGratis", dias) }
    }

    enum Hoy {
        /// «Hoy pagas»
        static var titulo: String { string("hoy.titulo") }
        /// «Primer cobro · 20 de enero»
        static func primerCobro(_ fecha: String) -> String { format("hoy.primerCobro", fecha) }
        /// «Te avisamos 2 días antes.»
        static var aviso: String { string("hoy.aviso") }
        /// «Cancela hasta un día antes y no pagas nada.»
        static var cancelaGratis: String { string("hoy.cancelaGratis") }
        /// «Se renueva cada año. Cancela cuando quieras.»
        static var renuevaAnual: String { string("hoy.renuevaAnual") }
        /// «Se renueva cada mes. Cancela cuando quieras.»
        static var renuevaMensual: String { string("hoy.renuevaMensual") }
    }

    enum Plan {
        /// «Sale a S/ 8.32 al mes · ahorras 35 %», debajo del importe anual.
        static func anualEquivalenteAhorro(_ equivalente: String, _ ahorro: Int) -> String {
            format("plan.anualEquivalenteAhorro", equivalente, ahorro)
        }
    }

    enum Linea {
        /// «Hasta el 19 de enero»: el último día para cancelar sin pagar.
        static func cancelaHasta(_ fecha: String) -> String { format("linea.cancelaHasta", fecha) }
    }

    enum Vitrina {
        static var vozTitulo: String { string("vitrina.voz.titulo") }
        static var fotoTitulo: String { string("vitrina.foto.titulo") }
        static var iaTitulo: String { string("vitrina.ia.titulo") }
        static var limitesTitulo: String { string("vitrina.limites.titulo") }
        static var almuerzo: String { string("vitrina.ejemplo.almuerzo") }
        static var supermercado: String { string("vitrina.ejemplo.super") }
        static var iaPregunta: String { string("vitrina.ia.pregunta") }
        /// «S/ 420.00 este mes»
        static func iaRespuesta(_ monto: String) -> String { format("vitrina.ia.respuesta", monto) }
        static var ahorros: String { string("vitrina.ejemplo.ahorros") }
        static var tarjeta: String { string("vitrina.ejemplo.tarjeta") }
        static var viajes: String { string("vitrina.ejemplo.viajes") }
    }
}
