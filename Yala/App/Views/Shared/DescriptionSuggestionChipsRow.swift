//
//  DescriptionSuggestionChipsRow.swift
//  Yala
//
//  La fila de cápsulas con descripciones anteriores bajo el campo de descripción (card y6du de Nuevo registro, 2.3).
//  La comparten Nuevo registro y la hoja de edición de un pendiente de la Bandeja (pedido de Jürgen, 3-dic-2026): se
//  ven igual en los dos sitios. Qué textos salen y en qué orden lo decide `DescriptionSuggestionLogic`; esta vista solo
//  los pinta y avisa del toque.
//

import SwiftUI

struct DescriptionSuggestionChipsRow: View {
    let suggestions: [String]
    /// Identificador de la fila entera (XCUITest).
    let rowIdentifier: String
    /// Identificador de cada cápsula (XCUITest).
    let chipIdentifier: String
    let onPick: (String) -> Void

    var body: some View {
        // Centradas bajo el campo cuando caben; si no, se desplazan a los lados.
        ViewThatFits(in: .horizontal) {
            chips
                .padding(.horizontal, DS.Spacing.lg)
            ScrollView(.horizontal, showsIndicators: false) {
                chips
                    .padding(.horizontal, DS.Spacing.lg)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .fadesTowardVerticalBar()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.Transaction.descriptionSuggestions)
        .accessibilityIdentifier(rowIdentifier)
    }

    private var chips: some View {
        HStack(spacing: DS.Spacing.sm) {
            ForEach(suggestions, id: \.self) { text in
                Button {
                    DS.Haptic.selection()
                    onPick(text)
                } label: {
                    Text(text)
                        .font(DS.Typography.subheadline)
                        .lineLimit(1)
                        .padding(.horizontal, DS.Spacing.md)
                        .padding(.vertical, DS.Spacing.xs)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityIdentifier(chipIdentifier)
            }
        }
    }
}
