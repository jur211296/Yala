//
//  LiveActivities24Texto.swift
//  Yala
//
//  Textos de las tarjetas de Live Activities 2.4. Tabla propia (`LiveActivities24.strings`), leída con el idioma de la
//  app como `Avisos24Text`, para no tocar `Localizable.strings`, que editan a la vez otros lotes.
//

import Foundation

enum LiveActivities24Texto {
    static let table = "LiveActivities24"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "liveActivities24.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    enum Cabecera {
        static var applePay: String { string("cabecera.applePay") }
        static var pago: String { string("cabecera.pago") }
        static var presupuesto: String { string("cabecera.presupuesto") }
        static var voz: String { string("cabecera.voz") }
    }

    enum Boton {
        static var editar: String { string("boton.editar") }
        static var guardar: String { string("boton.guardar") }
        static var deshacer: String { string("boton.deshacer") }
        static var completar: String { string("boton.completar") }
        static var completarEnYala: String { string("boton.completarEnYala") }
        static var marcarPagado: String { string("boton.marcarPagado") }
        static var elegirCuenta: String { string("boton.elegirCuenta") }
        static var listo: String { string("boton.listo") }
        static var cancelar: String { string("boton.cancelar") }
        static var seguir: String { string("boton.seguir") }
    }

    enum Accesible {
        static var editarApplePay: String { string("a11y.editarApplePay") }
        static var guardarApplePay: String { string("a11y.guardarApplePay") }
        static var deshacerApplePay: String { string("a11y.deshacerApplePay") }
        static var completar: String { string("a11y.completar") }
        static var marcarPagado: String { string("a11y.marcarPagado") }
        static var editarPago: String { string("a11y.editarPago") }
        static var elegirCuenta: String { string("a11y.elegirCuenta") }
        static var deshacerPago: String { string("a11y.deshacerPago") }
        static var listo: String { string("a11y.listo") }
        static var cancelar: String { string("a11y.cancelar") }
        static var seguir: String { string("a11y.seguir") }
    }

    enum ApplePay {
        static var titulo: String { string("applePay.titulo") }
        static var sinMontoTitulo: String { string("applePay.sinMonto.titulo") }
        static var sinMontoDetalle: String { string("applePay.sinMonto.detalle") }
        static var sinMontoPildora: String { string("applePay.sinMonto.pildora") }
        static var sinCuentaPildora: String { string("applePay.sinCuenta.pildora") }
        static var sinCategoriaPildora: String { string("applePay.sinCategoria.pildora") }
        static var guardadoTitulo: String { string("applePay.guardado.titulo") }
        static var devueltoTitulo: String { string("applePay.devuelto.titulo") }
        static var devueltoDetalle: String { string("applePay.devuelto.detalle") }
    }

    enum Pago {
        static var venceHoy: String { string("pago.venceHoy") }
        static func venceHoyDesde(_ cuenta: String) -> String { format("pago.venceHoyDesde", cuenta) }
        static var sinCuentaPildora: String { string("pago.sinCuenta.pildora") }
        static var pagadoTitulo: String { string("pago.pagado.titulo") }
        static var deshechoTitulo: String { string("pago.deshecho.titulo") }
        static func deshechoDetalle(_ nombre: String) -> String { format("pago.deshecho.detalle", nombre) }
    }

    enum Presupuesto {
        static func titulo(umbral: Int, nombre: String) -> String {
            switch umbral {
            case 50: return format("presupuesto.titulo.50", nombre)
            case 75: return format("presupuesto.titulo.75", nombre)
            case 90: return format("presupuesto.titulo.90", nombre)
            case 100...: return format("presupuesto.titulo.100", nombre)
            default: return format("presupuesto.titulo.otro", umbral, nombre)
            }
        }
        static func detalle(_ gastado: String, _ limite: String, quedan: String) -> String {
            format("presupuesto.detalle", gastado, limite, quedan)
        }
        static func detalleEncima(_ gastado: String, _ limite: String, encima: String) -> String {
            format("presupuesto.detalle.encima", gastado, limite, encima)
        }
    }

    enum Voz {
        static var escuchando: String { string("voz.escuchando") }
        static var escuchandoDetalle: String { string("voz.escuchando.detalle") }
        static var pausa: String { string("voz.pausa") }
        static var pausaDetalle: String { string("voz.pausa.detalle") }
        static var bandeja: String { string("voz.bandeja") }
        static var error: String { string("voz.error") }
        static var errorDetalle: String { string("voz.error.detalle") }
    }
}
