//
//  ScheduledPaymentStatusViews.swift
//  Yala
//
//  Piezas compartidas de Pagos planificados (auditoría UX 2.2, lote 10): la píldora de estado de una fecha (lista,
//  línea de tiempo y detalle) y la leyenda del calendario. Un color, un significado: índigo relleno = pagado, rosa
//  relleno = vencido, rosa suave = hoy, índigo suave = próximo, gris = saltado o pausado.
//

import SwiftUI

extension ScheduledPayment {
    /// Terminado: una sola vez ya pagado, o pasó su fecha de fin. No se puede reanudar.
    var isScheduleFinished: Bool {
        ScheduledPaymentListLogic.isFinished(
            isActive: isActive, isRecurring: isRecurring, lastPaidDate: lastPaidDate,
            nextDueDate: nextDueDate, endDate: endDate
        )
    }

    /// Pausado por la persona (L10-7).
    var isPausedByUser: Bool { !isActive && !isScheduleFinished }

    var isIncome: Bool { transactionType == "income" }
}

extension ScheduledPaymentSummary {
    /// El estado de esta fecha. Un pago de una sola vez ya terminado cuenta como pagado aunque su registro caiga en
    /// otro mes.
    var rowState: ScheduledPaymentRowState {
        ScheduledPaymentListLogic.rowState(
            isPaid: isPaidForMonth || (payment.isScheduleFinished && !payment.isRecurring),
            isSkipped: isSkippedForMonth,
            isPaused: payment.isPausedByUser,
            daysUntilDue: daysUntilDue
        )
    }

    /// El importe es una estimación: el pago es de monto variable y todavía no hay un registro con lo que costó. Es lo que
    /// enciende «≈» en su fila y en cada total que lo suma (YAL-773).
    var isAmountEstimate: Bool { paidAmount == nil && payment.isVariableAmount }
}

/// La píldora rellena con el estado de una fecha.
struct ScheduledPaymentStatusPill: View {
    let state: ScheduledPaymentRowState
    var isIncome: Bool = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Text(Self.text(for: state, isIncome: isIncome))
            .font(DS.Typography.badgeLabel)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(fill))
            .accessibilityIdentifier("scheduled_status_pill")
    }

    static func text(for state: ScheduledPaymentRowState, isIncome: Bool) -> String {
        switch state {
        case .overdue: return L10n.UXL10.stateOverdue
        case .dueToday: return L10n.UXL10.stateToday
        case .dueTomorrow: return L10n.UXL10.stateTomorrow
        case .dueInDays(let days): return L10n.UXL10.stateInDays(days)
        case .paid: return isIncome ? L10n.UXL10.stateReceived : L10n.UXL10.statePaid
        case .skipped: return L10n.UXL10.stateSkipped
        case .paused: return L10n.UXL10.statePaused
        }
    }

    private var fill: Color {
        switch state {
        case .overdue: return Color.hotPink
        case .dueToday: return Color.hotPink.opacity(0.18)
        case .dueTomorrow, .dueInDays: return theme.accent.opacity(0.18)
        case .paid: return theme.accent
        case .skipped, .paused: return Color(.tertiarySystemFill)
        }
    }

    private var foreground: Color {
        switch state {
        case .overdue: return .white
        case .paid: return theme.onAccent  // sobre el relleno del acento (card lbcr)
        case .dueToday, .dueTomorrow, .dueInDays: return .primary
        case .skipped, .paused: return .secondary
        }
    }
}

/// El color de un punto del calendario (L10-3).
extension ScheduledPaymentDotStatus {
    func color(accent: Color) -> Color {
        switch self {
        case .paid: return accent
        case .overdue: return Color.hotPink
        case .pending: return Color.secondary.opacity(0.45)
        }
    }
}

// MARK: - Calendario, opción A (Jürgen, 29-nov-2026)

/// Lo que decide el calendario de Pagos planificados en su opción A: el mosaico de logos de una celda, la marca de estado
/// del día, los totales del mes en tres cápsulas y el total del día elegido. Sin vistas, para probarlo solo.
enum ScheduledPaymentCalendarLogic {

