//
//  MascotaInfoCirculo.swift
//  Yala
//
//  El (i) de ayuda con la mascota dentro (decisión de Jürgen del 14-dic-2026: «la mascota va dentro del ícono (i) del
//  título, y en todos los (i) de la app»). No hubo maqueta del (i): la variante A es la lectura más literal y
//  conservadora —el círculo de hoy con la Gota en reposo, quieta, en lugar del «?»—, y B y C quedan dibujadas en el
//  arnés y en el artifact de la pieza 1 para que Jürgen elija si quiere otra.
//
//  Cómo lo usa una pieza: en la etiqueta de su botón de ayuda, `InfoAyudaEtiqueta()` en lugar de
//  `WidgetHelpCircleLabel()`. Con la mascota apagada pinta exactamente el de siempre. El botón conserva su etiqueta de
//  accesibilidad y su área táctil: esta vista solo cambia el dibujo.
//
//  Solo en la app: usa el tema, `contentControlFill` y `AppPreferences`.
//

import SwiftUI

/// El círculo de ayuda con la Gota. Quieta siempre: hay muchos (i) en una pantalla y a este tamaño el gesto no se lee.
struct MascotaInfoCirculo: View {
    enum Variante: CaseIterable {
        /// Recomendada. El círculo de hoy (superficie del contenido, 22 pt) con la Gota en reposo dentro.
        case circuloConGota
        /// La Gota sola, sin círculo, del tamaño del círculo.
        case gotaSola
        /// El «?» de hoy con una Gota pequeña asomando abajo a la derecha.
        case preguntaConGotaEnLaEsquina
    }

    var lado: CGFloat = DS.Panel.widgetAccessorySize
    var variante: Variante = .circuloConGota

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        switch variante {
        case .circuloConGota:
            gota(lado: lado * 0.8)
                .frame(width: lado, height: lado)
                .contentControlFill(Circle())
        case .gotaSola:
            gota(lado: lado)
        case .preguntaConGotaEnLaEsquina:
            WidgetHelpCircleLabel()
                .frame(width: lado, height: lado)
                .overlay(alignment: .bottomTrailing) {
                    gota(lado: lado * 0.55).offset(x: lado * 0.2, y: lado * 0.15)
                }
        }
    }

    private func gota(lado: CGFloat) -> some View {
        MascotaGota(estado: .reposo, lado: lado, paleta: MascotaPaleta(tema: theme), animada: false, sombra: false,
                    encuadre: .cuerpo, creceConTexto: false)
    }
}

/// La etiqueta del botón de ayuda de toda la app: la Gota si la mascota está encendida; el «?» de siempre si no.
struct InfoAyudaEtiqueta: View {
    @Environment(AppPreferences.self) private var appPreferences

    var body: some View {
        if appPreferences.muestraMascota(en: .ayuda) {
            MascotaInfoCirculo()
        } else {
            WidgetHelpCircleLabel()
        }
    }
}
