//
//  BudgetRowView.swift
//  Yala
//
//  Individual budget card component
//

import SwiftData
import SwiftUI

struct BudgetRowView: View {
    let summary: BudgetSummary
    let currencyCode: String
    /// Los días que quedan, en la fila. La lista los quita cuando ya los dice el título de la sección (todos los
    /// presupuestos del período comparten fin): repetidos en cada fila, no dejaban sitio y los importes perdían los decimales.
    var showsDaysLeft = true
    /// «Te quedan» sobre la cifra; la lista lo quita cuando ya lo dice el título de la sección.
    var showsRemainingLabel = true
    /// «A este ritmo…» sigue la curva del mes de calendario: con «Mi mes» puesto no se enseña.
    var predictsMonthEnd = true
    /// Cuánto de lo gastado salió de una tasa aproximada (`BudgetsViewModel.spentApproximateMagnitudes`): cada cifra de la
    /// fila decide su «≈» contra lo que enseña.
    var spentApproximateMagnitude: Double = 0

    private var approximateMarks: (spent: Bool, remaining: Bool) {
        BudgetsViewModel.rowApproximateMarks(
            limit: summary.limit, spent: summary.spent, approximateMagnitude: spentApproximateMagnitude,
            limitApproximateMagnitude: summary.limitResult?.magnitudAproximada ?? 0)
    }

    private var spentIsApproximate: Bool { approximateMarks.spent }
    private var remainingIsApproximate: Bool { approximateMarks.remaining }

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Borrar un presupuesto desde su editor o su detalle deja esta fila montada hasta que la lista recalcula (150 ms
        // después, `BudgetsViewModel.scheduleRecalculation`), y puede volver a pintarse con él ya borrado: en iOS 27.x
        // leerlo aborta la app. Molde de `RecordRowView` (card f8rj).
        if summary.budget.isDeleted || summary.budget.modelContext == nil {
            EmptyView()
        } else {
            row
        }
    }

