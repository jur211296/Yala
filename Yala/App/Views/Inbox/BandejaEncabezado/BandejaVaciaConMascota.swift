//
//  BandejaVaciaConMascota.swift
//  Yala
//
//  La Bandeja al día (punto 8 de la mascota «Yala IA», card YAL-457): Yala IA en reposo en el sitio del icono de la
//  bandeja vacía, con el texto de siempre. Con la mascota apagada, o con «Vacíos, errores y carga» apagado, el vacío de
//  siempre (`YalaEmptyState` con su icono).
//
//  Misma forma que `YalaEmptyState` (separaciones, letra, márgenes): solo cambia el icono por la Gota. Va aparte y no
//  como parámetro de `YalaEmptyState` porque ese componente es de otra pieza (vacíos y errores) y aquí la cara es otra:
//  reposo, no ayuda.
//

import SwiftUI

struct BandejaVaciaConMascota: View {
    let title: String
    let message: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme

    var body: some View {
        if appPreferences.muestraMascota(en: .vaciosErroresCarga) {
            VStack(spacing: DS.Spacing.lg) {
                // Quieta por defecto: en reposo y como decoración, VoiceOver lee el título y el texto.
                MascotaGota(estado: .reposo, lado: MascotaLado.mediano, paleta: MascotaPaleta(tema: theme))

                VStack(spacing: DS.Spacing.sm) {
                    Text(title)
                        .font(DS.Typography.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)

                    Text(message)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        // Con el texto explicativo arriba, en el iPhone SE la frase se quedaba en una línea con «…».
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(DS.Spacing.xxxl)
            .frame(maxWidth: .infinity)
            // La Gota no se lee (es decoración): el id va en el contenedor, para que las pruebas la encuentren.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("inbox_empty_mascota")
        } else {
            YalaEmptyState(icon: "tray", title: title, message: message)
        }
    }
}
