//
//  ScheduledDraftOccurrenceLogic.swift
//  Yala
//
//  Qué ocurrencia de un pago programado tiene retenida un borrador de la Bandeja, y qué le pasa a esa
//  ocurrencia cuando el borrador se descarta, vuelve a pendientes o se aprueba. Lógica pura: la usan
//  `DraftService` (descartar, devolver) y `ScheduledPaymentDraftService` (aprobar, barrido de duplicados).
//
//  Ticket `inbox-dismiss-x-does-not-delete-the-draft-for-good`: descartar el borrador de un pago
//  programado personal no saltaba su ocurrencia y `processDuePayments` lo volvía a crear en cada arranque
//  o vuelta a primer plano.
//

import Foundation

enum ScheduledDraftOccurrenceLogic {

    /// Lo que la lógica necesita de un `ScheduledPayment`. Sin `@Model` para poder probarla sin contexto.
    struct Schedule: Equatable {
        let isRecurring: Bool
        let recurrenceType: String
        let recurrenceInterval: Int
        let dayOfMonth: Int?
        let nextDueDate: Date
        let lastPaidDate: Date?
        /// Día del pago anual (el 29 de febrero), para volver a él al retroceder como el avance (lote P1).
        var yearlyDay: Int? = nil
        /// Días elegidos de un pago semanal («2,5» = lunes y jueves; domingo es 1), como en `ScheduledPayment`.
        var selectedWeekdays: String? = nil
    }

    /// Los orígenes cuyo borrador retiene una ocurrencia de un pago programado.
    static func holdsAnOccurrence(_ sourceType: DraftSourceType) -> Bool {
        sourceType == .scheduledPayment || sourceType == .subscription || sourceType == .groupScheduledExpense
    }

    /// La ocurrencia que retiene un borrador con fecha `draftDate`.
    ///
    /// `processDuePayments` crea el borrador con la fecha de `nextDueDate` y no mueve esa fecha hasta aprobar,
    /// así que un borrador pendiente retiene la próxima fecha del pago (lo mismo que asume `hasExistingDraft`:
    /// un pendiente cubre la próxima ocurrencia). La excepción es el borrador de una ocurrencia que la próxima
    /// fecha ya dejó atrás —volvió a pendientes desde Archivados, o lo creó otro dispositivo antes de saber
    /// que se saltó—: ese retiene la suya. La fecha del borrador solo se usa si cae EXACTAMENTE en el
    /// calendario del pago, porque la persona puede haberla editado y el adelanto (`createAdvancedDraft`) va
    /// fechado hoy.
    static func heldOccurrence(draftDate: Date, schedule: Schedule, calendar: Calendar = .current) -> Date {
        let draftDay = calendar.startOfDay(for: draftDate)
        let pointer = calendar.startOfDay(for: schedule.nextDueDate)
        if draftDay < pointer, isOccurrence(draftDay, before: pointer, schedule: schedule, calendar: calendar) {
            return draftDay
        }
        return pointer
    }

    /// La ocurrencia que hay que SALTAR al descartar (rechazar o borrar) un borrador PENDIENTE, o `nil` si no
    /// hay que saltar nada: el borrador es un duplicado de una ocurrencia que ya se pagó.
    static func occurrenceToSkipOnDismiss(
        draftDate: Date, schedule: Schedule, calendar: Calendar = .current
    ) -> Date? {
        let held = heldOccurrence(draftDate: draftDate, schedule: schedule, calendar: calendar)
        let pointer = calendar.startOfDay(for: schedule.nextDueDate)
        if held < pointer, let lastPaid = schedule.lastPaidDate, calendar.startOfDay(for: lastPaid) >= held {
            return nil
        }
        return held
    }

