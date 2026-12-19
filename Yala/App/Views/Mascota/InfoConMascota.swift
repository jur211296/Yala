//
//  InfoConMascota.swift
//  Yala
//
//  El (i) que acompaña a un texto de ayuda (o abre una). Entre el 14 y el 19-dic-2026 llevaba la Gota dentro con la
//  mascota encendida; desde la opción 3A de la revisión profunda de la mascota (card YAL-621, «vuelven los «?»») pinta
//  siempre el (i) que cada pantalla tenía, que es distinto en cada una y por eso lo pasa quien llama. La Gota va dentro
//  de la ayuda que se abre, no en el botón (`AyudaConGota`). Un botón que pinta el «?» usa `InfoAyudaEtiqueta`.
//
//  Se queda como pieza compartida para que el (i) de toda la app se decida en un solo sitio.
//

import SwiftUI

struct InfoConMascota<DeHoy: View>: View {
    @ViewBuilder let deHoy: DeHoy

    var body: some View {
        if AyudaConGota.etiquetaLlevaGota {
            MascotaInfoCirculo()
                // Junto a un texto alineado por línea base, el círculo va centrado con la primera línea.
                .widgetHelpCircleAlignment()
                .accessibilityHidden(true)
        } else {
            deHoy
        }
    }
}
