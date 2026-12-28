//
//  CifraGrandeText.swift
//  Yala
//
//  Los textos de la cifra grande elegida (YAL-24), en su propia tabla (`CifraGrande.strings`), leída con el idioma de la
//  app como `HeroEstadisticasText`. «Tu saldo hoy», «Tu dinero hoy» y «Te pasaste por» no están aquí: se leen de donde ya
//  viven, para que digan lo mismo en toda la app.
//

import Foundation

enum CifraGrandeText {
    static let table = "CifraGrande"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "cifraGrande.\(key)"
        var value = resolution.bundle.localizedString(forKey: fullKey, value: sentinel, table: table)
        if value == sentinel, let parent = resolution.parentBundle {
            value = parent.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        if value == sentinel {
            value = Bundle.main.localizedString(forKey: fullKey, value: sentinel, table: table)
        }
        return value == sentinel ? fullKey : value
    }

    // Los nombres de la cifra.
    static var balanceAtClose: String { string("balanceAtClose") }
    static var left: String { string("left") }
    static var leftPast: String { string("leftPast") }
    static var leftThisWeek: String { string("leftThisWeek") }
    static var leftThisMonth: String { string("leftThisMonth") }
    static var leftThisYear: String { string("leftThisYear") }
    static var leftLastMonth: String { string("leftLastMonth") }
    static var leftLastYear: String { string("leftLastYear") }

    // La explicación de cada opción del menú.
    static var balanceHint: String { string("balanceHint") }
    static var moneyHint: String { string("moneyHint") }
    static var leftHint: String { string("leftHint") }

    /// «Qué ver en grande»: el título del menú y lo que VoiceOver dice que hace.
    static var menuTitle: String { string("menuTitle") }

    /// La fila de «Configurar Panel».
    enum Config {
        static var title: String { string("config.title") }
        static var hint: String { string("config.hint") }
    }

    /// Las hojas del «?».
    enum Info {
        static var title: String { string("info.title") }
        static var leftBody: String { string("info.leftBody") }
    }
}
