//
//  InvitacionPorCorreoRow.swift
//  Yala
//
//  La fila de Miembros de alguien a quien invitaste por correo: «Invitación enviada a a…@gmail.com», cuándo y «Reenviar».
//

import SwiftUI

struct InvitacionPorCorreoRow: View {
    let invitacion: InvitacionPorCorreo
    /// Ya se reenvió con esta pantalla abierta.
    let reenviada: Bool
    let ocupada: Bool
    let onReenviar: () -> Void

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 36 // A11Y-DT: @ScaledMetric

    private var correo: String { InvitarPorCorreoLogic.enmascarar(invitacion.correo) }

    private var cuando: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = LanguageManager.resolved.locale
        formatter.dateTimeStyle = .named
        let calendar = Calendar.current
        let dias = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: invitacion.enviada), to: calendar.startOfDay(for: .now)).day ?? 0
        return formatter.localizedString(from: DateComponents(day: -max(0, dias)))
    }

    var body: some View {
        AdaptiveRowStack {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "envelope")
                    .font(DS.Typography.label)
                    .foregroundStyle(.secondary)
                    .frame(width: avatarSize, height: avatarSize)
                    .background(Color.secondary.opacity(0.15), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    // Con el separador invisible el correo baja entero de línea, no partido en «a…» y «@gmail.com».
                    Text(L10n.InvitarPorCorreo.fila(correo.replacing("…@", with: "…\u{2060}@")))
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(L10n.InvitarPorCorreo.fila(correo))
                    Text(cuando)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("invite_email_row")
            }
        } trailing: {
            if reenviada {
                Image(systemName: "checkmark")
                    .font(DS.Typography.label)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(L10n.InvitarPorCorreo.reenviada)
            } else {
                Button(L10n.InvitarPorCorreo.reenviar, action: onReenviar)
                    .font(DS.Typography.label)
                    .foregroundStyle(theme.accentText)
                    .buttonStyle(.plain)
                    .disabled(ocupada)
                    .accessibilityIdentifier("invite_email_resend")
            }
        }
    }
}
