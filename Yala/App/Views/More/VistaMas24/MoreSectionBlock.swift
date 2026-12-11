//
//  MoreSectionBlock.swift
//  Yala
//
//  Una sección de la vista Más en la opción B: su cabecera (ícono y título, como antes) y un bloque de tarjeta con una
//  fila por acceso, de solo título. Con texto grande el título pasa a varias líneas; nada se corta ni se encoge.
//

import SwiftUI

struct MoreSectionBlock: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let kind: MoreSectionKind
    let accesos: [MoreAccess]
    let tint: (MoreAccess) -> Color
    let action: (MoreAccess) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack(spacing: DS.Spacing.sm) {
                // Con texto de accesibilidad el ícono le quitaba medio ancho al título y lo partía («Estadísti-cas»).
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: kind.icon)
                        .font(DS.Typography.headline)
                        .foregroundStyle(theme.accentText)
                }
                Text(kind.title)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)
                Spacer()
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(accesos) { acceso in
                    MoreAccessRow(acceso: acceso, tint: tint(acceso)) { action(acceso) }
                        // Destino de las guías «dónde vive cada cosa» (Y23-15).
                        .placeGuideAnchor(acceso.rawValue)
                    if acceso != accesos.last {
                        Divider()
                            .padding(.leading, dynamicTypeSize.isAccessibilitySize
                                     ? DS.Spacing.lg : DS.Spacing.lg + DS.Icon.badgeMedium + DS.Spacing.md)
                    }
                }
            }
            .solidCard()
        }
    }
}

/// Una fila de la vista Más: ícono, título y chevron.
struct MoreAccessRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let acceso: MoreAccess
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.md) {
                // Con texto de accesibilidad el ícono va encima del título: al lado le quitaba ancho y partía palabras
                // («Compa-rativa»).
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                        badge
                        title
                    }
                } else {
                    badge
                    title
                }

                Spacer(minLength: DS.Spacing.sm)

                Image(systemName: "chevron.right")
                    .font(DS.Typography.chevron)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: DS.FormRow.minHeight, alignment: .leading)
            // Dentro de la etiqueta: con el `Spacer` y sin relleno, colgado del botón dejaba el centro muerto.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(acceso.cardIdentifier)
        .accessibilityElement(children: .combine)
    }

    private var badge: some View {
        AccentIconBadge(systemName: acceso.icon, tint: tint, size: DS.Icon.badgeMedium)
    }

    private var title: some View {
        Text(acceso.title)
            .font(DS.Typography.body)
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}
