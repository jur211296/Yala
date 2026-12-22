//
//  YalaIAMascotaSettingsView.swift
//  Yala
//
//  Ajustes › Personalización › Mascota de Yala IA (punto 25 de la mascota, card YAL-452): un solo sitio para apagar a Yala IA o
//  elegir dónde aparece. Armada con las piezas de Ajustes (`YalaSettingsList`). El nombre se ve y no se edita (decisión
//  de Jürgen, 14-dic). Las preferencias son las de la pieza 1 (`AppPreferences.mascotaVisible`, `mascotaEnVacios`,
//  `mascotaEnPresupuestos`, `mascotaEnGrupos`), de este dispositivo.
//
//  Con «Mostrar a Yala IA» apagada, la Gota de la cabecera se esconde y los tres sitios quedan desactivados (guardan su
//  valor: al volver a encenderla, cada sitio sigue como estaba). Lo que es la IA misma (chat, voz, borradores, chispa) no
//  depende de nada de aquí.
//

import SwiftUI

struct YalaIAMascotaSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.settingsListIsAlongside) private var settingsListIsAlongside
    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        @Bindable var prefs = appPreferences
        return YalaSettingsList {
            Section {
                cabecera
                    .listRowInsets(EdgeInsets(top: DS.Spacing.lg, leading: DS.Spacing.lg, bottom: DS.Spacing.lg, trailing: DS.Spacing.lg))
            }

            YalaSettingsSection {
                YalaSettingsToggleRow(MascotaVaciosText.mostrar, isOn: $prefs.mascotaVisible)
                    .accessibilityIdentifier("mascota_ajustes_mostrar")
                LabeledContent(MascotaVaciosText.nombre) {
                    Text(MascotaText.nombre)
                        .font(DS.Typography.body)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                }
                .font(DS.Typography.body)
                .foregroundStyle(.thPrimaryText)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("mascota_ajustes_nombre")
            }

            YalaSettingsSection(MascotaVaciosText.dondeAparece) {
                YalaSettingsToggleRow(MascotaVaciosText.vacios, isOn: $prefs.mascotaEnVacios,
                                      isDisabled: !MascotaAjustesReglas.sitiosActivos(maestra: prefs.mascotaVisible))
                    .accessibilityIdentifier("mascota_ajustes_vacios")
                YalaSettingsToggleRow(MascotaVaciosText.presupuestos, isOn: $prefs.mascotaEnPresupuestos,
                                      isDisabled: !MascotaAjustesReglas.sitiosActivos(maestra: prefs.mascotaVisible))
                    .accessibilityIdentifier("mascota_ajustes_presupuestos")
                YalaSettingsToggleRow(MascotaVaciosText.grupos, isOn: $prefs.mascotaEnGrupos,
                                      isDisabled: !MascotaAjustesReglas.sitiosActivos(maestra: prefs.mascotaVisible))
                    .accessibilityIdentifier("mascota_ajustes_grupos")
            } footer: {
                Text(MascotaVaciosText.pie)
            }
        }
        .navigationTitle(MascotaVaciosText.mascota)
        .navigationBarTitleDisplayMode(.inline)
        .yalaScreenBackground(.subtle)
        .swipeBack()
        .toolbar {
            // Con la lista de Ajustes al lado, la lista es la vuelta (como Personalización).
            if !settingsListIsAlongside {
                ToolbarItem(placement: .topBarLeading) {
                    YalaToolbarButton(systemName: "chevron.left", label: L10n.Action.back) {
                        dismiss()
                    }
                }
            }
        }
    }

    /// La Gota y lo que dice. La Gota solo con la maestra encendida; la frase siempre.
    private var cabecera: some View {
        HStack(spacing: DS.Spacing.lg) {
            if appPreferences.muestraMascota(en: .ia) {
                MascotaGota(estado: .bienvenida, lado: MascotaReglas.topeEnUso, paleta: MascotaPaleta(tema: theme), animada: true)
            }
            Text(MascotaVaciosText.saludo)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DS.Spacing.md)
                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
                .accessibilityIdentifier("mascota_ajustes_saludo")
        }
    }
}

/// La regla pura de la pantalla, para las pruebas.
enum MascotaAjustesReglas {
    /// Los interruptores de sitio solo se pueden tocar con la maestra encendida.
    static func sitiosActivos(maestra: Bool) -> Bool { maestra }
}

#if DEBUG
#Preview {
    NavigationStack {
        YalaIAMascotaSettingsView()
    }
    .previewAppPreferences()
}
#endif
