//
//  BandejaBarraGuardarListos.swift
//  Yala
//
//  «Guardar los N listos» en una barra fija abajo, como «Guardar» en Nuevo registro (encabezado B de la Bandeja, card
//  YAL-457). Solo sale con borradores listos (`BandejaEncabezadoLogica.muestraBarraGuardar`); con la Bandeja al día no hay
//  barra.
//
//  En `.safeAreaBar` y no en `.safeAreaInset`: la lista que pasa por debajo se difumina en vez de leerse a través del
//  botón (regla de `swiftui-ds.md`, «Los botones fijos debajo de un scroll»). El modificador está siempre puesto y lo que
//  cambia es su contenido: ponerlo o quitarlo rehace la vista que envuelve.
//

import SwiftUI

struct BandejaBarraGuardarListos<Boton: View>: ViewModifier {
    let muestra: Bool
    @ViewBuilder let boton: () -> Boton

    func body(content: Content) -> some View {
        content.safeAreaBar(edge: .bottom, spacing: DS.Spacing.sm) {
            if muestra {
                boton()
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.bottom, DS.Spacing.sm)
            }
        }
    }
}
