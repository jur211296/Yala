//
//  WidgetInfoChipView.swift
//  Yala
//
//  Tag visual coloreado para el header de `WidgetInfoSheet`. Resuelve el
//  `tintKey` contra `YalaTheme` (income/expense) o paletas dark-mode safe.
//

import SwiftUI

struct WidgetInfoChipView: View {
    let chip: InfoChip
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var resolvedTint: Color {
        switch chip.tintKey {
        case .income:  return theme.income
        case .expense: return theme.expense
        case .accent:  return Color.blue        // A11Y-DM: blue legible en ambos modos
        case .neutral: return Color.secondary   // SwiftUI semantic — dark-mode safe
        }
    }

    /// La cápsula de siempre; con texto de accesibilidad el rótulo puede ir en varias líneas y una cápsula las recortaría.
    private var shape: AnyShape {
        dynamicTypeSize.isAccessibilitySize
            ? AnyShape(RoundedRectangle(cornerRadius: DS.Radius.lg)) : AnyShape(Capsule())
    }

    var body: some View {
        InfoChipWidthLayout {
            content
        }
    }

    private var content: some View {
        HStack(spacing: DS.Spacing.xxs) {
            if let systemImage = chip.systemImage {
                Image(systemName: systemImage)
                    .font(DS.Typography.caption)
            }
            Text(chip.label)
                .font(DS.Typography.labelSmall)
        }
        .padding(.horizontal, DS.Spacing.sm)
        .padding(.vertical, DS.Spacing.xxs)
        .background(resolvedTint.opacity(0.15), in: shape)
        .foregroundStyle(resolvedTint)
    }
}

/// La fila de chips mide cada uno sin decirle cuánto sitio tiene, así que el rótulo largo salía en una sola línea y se
/// cortaba con texto grande. Aquí un chip nunca pide más que `maxWidth`: lo que no cabe pasa a otra línea.
struct InfoChipWidthLayout: Layout {
    /// Cabe en el iPhone más estrecho (375 pt) con los márgenes de la ayuda.
    var maxWidth: CGFloat = 320

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let limit = min(proposal.width ?? maxWidth, maxWidth)
        let ideal = content.sizeThatFits(.unspecified)
        return ideal.width <= limit ? ideal : content.sizeThatFits(ProposedViewSize(width: limit, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
