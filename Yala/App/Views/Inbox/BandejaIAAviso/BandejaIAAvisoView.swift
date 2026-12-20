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
    @Environment(AppPreferences.self) private var appPreferences

    /// Lo vuelve a medir quien lo monta (al aparecer la Bandeja). Aquí se apaga al cerrarlo o al aceptar el permiso.
    @Binding var isShown: Bool

    @State private var showsConsent = false
    @State private var pendingInput: PendingAIInput = .image

    var body: some View {
        VStack(spacing: DS.Spacing.none) {
            if isShown {
                if appPreferences.muestraMascota(en: .ia) {
                    gota.transition(.opacity)
                } else {
                    card.transition(.opacity)
                }
            }
        }
        .dsAnimation(DS.Animation.appear, value: isShown, reduceMotion: reduceMotion)
        .aiConsentAlert(isPresented: $showsConsent, pendingInput: $pendingInput) { _ in
            // Aceptado: los cargos que lleguen desde ahora pasan por la IA (`BandejaIAServicio.lanzar` lo mira en cada
            // tanda). El aviso ya no tiene nada que pedir.
            isShown = BandejaIAAvisoLogic.showsNow()
        }
    }

    /// 4A (pieza 3 de la mascota, YAL-622): lo dice la Gota, con «Activar la IA» y «Ahora no» en su globo.
    private var gota: some View {
        GotaQueHabla(sitio: .ia, dice: Self.dice(activar: { showsConsent = true }, cerrar: cerrar))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("inbox_ai_notice")
    }

    /// Lo que dice la Gota: el título en negrita y el porqué; las dos salidas, botones con los ids de siempre.
    @MainActor
    static func dice(activar: @escaping () -> Void, cerrar: @escaping () -> Void) -> GotaDice {
        GotaDice(
            id: "bandeja-ia-aviso", estado: .pidePermiso,
            partes: [.destacado(conPunto(BandejaIAAvisoText.title)), .texto(" " + BandejaIAAvisoText.message)],
            acciones: [
                GotaDice.Accion(id: "activar", texto: BandejaIAAvisoText.activate, estilo: .principal,
                                identificador: "inbox_ai_notice_activate", hacer: activar),
                GotaDice.Accion(id: "cerrar", texto: MascotaChatText.ahoraNo, estilo: .secundaria,
                                identificador: "inbox_ai_notice_dismiss", hacer: cerrar)
            ])
    }

    /// El título era un rótulo sin punto; dicho de corrido, cierra su frase.
    static func conPunto(_ titulo: String) -> String {
        guard let ultimo = titulo.last, !".!?。！？".contains(ultimo) else { return titulo }
        // En japonés y chino, el punto de su escritura.
        let cjk = titulo.unicodeScalars.contains { (0x3040...0x9FFF).contains($0.value) }
        return titulo + (cjk ? "。" : ".")
    }

    /// La X: no vuelve a salir en 30 días.
    private func cerrar() {
        BandejaIAAvisoLogic.recordDismissal(in: .standard, now: .now)
        isShown = false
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
