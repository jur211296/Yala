//
//  EnlaceDeGrupoRow.swift
//  Yala
//
//  Una fila de «Enlaces de invitación» en Miembros: cuándo caduca, cuántas veces se usó y un menú «···» como el de cada
//  miembro, con compartir, copiar y revocar.
//

import SwiftUI

struct EnlaceDeGrupoRow: View {
    let enlace: EnlaceDeGrupo
    let ocupada: Bool
    let onCompartir: () -> Void
    let onCopiar: () -> Void
    let onRevocar: () -> Void

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 36 // A11Y-DT: @ScaledMetric

    private var usos: String { L10n.EnlacesDeGrupo.usos(enlace.usos, de: enlace.maxUsos) }

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "link")
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
                .frame(width: iconSize, height: iconSize)
                .background(Color.secondary.opacity(0.15), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                if let caduca = enlace.caduca {
                    Text(L10n.EnlacesDeGrupo.caduca(caduca))
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)
                    Text(usos)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                } else {
                    Text(usos)
                        .font(DS.Typography.body)
                        .foregroundStyle(.primary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("group_invite_link_row")

            Spacer(minLength: DS.Spacing.sm)

            if ocupada {
                ProgressView()
                    .frame(width: DS.Button.actionSize, height: DS.Button.actionSize)
            } else {
                Menu {
                    Button(action: onCompartir) {
                        Label(L10n.UXL12.inviteShare, systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("group_invite_link_share")
                    Button(action: onCopiar) {
                        Label(L10n.EnlacesDeGrupo.copiar, systemImage: "doc.on.doc")
                    }
                    .accessibilityIdentifier("group_invite_link_copy")
                    Button(role: .destructive, action: onRevocar) {
                        Label(L10n.EnlacesDeGrupo.revocar, systemImage: "xmark.circle")
                    }
                    .accessibilityIdentifier("group_invite_link_revoke")
                } label: {
                    Image(systemName: "ellipsis")
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .frame(width: DS.Button.actionSize, height: DS.Button.actionSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.EnlacesDeGrupo.acciones)
                .accessibilityIdentifier("group_invite_link_actions")
            }
        }
        .padding(.vertical, DS.Spacing.xxs)
    }
}