    private var row: some View {
        NavigationLink(value: BudgetNavigationID(id: summary.budget.persistentModelID)) {
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                // Top row: Icon + Name + Amount. A tamaños de accesibilidad el importe baja bajo el
                // nombre (`AdaptiveRowStack`): en fila se partía carácter a carácter («S/ 435. / 00»).
                AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.sm) {
                    // Icon badge
                    budgetIcon

                    // Budget name
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        HStack(spacing: DS.Spacing.xs) {
                            // body (peso normal): la cifra de la derecha es lo único en semibold de la fila.
                            Text(summary.budget.name)
                                .font(DS.Typography.body)
                                .foregroundStyle(.primary)
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)

                            if summary.budget.isFavorite {
                                Image(systemName: "star.fill")
                                    .font(DS.Typography.captionSmall)
                                    .foregroundStyle(DS.Semantic.favoriteIcon)
                                    .accessibilityHidden(true)
                            }
                        }

                        // Status info (% spent + days remaining)
                        statusInfo
                    }
                } trailing: {
                    // Lo que queda, o lo que te pasaste (UX 2.2 · L9-1): es lo que se viene a mirar. Lo gastado va en la
                    // línea gris de la izquierda; la fila no crece.
                    HStack(alignment: .lastTextBaseline, spacing: DS.Spacing.xxs) {
                        if BudgetRemainingLogic.isOver(limit: summary.limit, spent: summary.spent) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(DS.Typography.captionSmall)
                                .foregroundStyle(Color.overBudgetText)
                                .accessibilityHidden(true)
                        }
                        BudgetRemainingFigure(
                            limit: summary.limit,
                            spent: summary.spent,
                            currencyCode: currencyCode,
                            daysRemaining: summary.daysRemaining,
                            alignment: .trailingUnlessStacked(dynamicTypeSize),
                            showsLabel: showsRemainingLabel,
                            isEstimate: remainingIsApproximate
                        )
                    }
                }

                // Progress bar
                // Barra y palabra del mismo estado (decisión 23 de 2.3): rosa y «Te pasaste» solo por encima del límite.
                BudgetProgressBar(
                    percentage: summary.percentage,
                    color: summary.color,
                    isExceeded: budgetStatus == .overLimit,
                    height: DS.Sizing.budgetRowProgressBarHeight
                )

                BudgetStatusLabel(status: budgetStatus)
                if predictsMonthEnd {
                    PrediccionPresupuestoFila(summary: summary, currencyCode: currencyCode,
                                              gastadoAproximado: spentApproximateMagnitude)
                }

                // Cómo se fija el límite, si sigue una regla («20 % de lo que ganas»), y si un ingreso no llegó.
                LimiteReglaNota(summary: summary, identificador: "budget_row_rule_label_\(summary.budget.name)")

                // Sin filtros cuenta TODO lo gastado (UX 2.2 · L9-2): «Viajes» salió al 1522% sin que nada lo dijera.
                if summary.budget.countsAllExpenses {
                    BudgetCountsAllExpensesNote()
                }

                // Presupuesto pasado: el monto ya sale arriba («Te pasaste por …»); la acción «Ajustar límite» vive en el
                // detalle, porque la fila entera es un botón (Jürgen, 14-nov).
            }
            .padding(DS.Spacing.lg)
            .contentShape(Rectangle())
            .solidCard(radius: DS.Radius.md)
        }
        .buttonStyle(.plain)
        // iPad con lista y detalle a la vez: el presupuesto abierto al lado queda marcado (lote L27).
        .marksOpenInDetailColumn(id: summary.budget.persistentModelID, cornerRadius: DS.Radius.md)
        .pointerHighlight(cornerRadius: DS.Radius.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText)
        .accessibilityIdentifier("budget_row_\(summary.budget.name)")
    }

    // MARK: - Components

    private var budgetIcon: some View {
        ZStack {
            Circle()
                .fill(Color(hex: summary.color))
                .frame(width: 40, height: 40)

            Image(systemName: summary.icon)
                .font(DS.Typography.label)
                .foregroundStyle(.white)
        }
    }

    /// «S/ 1,408.00 de S/ 1,800.00 · 18 días» (UX 2.2 · L9-1): sin porcentaje y en una línea. Un período cerrado dice
    /// «Cerrado».
    private var statusInfo: some View {
        BudgetSpentLine(
            spent: summary.spent,
            limit: summary.limit,
            currencyCode: currencyCode,
            suffix: showsDaysLeft ? L10n.UXL9.shortDays(summary.daysRemaining) : nil,
            spentIsEstimate: spentIsApproximate,
            limitIsEstimate: summary.limitIsApproximate
        )
    }

    private var budgetStatus: BudgetCounterStatus {
        BudgetStatusCounter.classify(spent: summary.spent, limit: summary.limit)
    }

    /// La fila combina sus hijos con etiqueta propia: sin añadirla aquí, VoiceOver no diría la palabra del estado. Lleva lo
    /// que la fila enseña en grande —«Te quedan S/ 392.00»— y los días, también cuando la fila no los pinta porque van
    /// en el título de la sección (lote 04 de mejoras necesarias 2.3: VoiceOver no decía ni lo uno ni lo otro).
    private var accessibilityLabelText: String {
        let base = L10n.Accessibility.budgetRow(summary.budget.name, Int(summary.percentage), formattedSpent, formattedLimit)
        var parts = [base, remainingSpoken, L10n.UXL9.shortDays(summary.daysRemaining)]
        if let word = BudgetStatusLabel.word(for: budgetStatus) { parts.append(word) }
        if let regla = LimiteReglaNota.textoHablado(summary, fijo: appPreferences.currency(
            summary.budget.limitAmount, currencyCode: currencyCode)) {
            parts.append(regla)
        }
        return parts.joined(separator: ", ")
    }

    private var remainingSpoken: String {
        let limit = summary.limit
        let label = BudgetRemainingLogic.figureLabel(limit: limit, spent: summary.spent, daysRemaining: summary.daysRemaining)
        let amount = appPreferences.currency(abs(BudgetRemainingLogic.remaining(limit: limit, spent: summary.spent)),
                                             currencyCode: currencyCode, isEstimate: remainingIsApproximate)
        return "\(L10n.UXL9.figureLabel(label)) \(amount)"
    }

    // MARK: - Formatters

    private var formattedSpent: String {
        appPreferences.currency(summary.spent, currencyCode: currencyCode, isEstimate: spentIsApproximate)
    }

    private var formattedLimit: String {
        appPreferences.currency(summary.limit, currencyCode: currencyCode, isEstimate: summary.limitIsApproximate)
    }
}
