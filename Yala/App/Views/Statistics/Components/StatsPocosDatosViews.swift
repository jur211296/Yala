//
//  StatsPocosDatosViews.swift
//  Yala
//
//  Estadísticas con pocos datos (decisión 27 de la revisión 2.3, F2 + F1 + F4; Jürgen: «lo que recomiendes»):
//
//  - `WeekdayWaitingCard`: «Gasto por día de la semana» espera cuatro semanas de historia y dice cuándo estará (F1).
//  - «Nueva» en vez de «N/A» (F2) va en `VariationChip`, que pintan Estadísticas y el Panel.
//  - `TrendsBalanceStartEndRow`: bajo la gráfica de saldo de Tendencias, de dónde partió y dónde está con su % (F4), la
//    regla del Panel (decisión 11, opción B) con la misma lógica (`PanelTrendSummaryLogic.startEnd`).
//

import SwiftUI

// MARK: - F1: la tarjeta del día de la semana, esperando

/// «Disponible el 28 de noviembre · Para saber qué día gastas más hacen falta 4 semanas de registros. Llevas 1 de 4.»
struct WeekdayWaitingCard: View {
    let waiting: WeekdayDataSufficiency.Waiting

    var body: some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            Image(systemName: "calendar.badge.clock")
                .font(DS.Typography.title3)
                .foregroundStyle(.thSecondaryText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(L10n.Finde23.weekdayWaitTitle(ScheduledPaymentDateText.dayMonthLong(waiting.readyDate)))
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L10n.Finde23.weekdayWaitBody(waiting.weeksSoFar))
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: DS.Spacing.none)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("weekday_waiting_card")
    }
}

// MARK: - F4: cuánto cambió el saldo

/// «1 nov S/ 76,099 → hoy S/ 73,356 · −3.6 %»: el eje no arranca en cero y una bajada pequeña llenaba la gráfica. La
/// fila da el tamaño real del cambio sin tener que leer el eje, como en el Panel.
struct TrendsBalanceStartEndRow: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.amountsHidden) private var amountsHidden

    let summary: PanelTrendSummaryLogic.StartEnd
    let currencyCode: String
    /// El final es aproximado (el saldo vivo mezcla monedas sin tasa exacta): la misma marca «≈» de la gráfica.
    var endIsApproximate: Bool = false

    private var startDate: String {
        PanelTrendSummaryLogic.shortDate(summary.startDate, today: .now, calendar: .current, locale: AppLocale.current)
    }

    private var endDate: String {
        summary.endIsToday
            ? L10n.Panel.trendToday
            : PanelTrendSummaryLogic.shortDate(summary.endDate, today: .now, calendar: .current, locale: AppLocale.current)
    }

    private var variation: Double? {
        appPreferences.showVariations ? summary.variation : nil
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                side(date: startDate, value: summary.startValue)
                arrow
                side(date: endDate, value: summary.endValue, isEstimate: endIsApproximate)
                variationText
            }
            // Texto al máximo: cada fecha encima de su monto y el % en su línea (como el Panel, card gphj).
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                side(date: startDate, value: summary.startValue, stacked: true)
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                    arrow
                    side(date: endDate, value: summary.endValue, isEstimate: endIsApproximate, stacked: true)
                }
                variationText
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityIdentifier("trends_balance_start_end")
    }

    private func side(date: String, value: Double, isEstimate: Bool = false, stacked: Bool = false) -> some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Spacing.none))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: DS.Spacing.xxs))
        return layout {
            Text(date)
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
            AmountText(
                value: value,
                currencyCode: currencyCode,
                font: DS.Typography.labelSmall,
                secondaryFont: DS.Typography.captionSmall,
                isEstimate: isEstimate
            )
        }
        .lineLimit(1)
        .fixedSize()
    }

    private var arrow: some View {
        Image(systemName: "arrow.right")
            .font(DS.Typography.captionSmall)
            .foregroundStyle(.thSecondaryText)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var variationText: some View {
        if let variation {
            Text("· \(PreviousPeriodHelper.formatVariationValue(variation))")
                .font(DS.Typography.labelSmall)
                .foregroundStyle(.thSecondaryText)
                .lineLimit(1)
                .fixedSize()
        }
    }

    private var accessibilityText: String {
        let amount: (Double, Bool) -> String = { value, isEstimate in
            AmountPrivacy.text(
                appPreferences.currency(value, currencyCode: currencyCode, isEstimate: isEstimate), hidden: amountsHidden
            )
        }
        let base = L10n.Panel.trendStartEndAccessibility(
            startDate, amount(summary.startValue, false), endDate, amount(summary.endValue, endIsApproximate))
        guard let variation else { return base }
        return "\(base). \(VariationChip.accessibilityText(for: variation))"
    }
}
