//
//  BuscandoAvisoBancoView.swift
//  Yala
//
//  «Buscando el movimiento del banco…» mientras dura `BusquedaAvisoBanco` (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`): mejor eso que una Bandeja vacía en silencio. Dos formas:
//  en lugar del vacío, o como aviso encima de los borradores que ya hay.
//

import SwiftUI

struct BuscandoAvisoBancoView: View {

    enum Forma {
        /// En lugar de «No tienes pendientes».
        case vacio
        /// Encima de la lista.
        case aviso
    }

    let forma: Forma

    var body: some View {
        switch forma {
        case .vacio:
            VStack(spacing: DS.Spacing.md) {
                ProgressView()
                    .controlSize(.large)
                Text(L10n.Inbox.bankSearchTitle)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                Text(L10n.Inbox.bankSearchMessage)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thSecondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, DS.Spacing.xl)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("inbox_bank_search")
        case .aviso:
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                ProgressView()
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Inbox.bankSearchTitle)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thPrimaryText)
                    Text(L10n.Inbox.bankSearchMessage)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .contentControlFill(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("inbox_bank_search")
        }
    }
}
