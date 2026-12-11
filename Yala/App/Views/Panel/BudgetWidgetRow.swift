//
//  BudgetWidgetRow.swift
//  Yala
//
//  Compact budget row for BudgetsWidget display
//

import SwiftUI

struct BudgetWidgetRow: View {
    let summary: BudgetSummary
    let currencyCode: String
    /// Qué cifras llevan «≈» (`BudgetsViewModel.rowApproximateMarks`, la regla de la fila de Planificación): lo gastado y
    /// lo que queda. El límite lo dice el propio resumen (`BudgetSummary.limitIsApproximate`).
    var approximateMarks: (spent: Bool, remaining: Bool) = (false, false)

    @Environment(AppPreferences.self) private var appPreferences
    /// «Ocultar montos» del Panel (`AmountPrivacy`).
    @Environment(\.amountsHidden) private var amountsHidden

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            // Icon badge
            ZStack {
                Circle()
                    .fill(Color(hex: summary.color))
                    .frame(width: DS.Icon.badgeLarge, height: DS.Icon.badgeLarge)

                Image(systemName: summary.icon)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }

            // Lo que queda arriba a la derecha y lo gastado de su límite con el porcentaje debajo (UX 2.2 · L9-10, alineado
            // con la fila de Planificación, L9-1). Antes la cifra era lo gastado, sin «gastado» ni «de S/ 1,800».
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                HStack(alignment: .firstTextBaseline) {
                    // Hasta dos líneas, como la fila del widget pequeño (observación del iPhone 14, 25-nov-2026).
                    Text(summary.budget.name)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: DS.Spacing.sm)

                    // En la divisa del presupuesto, que es en la que está lo gastado (antes, la del Panel).
                    Text(AmountPrivacy.text(
                        appPreferences.currency(abs(remaining), currencyCode: summary.budget.currencyCode,
                                                isEstimate: approximateMarks.remaining),
                        hidden: amountsHidden
                    ))
                        .font(DS.Typography.headline)
                        .foregroundStyle(isOver ? Color.overBudgetText : Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }

                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xs) {
                    BudgetSpentLine(
                        spent: summary.spent,
                        limit: summary.limit,
                        currencyCode: summary.budget.currencyCode,
                        suffix: percentText,
                        spentIsEstimate: approximateMarks.spent,
                        limitIsEstimate: summary.limitIsApproximate
                    )

                    Spacer(minLength: DS.Spacing.xs)

                    Text(isOver ? L10n.UXL9.overLabel : L10n.UXL9.remainingLabel)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(isOver ? Color.overBudgetText : Color.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }

                // Progress bar
                BudgetProgressBar(
                    percentage: summary.percentage,
                    color: summary.color,
                    isExceeded: summary.status == .exceeded,
                    simplified: true
                )

                // «Hoy puedes gastar S/ 42.30» (2.3): el cupo del día, que baja con cada gasto de hoy.
                DailyAllowanceLine(summary: summary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var remaining: Double {
        BudgetRemainingLogic.remaining(limit: summary.limit, spent: summary.spent)
    }

    private var isOver: Bool {
        BudgetRemainingLogic.isOver(limit: summary.limit, spent: summary.spent)
    }

    // MARK: - Formatters

    private var percentText: String {
        String(format: "%.0f%%", summary.percentage)
    }
}
