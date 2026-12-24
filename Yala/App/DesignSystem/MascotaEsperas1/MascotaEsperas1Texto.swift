//
//  MascotaEsperas1Texto.swift
//  Yala
//
//  Los textos de la Bandeja vacía y de las dos primeras esperas con la Gota («Conciliar con tu banco» y «Empieza con tu
//  último mes», card YAL-725). Tabla propia, `MascotaEsperas1.strings`, en los 16 idiomas y leída con el idioma de la app.
//  Lo que ya decían esas pantallas sigue saliendo de sus tablas de siempre.
//

import Foundation

enum MascotaEsperas1Texto {
    static let tabla = "MascotaEsperas1"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let completa = "mascotaEsperas1.\(key)"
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

    /// Con 1 va la forma `.one`, que no lleva número.
    private static func plural(_ key: String, _ cuantos: Int) -> String {
        cuantos == 1 ? string("\(key).one") : format("\(key).other", cuantos)
    }

    // MARK: - La Bandeja vacía

    static var bandejaVacia: String { string("bandeja.vacio") }

    // MARK: - Las páginas (las dos esperas)

    /// «Leí las 3 páginas».
    static func paginasLeidas(_ total: Int) -> String { plural("paginas.hecho", total) }
    /// «Leer las 3 páginas»; sin número mientras el archivo se abre.
    static func paginasPorLeer(_ total: Int) -> String {
        total > 0 ? plural("paginas.falta", total) : string("paginas.falta.sinNumero")
    }

    // MARK: - «Conciliar con tu banco»

    static var puedeTardar: String { string("conciliar.leer.espera") }
    static func movimientosHastaAhora(_ cuantos: Int) -> String { plural("conciliar.leer.van", cuantos) }
    static var contarMovimientos: String { string("conciliar.contar.falta") }
    static var compararFalta: String { string("conciliar.comparar.falta") }
    static var compararActivo: String { string("conciliar.comparar.activo") }
    static var compararHecho: String { string("conciliar.comparar.hecho") }
    /// «Del 11 de nov. al 10 de dic.»
    static func delAl(_ desde: String, _ hasta: String) -> String { format("conciliar.comparar.rango", desde, hasta) }
    static var nombresFalta: String { string("conciliar.nombres.falta") }
    static var nombresHecho: String { string("conciliar.nombres.hecho") }
    static var nombresEjemplo: String { string("conciliar.nombres.ejemplo") }

    // MARK: - «Empieza con tu último mes»

    static func archivoAbierto(_ archivo: String) -> String { format("mes.abrir.hecho", archivo) }
    static var contarRegistros: String { string("mes.contar.falta") }
    static func registrosHastaAhora(_ cuantos: Int) -> String { plural("mes.leer.van", cuantos) }
}
