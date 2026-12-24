//
//  CreditCardStatementLogic.swift
//  Yala
//
//  El estado de cuenta de una tarjeta de crédito (card nmtk, spec `tickets/done/credit-card-statement-cycle.md`): con el
//  día de corte y el día de pago, qué parte de lo que se debe ya está FACTURADA (cerró en el último corte y hay que
//  pagarla en la fecha de pago) y qué parte está POR FACTURAR (entra en el corte siguiente). Lo usan la ficha de la
//  cuenta, el aviso antes de pagar y el flujo de caja. Pura: sin SwiftData, sin `Date.now` ni `Calendar.current`.
//
//  Definiciones, fijadas en el spec para que nadie las reinvente:
//  - El último corte es el día de corte más reciente que no está en el futuro (hoy incluido).
//  - La fecha de pago es el primer día de pago POSTERIOR a ese corte: si el día de pago no es mayor que el de corte,
//    cae en el mes siguiente. Siempre antes del corte siguiente, así que hay como mucho un pago abierto.
//  - La deuda al corte es el saldo al terminar el día de corte. El límite es EXCLUSIVO (`< inicio del día siguiente`):
//    así un movimiento fechado a medianoche del día después no cae en los dos lados (la trampa del `DateInterval`
//    cerrado del `CLAUDE.md`), y uno fechado a medianoche del día de corte sí entra en el corte.
//  - El saldo inicial de una tarjeta apuntada después del corte entra en ese corte mientras su pago siga abierto: el
//    banco ya lo facturó (`Entry.isInStatement`). Con el pago ya pasado va como gastado desde el corte.
//  - Lo pagado desde el corte son las ENTRADAS a la tarjeta después del corte y hasta hoy (transferencias, ingresos,
//    devoluciones), sin los ajustes de saldo: un ajuste corrige el saldo, no paga nada.
//  - Facturado = deuda al corte − lo pagado, sin bajar de 0 y sin pasar de la deuda de hoy. Por facturar = lo que
//    falta hasta la deuda de hoy. Los dos suman la deuda de hoy: el «Por pagar» de la ficha no cambia.
//  - Días 1…28, como el día de pago de siempre: todos los meses los tienen.
//  - Una compra en cuotas (Cuotas 2.4) se factura por partes: de «Facturado» sale lo que aún no cobra en este corte, y lo
//    que no cobra ni en el siguiente va aparte, «En cuotas, por venir». Los tres siguen sumando la deuda de hoy.
//  - La hoja de la tarjeta lo enseña en tres partes (card YAL-397): «Pagas en el corte» (`billed`), «Próximo corte»
//    (`spentSinceStatement`, solo lo gastado desde el corte) y «En cuotas» (`inInstallments`: la cuota del corte
//    siguiente, `nextInstallments`, más lo que viene después). `unbilled = spentSinceStatement + nextInstallments`.
//

import Foundation

