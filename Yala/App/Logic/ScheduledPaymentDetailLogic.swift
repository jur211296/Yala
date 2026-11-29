//
//  ScheduledPaymentDetailLogic.swift
//  Yala
//
//  Reglas puras del detalle de un pago planificado y de su lista (auditoría UX 2.2, lote 10), separadas de la vista
//  para poder probarlas:
//
//  - **Qué fechas son historial y cuáles próximas.** El historial son las fechas que ya llegaron; las próximas, las
//    que no. Antes las dos se anclaban en el mes elegido en la lista: con «Próximo mes» elegido, el pago de mañana
//    salía en el historial como «Vencido» y faltaba en «Próximos».
//  - **Qué fecha cubre cada gasto vinculado.** La misma regla que la lista: dentro de cada mes, por orden. El detalle
//    buscaba a ±7 días y un gasto vinculado a 11 no salía nunca como pagado, mientras la lista sí lo contaba.
//  - **La próxima fecha** es la primera que no se saltó ni se pagó. Tras «Saltar», «Próxima fecha» seguía diciendo la
//    fecha saltada.
//  - **A qué fecha apuntan las acciones.** Con el mes en curso ya pagado, «Ya lo pagué» y «Saltar» son de la próxima
//    fecha, y lo dicen (card 3zva).
//  - **Cómo se nombra la frecuencia.** «Una sola vez», «Mensual» o «Cada 2 meses». La fila decía «Mensual» a un pago
//    de una sola vez y a uno de cada dos meses, y Ajustes decía «2 Meses».
//

import Foundation
import SwiftData

enum ScheduledPaymentDetailLogic {

    /// Ventana, en días a cada lado de una fecha, en la que «Vincular gasto» ofrece registros
    /// (`fetchCandidateTransactions`).
    static let linkWindowDays = 15

    // MARK: - Historial y próximas

    /// Fechas que ya llegaron, de la más reciente a la más vieja: las del mes elegido (o del mes en curso, si el elegido
    /// es futuro) y las de los tres meses anteriores, hasta `limit`.
    static func pastOccurrences(
        selectedMonth: Date,
        today: Date,
        limit: Int = 10,
        calendar: Calendar = .current,
        datesInMonth: (Date) -> [Date]
    ) -> [Date] {
        let todayStart = calendar.startOfDay(for: today)
        let anchor = min(calendar.startOfMonth(for: selectedMonth), calendar.startOfMonth(for: todayStart))
        var dates: [Date] = []
        for offset in 0...3 {
            guard let month = calendar.date(byAdding: .month, value: -offset, to: anchor) else { continue }
            dates.append(contentsOf: datesInMonth(month))
        }
        let past = Set(dates.filter { calendar.startOfDay(for: $0) <= todayStart })
        return Array(past.sorted(by: >).prefix(limit))
    }

    /// Las próximas `count` fechas a partir de mañana, mirando hasta `monthsAhead` meses desde el mes en curso.
    static func upcomingOccurrences(
        today: Date,
        count: Int = 3,
        monthsAhead: Int = 12,
        calendar: Calendar = .current,
        datesInMonth: (Date) -> [Date]
    ) -> [Date] {
        let todayStart = calendar.startOfDay(for: today)
        let currentMonth = calendar.startOfMonth(for: todayStart)
        var dates: [Date] = []
        for offset in 0...monthsAhead {
            guard let month = calendar.date(byAdding: .month, value: offset, to: currentMonth) else { continue }
            dates.append(contentsOf: datesInMonth(month).filter { calendar.startOfDay(for: $0) > todayStart })
            if dates.count >= count { break }
        }
        return Array(Set(dates).sorted().prefix(count))
    }

    // MARK: - Gastos vinculados

    /// Qué gasto cubre cada fecha: `[índice de la fecha en occurrences: índice del gasto en linkedDates]`. La regla de la
    /// lista (`calculatePaymentData` + `ScheduledPaymentPaidStatusHelper`): dentro de cada mes, los gastos del mes cubren
    /// las fechas del mes por orden, saltándose las fechas saltadas. Así el detalle y la lista dicen lo mismo; con la
    /// regla de cercanía a ±7 días, un gasto del día 4 vinculado al 15 contaba en la lista y no en el detalle.
    static func linkedOccurrences(
        occurrences: [Date],
        linkedDates: [Date],
        isSkipped: (Date) -> Bool = { _ in false },
        calendar: Calendar = .current
    ) -> [Int: Int] {
        func monthKey(_ date: Date) -> Int {
            let c = calendar.dateComponents([.year, .month], from: date)
            return (c.year ?? 0) * 100 + (c.month ?? 0)
        }
        let occurrencesByMonth = Dictionary(grouping: occurrences.indices) { monthKey(occurrences[$0]) }
        let linkedByMonth = Dictionary(grouping: linkedDates.indices) { monthKey(linkedDates[$0]) }
        var result: [Int: Int] = [:]
        for (month, occIndices) in occurrencesByMonth {
            var queue = (linkedByMonth[month] ?? []).sorted { linkedDates[$0] < linkedDates[$1] }
            for occIndex in occIndices.sorted(by: { occurrences[$0] < occurrences[$1] }) {
                guard !queue.isEmpty, !isSkipped(occurrences[occIndex]) else { continue }
                result[occIndex] = queue.removeFirst()
            }
        }
        return result
    }

