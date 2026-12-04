//
//  L10n+Finde23ProductoDecidido.swift
//  Yala
//
//  Textos del lote 5 de 2.3 (fin de semana del 28-nov-2026): Estadísticas honesta con pocos datos (decisión 27 de la
//  revisión 2.3), deshacer «Apuntar» un pago y la pregunta de «Ya no está pagado» (decisión 24) y el aviso antes de que
//  termine la prueba de Pro. En su propio fichero, como los de cada lote, para no pisar `L10n.swift` con otras sesiones.
//

import Foundation

/// La misma cadena de búsqueda que `ls()` de `L10n.swift` (variante → padre → main → key), que es `private` allí.
private func f23(_ key: String) -> String {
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

extension L10n {
    enum Finde23 {
        // MARK: Estadísticas con pocos datos (decisión 27: F2 + F1 + F4)

        /// «Nueva»: la categoría no tenía gasto en el período anterior (antes «N/A»).
        static var variationNew: String { f23("finde23.stats.variationNew") }
        /// «Disponible el 28 de noviembre»: la tarjeta del día de la semana espera sus cuatro semanas (F1).
        static func weekdayWaitTitle(_ date: String) -> String {
            String(format: f23("finde23.stats.weekday.waitTitle %@"), date)
        }
        /// «Para saber qué día gastas más hacen falta 4 semanas de registros. Llevas 1 de 4.»
        static func weekdayWaitBody(_ weeks: Int) -> String {
            String(format: f23("finde23.stats.weekday.waitBody %d"), weeks)
        }
        /// «En estos 7 días gastaste»: un período de menos de cuatro semanas no tiene «semana tipo» (F2).
        static func weekdayShortCaption(_ days: Int) -> String {
            String(format: f23("finde23.stats.weekday.shortCaption %d"), days)
        }
        /// «El jueves gastaste más: S/ 2,314. Fue un solo día.»
        static func priciestOnce(_ weekday: String, _ amount: String) -> String {
            String(format: f23("finde23.stats.weekday.priciestOnce %@ %@"), weekday, amount)
        }
        /// «El jueves gastaste más: S/ 1,200 en promedio, de 3 días.»
        static func priciestFew(_ weekday: String, _ amount: String, _ days: Int) -> String {
            String(format: f23("finde23.stats.weekday.priciestFew %@ %@ %d"), weekday, amount, days)
        }
        /// «S/ 2,314 · un solo día»: el detalle de «Día de más gasto» en Resumen.
        static func highestDayOnce(_ amount: String) -> String {
            String(format: f23("finde23.stats.highestDay.once %@"), amount)
        }
        /// «S/ 1,200 · promedio de 3 días».
        static func highestDayFew(_ amount: String, _ days: Int) -> String {
            String(format: f23("finde23.stats.highestDay.few %@ %d"), amount, days)
        }
        /// «Tus ingresos cubren el 240 % de lo que llevas gastado: vas en positivo.» (el período sigue en curso).
        static func cashFlowSurplusSoFar(_ ratio: Int) -> String {
            String(format: f23("finde23.stats.cashFlowSurplusSoFar %d"), ratio)
        }
        /// «Tus ingresos cubren el 60 % de lo que llevas gastado: llevas gastado más de lo que entró.»
        static func cashFlowDeficitSoFar(_ ratio: Int) -> String {
            String(format: f23("finde23.stats.cashFlowDeficitSoFar %d"), ratio)
        }

        // MARK: Planificación (decisión 24: D1 + D2)

        /// «Apuntaste S/ 45.00 en BCP»: el aviso con «Deshacer» tras «Apuntarlo ahora».
        static func recorded(_ amount: String, _ account: String) -> String {
            String(format: f23("finde23.scheduled.recorded %@ %@"), amount, account)
        }
        /// «Apuntaste S/ 45.00»: el mismo aviso sin cuenta.
        static func recordedNoAccount(_ amount: String) -> String {
            String(format: f23("finde23.scheduled.recordedNoAccount %@"), amount)
        }
        /// «¿Qué hacemos con el gasto?»: «Ya no está pagado» con un gasto apuntado.
        static var unpaidTitleExpense: String { f23("finde23.scheduled.unpaid.titleExpense") }
        /// «¿Qué hacemos con el ingreso?».
        static var unpaidTitleIncome: String { f23("finde23.scheduled.unpaid.titleIncome") }
        /// Qué cambia: el pago deja de contar como pagado, y el registro se borra o se queda suelto.
        static func unpaidMessage(_ amount: String) -> String {
            String(format: f23("finde23.scheduled.unpaid.message %@"), amount)
        }
        /// «Borrar el registro»: se borra con unos segundos para deshacerlo, como en Registros.
        static var unpaidDelete: String { f23("finde23.scheduled.unpaid.delete") }
        /// «Dejarlo suelto»: el registro se queda, sin este pago.
        static var unpaidKeep: String { f23("finde23.scheduled.unpaid.keep") }

        // MARK: Prueba de Pro

        /// «Te avisamos antes de que termine la prueba.»: la línea de tiempo de la prueba, con la fecha del aviso.
        static var trialReminderStep: String { f23("finde23.pro.trialReminderStep") }
    }
}