    /// Si un borrador PENDIENTE se retira al resolver a mano la ocurrencia `occurrence` del pago: asociarle un registro
    /// («Ya lo pagué» desde el pago o desde la Bandeja) o saltarla. Solo el que retiene ESA ocurrencia; los de otras
    /// fechas siguen pendientes (lote E de hallazgos 2.3.1: se retiraban todos los del pago, y «Deshacer» el salto solo
    /// devolvía el suyo). `schedule` es el calendario de ANTES de avanzar la próxima fecha, y `isAccountedFor` dice si una
    /// ocurrencia ya estaba saltada ANTES de este gesto.
    ///
    /// Se retira el pendiente fechado ESE día (desde la Bandeja la hoja se abre con la fecha del propio pendiente, también
    /// si la persona la editó) y el que retiene esa ocurrencia. La fecha que llega no se reinterpreta: con un pago de
    /// lunes y jueves, leer un jueves como la próxima fecha retiraba el pendiente del lunes (revisor con checklist,
    /// ronda 2). Un pendiente fechado en una ocurrencia anterior ya cubierta (pagada ese día o saltada) es un adelanto de
    /// la próxima fecha, como en `approvalAdvancesPointer`. `draftDate` es la que dice qué ocurrencia es
    /// (`InboxDraft.scheduledOccurrenceDate`): un pendiente unido a un cargo lleva además la del banco, que aquí no cuenta.
    static func retiresOnResolving(
        draftDate: Date, occurrence: Date, schedule: Schedule,
        isAccountedFor: (Date) -> Bool = { _ in false }, calendar: Calendar = .current
    ) -> Bool {
        let target = calendar.startOfDay(for: occurrence)
        if calendar.startOfDay(for: draftDate) == target { return true }
        return resolvedHeldOccurrence(draftDate: draftDate, schedule: schedule, isAccountedFor: isAccountedFor,
                                      calendar: calendar) == target
    }

    /// `heldOccurrence`, salvo que la ocurrencia retenida ya estuviera cubierta: entonces el pendiente es un adelanto de
    /// la próxima fecha.
    private static func resolvedHeldOccurrence(
        draftDate: Date, schedule: Schedule, isAccountedFor: (Date) -> Bool, calendar: Calendar
    ) -> Date {
        let held = heldOccurrence(draftDate: draftDate, schedule: schedule, calendar: calendar)
        let pointer = calendar.startOfDay(for: schedule.nextDueDate)
        guard held < pointer else { return held }
        let paidThatDay = schedule.lastPaidDate.map { calendar.isDate($0, inSameDayAs: held) } ?? false
        return paidThatDay || isAccountedFor(held) ? pointer : held
    }

    /// La ocurrencia que hay que DESHACER del salto al devolver un borrador a pendientes, o `nil`.
    static func occurrenceToRestoreOnReturn(
        draftDate: Date, schedule: Schedule, isSkipped: (Date) -> Bool, calendar: Calendar = .current
    ) -> Date? {
        let held = heldOccurrence(draftDate: draftDate, schedule: schedule, calendar: calendar)
        return isSkipped(held) ? held : nil
    }

    /// Si un borrador PENDIENTE pertenece a una ocurrencia que la persona ya descartó (saltada), y por tanto
    /// es un duplicado que otro dispositivo creó antes de enterarse. Lo usa el barrido de `processDuePayments`.
    static func belongsToADismissedOccurrence(
        draftDate: Date, schedule: Schedule, isSkipped: (Date) -> Bool, calendar: Calendar = .current
    ) -> Bool {
        isSkipped(heldOccurrence(draftDate: draftDate, schedule: schedule, calendar: calendar))
    }

    /// Si aprobar el borrador tiene que AVANZAR la próxima fecha del pago.
    ///
    /// No avanza cuando el borrador es de una ocurrencia que la próxima fecha ya dejó atrás sin que nada la
    /// cubriera: se rechazó, la app pasó de largo y volvió a pendientes desde Archivados. Avanzar ahí se comería la
    /// ocurrencia siguiente. Sí avanza el borrador de la próxima fecha y el adelanto, también el fechado el día de
    /// una ocurrencia que ya está cubierta (`isAccountedFor`: saltada o con una transacción enlazada) o pagada ese
    /// día: es el pago adelantado de la siguiente.
    static func approvalAdvancesPointer(
        draftDate: Date, schedule: Schedule, isAccountedFor: (Date) -> Bool, calendar: Calendar = .current
    ) -> Bool {
        let draftDay = calendar.startOfDay(for: draftDate)
        let pointer = calendar.startOfDay(for: schedule.nextDueDate)
        guard draftDay < pointer,
              isOccurrence(draftDay, before: pointer, schedule: schedule, calendar: calendar) else { return true }
        if isAccountedFor(draftDay) { return true }
        if let lastPaid = schedule.lastPaidDate, calendar.isDate(lastPaid, inSameDayAs: draftDay) { return true }
        return false
    }