    // MARK: - Próxima fecha

    /// La primera de `upcoming` que no está saltada ni pagada; si todas lo están (o no hay), `fallback`.
    static func nextDate(
        upcoming: [Date],
        isSkipped: (Date) -> Bool,
        isPaid: (Date) -> Bool,
        fallback: Date
    ) -> Date {
        upcoming.first { !isSkipped($0) && !isPaid($0) } ?? fallback
    }

    /// La próxima fecha que toca de verdad, desde `nextDueDate` (que puede estar vencida y sin pagar): la primera del
    /// calendario del pago que no se saltó ni se pagó. No depende del mes elegido en la lista.
    static func nextDate(
        nextDueDate: Date,
        linkedDates: [Date],
        isSkipped: (Date) -> Bool,
        monthsAhead: Int = 13,
        calendar: Calendar = .current,
        datesInMonth: (Date) -> [Date]
    ) -> Date {
        let from = calendar.startOfDay(for: nextDueDate)
        let firstMonth = calendar.startOfMonth(for: from)
        var all: [Date] = []
        for offset in 0...monthsAhead {
            guard let month = calendar.date(byAdding: .month, value: offset, to: firstMonth) else { continue }
            all.append(contentsOf: datesInMonth(month))
        }
        all = Array(Set(all)).sorted()
        let paid = Set(linkedOccurrences(occurrences: all, linkedDates: linkedDates, isSkipped: isSkipped, calendar: calendar).keys)
        let candidates = all.indices.filter { all[$0] >= from }
        guard let next = candidates.first(where: { !isSkipped(all[$0]) && !paid.contains($0) }) else { return nextDueDate }
        return all[next]
    }

    // MARK: - A qué fecha apuntan las acciones (card 3zva)

    /// El mes en curso ya está hecho: todas sus fechas pagadas o saltadas, y la próxima cae más adelante. Entonces
    /// «Ya lo pagué» y «Saltar» del detalle apuntan a la próxima fecha, que es de otro mes.
    static func currentMonthSettled(
        isRecurring: Bool,
        isActive: Bool,
        datesThisMonth: [Date],
        nextDate: Date,
        now: Date,
        calendar: Calendar = .current,
        isCovered: (Date) -> Bool
    ) -> Bool {
        guard isRecurring, isActive else { return false }
        guard !datesThisMonth.isEmpty, !calendar.isDate(nextDate, equalTo: now, toGranularity: .month) else { return false }
        // «Más adelante»: una fecha de un mes ANTERIOR sin pagar no es la próxima, es una atrasada (lo cazó la review de
        // la card 3zva: decía «Próximo: octubre» con octubre vencido).
        guard nextDate > now else { return false }
        return datesThisMonth.allSatisfy(isCovered)
    }

    /// Cómo quedó hecho el mes en curso, para no rotular «ya está pagado» un mes que se saltó (lote 04 de mejoras
    /// necesarias 2.3, card «Tras Saltar este mes…»: `currentMonthSettled` cuenta lo pagado Y lo saltado).
    enum SettledMonth: Equatable {
        /// Todas sus fechas pagadas: «Noviembre de 2026 ya está pagado».
        case paid
        /// Todas saltadas, ninguna pagada: «Saltaste noviembre de 2026».
        case skipped
        /// Unas pagadas y otras saltadas (semanal, diario): «Noviembre de 2026 ya está al día».
        case mixed
    }

    /// Solo tiene sentido con `currentMonthSettled` en `true`: cada fecha del mes está pagada o saltada.
    static func settledMonth(datesThisMonth: [Date], isPaid: (Date) -> Bool) -> SettledMonth {
        let paid = datesThisMonth.filter(isPaid).count
        if paid == datesThisMonth.count { return .paid }
        return paid == 0 ? .skipped : .mixed
    }

