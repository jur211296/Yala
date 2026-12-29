//
//  ScheduledPaymentDateCalculator.swift
//  Yala
//
//  Shared date calculation for scheduled payments.
//  Fixes: BUG-25 (endDate), BUG-26 (weekly interval), BUG-27 (monthly interval),
//  BUG-28 (daily safety), BUG-29 (dedup VM/Widget).
//

import Foundation

enum ScheduledPaymentDateCalculator {

    struct PaymentParams {
        let isRecurring: Bool
        let recurrenceType: String
        let recurrenceInterval: Int
        let nextDueDate: Date
        let createdAt: Date
        let endDate: Date?
        let dayOfMonth: Int?
        let selectedWeekdays: String?
        let yearlyMonth: Int?
        let yearlyDay: Int?
        /// La fecha de inicio, cuando se conoce: ninguna fecha FUTURA sale antes de ella. No se guarda aparte (es el primer
        /// `nextDueDate`), así que el puente la da solo mientras nada ha movido la próxima fecha
        /// (`ScheduledPayment.knownStartDate`). `nil` = solo `createdAt` limita, como antes.
        var startDate: Date? = nil
        /// «Hoy», para el límite del inicio: solo se quitan las fechas posteriores a hoy (ver `applyPostFilters`).
        var today: Date = .now
        /// Si un día ya tiene un movimiento enlazado al pago: decide si la fecha de HOY anterior al inicio se procesó.
        /// Se consulta solo en ese caso (YAL-401). `nil` = no se sabe, y la fecha de hoy anterior al inicio no sale.
        var hasLinkedTransactionOn: ((Date) -> Bool)? = nil
        /// En qué día empieza la semana (1 = domingo, 2 = lunes): decide qué semanas tocan en un pago «cada 2 semanas» con
        /// domingo. Es el ajuste de Yala, no el del país del teléfono, para que la app y Yala web den las mismas fechas
        /// (YAL-823).
        var firstWeekday: Int = userConfiguredCalendar().firstWeekday
    }

    /// El inicio de la semana de `date`, con la semana de Yala.
    static func weekStart(of date: Date, firstWeekday: Int, calendar: Calendar) -> Date? {
        var week = calendar
        week.firstWeekday = firstWeekday
        return week.dateInterval(of: .weekOfYear, for: date)?.start
    }

    // MARK: - Public API

