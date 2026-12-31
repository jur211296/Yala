//
//  RevocarEnlacePresentation.swift
//  Yala
//
//  La pregunta antes de revocar un enlace de invitación desde Miembros (YAL-892).
//

import SwiftUI

/// «¿Revocar este enlace?». Una alerta y no un diálogo: pinta siempre las dos salidas.
struct RevocarEnlacePresentation: ViewModifier {
    @Binding var enlace: EnlaceDeGrupo?
    @Binding var isPresented: Bool
    let onConfirm: (EnlaceDeGrupo) -> Void

    func body(content: Content) -> some View {
        content.alert(L10n.EnlacesDeGrupo.revocarPregunta, isPresented: $isPresented, presenting: enlace) { enlace in
            Button(L10n.EnlacesDeGrupo.revocar, role: .destructive) { onConfirm(enlace) }
                .accessibilityIdentifier("group_invite_link_revoke_confirm")
            Button(L10n.Common.cancel, role: .cancel) {}
                .accessibilityIdentifier("group_invite_link_revoke_cancel")
        } message: { _ in
            Text(L10n.EnlacesDeGrupo.revocarDetalle)
        }
    }
}