    /// A qué fecha apuntan «Ya lo pagué» y «Saltar» del detalle, y cómo se nombran.
    enum ActionTarget: Equatable {
        /// La fecha que toca es del mes en curso: los textos de siempre («Ya lo pagué», «Saltar este mes»).
        case current
        /// El mes en curso ya está hecho y la próxima fecha es la única de su mes: se nombra el mes («Saltar diciembre»).
        case nextMonth(Date)
        /// El mes en curso ya está hecho y el mes de la próxima fecha tiene varias (semanal, diario): se nombra la fecha,
        /// porque saltar quita una sola y «Saltar diciembre» mentiría.
        case nextDate(Date)
    }

    /// Hasta la card 3zva (Jürgen, 2026-11-01) el detalle decía «Noviembre de 2026 ya está pagado» y, debajo, «Ya lo
    /// pagué» y «Saltar este mes» sin decir que eran de diciembre. Con el mes en curso sin hacer, nada cambia.
    static func actionTarget(currentMonthSettled: Bool, nextDate: Date, datesInNextDateMonth: Int) -> ActionTarget {
        guard currentMonthSettled else { return .current }
        return datesInNextDateMonth > 1 ? .nextDate(nextDate) : .nextMonth(nextDate)
    }

    // MARK: - Frecuencia

    /// «Una sola vez», el nombre del tipo («Mensual») o «Cada 2 meses».
    static func frequencyText(isRecurring: Bool, recurrenceType: String, interval: Int) -> String {
        guard isRecurring else { return L10n.Scheduled.Editor.onetime }
        let type = RecurrenceType(rawValue: recurrenceType) ?? .monthly
        guard interval > 1 else { return type.localizedName }
        return L10n.Scheduled.Frequency.every(interval, type)
    }

    // MARK: - Candidatos de «Vincular gasto»

    /// `true` si un registro puede cubrir el pago: ni transferencia ni ajuste de saldo, y del mismo tipo (gasto con gasto,
    /// ingreso con ingreso).
    /// Ingreso o gasto con la regla de toda la app (`TransactionClassificationLogic`): un registro sin categoría lo decide
    /// su signo, no «gasto» por defecto.
    static func isLinkCandidate(
        adjustmentType: String?, categoryIsIncome: Bool?, amount: Double, paymentIsIncome: Bool
    ) -> Bool {
        adjustmentType == nil
            && TransactionClassificationLogic.isIncome(categoryIsIncome: categoryIsIncome, signedAmount: amount)
                == paymentIsIncome
    }

    /// Diferencia de importe para ordenar candidatos: compara magnitudes, porque el gasto se guarda en negativo y el
    /// pago en positivo. Comparando con signo, el gasto de S/ 60 quedaba detrás de todos los pequeños.
    static func amountDistance(transactionAmount: Double, paymentAmount: Double) -> Double {
        abs(abs(transactionAmount) - abs(paymentAmount))
    }
}

// MARK: - Fechas en el idioma de la app

/// Fechas de Pagos planificados en el idioma de la app (`AppLocale`), no en el del sistema. Por llamada y no
/// `static let`: el idioma se cambia en caliente dentro de la app y un formatter guardado se quedaba con el anterior.
enum ScheduledPaymentDateText {

    /// «miércoles, 14 de octubre de 2026». El formato fijo `EEEE, d MMMM yyyy` daba «14 octubre 2026», sin «de».
    static func full(_ date: Date, locale: Locale = AppLocale.current) -> String {
        formatter(template: "EEEEdMMMMyyyy", locale: locale).string(from: date)
    }

