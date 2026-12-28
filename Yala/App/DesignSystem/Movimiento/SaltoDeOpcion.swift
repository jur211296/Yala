//
//  SaltoDeOpcion.swift
//  Yala
//
//  Tocar el «+» (YAL-29, opción C): las opciones de la hoja saltan a su sitio una tras otra. El abanico de mantener
//  pulsado conserva su propio movimiento.
//

import SwiftUI

private struct SaltoDeOpcion: ViewModifier {
    let puesto: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dentro = false

    func body(content: Content) -> some View {
        let fuera = Movimiento.activo(reduceMotion: reduceMotion) && !dentro
        let espera = Movimiento.esperaDeOpcion(puesto)
        content
            .animation(Movimiento.resorte.delay(espera)) {
                $0
                    .scaleEffect(fuera ? Movimiento.escalaDeOpcion : 1)
                    .offset(y: fuera ? Movimiento.subidaDeOpcion : 0)
            }
            .animation(Movimiento.aparicion.delay(espera)) {
                $0.opacity(fuera ? 0 : 1)
            }
            .onAppear { dentro = true }
    }
}

extension View {
    /// Una opción de la hoja del «+» entra saltando, en su puesto.
    func saltoDeOpcion(puesto: Int) -> some View {
        modifier(SaltoDeOpcion(puesto: puesto))
    }
}
