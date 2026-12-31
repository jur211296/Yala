//
//  EnlacesDeGrupoSection.swift
//  Yala
//
//  La sección «Enlaces de invitación» de Miembros (YAL-892, GRU-23). Quien la monta decide si toca (administrador de un
//  grupo de la nube); aquí solo se pinta lo que el modelo sabe.
//

import SwiftUI

struct EnlacesDeGrupoSection: View {
    let model: EnlacesDeGrupoModel
    let onCompartir: (EnlaceDeGrupo) -> Void
    let onCopiar: (EnlaceDeGrupo) -> Void
    let onRevocar: (EnlaceDeGrupo) -> Void

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        switch model.estado {
        case .oculta:
            EmptyView()
        case .lista(let enlaces):
            YalaSettingsSection(L10n.EnlacesDeGrupo.titulo) {
                if enlaces.isEmpty {
                    Text(L10n.EnlacesDeGrupo.vacio)
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("group_invite_links_empty")
                }
                ForEach(enlaces) { enlace in
                    EnlaceDeGrupoRow(
                        enlace: enlace,
                        ocupada: model.revocando == enlace.token,
                        onCompartir: { onCompartir(enlace) },
                        onCopiar: { onCopiar(enlace) },
                        onRevocar: { onRevocar(enlace) }
                    )
                    .disabled(model.revocando != nil)
                }
            }
        case .sinConexion:
            YalaSettingsSection(L10n.EnlacesDeGrupo.titulo) {
                AdaptiveRowStack {
                    Text(L10n.EnlacesDeGrupo.sinConexion)
                        .font(DS.Typography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } trailing: {
                    Button(L10n.Action.retry) { Task { await model.cargar() } }
                        .font(DS.Typography.label)
                        .foregroundStyle(theme.accentText)
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("group_invite_links_retry")
                }
            }
        }
    }
}