    /// «14 oct 2026».
    static func medium(_ date: Date, locale: Locale = AppLocale.current) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: date)
    }

    /// «14». Formato fijo y no plantilla: en japonés y chino la plantilla da «14日», que no cabe en la columna del día y
    /// repite el «月» del mes de debajo.
    static func day(_ date: Date, locale: Locale = AppLocale.current) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "d"
        return f.string(from: date)
    }

    /// «15 oct». La fecha bajo el nombre en la lista (L10-1).
    static func dayMonth(_ date: Date, locale: Locale = AppLocale.current) -> String {
        formatter(template: "dMMM", locale: locale).string(from: date)
    }

    /// «15 de octubre». En la píldora del detalle, el aviso tras guardar y los títulos de «Pagar ahora».
    static func dayMonthLong(_ date: Date, locale: Locale = AppLocale.current) -> String {
        formatter(template: "dMMMM", locale: locale).string(from: date)
    }

    /// «OCT».
    static func monthAbbreviation(_ date: Date, locale: Locale = AppLocale.current) -> String {
        formatter(template: "MMM", locale: locale).string(from: date).uppercased(with: locale)
    }

    /// «diciembre», el mes solo, en la forma que va dentro de una frase («Saltar diciembre»): sin mayúscula en español,
    /// con ella en inglés y alemán, y en nominativo en polaco (la plantilla da el mes autónomo, `LLLL`).
    /// El mes autónomo sale en mayúscula en `es_PE` («Diciembre»), también con el contexto de mitad de frase (medido el
    /// 2026-11-03): en los idiomas que escriben el mes en minúscula se baja la primera letra.
    static func monthName(_ date: Date, locale: Locale = AppLocale.current) -> String {
        let f = formatter(template: "MMMM", locale: locale)
        f.formattingContext = .middleOfSentence
        let name = f.string(from: date)
        guard let language = locale.language.languageCode?.identifier,
              lowercaseMonthLanguages.contains(language),
              let first = name.first else { return name }
        return String(first).lowercased(with: locale) + name.dropFirst()
    }

    /// Los idiomas de Yala que escriben el nombre del mes en minúscula dentro de una frase.
    private static let lowercaseMonthLanguages: Set<String> = ["es", "pt", "fr", "it", "nl", "pl"]

    /// «diciembre de 2026», dentro de una frase («Próximo: diciembre de 2026»). `monthYear` capitaliza para ir sola.
    static func monthYearInline(_ date: Date, locale: Locale = AppLocale.current) -> String {
        let f = formatter(template: "MMMMyyyy", locale: locale)
        f.formattingContext = .middleOfSentence
        return f.string(from: date)
    }

    /// «Octubre de 2026»: mayúscula solo en la primera letra (`capitalized` la ponía en cada palabra).
    static func monthYear(_ date: Date, locale: Locale = AppLocale.current) -> String {
        formatter(template: "MMMMyyyy", locale: locale).string(from: date).capitalizingFirstLetter(locale: locale)
    }

    private static func formatter(template: String, locale: Locale) -> DateFormatter {
        let f = DateFormatter()
        f.locale = locale
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }
}

// MARK: - Deshacer «Apuntarlo ahora» (decisión 24 de la revisión 2.3, D1)

/// Lo que «Ya lo pagué → Apuntarlo ahora» cambió, para deshacerlo: el registro creado (por su identificador: el deshacer
/// nunca borra otro de la misma fecha), cómo estaba el pago y cómo estaba el borrador de esa fecha.
struct RecordedPaymentUndo: Equatable {
    let transactionID: PersistentIdentifier
    let paymentID: UUID
    let draftID: PersistentIdentifier
    /// El borrador se creó para apuntar (no esperaba en la Bandeja): al deshacer se borra.
    let draftWasNew: Bool
    let previousNextDueDate: Date
    let previousLastPaidDate: Date?
    /// Cómo quedó el pago al apuntar: si al deshacer sigue así, vuelve a lo de antes; si otro lo movió, no se toca.
    let recordedNextDueDate: Date
    let recordedLastPaidDate: Date?
    let previousDraftAmount: Double?
    let draftHadAccount: Bool
    let draftHadSubcategory: Bool
    /// Para el aviso: «Apuntaste S/ 45.00 en BCP».
    let amount: Double
    let currencyCode: String
    let accountName: String?
}

enum RecordedPaymentUndoLogic {
    struct Schedule: Equatable {
        let nextDueDate: Date
        let lastPaidDate: Date?
    }

    /// La fecha y el último pago a los que vuelve el pago al deshacer, o `nil` si alguien los movió después de apuntar
    /// (otro pago apuntado, un salto, la edición del pago): entonces se dejan como están, porque volver atrás se
    /// comería ese cambio.
    static func restoredSchedule(
        _ undo: RecordedPaymentUndo, currentNextDueDate: Date, currentLastPaidDate: Date?
    ) -> Schedule? {
        guard currentNextDueDate == undo.recordedNextDueDate, currentLastPaidDate == undo.recordedLastPaidDate else {
            return nil
        }
        return Schedule(nextDueDate: undo.previousNextDueDate, lastPaidDate: undo.previousLastPaidDate)
    }

    /// Qué registros de una fecha deja ir «Ya no está pagado» (decisión 24, D2): los mismos que desenlaza
    /// `unlinkTransactionsForDate` (enlazados al pago y del mismo día). «Borrar el registro» solo se ofrece si todos se
    /// pueden borrar desde aquí; uno de grupo se borra desde su grupo.
    static func unpaidRecords<ID: Hashable>(
        linked: [(id: ID, date: Date, deletable: Bool)], on day: Date, calendar: Calendar = .current
    ) -> (ids: [ID], allDeletable: Bool) {
        let sameDay = linked.filter { calendar.isDate($0.date, inSameDayAs: day) }
        return (sameDay.map(\.id), !sameDay.isEmpty && sameDay.allSatisfy(\.deletable))
    }
}
