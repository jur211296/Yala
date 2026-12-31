//
//  DistribucionRepartoList.swift
//  Yala
//
//  La lista de Distribución › Detalle por comercio y por cuenta (EST-43). Se ve como la de subcategorías, pero sus filas no
//  se tocan: qué hace el toque en Estadísticas espera decisión de Jürgen (propuestas A, B y D, 30-dic-2026).
//

import SwiftUI

struct DistribucionRepartoList: View {
    let filas: [FilaDeReparto]
    let currencyCode: String
    /// Solo con gastos a la vista el porcentaje es «del gasto».
    let esDelGasto: Bool
    /// Los iconos de cuenta van sobre el color que eligió la persona; los de comercio, sobre el de su categoría.
    let iconoSegunContraste: Bool
    let isExpanded: Bool
    let showVariation: Bool
    let rowIdentifier: String
    let onToggleExpanded: () -> Void

    private static let visibles = 10

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Al cambiar de período, las filas se relevan con el resorte (`RelevoDeFilas`), como en las otras listas.
    private var movimiento: Bool { Movimiento.activo(reduceMotion: reduceMotion) }

    private var mostradas: [FilaDeReparto] {
        isExpanded ? filas : Array(filas.prefix(Self.visibles))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.lg) {
            let mayor = mostradas.map(\.amount).max() ?? 0
            ForEach(RelevoDeFilas.conPuesto(mostradas, movimiento: movimiento)) { fila in
                DistribucionRepartoRow(
                    fila: fila.fila,
                    maxAmount: mayor,
                    currencyCode: currencyCode,
                    esDelGasto: esDelGasto,
                    iconoSegunContraste: iconoSegunContraste,
                    showVariation: showVariation
                )
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(rowIdentifier)
                .transition(.relevoDeFila(puesto: fila.puesto, movimiento: movimiento))
            }

            if filas.count > Self.visibles { expandButton }
        }
        .padding(.bottom, DS.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var expandButton: some View {
        Button(action: onToggleExpanded) {
            HStack {
                Spacer()
                Text(isExpanded ? L10n.Action.viewLess : L10n.Action.viewAll)
                    .font(DS.Typography.headline)
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(DS.Typography.caption)
                    .accessibilityHidden(true)
                Spacer()
            }
            .padding(.vertical, DS.Spacing.md)
            .foregroundStyle(theme.accentText)
            .background(theme.accent.opacity(DS.Opacity.subtle))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct DistribucionRepartoRow: View {
    private static let percentFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .percent
        f.maximumFractionDigits = 1
        return f
    }()

    let fila: FilaDeReparto
    let maxAmount: Double
    let currencyCode: String
    let esDelGasto: Bool
    let iconoSegunContraste: Bool
    let showVariation: Bool

    private var color: Color { Color(hex: fila.colorHex) }
    private var ratio: Double { maxAmount > 0 ? fila.amount / maxAmount : 0 }

    private var detalle: String {
        guard fila.amount >= 0 else { return L10n.Stats.Distribution.refunds }
        let porcentaje = Self.percentFormatter.string(from: NSNumber(value: fila.percentage / 100)) ?? "0%"
        return esDelGasto ? "\(porcentaje) \(L10n.Statistics.ofExpense)" : porcentaje
    }

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 40, height: 40)
                Image(systemName: fila.iconName)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(iconoSegunContraste ? Color.contrastingText(for: color) : .white)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                // Con texto de accesibilidad el importe baja a su línea, como en las otras listas.
                AdaptiveRowStack {
                    Text(fila.nombre)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                } trailing: {
                    AmountText(
                        value: fila.amount,
                        currencyCode: currencyCode,
                        font: DS.Typography.headline, secondaryFont: DS.Typography.caption,
                        isEstimate: fila.isApproximate
                    )
                }

                // En su propia pila, como en las otras listas: sueltos aquí, el importe de arriba cede alto y se encoge.
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    HStack(spacing: DS.Spacing.sm) {
                        Text(detalle)
                            .font(DS.Typography.captionSmall)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if showVariation {
                            VariationChip(variation: fila.variation, size: .small, showNAWhenNil: true)
                        }
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(DS.Semantic.neutralBackground)
                                .frame(height: 6)
                            Capsule()
                                .fill(color)
                                .frame(width: max(0, ratio) * geo.size.width, height: 6)
                                .barraViva(ratio)
                        }
                    }
                    .frame(height: 6)
                }
            }
        }
    }
}
