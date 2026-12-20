//
//  TuYalaEstaListoText.swift
//  Yala
//
//  «Tu Yala está listo» al final de Primeros pasos (card YAL-639, propuesta 2 de la revisión del paywall, aprobada por
//  Jürgen el 20-dic-2026) y, en la misma hoja, «Hoy pagas S/ 0.00» y la línea de tiempo en orden de calendario
//  (propuesta 1). En su propia tabla (`TuYalaEstaListo.strings`), leída con el idioma de la app como
//  `PulidoPrimerosPasosPaywallText`: así no se cruza con las ramas que editan `Localizable.strings`.
//

import Foundation

enum TuYalaEstaListoText {
    static let table = "TuYalaEstaListo"

    static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
        let sentinel = "__YALA_MISSING__"
        let fullKey = "tuYalaListo.\(key)"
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

    // MARK: - Cabecera

    /// «Tu Yala está listo».
    static var title: String { string("title") }

    // MARK: - Lo que configuró

    static func item(_ item: TuYalaEstaListoLogic.Item) -> String { string("item.\(item.rawValue)") }

    // MARK: - Lo que Pro haría

    /// «Con Pro, así de rápido».
    static var demoTitle: String { string("demo.title") }
    /// «Anotado».
    static var demoDone: String { string("demo.done") }
    /// Lo que la persona dice, fotografía o le pide a Yala IA.
    static func demoInput(_ method: RecordTutorialLogic.Method) -> String { string("demo.\(method.rawValue).input") }
    /// El título de la fila que queda anotada.
    static func demoRecord(_ method: RecordTutorialLogic.Method) -> String { string("demo.\(method.rawValue).record") }
    /// La categoría de esa fila.
    static func demoCategory(_ method: RecordTutorialLogic.Method) -> String {
        string("demo.\(method.rawValue).category")
    }
    /// «Con tu voz», «Con una foto», «Con Yala IA».
    static func demoVia(_ method: RecordTutorialLogic.Method) -> String { string("demo.\(method.rawValue).via") }

    // MARK: - Hoy pagas

    /// «Hoy pagas».
    static var todayPay: String { string("today.pay") }
    /// «El 20 de enero, S/ 99.90 al año».
    static func todayCharge(_ date: String, _ price: String, yearly: Bool) -> String {
        format(yearly ? "today.chargeYearly" : "today.chargeMonthly", date, price)
    }
    /// «Te avisamos 2 días antes».
    static func todayReminder(_ days: Int) -> String { format("today.reminder", days) }

    // MARK: - Línea de tiempo

    /// «Hoy».
    static var timelineToday: String { string("timeline.today") }
    /// «Empieza tu mes gratis».
    static var timelineTodayOneMonth: String { string("timeline.todayOneMonth") }
    /// «Empiezan tus 7 días gratis».
    static func timelineTodayDays(_ days: Int) -> String { format("timeline.todayDays", days) }
    /// «Te avisamos que se acaba la prueba».
    static var timelineReminder: String { string("timeline.reminder") }
    /// «Primer cobro: S/ 99.90. Cancela antes y no pagas nada.».
    static func timelineCharge(_ price: String) -> String { format("timeline.charge", price) }
}
