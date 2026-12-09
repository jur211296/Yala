//
//  AIStaleMarkView.swift
//  Yala
//
//  «Escrito con tus datos de las 18:05 · Actualizar», debajo del resumen con IA cuando se escribió con cifras que ya no
//  son las de ahora (opción B de Jürgen, 2026-11-17). Nació en Observaciones; Distribución enseña el mismo texto y lo
//  pintaba sin la marca (lote B de hallazgos 2.3.1), así que las dos pantallas montan esta vista.
//

import SwiftUI

struct AIStaleMarkView: View {
    @Environment(\.yalaTheme) private var theme

    let writtenAt: Date
    @Bindable var viewModel: InsightsViewModel
    /// Margen lateral: Observaciones la pinta fuera de la tarjeta (con margen); Distribución, dentro (sin él).
    var horizontalPadding: CGFloat = DS.Spacing.lg

    var body: some View {
        let label = Text(L10n.ResumenIAHora.writtenAt(L10n.ResumenIAHora.time(writtenAt)))
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
        let button = Button {
            Task { await viewModel.refreshStaleAI() }
        } label: {
            Text(L10n.ResumenIAHora.refresh)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(theme.accentText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(L10n.ResumenIAHora.refreshHint)
        .accessibilityIdentifier("insights_ai_stale_refresh")

        // En fila si cabe; con texto grande, «Actualizar» baja a su línea. Con el techo del día gastado, o si la
        // regeneración falló, dice por qué debajo.
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.Spacing.xs) {
                    label.fixedSize()
                    Text(verbatim: "·")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    button.fixedSize()
                }
                VStack(alignment: .leading, spacing: 0) {
                    label.fixedSize(horizontal: false, vertical: true)
                    button
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("insights_ai_stale_mark")
            if let reason = refreshProblem {
                Text(reason)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DS.Semantic.warningForeground)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("insights_ai_stale_problem")
            }
        }
        .padding(.horizontal, horizontalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Por qué «Actualizar» no trajo un texto nuevo: el techo del día o el fallo de la llamada. Nunca en silencio.
    private var refreshProblem: String? {
        if viewModel.staleRefreshBlockedByDailyCap { return L10n.ResumenIAHora.dailyCapReached }
        if let error = viewModel.aiError { return AIInsightCardComponents.message(for: error) }
        return nil
    }
}
