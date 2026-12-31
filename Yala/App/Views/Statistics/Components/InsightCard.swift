//
//  InsightCard.swift
//  Yala
//
//  Card with icon + text + sentiment color accent for rule-based/AI insights.
//

import SwiftUI

struct InsightCard: View {
    let insight: InsightResult
    /// Una salida de la IA. Con la mascota encendida en «Presupuestos e hitos» la dice la Gota de 56 pt en su globo,
    /// firmada «Yala IA» (opción 4A de la revisión profunda, pieza 3, card YAL-622); apagada, la tarjeta de siempre.
    var firmaYalaIA: Bool = false

    @Environment(AppPreferences.self) private var appPreferences

    private var conMascota: Bool { firmaYalaIA && appPreferences.muestraMascota(en: .presupuestosHitos) }

    /// El interruptor que la apaga: el de «Presupuestos, estadísticas e hitos».
    static let sitio: MascotaSitio = .presupuestosHitos

    /// Lo que dice la Gota: el texto de la IA y, si trae consejo, el consejo en su párrafo.
    @MainActor
    static func dice(_ insight: InsightResult) -> GotaDice {
        var partes: [GotaDice.Parte] = [.rico(insight.text)]
        if let tip = insight.tip {
            partes.append(.texto("\n\n"))
            partes.append(.rico(tip))
        }
        return GotaDice(id: insight.id, titulo: MascotaText.nombre, partes: partes)
    }

    var body: some View {
        if conMascota {
            GotaQueHabla(sitio: Self.sitio, dice: Self.dice(insight))
        } else {
            tarjeta
        }
    }

    private var accentColor: Color {
        switch insight.sentiment {
        case .positive: return DS.Semantic.successForeground
        case .neutral: return .primary
        case .attention: return DS.Semantic.warningForeground
        }
    }

    private var tarjeta: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            // Main row: icon + text
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Image(systemName: insight.icon)
                    .font(DS.Typography.body)
                    .foregroundStyle(accentColor)
                    .frame(width: 28)
                    .accessibilityHidden(true)

                TextoConMontos(insight.text)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.primary)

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
