//
//  CicloDeCobroText.swift
//  Yala
//
//  Los textos de «Mi mes» (YAL-788), en su propia tabla (`CicloDeCobro.strings`), leída con el idioma de la app como
//  `CifraGrandeText`. «Mi mes» no se enseña nunca sin decir qué es o qué fechas cubre.
//

import Foundation

enum CicloDeCobroText {
    static let table = "CicloDeCobro"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "cicloDeCobro.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    static var name: String { string("name") }
    static var lastName: String { string("lastName") }

    /// «Mi mes · 25 nov – 24 dic», para los sitios que no ponen las fechas al lado. Sin día elegido, el nombre.
    static func nameWithDates(_ period: DetailPeriod) -> String {
        guard let dates = period.payCycleDates() else { return period.shortName }
        return "\(period.shortName) · \(dates)"
    }

    /// Bajo «Mi mes» en el menú: qué es. «Empieza el día que te pagan».
    static var whatItIs: String { string("what") }
    /// Bajo «Mi mes» en el menú desplegado y en Ajustes: «Desde el día que te pagan · 25 nov – 24 dic».
    static func whatItIsWithDates(_ dates: String) -> String { String(format: string("whatWithDates"), dates) }

    /// La hoja del día y su fila en el menú.
    enum Day {
        static func row(_ day: Int) -> String { String(format: string("day.row"), String(day)) }
        static var title: String { string("day.title") }
        static var explanation: String { string("day.explanation") }
        static var shortMonths: String { string("day.shortMonths") }
        static var cards: String { string("day.cards") }
        static func option(_ day: Int) -> String { String(format: string("day.option"), String(day)) }
    }
}