    static func paymentDatesInMonth(
        params: PaymentParams, month: Date, calendar: Calendar = .current
    ) -> [Date] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: month) else { return [] }

        var dates: [Date] = []

        // One-time payments
        if !params.isRecurring {
            let paymentDate = calendar.startOfDay(for: params.nextDueDate)
            // Semiabierto: el mes de `Calendar` acaba en la medianoche del 1 del siguiente y `DateInterval` es cerrado,
            // así que un pago de una vez del día 1 salía también en el mes anterior y contaba dos veces en un período que
            // cruza los dos meses (2026-11-22, `InsightsToPayUntilPeriodEndTests.thisWeek_boundaryAtTheEndOfTheWeek`).
            if paymentDate >= monthInterval.start && paymentDate < monthInterval.end {
                dates.append(paymentDate)
            }
            return applyPostFilters(dates: dates, params: params, calendar: calendar)
        }

        // Recurring payments
        guard let recurrenceType = RecurrenceType(rawValue: params.recurrenceType) else { return [] }
        let interval = max(1, params.recurrenceInterval)

        switch recurrenceType {
        case .daily:
            dates = dailyDates(params: params, interval: interval, monthInterval: monthInterval, calendar: calendar)

        case .weekly:
            dates = weeklyDates(params: params, interval: interval, monthInterval: monthInterval, calendar: calendar)

        case .monthly:
            dates = monthlyDates(params: params, interval: interval, month: month, monthInterval: monthInterval, calendar: calendar)

        case .yearly:
            dates = yearlyDates(params: params, interval: interval, month: month, monthInterval: monthInterval, calendar: calendar)
        }

        return applyPostFilters(dates: dates, params: params, calendar: calendar)
    }

    /// La primera fecha del calendario del pago en `start` o después, o `nil` si no hay ninguna en `monthsAhead` meses
    /// (por ejemplo, una fecha de fin anterior).
    ///
    /// El editor guardaba como primer vencimiento la «Fecha de inicio» tal cual: un pago «cada mes, día 1, desde hoy»
    /// creado el 14 vencía el 14, y el arranque dejaba ese mismo día un borrador en la Bandeja por un pago que tocaba el
    /// 1 del mes siguiente (lote 5 de la auditoría UX 2.2; lote 10, B10). `start` hace de límite inferior en lugar de
    /// `createdAt`.
    static func firstOccurrence(
        onOrAfter start: Date,
        params: PaymentParams,
        monthsAhead: Int = 72,
        calendar: Calendar = .current
    ) -> Date? {
        let startDay = calendar.startOfDay(for: start)
        let bounded = PaymentParams(
            isRecurring: params.isRecurring,
            recurrenceType: params.recurrenceType,
            recurrenceInterval: params.recurrenceInterval,
            nextDueDate: params.nextDueDate,
            createdAt: startDay,
            endDate: params.endDate,
            dayOfMonth: params.dayOfMonth,
            selectedWeekdays: params.selectedWeekdays,
            yearlyMonth: params.yearlyMonth,
            yearlyDay: params.yearlyDay,
            firstWeekday: params.firstWeekday
        )
        guard let firstMonth = calendar.dateInterval(of: .month, for: startDay)?.start else { return nil }
        for offset in 0...monthsAhead {
            guard let month = calendar.date(byAdding: .month, value: offset, to: firstMonth) else { break }
            if let first = paymentDatesInMonth(params: bounded, month: month, calendar: calendar).sorted().first {
                return first
            }
        }
        return nil
    }

    static func parseWeekdays(_ raw: String?) -> Set<Int> {
        guard let string = raw, !string.isEmpty else { return [] }
        return Set(string.split(separator: ",").compactMap { Int($0) })
    }

    // MARK: - Daily (BUG-28 fix: safety counter + guard let with break)

    private static func dailyDates(
        params: PaymentParams, interval: Int, monthInterval: DateInterval, calendar: Calendar
    ) -> [Date] {
        var dates: [Date] = []
        var date = calendar.startOfDay(for: params.nextDueDate)

        // Go back to find first occurrence at or before month start
        var safety = 0
        while date > monthInterval.start && safety < 400 {
            guard let prev = calendar.date(byAdding: .day, value: -interval, to: date) else { break }
            date = prev
            safety += 1
        }

        // Iterate forward through the month
        while date < monthInterval.end {
            if date >= monthInterval.start {
                dates.append(date)
            }
            guard let next = calendar.date(byAdding: .day, value: interval, to: date) else { break }
            date = next
        }

        return dates
    }

    /// La ocurrencia que sigue a `current` en un pago semanal de VARIOS días (lunes y jueves): el siguiente día elegido, en
    /// una semana que toca contando desde la de `current`. Es la regla de `weeklyDates`, que ancla en la semana de la próxima
    /// fecha. Conserva la hora de `current`. Devuelve `nil` con uno o ningún día elegido: ahí manda el paso de semanas de
    /// siempre, que es también el que deshace `ScheduledDraftOccurrenceLogic.isOccurrence` (lote nocturno A de 2.3.1).
    static func nextMultiWeekdayDate(
        after current: Date, selectedWeekdays: String?, interval: Int, calendar: Calendar = .current,
        firstWeekday: Int = userConfiguredCalendar().firstWeekday
    ) -> Date? {
        let weekdays = parseWeekdays(selectedWeekdays)
        guard weekdays.count > 1 else { return nil }
        let step = max(1, interval)
        guard let anchorWeek = weekStart(of: current, firstWeekday: firstWeekday, calendar: calendar) else { return nil }
        // Como mucho, el resto de esta semana y la semana entera que toca después.
        for offset in 1...(7 * (step + 1)) {
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: current) else { return nil }
            guard weekdays.contains(calendar.component(.weekday, from: candidate)) else { continue }
            if step == 1 { return candidate }
            guard let week = weekStart(of: candidate, firstWeekday: firstWeekday, calendar: calendar) else { continue }
            let days = calendar.dateComponents([.day], from: anchorWeek, to: week).day ?? 0
            if (days / 7) % step == 0 { return candidate }
        }
        return nil
    }

    // MARK: - Weekly (BUG-26 fix: respect recurrenceInterval)

    private static func weeklyDates(
        params: PaymentParams, interval: Int, monthInterval: DateInterval, calendar: Calendar
    ) -> [Date] {
        let weekdays = parseWeekdays(params.selectedWeekdays)
        guard !weekdays.isEmpty else { return [] }

        let anchor = calendar.startOfDay(for: params.nextDueDate)
        guard let anchorWeekStart = weekStart(of: anchor, firstWeekday: params.firstWeekday, calendar: calendar) else { return [] }

        var dates: [Date] = []
        var date = monthInterval.start

        while date < monthInterval.end {
            let weekday = calendar.component(.weekday, from: date)
            if weekdays.contains(weekday) {
                // BUG-26: Check week offset respects interval
                if interval == 1 {
                    dates.append(date)
                } else if let dateWeekStart = weekStart(of: date, firstWeekday: params.firstWeekday, calendar: calendar) {
                    let daysBetween = calendar.dateComponents([.day], from: anchorWeekStart, to: dateWeekStart).day ?? 0
                    let weekOffset = daysBetween / 7
                    if weekOffset % interval == 0 {
                        dates.append(date)
                    }
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }

        return dates
    }

    // MARK: - Monthly (BUG-27 fix: respect recurrenceInterval)

    private static func monthlyDates(
        params: PaymentParams, interval: Int, month: Date, monthInterval: DateInterval, calendar: Calendar
    ) -> [Date] {
        let dayOfMonth = params.dayOfMonth ?? calendar.component(.day, from: params.nextDueDate)
        let monthComponents = calendar.dateComponents([.year, .month], from: month)

        guard let year = monthComponents.year, let mon = monthComponents.month else { return [] }

        // BUG-27: Check month offset respects interval
        let anchorComponents = calendar.dateComponents([.year, .month], from: params.nextDueDate)
        guard let anchorYear = anchorComponents.year, let anchorMonth = anchorComponents.month else { return [] }

        let monthsBetween = (year - anchorYear) * 12 + (mon - anchorMonth)
        guard monthsBetween % interval == 0 else { return [] }

        let maxDay = calendar.range(of: .day, in: .month, for: month)?.count ?? 28
        guard var paymentDate = calendar.date(from: DateComponents(
            year: year,
            month: mon,
            day: min(dayOfMonth, maxDay)
        )) else { return [] }

        paymentDate = calendar.startOfDay(for: paymentDate)
        guard monthInterval.contains(paymentDate) else { return [] }

        return [paymentDate]
    }

    // MARK: - Yearly

    private static func yearlyDates(
        params: PaymentParams, interval: Int, month: Date, monthInterval: DateInterval, calendar: Calendar
    ) -> [Date] {
        let targetMonth = params.yearlyMonth ?? calendar.component(.month, from: params.nextDueDate)
        let targetDay = params.yearlyDay ?? calendar.component(.day, from: params.nextDueDate)
        let monthComponents = calendar.dateComponents([.year, .month], from: month)

        guard monthComponents.month == targetMonth, let year = monthComponents.year else { return [] }

        // Check year offset respects interval
        let anchorYear = calendar.component(.year, from: params.nextDueDate)
        let yearsBetween = year - anchorYear
        guard yearsBetween % interval == 0 else { return [] }

        // El 29 de febrero en un año no bisiesto cae el 28: `Calendar.date(from:)` lo convertía en el 1 de marzo, el
        // respaldo nunca corría y ese año se quedaba sin fecha (lote P1).
        guard let paymentDate = yearlyDate(year: year, month: targetMonth, day: targetDay, calendar: calendar) else { return [] }

        let startOfPayment = calendar.startOfDay(for: paymentDate)
        guard monthInterval.contains(startOfPayment) else { return [] }

        return [startOfPayment]
    }

    /// La fecha anual de `day`/`month` en `year`, con el día acotado al largo del mes (el 29 de febrero, el 28 en un año
    /// no bisiesto), como el mensual hace con el 31. La comparten el calendario, el avance de `nextDueDate`
    /// (`ScheduledPaymentDraftService.advanceToNextDueDate`) y la vuelta atrás de `ScheduledDraftOccurrenceLogic`, para que
    /// los tres caigan en el mismo día y el 29 vuelva en el bisiesto siguiente en vez de quedarse en el 28.
    static func yearlyDate(year: Int, month: Int, day: Int, calendar: Calendar = .current) -> Date? {
        guard let firstOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let maxDay = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: min(max(day, 1), maxDay)))
            .map { calendar.startOfDay(for: $0) }
    }

    // MARK: - Post Filters (createdAt + endDate)

    private static func applyPostFilters(
        dates: [Date], params: PaymentParams, calendar: Calendar
    ) -> [Date] {
        let createdDay = calendar.startOfDay(for: params.createdAt)
        var filtered = dates.filter { $0 >= createdDay }

        // Un pago con fecha de inicio futura no enseña fechas anteriores a ella (encargo del 29-nov-2026). Solo las
        // FUTURAS: una fecha que ya pasó y quedó antes de la próxima pudo procesarse con un movimiento enlazado, que
        // avanza la próxima fecha sin escribir `lastPaidDate` (`processDuePayments`, `hasLinkedTransaction`), y quitarla
        // escondería un pago hecho. Una fecha futura no se procesa nunca sin pagarla o saltarla, que apagan el límite.
        //
        // HOY es distinto (YAL-401): un préstamo creado hoy con la primera cuota el mes que viene, el mismo día del mes,
        // salía hoy como «Vence hoy» sin haberse procesado nunca. La fecha de hoy anterior al inicio sale solo si ya
        // tiene un movimiento enlazado, que es lo que dejó atrás `processDuePayments` al avanzar la próxima fecha.
        if let startDay = params.startDate.map({ calendar.startOfDay(for: $0) }) {
            let todayDay = calendar.startOfDay(for: params.today)
            filtered = filtered.filter { day in
                if day >= startDay || day < todayDay { return true }
                guard day == todayDay else { return false }
                return params.hasLinkedTransactionOn?(day) ?? false
            }
        }

        // BUG-25: endDate is inclusive (payment on the last day counts)
        if let endDay = params.endDate.map({ calendar.startOfDay(for: $0) }) {
            filtered = filtered.filter { $0 <= endDay }
        }

        return filtered
    }
}

