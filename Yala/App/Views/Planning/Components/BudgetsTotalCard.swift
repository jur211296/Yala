//
//  BudgetsTotalCard.swift
//  Yala
//
//  Lo que queda entre todos los presupuestos, encima de la lista (PRE-21, YAL-889). Las piezas de la fila de un
//  presupuesto: la cifra manda, lo gastado va en una línea y la barra debajo.
//

import SwiftUI

struct BudgetsTotalCard: View {
    let total: TotalDePresupuestos
    /// «Este mes», «Mi mes»… Vacío en los de fecha propia.
    let periodo: String

    @Environment(AppPreferences.self) private var appPreferences

    private var marcas: (spent: Bool, remaining: Bool) {
        BudgetsViewModel.rowApproximateMarks(
            limit: total.limite, spent: total.gastado, approximateMagnitude: total.gastadoAproximado,
            limitApproximateMagnitude: total.limiteAproximado)
    }

    private var seExcedio: Bool { BudgetRemainingLogic.isOver(limit: total.limite, spent: total.gastado) }
    private var restante: Double { BudgetRemainingLogic.remaining(limit: total.limite, spent: total.gastado) }

    private var rotulo: String {
        let cifra = L10n.UXL9.figureLabel(BudgetRemainingLogic.figureLabel(
            limit: total.limite, spent: total.gastado, daysRemaining: total.diasRestantes))
        return periodo.isEmpty ? cifra : "\(cifra) · \(periodo)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(rotulo)
                    .font(DS.Typography.caption)
                    .foregroundStyle(seExcedio ? Color.overBudgetText : Color.secondary)
                AmountText(
                    value: abs(restante), currencyCode: total.divisa, font: DS.Typography.title2,
                    tint: seExcedio ? .color(.overBudgetText) : .primary, isEstimate: marcas.remaining,
                    animatesValue: true)
                    .accessibilityIdentifier("budgets_total_amount")
            }
            BudgetProgressBar(
                percentage: total.porcentaje, color: AppConstants.uncategorizedColorHex, isExceeded: seExcedio,
                simplified: true, height: DS.Sizing.budgetRowProgressBarHeight)
            BudgetSpentLine(
                spent: total.gastado, limit: total.limite, currencyCode: total.divisa,
                suffix: L10n.UXL9.shortDays(total.diasRestantes), font: DS.Typography.caption,
                spentIsEstimate: marcas.spent,
                limitIsEstimate: ApproximateMarkThreshold.marks(
                    approximate: total.limiteAproximado, total: total.limite))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.lg)
        .solidCard(radius: DS.Radius.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("budgets_total_card")
    }
}