    /// Cómo se reparten los logos de un día en su celda.
    struct Mosaic: Equatable {
        /// Logos que se pintan.
        let logos: Int
        /// Pagos que no caben y van como «+N» en el cuarto hueco (0 = no hay «+N»).
        let overflow: Int
        /// Diámetro de cada logo.
        let diameter: CGFloat
        /// `true` = rejilla 2×2; `false` = un solo logo centrado.
        let isGrid: Bool
    }

    static let singleLogoDiameter: CGFloat = 26
    static let gridLogoDiameter: CGFloat = 20

    /// Un pago: un logo de 26 pt. De 2 a 4: mosaico 2×2 de 20 pt. Con 5 o más: tres logos y «+N» en el cuarto hueco.
    static func mosaic(count: Int) -> Mosaic? {
        switch count {
        case ..<1: return nil
        case 1: return Mosaic(logos: 1, overflow: 0, diameter: singleLogoDiameter, isGrid: false)
        case 2...4: return Mosaic(logos: count, overflow: 0, diameter: gridLogoDiameter, isGrid: true)
        default: return Mosaic(logos: 3, overflow: count - 3, diameter: gridLogoDiameter, isGrid: true)
        }
    }

    /// La marca de estado de un día, arriba a la derecha de la celda.
    enum DayMark: Equatable {
        case overdue
        case allPaid
    }

    /// Primero vencido (basta uno); luego todo pagado (todos lo están). Si hay algo pendiente y nada vencido, sin marca.
    static func dayMark(_ statuses: [ScheduledPaymentDotStatus]) -> DayMark? {
        guard !statuses.isEmpty else { return nil }
        if statuses.contains(.overdue) { return .overdue }
        if statuses.allSatisfy({ $0 == .paid }) { return .allPaid }
        return nil
    }

    /// Lo que cuenta de una fecha del mes para las cápsulas.
    struct MonthItem {
        let amount: Double
        let currencyCode: String
        let isIncome: Bool
        let isActive: Bool
        let isPaid: Bool
        let isSkipped: Bool
        let isOverdue: Bool
        /// El importe es una estimación (`ScheduledPaymentSummary.isAmountEstimate`).
        var isEstimate = false

        /// Entra en los totales del mes: sin ingresos ni fechas saltadas; lo pendiente, solo si el pago está activo.
        var counts: Bool { !isSkipped && !isIncome && (isPaid || isActive) }
    }

    struct MonthTotals: Equatable {
        let paid: Double
        let toPay: Double
        let overdue: Double
    }

    /// Una suma con la parte que salió de una tasa aproximada: lleva «≈» cuando esa parte pesa (`ApproximateMarkThreshold`,
    /// el 5 % de toda la app). Cada total mide lo suyo, así que el de dos partes se suma, no se deduce de sus marcas.
    struct RatedSum: Equatable {
        private(set) var total = 0.0
        private(set) var approximate = 0.0

        mutating func add(_ value: Double, isApproximate: Bool) {
            total += value
            if isApproximate { approximate += abs(value) }
        }

        static func + (lhs: Self, rhs: Self) -> Self {
            var sum = lhs
            sum.total += rhs.total
            sum.approximate += rhs.approximate
            return sum
        }

        var isApproximate: Bool { ApproximateMarkThreshold.marks(approximate: approximate, total: total) }
    }

    struct RatedMonthTotals: Equatable {
        var paid = RatedSum()
        var toPay = RatedSum()
        var overdue = RatedSum()
    }

    /// Las tres cápsulas del mes, con la regla de la cabecera (`ScheduledPaymentsViewModel.monthlyTotalPaid`/`Pending`):
    /// sin ingresos ni fechas saltadas; lo pagado cuenta siempre, lo pendiente solo si el pago está activo. «Por pagar» es
    /// lo pendiente que aún no venció; lo vencido va aparte. `convert` pasa un importe a la divisa de las cápsulas.
    static func monthTotals(_ items: [MonthItem], convert: (Double, String) -> Double) -> MonthTotals {
        let rated = ratedMonthTotals(items) { (convert($0, $1), false) }
        return MonthTotals(paid: rated.paid.total, toPay: rated.toPay.total, overdue: rated.overdue.total)
    }