nonisolated enum CreditCardStatementLogic {

    /// Los días que se pueden elegir para el corte y para el pago.
    static let dayRange = 1...28

    /// Las antelaciones del aviso que se ofrecen (D3-A de Jürgen): el mismo día, 1, 3 o 5 días antes.
    static let reminderLeadOptions = [0, 1, 3, 5]

    /// La hora del aviso cuando el usuario no tiene puesto el resumen de pagos planificados (que trae la suya).
    static let defaultReminderHour = 9
    static let defaultReminderMinute = 0

    /// Un día válido, o `nil` si viene de fuera del rango (un dato viejo o de otro teléfono).
    static func validDay(_ day: Int?) -> Int? {
        guard let day, dayRange.contains(day) else { return nil }
        return day
    }

    /// Una antelación válida: las que no se ofrecen se leen como «el mismo día».
    static func validLead(_ days: Int) -> Int {
        reminderLeadOptions.contains(days) ? days : 0
    }

    // MARK: - El ciclo

    struct Cycle: Equatable, Sendable {
        /// Inicio del día del último corte.
        let statementDate: Date
        /// Primer instante que ya NO entra en ese corte (inicio del día siguiente).
        let statementClosesAt: Date
        /// Inicio del día en que hay que pagar lo facturado.
        let paymentDate: Date
        /// Inicio del día del corte siguiente.
        let nextStatementDate: Date
    }

    /// El ciclo vigente a `now`: el del último corte. `nil` si los días no son válidos.
    static func cycle(statementDay: Int, paymentDay: Int, now: Date, calendar: Calendar) -> Cycle? {
        guard dayRange.contains(statementDay), dayRange.contains(paymentDay) else { return nil }
        let today = calendar.startOfDay(for: now)
        let todayParts = calendar.dateComponents([.year, .month, .day], from: today)
        guard let todayDay = todayParts.day,
              let monthStart = calendar.date(from: DateComponents(year: todayParts.year, month: todayParts.month, day: 1))
        else { return nil }
        let statementMonth = todayDay >= statementDay
            ? monthStart
            : calendar.date(byAdding: .month, value: -1, to: monthStart)
        guard let statementMonth else { return nil }
        return cycle(statementMonth: statementMonth, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
    }

    /// El ciclo siguiente al vigente (su corte aún no ha llegado).
    static func nextCycle(after cycle: Cycle, statementDay: Int, paymentDay: Int, calendar: Calendar) -> Cycle? {
        shifted(cycle, by: 1, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
    }

    /// El ciclo anterior al vigente. Solo importa con el día de pago IGUAL al de corte: su pago cae el día del corte
    /// siguiente, y ese día el ciclo vigente ya es el nuevo (lo cazó la review).
    static func previousCycle(before cycle: Cycle, statementDay: Int, paymentDay: Int, calendar: Calendar) -> Cycle? {
        shifted(cycle, by: -1, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
    }

    private static func shifted(_ cycle: Cycle, by months: Int, statementDay: Int, paymentDay: Int,
                                calendar: Calendar) -> Cycle? {
        let parts = calendar.dateComponents([.year, .month], from: cycle.statementDate)
        guard let month = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: 1)),
              let target = calendar.date(byAdding: .month, value: months, to: month)
        else { return nil }
        return self.cycle(statementMonth: target, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
    }

    private static func cycle(statementMonth: Date, statementDay: Int, paymentDay: Int, calendar: Calendar) -> Cycle? {
        guard let statement = day(statementDay, inMonthOf: statementMonth, calendar: calendar),
              let closes = calendar.date(byAdding: .day, value: 1, to: statement),
              let nextMonth = calendar.date(byAdding: .month, value: 1, to: statementMonth),
              let nextStatement = day(statementDay, inMonthOf: nextMonth, calendar: calendar)
        else { return nil }
        let paymentMonth = paymentDay > statementDay ? statementMonth : nextMonth
        guard let payment = day(paymentDay, inMonthOf: paymentMonth, calendar: calendar) else { return nil }
        return Cycle(statementDate: statement, statementClosesAt: calendar.startOfDay(for: closes),
                     paymentDate: payment, nextStatementDate: nextStatement)
    }

    private static func day(_ day: Int, inMonthOf month: Date, calendar: Calendar) -> Date? {
        let parts = calendar.dateComponents([.year, .month], from: month)
        guard let date = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: day)) else { return nil }
        return calendar.startOfDay(for: date)
    }

    // MARK: - El estado de cuenta

    /// Un movimiento de la tarjeta (de UNA línea: cada divisa se factura por separado).
    struct Entry: Equatable, Sendable {
        let date: Date
        let amount: Double
        /// Saldo inicial o ajuste de saldo (`balanceAdjustmentType != nil`): cuenta en el saldo, no como pago.
        let isBalanceAdjustment: Bool
        /// Una compra en cuotas (Cuotas 2.4): la tarjeta la factura por partes, no entera en su corte.
        let installments: CompraEnCuotasLogic.Terminos?
        /// Solo en el saldo inicial y en lo pasado a cuotas de él: cuándo se apuntó la tarjeta en Yala.
        let openingRecordedAt: Date?

        init(date: Date, amount: Double, isBalanceAdjustment: Bool,
             installments: CompraEnCuotasLogic.Terminos? = nil, openingRecordedAt: Date? = nil) {
            self.date = date
            self.amount = amount
            self.isBalanceAdjustment = isBalanceAdjustment
            self.installments = installments
            self.openingRecordedAt = openingRecordedAt
        }

        /// Si entra en la deuda del corte de `cycle`. Un movimiento entra por su fecha. El saldo inicial de una tarjeta
        /// apuntada después del corte también, mientras el pago de ese corte siga abierto (su mismo día incluido): esa
        /// deuda ya venía en el estado de cuenta del banco. Con el pago ya pasado no entra: saldría «Venció» en una
        /// tarjeta recién creada.
        func isInStatement(of cycle: Cycle, calendar: Calendar) -> Bool {
            if date < cycle.statementClosesAt { return true }
            guard let openingRecordedAt else { return false }
            return calendar.startOfDay(for: max(date, openingRecordedAt)) <= cycle.paymentDate
        }
    }

    struct Statement: Equatable, Sendable {
        /// Lo que se debía al cerrar el último corte.
        let debtAtStatement: Double
        /// Lo que entró en la tarjeta después del corte y hasta hoy.
        let paidSinceStatement: Double
        /// Lo que se debe hoy (el «Por pagar» de la ficha).
        let debtToday: Double
        /// Lo que falta pagar de ese corte.
        let billed: Double
        /// Lo gastado desde el corte que aún no se ha facturado (de una compra en cuotas, solo la cuota del corte
        /// siguiente).
        let unbilled: Double
        /// «En cuotas, por venir» (Cuotas 2.4): lo que las compras en cuotas aún no facturan, ni en este corte ni en el
        /// siguiente. `billed + unbilled + upcomingInstallments` es la deuda de hoy.
        let upcomingInstallments: Double
        /// La cuota del corte siguiente de las compras en cuotas (card YAL-397). Va dentro de `unbilled`: lo que queda de
        /// `unbilled` es lo gastado desde el corte.
        let nextInstallments: Double
        /// Las compras en cuotas que siguen vivas en el pago abierto (alguna cuota en ese pago o después): las mismas que
        /// enseña la lista de cuotas de la tarjeta (`CuotasTarjetaLogic.resumen` con ese pago), para que «Compras: N» de
        /// la hoja y la lista digan lo mismo. Cuenta también una compra fechada después de hoy, como la lista.
        let installmentPurchases: Int

        init(debtAtStatement: Double, paidSinceStatement: Double, debtToday: Double, billed: Double, unbilled: Double,
             upcomingInstallments: Double = 0, nextInstallments: Double = 0, installmentPurchases: Int = 0) {
            self.debtAtStatement = debtAtStatement
            self.paidSinceStatement = paidSinceStatement
            self.debtToday = debtToday
            self.billed = billed
            self.unbilled = unbilled
            self.upcomingInstallments = upcomingInstallments
            self.nextInstallments = nextInstallments
            self.installmentPurchases = installmentPurchases
        }

        /// «Próximo corte» de la hoja: solo lo gastado desde el corte (sin la cuota del corte siguiente).
        var spentSinceStatement: Double {
            CreditCardStatementLogic.rounded(max(0, Decimal(unbilled) - Decimal(nextInstallments)))
        }

        /// «En cuotas · baja sola» de la hoja: lo que las cuotas aún no facturan, con la cuota del corte siguiente.
        var inInstallments: Double {
            CreditCardStatementLogic.rounded(Decimal(nextInstallments) + Decimal(upcomingInstallments))
        }
    }

    static func statement(entries: [Entry], cycle: Cycle, now: Date, calendar: Calendar) -> Statement {
        let startOfTomorrow = calendar.dateInterval(of: .day, for: now)?.end
            ?? calendar.startOfDay(for: now).addingTimeInterval(86_400)
        var atStatement = Decimal(0)
        var today = Decimal(0)
        var paid = Decimal(0)
        // Cuotas 2.4: lo que una compra en cuotas aún no factura en ESTE corte (sale de «Facturado») y lo que no factura
        // ni en el siguiente («En cuotas, por venir»). En capital: es lo que la deuda de Yala refleja.
        var deferredAtStatement = Decimal(0)
        var upcoming = Decimal(0)
        // La cuota del corte siguiente (card YAL-397): lo que se factura entre el pago abierto y el siguiente.
        var nextRaw = Decimal(0)
        // «Compras: N»: vivas en el pago abierto, con cualquier fecha (la lista no filtra por fecha).
        let previousPayment = calendar.date(byAdding: .month, value: -1, to: cycle.paymentDate) ?? cycle.paymentDate
        let purchases = entries.filter { entry in
            guard let terms = entry.installments, entry.amount < 0 else { return false }
            return CompraEnCuotasLogic.capitalPorFacturar(terms, despuesDelPagoDe: previousPayment, calendar: calendar) > 0
        }.count
        let nextPayment = calendar.date(byAdding: .month, value: 1, to: cycle.paymentDate) ?? cycle.paymentDate
        for entry in entries where entry.date < startOfTomorrow {
            let amount = Decimal(entry.amount)
            let inStatement = entry.isInStatement(of: cycle, calendar: calendar)
            today += amount
            if inStatement {
                atStatement += amount
            } else if entry.amount > 0 && !entry.isBalanceAdjustment {
                paid += amount
            }
            if let terms = entry.installments, entry.amount < 0 {
                let afterThis = Decimal(CompraEnCuotasLogic.capitalPorFacturar(
                    terms, despuesDelPagoDe: cycle.paymentDate, calendar: calendar))
                let afterNext = Decimal(CompraEnCuotasLogic.capitalPorFacturar(
                    terms, despuesDelPagoDe: nextPayment, calendar: calendar))
                if inStatement {
                    deferredAtStatement += afterThis
                }
                upcoming += afterNext
                nextRaw += max(0, afterThis - afterNext)
            }
        }
        let debtAtStatement = max(0, -atStatement)
        let debtToday = max(0, -today)
        let billed = min(debtToday, max(0, debtAtStatement - deferredAtStatement - paid))
        let upcomingInstallments = min(max(0, debtToday - billed), upcoming)
        let unbilled = max(0, debtToday - billed - upcomingInstallments)
        // Un pago de más baja primero lo gastado desde el corte: la cuota del corte siguiente se queda con lo que quepa.
        let nextInstallments = min(unbilled, nextRaw)
        return Statement(
            debtAtStatement: rounded(debtAtStatement), paidSinceStatement: rounded(paid), debtToday: rounded(debtToday),
            billed: rounded(billed), unbilled: rounded(unbilled), upcomingInstallments: rounded(upcomingInstallments),
            nextInstallments: rounded(nextInstallments), installmentPurchases: purchases)
    }

    fileprivate static func rounded(_ value: Decimal) -> Double {
        var input = value
        var output = Decimal()
        // 3 decimales: limpia el ruido de pasar `Double` a `Decimal` sin recortar las divisas de 3 (KWD, BHD…).
        NSDecimalRound(&output, &input, 3, .plain)
        return (output as NSDecimalNumber).doubleValue
    }

    // MARK: - Qué dice la línea de «Facturado»

    enum BilledStatus: Equatable, Sendable {
        /// Queda algo por pagar y la fecha de pago es hoy o después.
        case payBy(Date)
        /// Queda algo por pagar y la fecha de pago ya pasó.
        case overdue(Date)
        /// No queda nada de ese corte.
        case settled
    }

    static func billedStatus(billed: Double, cycle: Cycle, now: Date, calendar: Calendar) -> BilledStatus {
        guard billed > 0 else { return .settled }
        return cycle.paymentDate >= calendar.startOfDay(for: now) ? .payBy(cycle.paymentDate) : .overdue(cycle.paymentDate)
    }

    // MARK: - El aviso antes de pagar

    /// Un importe de una línea de la tarjeta, en su divisa.
    struct LineAmount: Equatable, Sendable {
        let amount: Double
        let currencyCode: String
    }

    /// Un aviso que hay que dejar programado.
    struct Reminder: Equatable, Sendable {
        /// Día del aviso (inicio del día), y su clave `yyyyMMdd` para el identificador y el dedup.
        let day: Date
        let fireDate: Date
        /// La fecha de pago a la que avisa.
        let paymentDate: Date
        /// `nil` = el corte de ese pago aún no ha cerrado (o la tarjeta no tiene día de corte): el aviso va sin importe.
        let amounts: [LineAmount]?
        /// Días entre el aviso y el pago (0 = el mismo día).
        let leadDays: Int
    }

    /// Los avisos pendientes de una tarjeta, en orden: como mucho el del pago abierto y el del siguiente. Incluye uno de
    /// HOY cuya hora ya pasó (`fireDate <= now`): quien programa decide si lo manda ya o ya salió.
    ///
    /// - `billed`: lo facturado de un ciclo ya cerrado, por línea. Solo se llama con ciclos cuyo corte cerró. Un aviso
    ///   cuyas líneas están todas en 0 no se programa: ya está pagado (o no hubo gasto).
    /// - Sin día de corte el aviso solo puede ser el mismo día del pago y va sin importe (spec).
    static func reminders(
        statementDay: Int?,
        paymentDay: Int,
        leadDays: Int,
        hour: Int,
        minute: Int,
        now: Date,
        calendar: Calendar,
        billed: (Cycle) -> [LineAmount]
    ) -> [Reminder] {
        guard dayRange.contains(paymentDay) else { return [] }
        let today = calendar.startOfDay(for: now)
        var result: [Reminder] = []

        func reminder(payment: Date, lead: Int, amounts: [LineAmount]?) -> Reminder? {
            guard let day = calendar.date(byAdding: .day, value: -lead, to: payment),
                  let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            else { return nil }
            guard calendar.startOfDay(for: day) >= today else { return nil }
            return Reminder(day: calendar.startOfDay(for: day), fireDate: fire, paymentDate: payment,
                            amounts: amounts, leadDays: lead)
        }

        guard let statementDay = validDay(statementDay) else {
            // Sin corte: el día de pago de este mes y el del siguiente, el mismo día y sin importe.
            let parts = calendar.dateComponents([.year, .month], from: today)
            guard let monthStart = calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: 1)) else { return [] }
            for offset in 0...1 {
                guard let month = calendar.date(byAdding: .month, value: offset, to: monthStart),
                      let payment = day(paymentDay, inMonthOf: month, calendar: calendar),
                      let item = reminder(payment: payment, lead: 0, amounts: nil)
                else { continue }
                result.append(item)
            }
            return result
        }

        let lead = validLead(leadDays)
        guard let current = cycle(statementDay: statementDay, paymentDay: paymentDay, now: now, calendar: calendar) else { return [] }
        let next = nextCycle(after: current, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
        let previous = previousCycle(before: current, statementDay: statementDay, paymentDay: paymentDay, calendar: calendar)
        // El anterior solo si su pago aún no ha pasado (pago = corte); en los demás casos ya pasó y `reminder` lo descarta.
        for candidate in [previous, current, next].compactMap({ $0 }) {
            let closed = candidate.statementClosesAt <= now
            var amounts: [LineAmount]?
            if closed {
                let lines = billed(candidate).filter { $0.amount > 0 }
                guard !lines.isEmpty else { continue }
                amounts = lines
            }
            if let item = reminder(payment: candidate.paymentDate, lead: lead, amounts: amounts) {
                result.append(item)
            }
        }
        return result
    }

    /// `yyyyMMdd` en el calendario dado: la clave del aviso de ese día.
    static func dayKey(_ day: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d%02d%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
