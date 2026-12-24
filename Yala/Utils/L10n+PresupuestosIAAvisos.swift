//
//  L10n+PresupuestosIAAvisos.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3: textos de la sugerencia de la IA, «Presupuestos para ti» y los avisos
//  inteligentes. Tabla propia (`PresupuestosIAAvisos.strings`), leída con el idioma de la app como `BandejaIAAvisoText`,
//  para no tocar `Localizable.strings` ni `Avisos24.strings`, que editan a la vez otros lotes.
//

import Foundation

enum PresupuestosIAAvisosText {
    static let table = "PresupuestosIAAvisos"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "presupuestosIA.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    private static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: LanguageManager.resolved.locale, arguments: args)
    }

    /// «S/ 1,050.00»: el monto con el símbolo de su divisa, con dos decimales.
    /// `isEstimate`: la cifra salió en buena parte de una tasa aproximada («≈», `currency-fx.md`).
    static func monto(_ valor: Double, _ currencyCode: String, isEstimate: Bool = false) -> String {
        CurrencyFormattingHelper.currency(valor, decimals: 2, identifier: CurrencyUtils.symbol(for: currencyCode),
                                          forceSign: false, isEstimate: isEstimate)
    }

    /// «enero»: el nombre del mes siguiente a `now`, en el idioma de la app.
    static func mesSiguiente(_ now: Date = .now, calendar calendarioPedido: Calendar? = nil) -> String {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        let inicio = SugerenciasPospuestas.hasta(now: now, calendar: calendar)
        let f = DateFormatter()
        f.locale = LanguageManager.resolved.locale
        f.calendar = calendar
        f.setLocalizedDateFormatFromTemplate("LLLL")
        return f.string(from: inicio)
    }

    // MARK: - Avisos

    enum Aviso {
        static func aPuntoTitulo(_ nombre: String) -> String { format("aviso.aPunto.titulo", nombre) }
        static func aPuntoCuerpo(prediccion: String, limite: String, dias: Int) -> String {
            format("aviso.aPunto.cuerpo", prediccion, limite, dias)
        }
        static func ritmoAltoTitulo(_ nombre: String) -> String { format("aviso.ritmoAlto.titulo", nombre) }
        static func ritmoAltoCuerpo(_ porcentaje: Int) -> String { format("aviso.ritmoAlto.cuerpo", porcentaje) }
        static func buenaRachaTitulo(_ nombre: String) -> String { format("aviso.buenaRacha.titulo", nombre) }
        static var buenaRachaCuerpo: String { string("aviso.buenaRacha.cuerpo") }
        static func ajustar(_ monto: String) -> String { format("accion.ajustar", monto) }
        static var verEnQueSeFue: String { string("accion.verEnQueSeFue") }
    }

    // MARK: - Perfil › Notificaciones

    enum Ajustes {
        static var inteligentes: String { string("ajustes.inteligentes") }
        static var inteligentesDetalle: String { string("ajustes.inteligentes.detalle") }
    }

    // MARK: - Tarjeta del detalle

    enum Tarjeta {
        static var titulo: String { string("tarjeta.titulo") }
        static func propongo(_ monto: String) -> String { format("tarjeta.propongo", monto) }
        static func usar(_ monto: String) -> String { format("tarjeta.usar", monto) }
        static var ahoraNo: String { string("tarjeta.ahoraNo") }
        static func pospuesta(hasta mes: String) -> String { format("tarjeta.pospuesta", mes) }
        static func usada(_ monto: String) -> String { format("tarjeta.usada", monto) }
        static var cargando: String { string("tarjeta.cargando") }
        static var noDisponible: String { string("tarjeta.noDisponible") }
        static var reintentar: String { string("tarjeta.reintentar") }
        static var sinPermiso: String { string("tarjeta.sinPermiso") }
        static var calculoTitulo: String { string("calculo.titulo") }
        static func calculoCuerpo(tipico: String, limite: String) -> String { format("calculo.cuerpo", tipico, limite) }
        static func aPuntoCuerpo(prediccion: String, limite: String) -> String {
            format("aPunto.cuerpo", prediccion, limite)
        }
        static var proLinea: String { string("pro.linea") }
        static var proBoton: String { string("pro.boton") }
    }

    // MARK: - Presupuestos para ti

    enum ParaTi {
        static var titulo: String { string("paraTi.titulo") }
        static var entrada: String { string("paraTi.entrada") }
        /// La × de la tarjeta de entrada, para VoiceOver.
        static var descartar: String { string("paraTi.descartar") }
        static func ajuste(hoy limite: String) -> String { format("paraTi.ajuste", limite) }
        static var nuevo: String { string("paraTi.nuevo") }
        /// «Crear 2 y ajustar 1», «Crear 2», «Ajustar 1» o «Elige al menos uno».
        static func boton(crear: Int, ajustar: Int) -> String {
            switch (crear, ajustar) {
            case (0, 0): return string("paraTi.elige")
            case (_, 0): return format("paraTi.crear", crear)
            case (0, _): return format("paraTi.ajustarN", ajustar)
            default: return format("paraTi.crearYAjustar", crear, ajustar)
            }
        }
        static var pocaHistoriaTitulo: String { string("paraTi.pocaHistoria.titulo") }
        static func pocaHistoriaCuerpo(mes: String) -> String { format("paraTi.pocaHistoria.cuerpo", mes) }
        static var nadaTitulo: String { string("paraTi.nada.titulo") }
        static var nadaCuerpo: String { string("paraTi.nada.cuerpo") }
        static var unMes: String { string("paraTi.unMes") }
        static var listo: String { string("paraTi.listo") }
        static var cerrar: String { string("paraTi.cerrar") }
    }
}