    /// Las mismas cápsulas sabiendo qué importes se convirtieron con una tasa aproximada.
    static func ratedMonthTotals(
        _ items: [MonthItem], convert: (Double, String) -> (value: Double, isApproximate: Bool)
    ) -> RatedMonthTotals {
        var totals = RatedMonthTotals()
        for item in items {
            guard item.counts else { continue }
            let converted = convert(abs(item.amount), item.currencyCode)
            if item.isPaid {
                totals.paid.add(converted.value, isApproximate: converted.isApproximate)
            } else if item.isOverdue {
                totals.overdue.add(converted.value, isApproximate: converted.isApproximate)
            } else {
                totals.toPay.add(converted.value, isApproximate: converted.isApproximate)
            }
        }
        return totals
    }

    /// Qué totales del mes suman algún monto estimado y llevan «≈»: los de las tres cápsulas y los de la cabecera.
    struct MonthEstimates: Equatable {
        var paid = false
        var toPay = false
        var overdue = false

        /// «Te falta pagar» suma lo que está por pagar y lo vencido.
        var pending: Bool { toPay || overdue }
        /// «Pagaste X de Y»: Y suma lo pagado y lo que falta.
        var total: Bool { paid || pending }
    }

    static func monthEstimates(_ items: [MonthItem]) -> MonthEstimates {
        let estimated = items.filter { $0.counts && $0.isEstimate && $0.amount != 0 }
        return MonthEstimates(
            paid: estimated.contains { $0.isPaid },
            toPay: estimated.contains { !$0.isPaid && !$0.isOverdue },
            overdue: estimated.contains { !$0.isPaid && $0.isOverdue }
        )
    }

    /// El total del día elegido, una cifra por divisa y en el orden en que aparecen: no se convierte, para que la cabecera
    /// diga lo mismo que las filas de debajo.
    static func dayTotals(_ amounts: [(amount: Double, currencyCode: String)]) -> [(value: Double, currencyCode: String)] {
        var order: [String] = []
        var sums: [String: Double] = [:]
        for entry in amounts {
            if sums[entry.currencyCode] == nil { order.append(entry.currencyCode) }
            sums[entry.currencyCode, default: 0] += abs(entry.amount)
        }
        return order.map { ($0, sums[$0] ?? 0) }.map { (value: $0.1, currencyCode: $0.0) }
    }
}

/// La marca de estado de un día del calendario, con forma además de color: ✓ todo pagado, ! algo vencido.
struct ScheduledPaymentCalendarDayMarkView: View {
    let mark: ScheduledPaymentCalendarLogic.DayMark

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Image(systemName: mark == .overdue ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
            .font(.system(size: 13, weight: .bold)) // A11Y-DT: marca de la celda del calendario, tamaño fijo como el mosaico
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, mark == .overdue ? Color.hotPink : theme.accent)
            .accessibilityHidden(true)
    }
}

/// La leyenda de una línea bajo el calendario, con las mismas marcas que las celdas.
struct ScheduledPaymentCalendarLegend: View {
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        HStack(spacing: DS.Spacing.lg) {
            item(Image(systemName: "checkmark.circle.fill"), L10n.UXL10.statePaid, primary: .white, secondary: theme.accent)
            item(Image(systemName: "exclamationmark.circle.fill"), L10n.UXL10.stateOverdue, primary: .white, secondary: Color.hotPink)
            item(Image(systemName: "circle"), L10n.UXL10.statePending, primary: .secondary, secondary: .secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scheduled_calendar_legend")
    }

    private func item(_ image: Image, _ label: String, primary: Color, secondary: Color) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            image
                .font(DS.Typography.captionSmall)
                .symbolRenderingMode(.palette)
                .foregroundStyle(primary, secondary)
                .accessibilityHidden(true)
            Text(label)
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
        }
    }
}
