//
//  BandejaIAAvisoView.swift
//  Yala
//
//  Aviso discreto arriba de la Bandeja para aceptar el permiso de IA (opción A de Jürgen del 4-dic-2026). Sale con la
//  capa de IA liviana encendida y sin el permiso vigente (`BandejaIAAvisoLogic`); «Activar la IA» abre el permiso de
//  siempre (`.aiConsentAlert`, texto `AIConsentRevision.processing`) y la X lo cierra por 30 días.
//
//  El aviso es dueño de su alerta (un solo anchor por observable, como `GroupBridgeLeftoversNotice`): la Bandeja ya
//  cuelga muchas presentaciones.
//

import SwiftUI

struct BandejaIAAvisoView: View {

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lo vuelve a medir quien lo monta (al aparecer la Bandeja). Aquí se apaga al cerrarlo o al aceptar el permiso.
    @Binding var isShown: Bool

    @State private var showsConsent = false
    @State private var pendingInput: PendingAIInput = .image

    var body: some View {
        VStack(spacing: DS.Spacing.none) {
            if isShown { card.transition(.opacity) }
        }
        .dsAnimation(DS.Animation.appear, value: isShown, reduceMotion: reduceMotion)
        .aiConsentAlert(isPresented: $showsConsent, pendingInput: $pendingInput) { _ in
            // Aceptado: los cargos que lleguen desde ahora pasan por la IA (`BandejaIAServicio.lanzar` lo mira en cada
            // tanda). El aviso ya no tiene nada que pedir.
            isShown = BandejaIAAvisoLogic.showsNow()
        }
    }

    private var card: some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            Image(systemName: "sparkles")
                .font(DS.Typography.title)
                .foregroundStyle(theme.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(BandejaIAAvisoText.title)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(BandejaIAAvisoText.message)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    showsConsent = true
                } label: {
                    Text(BandejaIAAvisoText.activate)
                        .font(DS.Typography.labelSmall)
                        .foregroundStyle(theme.accentText)
                        .padding(.vertical, DS.Spacing.xxs)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("inbox_ai_notice_activate")
            }
            Spacer(minLength: 0)
            Button {
                BandejaIAAvisoLogic.recordDismissal(in: .standard, now: .now)
                DS.Haptic.selection()
                isShown = false
            } label: {
                Image(systemName: "xmark")
                    .font(DS.Typography.caption)
                    .foregroundStyle(.thSecondaryText)
                    .frame(minWidth: DS.Button.actionSize, minHeight: DS.Button.actionSize, alignment: .topTrailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(BandejaIAAvisoText.dismiss)
            .accessibilityIdentifier("inbox_ai_notice_dismiss")
        }
        .padding(DS.Spacing.md)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: DS.Radius.lg))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("inbox_ai_notice")
    }
}
