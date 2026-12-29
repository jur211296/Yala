//
//  MascotaBurbuja.swift
//  Yala
//
//  El globo con el que la mascota cuenta en el Panel que se la puede tocar y esconder (card YAL-815). No es modal: flota a
//  su izquierda y el resto del Panel sigue vivo. Tocarlo lo cierra.
//

import SwiftUI

struct MascotaBurbuja: View {
    let aviso: MascotaAviso
    /// Lo que hay entre el margen de la página y la mascota.
    let sitio: CGFloat
    let cerrar: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Con texto de accesibilidad usa todo el sitio que haya; si no, se queda discreto.
    private var ancho: CGFloat { max(0, min(sitio, dynamicTypeSize.isAccessibilitySize ? 440 : 248)) }

    private var texto: String {
        aviso == .primero ? MascotaEscondibleText.burbujaPrimera : MascotaEscondibleText.burbujaSegunda
    }

    var body: some View {
        Button(action: cerrar) {
            HStack(alignment: .top, spacing: DS.Spacing.sm) {
                Text(texto)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "xmark")
                    .font(DS.Typography.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, DS.Spacing.xxs)
            }
            .padding(DS.Spacing.md)
            .padding(.trailing, GloboConCola.colaAncho)
            .background { GloboDeLaMascota() }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // El globo no pasa de aquí: más grande no cabría al lado de la mascota en un iPhone SE.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .frame(width: ancho, alignment: .trailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texto)
        .accessibilityHint(MascotaEscondibleText.cerrar)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { cerrar() }
        .accessibilityAction(.escape) { cerrar() }
        .accessibilityIdentifier("mascota_burbuja")
    }
}

/// El globo de «La Gota que habla» con la cola hacia el otro lado y abajo, a la altura de la cara: si el texto crece, crece
/// hacia arriba y no pisa el «+». Con la misma superficie opaca que el suelo de la mascota.
private struct GloboDeLaMascota: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let forma = GloboConCola(colaCentroY: proxy.size.height - GotaVivaSobreElMasLogic.lado / 2)
            forma.fill(theme.background.shadow(.drop(color: .black.opacity(0.18), radius: 6, y: 2)))
                .overlay(forma.fill(theme.card))
                .overlay(forma.fill(.white.opacity(colorScheme == .dark ? 0.12 : 0)))
                .overlay(forma.stroke(theme.accentText.opacity(colorScheme == .dark ? 0.7 : 0.4), lineWidth: 1))
                .scaleEffect(x: -1)
        }
        .accessibilityHidden(true)
    }
}
