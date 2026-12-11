//
//  CambioDeDivisaTexto.swift
//  Yala
//
//  Textos de la pantalla del cambio de divisa (cuentas 2.4). En su propia tabla (`CambioDeDivisa.strings`), leída con el
//  idioma de la app como `HeroEstadisticasText`: variante → padre → principal.
//

import Foundation

enum CambioDeDivisaTexto {
    static let table = "CambioDeDivisa"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "cambioDeDivisa.\(key)"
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
        String(format: string(key), locale: AppLocale.current, arguments: args)
    }

    static func titulo(hacia: String) -> String { format("titulo", hacia) }

    static var pasoTasas: String { string("paso.tasas") }
    static var pasoRegistros: String { string("paso.registros") }
    static var pasoGuardar: String { string("paso.guardar") }
    static func detalleTasas(_ hechos: Int, de total: Int) -> String { format("detalle.tasas", hechos, total) }
    static func detalleRegistros(_ hechos: Int, de total: Int) -> String { format("detalle.registros", hechos, total) }

    /// «Quedan unos 40 s» hasta un minuto y medio; a partir de ahí, en minutos redondeados hacia arriba.
    static func quedan(segundos: Int) -> String {
        if segundos < 90 { return format("quedanSegundos", segundos) }
        return format("quedanMinutos", Int((Double(segundos) / 60).rounded(.up)))
    }

    static func nota(desde: String) -> String { format("nota", desde) }

    enum Terminada {
        static func titulo(cuenta: String, hacia: String) -> String {
            CambioDeDivisaTexto.format("terminada.titulo", cuenta, hacia)
        }
        static func registros(_ n: Int) -> String { CambioDeDivisaTexto.format("terminada.registros", n) }
        static func aproximados(_ n: Int) -> String { CambioDeDivisaTexto.format("terminada.aproximados", n) }
        static func planes(_ n: Int) -> String { CambioDeDivisaTexto.format("terminada.planes", n) }
        static func borradores(_ n: Int) -> String { CambioDeDivisaTexto.format("terminada.borradores", n) }
        static var listo: String { CambioDeDivisaTexto.string("terminada.listo") }
    }

    enum Cancelada {
        static var titulo: String { CambioDeDivisaTexto.string("cancelada.titulo") }
        static func cuerpo(cuenta: String, desde: String) -> String {
            CambioDeDivisaTexto.format("cancelada.cuerpo", cuenta, desde)
        }
        static var volver: String { CambioDeDivisaTexto.string("cancelada.volver") }
    }

    enum SinConexion {
        static var titulo: String { CambioDeDivisaTexto.string("sinConexion.titulo") }
        static var cuerpo: String { CambioDeDivisaTexto.string("sinConexion.cuerpo") }
    }

    static var accesibilidadAvance: String { string("accesibilidad.avance") }
}
