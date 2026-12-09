//
//  BuscandoAvisoBancoView.swift
//  Yala
//
//  «Buscando el movimiento del banco…» mientras dura `BusquedaAvisoBanco` (ticket
//  `2026-12-06-bandeja-no-se-actualiza-desde-notificacion`): mejor eso que una Bandeja vacía en silencio. Dos formas:
//  en lugar del vacío, o como aviso encima de los borradores que ya hay.
//
//  Si la búsqueda se acaba sin encontrarlo, el aviso se queda y lo dice (ticket
//  `2026-12-07-movimiento-banco-perdido-bandeja`): sin la rueda, «Aparecerá aquí en cuanto llegue.» y «Reintentar».
//  Antes desaparecía sin decir nada y la persona no sabía si el movimiento se había perdido.
//

import SwiftUI

struct BuscandoAvisoBancoView: View {

    enum Forma {
        /// En lugar de «No tienes pendientes».
        case vacio
        /// Encima de la lista.
        case aviso
    }

    enum Estado {
        /// La búsqueda sigue: rueda y «Buscando…».
        case buscando
        /// La búsqueda se acabó sin encontrarlo: lo dice y ofrece reintentar.
        case sinLlegar
    }

    let forma: Forma
    var estado: Estado = .buscando
    var alReintentar: () -> Void = {}

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        switch (forma, estado) {
        case (.vacio, .buscando):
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
        case (.vacio, .sinLlegar):
            VStack(spacing: DS.Spacing.md) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(DS.Typography.title2)
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityHidden(true)
                Text(L10n.Inbox.bankSearchMessage)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("inbox_bank_not_arrived")
                botonReintentar
            }
            .padding(.horizontal, DS.Spacing.xl)
        case (.aviso, .buscando):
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
        case (.aviso, .sinLlegar):
            HStack(alignment: .center, spacing: DS.Spacing.md) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.thSecondaryText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(L10n.Inbox.bankSearchMessage)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(.thPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("inbox_bank_not_arrived")
                    botonReintentar
                }
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .contentControlFill(RoundedRectangle(cornerRadius: DS.Radius.lg))
        }
    }

    /// «Reintentar»: vuelve a preguntar a la cola y a la nube por ese movimiento.
    private var botonReintentar: some View {
        Button {
            DS.Haptic.selection()
            alReintentar()
        } label: {
            Text(L10n.Action.retry)
                .font(DS.Typography.labelSmall)
                .foregroundStyle(theme.accentText)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("inbox_bank_search_retry")
    }
}
