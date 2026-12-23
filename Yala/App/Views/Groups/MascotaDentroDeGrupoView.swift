//
//  MascotaDentroDeGrupoView.swift
//  Yala
//
//  La Gota dentro de un grupo: la de 56 pt con su globo, como en Compartido. La apaga «Grupos» en Ajustes › Yala IA, y
//  entonces no ocupa sitio. Con texto de accesibilidad, si la Gota no cabe, la frase va en una tarjeta.
//

import SwiftUI

struct MascotaDentroDeGrupoView: View {
    let dice: MascotaDentroDeGrupo

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: .grupos) {
            GotaConFrase(sitio: .grupos, estado: dice.estado, frase: dice.frase, identificador: dice.identificador) {
                Text(dice.frase)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .solidCard(padding: DS.Spacing.md, radius: DS.Radius.lg)
                    .accessibilityIdentifier(dice.identificador)
            }
        }
    }
}
