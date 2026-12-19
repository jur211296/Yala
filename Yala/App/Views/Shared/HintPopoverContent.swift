//
//  HintPopoverContent.swift
//  Yala
//
//  Shared content for hint/info popovers (InfoHintButton, FilterBlockedPopover).
//

import SwiftUI

/// Reusable popover content with icon + title + message.
///
/// `conMascota` (opción 3A de la revisión profunda de la mascota, card YAL-621): el título queda arriba sin icono y
/// debajo la Gota que habla dice el mensaje (`GotaQueHabla`, 56 pt con su globo). El globo conserva sus 280 pt de ancho:
/// solo baja el margen interior para que el texto tenga sitio junto a la Gota. La Gota va quieta: en la pantalla de
/// detrás ya se mueve la del «+». VoiceOver lee el título y «Yala IA: <mensaje>». Lo pide quien abre el globo con la
/// mascota encendida (`AyudaConGota.ayudaLlevaGota`); sin ella, el icono, el título y el mensaje de siempre.
struct HintPopoverContent: View {
    let iconName: String
    let iconColor: Color
    let title: String
    let message: String
    var conMascota: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            if conMascota {
                Text(title)
                    .font(DS.Typography.labelSmall)
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)
                GotaQueHabla(sitio: .ayuda, dice: AyudaConGota.globo(message))
                    .mascotaSinAnimar()
            } else {
                Label {
                    Text(title)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(.primary)
                } icon: {
                    Image(systemName: iconName)
                        .font(DS.Typography.caption)
                        .foregroundStyle(iconColor)
                }

                Text(message)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(DS.Spacing.xxs)
            }
        }
        .padding(conMascota ? DS.Spacing.md : DS.Spacing.lg)
        .frame(width: 280, alignment: .leading)
    }
}