    // MARK: - Borradores idénticos de la misma ocurrencia

    /// Lo que hace que dos borradores pendientes sean el MISMO: mismo pago, origen y ocurrencia, y el mismo contenido
    /// (día, importe, nota, cuenta, subcategoría, etiquetas, evidencia, grupo). Los que crea cada dispositivo para el
    /// mismo vencimiento salen iguales campo por campo; uno que la persona editó deja de serlo y no se funde.
    struct DuplicateKey: Hashable {
        let paymentID: String
        let sourceTypeRaw: String
        let occurrence: Date
        let day: Date
        let amount: Double?
        let note: String
        let accountID: UUID?
        let subcategoryID: UUID?
        let tagIDs: String
        let evidence: String?
        let groupZoneID: String?
    }

    /// Un borrador candidato al barrido: su clave, su `createdAt` (viaja igual a todos los dispositivos) y un índice
    /// para devolverlo.
    struct DuplicateCandidate {
        let key: DuplicateKey
        let createdAt: Date
        let index: Int
    }

    /// Los borradores que sobran: en cada grupo de idénticos se queda el de menor `createdAt`, la MISMA regla en todos
    /// los dispositivos, para que entre los dos no borren uno cada uno y se queden sin ninguno (regla «Fundir duplicados
    /// que llegan de dos dispositivos»). Si los dos más antiguos están a menos de `tieTolerance` (iCloud redondea las
    /// fechas), no se sabe cuál elegiría el otro dispositivo y el grupo no se toca.
    static func duplicatesToRemove(
        _ candidates: [DuplicateCandidate], tieTolerance: TimeInterval = 0.001
    ) -> [Int] {
        var losers: [Int] = []
        for group in Dictionary(grouping: candidates, by: \.key).values where group.count > 1 {
            let sorted = group.sorted { $0.createdAt < $1.createdAt }
            guard sorted[1].createdAt.timeIntervalSince(sorted[0].createdAt) >= tieTolerance else { continue }
            losers.append(contentsOf: sorted.dropFirst().map(\.index))
        }
        return losers.sorted()
    }

    // MARK: - Calendario del pago

    /// Si `day` es una ocurrencia del pago anterior a `pointer`. Recorre hacia atrás desde la próxima fecha
    /// con el MISMO paso que `ScheduledPaymentDraftService.advanceToNextDueDate` (y no con
    /// `ScheduledPaymentDateCalculator`, que filtra por `createdAt`: un pago dado de alta con fecha pasada perdería su
    /// primera ocurrencia).
    ///
    /// Un pago semanal de VARIOS días es la excepción: retroceder de semana en semana desde la próxima fecha solo pasa por
    /// su día de la semana, y el jueves atrasado de un pago de lunes y jueves se leía como la próxima fecha (hallazgo de
    /// 2.3.1). Ahí manda la regla de `ScheduledPaymentDateCalculator.weeklyDates`: uno de los días elegidos, en una semana
    /// que toca contando desde la de la próxima fecha. Con un solo día elegido, el paso de siempre.
    static func isOccurrence(
        _ day: Date, before pointer: Date, schedule: Schedule, calendar: Calendar = .current,
        firstWeekday: Int = userConfiguredCalendar().firstWeekday
    ) -> Bool {
        guard schedule.isRecurring else { return false }
        let target = calendar.startOfDay(for: day)
        if schedule.recurrenceType == RecurrenceType.weekly.rawValue {
            let weekdays = ScheduledPaymentDateCalculator.parseWeekdays(schedule.selectedWeekdays)
            if weekdays.count > 1 {
                return isMultiWeekdayOccurrence(
                    target, before: calendar.startOfDay(for: pointer), weekdays: weekdays,
                    interval: max(1, schedule.recurrenceInterval), calendar: calendar, firstWeekday: firstWeekday)
            }
        }
        var current = calendar.startOfDay(for: pointer)
        let targetDay = schedule.dayOfMonth ?? calendar.component(.day, from: current)
        var steps = 0
        while current > target, steps < 2000 {
            guard let previous = retreat(current, schedule: schedule, monthlyDay: targetDay, calendar: calendar),
                  previous < current else { return false }
            current = previous
            steps += 1
        }
        return current == target
    }

