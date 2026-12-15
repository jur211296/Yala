//
//  InfoConMascota.swift
//  Yala
//
//  El (i) que acompaña a un texto de ayuda (o abre una) con la Gota dentro: pieza 9 de la mascota «Yala IA» (decisión
//  de Jürgen del 14-dic-2026, «la mascota va en todos los (i) de la app»). Pinta la misma variante que los botones de
//  ayuda (`MascotaInfoCirculo`); con la mascota apagada, el (i) que cada pantalla tenía, que es distinto en cada una y
//  por eso lo pasa quien llama. Un botón que hoy pinta el «?» usa `InfoAyudaEtiqueta`, no esta.
//
//  Es decoración para VoiceOver: lo que se lee es el texto de al lado o la etiqueta del botón. No sirve en extensiones
//  ni widgets (lee `AppPreferences`).
//

import SwiftUI

struct InfoConMascota<DeHoy: View>: View {
    @ViewBuilder let deHoy: DeHoy

    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: .ayuda) {
            MascotaInfoCirculo()
                // Junto a un texto alineado por línea base, el círculo va centrado con la primera línea.
                .widgetHelpCircleAlignment()
                .accessibilityHidden(true)
        } else {
            deHoy
        }
    }
}