// MARK: - SwiftData Bridge

import SwiftData

extension ScheduledPayment {
    var dateCalculatorParams: ScheduledPaymentDateCalculator.PaymentParams {
        ScheduledPaymentDateCalculator.PaymentParams(
            isRecurring: isRecurring,
            recurrenceType: recurrenceType,
            recurrenceInterval: recurrenceInterval,
            nextDueDate: nextDueDate,
            createdAt: createdAt,
            endDate: endDate,
            dayOfMonth: dayOfMonth,
            selectedWeekdays: selectedWeekdays,
            yearlyMonth: yearlyMonth,
            yearlyDay: yearlyDay,
            startDate: knownStartDate,
            hasLinkedTransactionOn: { [weak self] day in self?.hasLinkedTransaction(around: day) ?? false }
        )
    }

    /// Si hay un movimiento enlazado a este pago entre el día anterior y el siguiente a `day`: la misma ventana con la
    /// que `ScheduledPaymentDraftService.processDuePayments` da una fecha por procesada. Sin contexto (un pago aún sin
    /// guardar, o en una prueba), no lo hay.
    func hasLinkedTransaction(around day: Date, calendar: Calendar = .current) -> Bool {
        guard let context = modelContext else { return false }
        let startOfDay = calendar.startOfDay(for: day)
        guard let windowStart = calendar.date(byAdding: .day, value: -1, to: startOfDay),
              let windowEnd = calendar.date(byAdding: .day, value: 2, to: startOfDay) else { return false }
        let paymentIDString = id.uuidString
        var descriptor = FetchDescriptor<TransactionItem>(predicate: #Predicate { tx in
            tx.scheduledPaymentID == paymentIDString && tx.date >= windowStart && tx.date < windowEnd
        })
        descriptor.fetchLimit = 1
        do {
            return try context.fetchCount(descriptor) > 0
        } catch {
            #if DEBUG
            print("ScheduledPaymentDateCalculator: Error checking linked transaction: \(error)")
            #endif
            return false
        }
    }

    /// La fecha de inicio, si todavía se sabe cuál es. No hay campo propio: el editor guarda el primer vencimiento en
    /// `nextDueDate`, y ese valor solo se mueve al marcar una fecha pagada (`lastPaidDate`), al saltarla
    /// (`skippedDates`), al reanudar tras una pausa o al encontrar un movimiento ya enlazado. Mientras no haya pagos ni
    /// saltos, la próxima fecha ES el inicio. Una fecha vencida sin pagar no mueve `nextDueDate` (el borrador de la
    /// Bandeja no lo avanza hasta aprobarse), así que sigue saliendo: el límite solo quita lo anterior a ella.
    var knownStartDate: Date? {
        guard lastPaidDate == nil, skippedDatesRaw.isEmpty else { return nil }
        // Una serie que termina antes de su próxima fecha empezó antes de ella: ahí la próxima fecha no es el inicio.
        if let endDate, endDate < nextDueDate { return nil }
        return nextDueDate
    }
}