    /// La regla de `ScheduledPaymentDateCalculator.weeklyDates` para un día anterior a la próxima fecha.
    private static func isMultiWeekdayOccurrence(
        _ target: Date, before pointer: Date, weekdays: Set<Int>, interval: Int, calendar: Calendar, firstWeekday: Int
    ) -> Bool {
        guard target < pointer, weekdays.contains(calendar.component(.weekday, from: target)) else { return false }
        guard interval > 1 else { return true }
        guard let pointerWeek = ScheduledPaymentDateCalculator.weekStart(of: pointer, firstWeekday: firstWeekday, calendar: calendar),
              let targetWeek = ScheduledPaymentDateCalculator.weekStart(of: target, firstWeekday: firstWeekday, calendar: calendar)
        else { return false }
        let days = calendar.dateComponents([.day], from: pointerWeek, to: targetWeek).day ?? 0
        return (days / 7) % interval == 0
    }

    private static func retreat(_ date: Date, schedule: Schedule, monthlyDay: Int, calendar: Calendar) -> Date? {
        guard let type = RecurrenceType(rawValue: schedule.recurrenceType) else { return nil }
        let interval = max(1, schedule.recurrenceInterval)
        switch type {
        case .daily:
            return calendar.date(byAdding: .day, value: -interval, to: date)
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: -interval, to: date)
        case .monthly:
            guard let shifted = calendar.date(byAdding: .month, value: -interval, to: date) else { return nil }
            let maxDay = calendar.range(of: .day, in: .month, for: shifted)?.count ?? 28
            var components = calendar.dateComponents([.year, .month], from: shifted)
            components.day = min(monthlyDay, maxDay)
            return calendar.date(from: components).map { calendar.startOfDay(for: $0) }
        case .yearly:
            guard let shifted = calendar.date(byAdding: .year, value: -interval, to: date) else { return nil }
            let targetDay = schedule.yearlyDay ?? calendar.component(.day, from: date)
            return ScheduledPaymentDateCalculator.yearlyDate(
                year: calendar.component(.year, from: shifted),
                month: calendar.component(.month, from: shifted),
                day: targetDay,
                calendar: calendar
            ) ?? shifted
        }
    }
}

extension InboxDraft {
    /// La fecha con la que este borrador dice QUÉ ocurrencia de su pago es. Al unirse a un cargo del banco el borrador toma la
    /// fecha del cargo, que no es una fecha del pago: la suya es la de antes de unir (YAL-705, YAL-748). La leen aprobar,
    /// descartar, devolver a pendientes y los barridos: con `date` a secas, un atrasado ya unido se leía como la próxima
    /// fecha y se la llevaba.
    var scheduledOccurrenceDate: Date {
        if case .record(let record) = InboxJoinRecord.read(joinRecordRaw), record.holderIsPlanned,
           let planned = record.holderBefore.date {
            return planned
        }
        return effectiveDate
    }

    /// Fija la ocurrencia de este borrador al descartarlo. En uno unido va en lo de antes de unir, y conserva la fecha del
    /// cargo; en los demás es su fecha.
    func setScheduledOccurrenceDate(_ occurrence: Date) {
        guard case .record(var record) = InboxJoinRecord.read(joinRecordRaw), record.holderIsPlanned else {
            date = occurrence
            return
        }
        record.holderBefore.date = occurrence
        // Sin poder escribirlo se queda como estaba: el registro guarda lo que «Separar» devuelve.
        if let raw = record.encoded() { joinRecordRaw = raw }
    }
}

extension ScheduledPayment {
    /// El calendario del pago tal como lo lee `ScheduledDraftOccurrenceLogic`.
    var occurrenceSchedule: ScheduledDraftOccurrenceLogic.Schedule {
        ScheduledDraftOccurrenceLogic.Schedule(
            isRecurring: isRecurring,
            recurrenceType: recurrenceType,
            recurrenceInterval: recurrenceInterval,
            dayOfMonth: dayOfMonth,
            nextDueDate: nextDueDate,
            lastPaidDate: lastPaidDate,
            yearlyDay: yearlyDay,
            selectedWeekdays: selectedWeekdays
        )
    }
}
