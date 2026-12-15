//
//  HintPopoverContent.swift
//  Yala
//
//  Shared content for hint/info popovers (InfoHintButton, FilterBlockedPopover).
//

import SwiftUI

/// Reusable popover content with icon + title + message.
///
/// `conMascota`: el icono es la Gota de «Yala IA» en reposo en lugar del símbolo (lo pide `InfoHintButton` con la
/// mascota encendida). Es decoración: VoiceOver lee el título y el mensaje igual que con el símbolo.
struct HintPopoverContent: View {
    let iconName: String
    let iconColor: Color
    let title: String
    let message: String
    var conMascota: Bool = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            Label {
                Text(title)
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.primary)
            } icon: {
                if conMascota {
                    MascotaGota(estado: .reposo, lado: 18, paleta: MascotaPaleta(tema: theme), sombra: false, encuadre: .cuerpo)
                } else {
                    Image(systemName: iconName)
                        .font(DS.Typography.caption)
                        .foregroundStyle(iconColor)
                }
            }

            Text(message)
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(DS.Spacing.xxs)
        }
        .padding(DS.Spacing.lg)
        .frame(width: 280, alignment: .leading)
    }
}
