//
//  InsightCard.swift
//  Yala
//
//  Card with icon + text + sentiment color accent for rule-based/AI insights.
//

import SwiftUI

struct InsightCard: View {
    let insight: InsightResult
    /// El resumen de la IA (punto 13 de la mascota, card YAL-453): la cara de Yala IA en lugar del icono y, para
    /// VoiceOver, firmado por Yala IA. Con la mascota apagada en «Presupuestos e hitos», la tarjeta de siempre.
    var firmaYalaIA: Bool = false

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    private var conMascota: Bool { firmaYalaIA && appPreferences.muestraMascota(en: .presupuestosHitos) }

    private var accentColor: Color {
        switch insight.sentiment {
        case .positive: return DS.Semantic.successForeground
        case .neutral: return .primary
        case .attention: return DS.Semantic.warningForeground
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            // Main row: icon + text
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                if conMascota {
                    MascotaGota(estado: .reposo, lado: MascotaLado.chico, paleta: MascotaPaleta(tema: theme))
                        .frame(width: 28)
                } else {
                    Image(systemName: insight.icon)
                        .font(DS.Typography.body)
                        .foregroundStyle(accentColor)
                        .frame(width: 28)
                        .accessibilityHidden(true)
                }

                Text(insight.text)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.primary)
                    .accessibilityLabel(conMascota
                        ? Text(AttributedString("\(MascotaText.nombre): ") + insight.text)
                        : Text(insight.text))

                Spacer(minLength: 0)
            }

            // Tip row: lightbulb aligned with main icon
            if let tip = insight.tip {
                HStack(alignment: .top, spacing: DS.Spacing.md) {
                    Image(systemName: "lightbulb")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 28)
                        .accessibilityHidden(true)

                    Text(tip)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)

                    Spacer(minLength: 0)
                }
            }
        }
        .padding(DS.Spacing.lg)
        .solidCard(radius: DS.Radius.lg)
    }
}
