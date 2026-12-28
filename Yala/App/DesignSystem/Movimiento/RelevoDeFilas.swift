//
//  RelevoDeFilas.swift
//  Yala
//
//  Una lista ordenada por importe que cambia de período (YAL-29, opción C). En la maqueta las filas viajaban a su puesto
//  nuevo y, al cruzarse, sus nombres se pisaban. Aquí ninguna viaja: la que conserva su puesto se queda y hace rodar su
//  cifra; la que cambia de puesto se va en el acto y entra, con el resorte, donde le toca. Dos nombres nunca comparten
//  sitio, ni un cuadro.
//

import SwiftUI

struct FilaConPuesto<Fila: Identifiable>: Identifiable {
    struct Clave: Hashable {
        let fila: Fila.ID
        /// `nil` sin movimiento: la fila es la misma esté donde esté, como siempre.
        let puesto: Int?
    }

    let id: Clave
    let puesto: Int
    let fila: Fila
}

enum RelevoDeFilas {
    static func conPuesto<Fila: Identifiable>(_ filas: [Fila], movimiento: Bool) -> [FilaConPuesto<Fila>] {
        filas.enumerated().map { puesto, fila in
            FilaConPuesto(id: .init(fila: fila.id, puesto: movimiento ? puesto : nil), puesto: puesto, fila: fila)
        }
    }
}

/// Desde dónde entra una fila: cerca de su sitio, sin llegar a la de al lado. Nace ya legible, no invisible: el cálculo que
/// sigue al cambio de período ocupa el hilo principal, y una fila que naciera en cero dejaba la lista vacía ese rato.
private struct EntradaDeFila: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(phase.isIdentity ? 1 : 0.94)
            .offset(y: phase.isIdentity ? 0 : 12)
            .blur(radius: phase.isIdentity ? 0 : 2)
            .opacity(phase.isIdentity ? 1 : 0.4)
    }
}

/// La dona nueva: se reconstruye entera con cada dato (interpolar sus sectores provocaba cierres) y entra con el resorte.
private struct EntradaDeDona: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(phase.isIdentity ? 1 : 0.86)
            .rotationEffect(.degrees(phase.isIdentity ? 0 : -24))
            .opacity(phase.isIdentity ? 1 : 0.4)
    }
}

extension AnyTransition {
    /// Con su propia animación: dentro de una pestaña `ContentView` apaga la de la transacción. La salida, en el acto.
    static func relevoDeFila(puesto: Int, movimiento: Bool) -> AnyTransition {
        guard movimiento else { return .identity }
        let entra = Movimiento.resorte.delay(Movimiento.esperaDeFila(puesto))
        return .asymmetric(insertion: AnyTransition(EntradaDeFila()).animation(entra), removal: .identity)
    }

    static func relevoDeDona(movimiento: Bool) -> AnyTransition {
        guard movimiento else { return .identity }
        return .asymmetric(
            insertion: AnyTransition(EntradaDeDona()).animation(Movimiento.resorte), removal: .identity)
    }
}
