//
//  ScheduledPaymentsWidget.swift
//  Yala
//
//  Widget displaying upcoming scheduled payments in PanelView.
//  - small: KPI block + ring (% paid) + filter selector.
//  - medium: list of upcoming payments + filter selector in header.
//  Reads from PanelScheduledPaymentsData (pre-computed in PanelViewModel) —
//  zero iteration over @Observable models in body.
//

import SwiftUI

struct ScheduledPaymentsWidget: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`).
    @Environment(\.amountsHidden) private var amountsHidden

    let data: PanelScheduledPaymentsData
    let currencyCode: String

    /// PP2-06b: tamaño del card. `.small` muestra KPI + ring; `.medium` lista de próximos pagos.
    var size: WidgetSize = .medium

    /// Filter state (all/recurring/subscriptions)
    @Binding var filter: ScheduledPaymentsWidgetFilter

    /// Callback when user taps to show more
    var onShowMore: (() -> Void)?

    /// Slot pedagógico opcional inyectado en el header (Panel Polish #2).
    var headerInfoButton: AnyView? = nil

    @Namespace private var filterNamespace

    var body: some View {
        Group {
            if size == .small {
                smallCardContent
            } else {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    headerSection
                    listContent
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panelCard(small: size == .small)
        // Como mínimo el alto de la pareja, y lo que le dé la fila del par si su pareja crece (texto grande): con el alto
        // fijo, Presupuestos crecía a su lado y el par quedaba desparejo.
        .frame(minHeight: size == .small ? WidgetSize.smallHeight : nil)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel_scheduled_card")
    }

    // MARK: - Small Layout (PP2-06b)

    private var smallCardContent: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            PanelSmallWidgetHeader(
                title: smallDynamicTitle,
                accessibilityLabel: L10n.Panel.seeMoreHintScheduled,
                action: onShowMore,
                headerInfoButton: headerInfoButton
            )

            if data.activeCount == 0 {
                smallEmptyState
            } else if data.monthlyTotal == 0 {
                // Nada que pagar este mes: el próximo pago, aunque caiga el mes que viene (opción 1 de Jürgen,
                // 25-nov-2026). Un ingreso planificado no es un pago. Sin ninguno a la vista, el vacío de siempre.
                if let next = data.upcomingPayments.first(where: { !$0.isIncome }) {
                    smallNextPayment(next)
                } else {
                    smallEmptyState
                }
            } else {
                // En columna: compartiendo fila con el anillo, la cifra no cabía en media tarjeta y salía «S/ 2,…».
                VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                    smallKPIBlock
                    smallRing
                        .accessibilityLabel(ringAccessibilityLabel)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        // Tope con motivo: la tarjeta pequeña del Panel tiene alto fijo (`WidgetSize.smallHeight`) y comparte
        // fila con otra; pasado AX1 la cabecera, la cifra y el anillo no caben y se cortan entre sí.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var smallKPIBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            AmountText(
                value: smallToPayAmount,
                currencyCode: currencyCode,
                // A11Y-DT: KPI widget — escala vía minimumScaleFactor(0.7).
                font: .system(size: 28, weight: .semibold),
                secondaryFont: .system(size: 14),
                isEstimate: data.pendingIsEstimate
            )

            Text(L10n.Scheduled.Widget.smallToPay)
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
        }
    }

    private var smallRing: some View {
        ZStack {
            ScoreRingView(
                progress: smallProgress,
                size: 56,
                lineWidth: 7,
                foreground: smallRingColor
            )
        }
        .frame(width: DS.Button.fabSize, height: DS.Button.fabSize)
    }

    /// % se omite: ya vive dentro del ring.
    private var smallInfoText: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(String(
                format: L10n.Scheduled.Widget.smallPaidAmount,
                AmountPrivacy.text(appPreferences.currency(data.paidAmount, currencyCode: currencyCode), hidden: amountsHidden)
            ))
            .font(DS.Typography.captionSmall)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)

            Text(String(
                format: L10n.Scheduled.Widget.smallActivePending,
                data.activeCount,
                data.pendingCount
            ))
            .font(DS.Typography.captionSmall)
            .foregroundStyle(.tertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    // MARK: - Small derived values

    private var smallToPayAmount: Double {
        max(0, data.monthlyTotal - data.paidAmount)
    }

    private var smallProgress: Double {
        guard data.monthlyTotal > 0 else { return 0 }
        return max(0, min(1, data.paidAmount / data.monthlyTotal))
    }

    private var smallPercentPaid: Int {
        Int((smallProgress * 100).rounded())
    }

    private var ringAccessibilityLabel: String {
        "\(smallPercentPaid)%"
    }

    private var smallDynamicTitle: String {
        switch filter {
        case .all: return L10n.Scheduled.Widget.smallTitle
        case .recurring: return L10n.Scheduled.Tab.recurring
        case .subscriptions: return L10n.Scheduled.Tab.subscriptions
        }
    }

    /// Large mode title — mirror dynamic behavior of `smallDynamicTitle` but
    /// uses the full-form labels ("Pagos planificados" / "Pagos recurrentes")
    /// that read better in the wider layout.
    private var largeDynamicTitle: String {
        switch filter {
        case .all: return L10n.WidgetType.scheduledPayments
        case .recurring: return L10n.Scheduled.Widget.largeTitleRecurring
        case .subscriptions: return L10n.Scheduled.Tab.subscriptions
        }
    }

    private static let ringFromRGB: (r: CGFloat, g: CGFloat, b: CGFloat) = {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(Color.hotPink).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }()

    private static let ringToRGB: (r: CGFloat, g: CGFloat, b: CGFloat) = {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(Color.indigo).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }()

    /// Color del ring interpolado entre hotPink (0%) e indigo (100%).
    private var smallRingColor: Color {
        let t = smallProgress
        let from = Self.ringFromRGB
        let to = Self.ringToRGB
        return Color(
            red: from.r + (to.r - from.r) * t,
            green: from.g + (to.g - from.g) * t,
            blue: from.b + (to.b - from.b) * t
        )
    }

    /// «Próximo pago», su nombre y cuándo vence, cuando este mes no queda nada.
    private func smallNextPayment(_ item: ScheduledPaymentListItem) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(L10n.Scheduled.Detail.nextFirst)
                .font(DS.Typography.captionSmall)
                .foregroundStyle(.secondary)
            Text(item.name)
                .font(DS.Typography.label)
                .foregroundStyle(.primary)
                .lineLimit(2)
            Text(item.dueDateLabel)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("scheduled_widget_small_next")
    }

    private var smallEmptyState: some View {
        VStack(spacing: DS.Spacing.xs) {
            Image(systemName: "calendar.badge.clock")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(emptyCopy.title)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                    Text(largeDynamicTitle)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    WidgetHeaderInfoSlot(
                        injected: headerInfoButton,
                        legacyTitle: largeDynamicTitle,
                        legacyMessage: L10n.Widget.Hint.scheduledPayments
                    )
                }

                // Period label
                Text(data.periodLabel)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: DS.Spacing.xs) {
                // Filter selector
                filterSelector
            }
        }
    }

    private var filterSelector: some View {
        HStack(spacing: DS.Spacing.sm) {
            ForEach(ScheduledPaymentsWidgetFilter.allCases) { filterOption in
                filterButton(for: filterOption)
            }
        }
        // El círculo elegido se desliza (card C2). Implícita: en el Panel un `withAnimation` no anima.
        .dsAnimation(DS.Animation.selection, value: filter, reduceMotion: reduceMotion)
    }

    private func filterButton(for filterOption: ScheduledPaymentsWidgetFilter) -> some View {
        let isSelected = filter == filterOption

        return Button {
            filter = filterOption
        } label: {
            Image(systemName: filterOption.iconName)
                .font(DS.Typography.labelSmall)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? theme.onAccent : theme.secondaryText)
                .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                .background {
                    if isSelected {
                        Circle()
                            .fill(theme.accent)
                            .matchedGeometryEffect(id: "filterSelector", in: filterNamespace)
                    } else {
                        Circle()
                            .fill(.thSecondaryText.opacity(0.08))
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(filterOption == .all ? L10n.Accessibility.filterScheduledAll : filterOption == .recurring ? L10n.Accessibility.filterScheduledRecurring : L10n.Accessibility.filterScheduledSubscriptions)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - List Content

    private var listContent: some View {
        VStack(spacing: DS.Spacing.md) {
            if data.upcomingPayments.isEmpty {
                emptyListState
            } else {
                ForEach(data.upcomingPayments) { item in
                    paymentRow(item)
                }
            }
        }
    }

    /// Lo que dice el vacío: «Sin pagos próximos» solo cuando el widget mira desde hoy (encargo de claridad, 6-dic-2026).
    private var emptyCopy: ScheduledPaymentsWidgetEmptyCopy {
        ScheduledPaymentsWidgetEmptyCopy.make(displayMonth: data.displayMonth, hasPayments: data.activeCount > 0)
    }

    private var emptyListState: some View {
        YalaEmptyState(
            icon: "calendar.badge.clock",
            title: emptyCopy.title,
            message: emptyCopy.message,
            style: .widget
        )
    }

    private func paymentRow(_ item: ScheduledPaymentListItem) -> some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon circle
            ZStack {
                Circle()
                    .fill(Color(hex: item.color))
                    .frame(width: 36, height: 36)

                Image(systemName: item.icon)
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            // Info
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(item.name)
                    .font(DS.Typography.label)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .opacity(item.isPaid ? 0.6 : 1.0)

                Text(item.dueDateLabel)
                    .font(DS.Typography.caption)
                    .foregroundStyle(item.dueStatus == .past ? Color.hotPink : .secondary)
            }

            Spacer()

            // Amount + status badge
            HStack(spacing: DS.Spacing.xs) {
                AmountText(
                    value: item.isIncome ? item.amount : -item.amount,
                    currencyCode: item.currencyCode,
                    font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                    // Misma regla que `RecentRecordsWidget`: sólo el ingreso lleva
                    // color. `priorityNeed` daba 2,19 de contraste sobre tarjeta
                    // blanca, el peor de la paleta y muy por debajo del AA de 4,5.
                    tint: .color(item.isIncome ? Color.incomeAmount : Color.primary),
                    forceSign: true,
                    isEstimate: item.isVariableAmount,
                    forceFullPrecision: true
                )
                .opacity(item.isPaid || item.isSkipped ? 0.6 : 1.0)

                if item.isSkipped {
                    Image(systemName: "arrow.uturn.forward.circle")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                } else if item.isPaid {
                    Image(systemName: "checkmark.circle.fill")
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(theme.accentText)
                        .accessibilityHidden(true)
                }
            }
        }
    }

}


/// El vacío del widget de Pagos planificados del Panel. Con el mes de hoy a la vista, la lista es de próximos (suma el
/// siguiente vencimiento aunque caiga el mes que viene, `ScheduledPaymentsUpcomingLogic`) y el vacío dice «Sin pagos
/// próximos». Con el Panel en «Mes pasado» o en un rango pasado, el widget mira ese mes: decir «Sin pagos próximos»
/// prometía algo que no miraba aunque hubiera un pago dentro de unos días (hallazgo del 20-nov-2026). Ahí dice qué mes
/// mira y dónde se ven los próximos.
struct ScheduledPaymentsWidgetEmptyCopy: Equatable {
    let title: String
    let message: String

    static func make(
        displayMonth: Date, hasPayments: Bool, now: Date = .now, calendar: Calendar = .current,
        locale: Locale = AppLocale.current
    ) -> ScheduledPaymentsWidgetEmptyCopy {
        // Sin ningún pago planificado no hay mes que nombrar: el vacío de siempre.
        if !hasPayments || ScheduledPaymentsUpcomingLogic.looksAhead(displayMonth: displayMonth, now: now, calendar: calendar) {
            return .init(title: L10n.Scheduled.Widget.emptyTitle, message: L10n.Scheduled.Widget.emptyMessage)
        }
        // El mes dentro de la frase va en minúscula donde el idioma lo pide («noviembre de 2026», no «Noviembre»).
        return .init(title: L10n.Scheduled.Widget.emptyPeriodTitle(
                        ScheduledPaymentDateText.monthYearInline(displayMonth, locale: locale)),
                     message: L10n.Scheduled.Widget.emptyPeriodMessage)
    }
}
