//
//  L10n+PrestamoPantalla.swift
//  Yala
//
//  Textos de la pantalla propia del préstamo y de «Terminar el préstamo» (YAL-394). En su propio fichero, como los de
//  cada lote, para no pisar `L10n.swift`. Lo que ya decía el detalle del préstamo («Debes», «Interés que falta»,
//  «Calendario», «Cuota k de n») se reusa de `Cuotas24Text`.
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` allí.
private func prestamoPantallaString(_ key: String) -> String {
    let resolution = LanguageManager.resolved
    let sentinel = "__YALA_MISSING__"
    let variantValue = NSLocalizedString(key, bundle: resolution.bundle, value: sentinel, comment: "")
    if variantValue != sentinel { return variantValue }
    if let parent = resolution.parentBundle {
        let parentValue = NSLocalizedString(key, bundle: parent, value: sentinel, comment: "")
        if parentValue != sentinel { return parentValue }
    }
    let mainValue = NSLocalizedString(key, bundle: .main, value: sentinel, comment: "")
    if mainValue != sentinel { return mainValue }
    return key
}

private func s(_ key: String) -> String { prestamoPantallaString("prestamoPantalla.\(key)") }

private func f(_ key: String, _ args: CVarArg...) -> String {
    String(format: prestamoPantallaString("prestamoPantalla.\(key)"), locale: LanguageManager.resolved.locale,
           arguments: args)
}

extension L10n {
    enum PrestamoPantalla {
        // MARK: Cabecera
        /// «Terminas en abr 2028».
        static func endsIn(_ month: String) -> String { f("endsIn %@", month) }
        /// VoiceOver de la barra de avance: «8 de 24 cuotas pagadas. Terminas en abr 2028.»
        static func progressA11y(_ paid: Int, _ total: Int, _ month: String) -> String {
            f("progress.a11y %1$d %2$d %3$@", paid, total, month)
        }

        // MARK: Próxima cuota
        /// «Próxima cuota · 9 de 24».
        static func nextTitle(_ number: Int, _ total: Int) -> String { f("next.title %1$d %2$d", number, total) }
        /// «15 ene 2027 · desde BCP Ahorros».
        static func nextFrom(_ date: String, _ account: String) -> String { f("next.from %1$@ %2$@", date, account) }

        // MARK: Cifras
        static var figurePaid: String { s("figure.paid") }
        static var figureTEA: String { s("figure.tea") }
        static var figurePrincipal: String { s("figure.principal") }
        static var figureCount: String { s("figure.count") }

        // MARK: Calendario
        /// «Ver las 24 cuotas».
        static func seeAll(_ count: Int) -> String { f("seeAll %d", count) }
        /// «Cuota 9 · 15 ene 2027».
        static func rowTitle(_ number: Int, _ date: String) -> String { f("row.title %1$d %2$@", number, date) }
        static var rowPaid: String { s("row.paid") }
        static var rowNext: String { s("row.next") }
        /// Título de la hoja con todas las cuotas.
        static var allTitle: String { s("all.title") }

        // MARK: Terminar el préstamo
        static var finish: String { s("finish") }
        static var finishHelp: String { s("finish.help") }
        static var finishAlertTitle: String { s("finish.alert.title") }
        static func finishAlertMessage(_ amount: String, _ interest: String) -> String {
            f("finish.alert.message %1$@ %2$@", amount, interest)
        }
        static func finishAlertMessageNoInterest(_ amount: String) -> String {
            f("finish.alert.messageNoInterest %@", amount)
        }
        static var finishConfirm: String { s("finish.confirm") }
        /// La nota del gasto que se registra: «Pago final · Préstamo BCP».
        static func finishNote(_ name: String) -> String { f("finish.note %@", name) }
        static var finishError: String { s("finish.error") }

        // MARK: Terminado
        static var finishedTitle: String { s("finished.title") }
        /// «Lo terminaste en dic 2026».
        static func finishedDate(_ month: String) -> String { f("finished.date %@", month) }
    }
}
