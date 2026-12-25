//
//  PrestamosTexto.swift
//  Yala
//
//  Los textos de los préstamos con personas (`prestamos.*` en `Localizable.strings`, los 16 idiomas), leídos con el
//  idioma de la app (variante → padre → main → la clave), como `L10n.Compartido`.
//

import Foundation

enum PrestamosTexto {
    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "prestamos.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: nil)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: nil)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: nil)
        }
        return value == sentinel ? fullKey : value
    }

    private static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    // Ficha
    static var lePreste: String { string("boton.lePreste") }
    static var mePresto: String { string("boton.mePresto") }
    static var registrarAbono: String { string("boton.abono") }
    static var recordarle: String { string("boton.recordarle") }
    /// Los dos botones del recordatorio en Bandeja › Avisos (YAL-127).
    static var mandarRecordatorio: String { string("bandeja.mandarRecordatorio") }
    static var moverFecha: String { string("bandeja.moverFecha") }
    static var chip: String { string("chip") }
    /// La fila de un préstamo en la lista de movimientos del grupo de la persona: «Lucía le prestó a Diego».
    static func filaPrestamo(_ quien: String, _ aQuien: String) -> String { f("filaPrestamo", quien, aQuien) }
    static func prestamoDel(_ fecha: String) -> String { f("desglose.prestamo", fecha) }
    static var restoSinGrupo: String { string("desglose.resto") }
    static var restoOtros: String { string("desglose.restoOtros") }
    static func abono(deEl: Bool, abonado: String, total: String) -> String {
        f(deEl ? "desglose.abonoDeEl" : "desglose.abonoTuyo", abonado, total)
    }
    static func notaSaldo(teDeben: Bool, monto: String) -> String {
        f(teDeben ? "nota.porCobrar" : "nota.porPagar", monto)
    }
    static var fechaParaDevolver: String { string("fecha.fila") }

    // Alta
    static func tituloAlta(_ sentido: PrestamosLogic.Sentido, persona: String) -> String {
        f(sentido == .lePreste ? "alta.titulo.lePreste" : "alta.titulo.mePresto", persona)
    }
    static var cuanto: String { string("alta.cuanto") }
    static var desde: String { string("alta.desde") }
    static var entraA: String { string("alta.entraA") }
    static var fecha: String { string("alta.fecha") }
    static var paraCuando: String { string("alta.paraCuando") }
    static var opcional: String { string("alta.opcional") }
    static var sinFecha: String { string("alta.sinFecha") }
    static var recordarme: String { string("alta.recordarme") }
    static var nota: String { string("alta.nota") }
    static func explicaAlta(_ sentido: PrestamosLogic.Sentido, persona: String) -> String {
        f(sentido == .lePreste ? "alta.explica.lePreste" : "alta.explica.mePresto", persona)
    }
    static var guardarPrestamo: String { string("alta.guardar") }
    static var elegirCuenta: String { string("alta.elegirCuenta") }
    static var errorGuardar: String { string("error.guardar") }

    // Abono
    static func tituloAbono(deEl: Bool, persona: String) -> String {
        f(deEl ? "abono.titulo.deEl" : "abono.titulo.tuyo", persona)
    }
    static func debe(deEl: Bool, pendiente: String, total: String) -> String {
        f(deEl ? "abono.teDebe" : "abono.leDebes", pendiente, total)
    }
    static func todo(_ monto: String) -> String { f("abono.todo", monto) }
    static var unaParte: String { string("abono.parte") }
    static var saleDe: String { string("abono.saleDe") }
    static func despues(_ queda: String) -> String { f("abono.despues", queda) }
    static func explicaAbono(deEl: Bool, cuenta: String) -> String {
        f(deEl ? "abono.explica.entra" : "abono.explica.sale", cuenta)
    }
    static var apuntarAbono: String { string("abono.apuntar") }
    static func errorAbono(_ persona: String) -> String { f("abono.error", persona) }

    // Aviso
    static func avisoTitulo(_ persona: String) -> String { f("aviso.titulo", persona) }
    static func avisoCuerpo(pendiente: String, total: String, fecha: String) -> String {
        f("aviso.cuerpo", pendiente, total, fecha)
    }
    static func bandejaTitulo(persona: String, pendiente: String) -> String { f("bandeja.titulo", persona, pendiente) }
    static var bandejaCuerpo: String { string("bandeja.cuerpo") }

    // Imagen para compartir (en tercera persona: habla quien envía, con su nombre)
    static func imagenTitulo(quien: String, monto: String) -> String { f("imagen.titulo", quien, monto) }
    static func imagenFaltan(_ monto: String) -> String { f("imagen.faltan", monto) }
    static func imagenAbonaste(_ monto: String, fecha: String) -> String { f("imagen.abonaste", monto, fecha) }
    static var compartirImagen: String { string("imagen.compartir") }

    // Flujo de caja
    static func teDevuelve(_ persona: String) -> String { f("flujo.teDevuelve", persona) }
    static func aPersona(_ persona: String) -> String { f("flujo.aPersona", persona) }
}
