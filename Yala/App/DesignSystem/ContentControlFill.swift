//
//  ContentControlFill.swift
//  Yala
//
//  El fondo de un control que vive DENTRO del contenido que se desplaza: el «?» de los widgets y de los héroes, los
//  círculos de las cabeceras de sección, la píldora de período, los chips de cuentas, de filtro y rápidos, «Hoy».
//
//  Sin vidrio (opción B de Jürgen, 5-dic-2026, tirones 2.3.1 · 4). Un vidrio que se mueve con el scroll se recalcula en
//  cada cuadro: medido en el iPhone 14 con 3.100 registros, desplazar el Panel pedía ~890 actualizaciones de SwiftUI
//  por cuadro, la mayoría de esos vidrios (el «?» de cada widget, ~129); con esta pieza, ~126
//  (docs/rendimiento-2-3-1/04-desplazar-medicion.md). El vidrio se queda en lo que flota: la barra de arriba, la de
//  pestañas y el «+».
//
//  El tono, también de Jürgen (5-dic, 09:28, con su referencia): el contraste sale de una superficie blanca sobre el
//  fondo gris claro, con sombra suave, no de rellenar el botón de gris («demasiado gris»). En los temas oscuros, la
//  misma idea: una superficie un poco más clara que el fondo (+12 % de blanco, el tono medido del vidrio de antes).
//  La sombra es de estilo de relleno, como la de las tarjetas (`ThemeSurface`): no cambia al desplazar.
//
//  Un control nuevo dentro de una página que se desplaza usa esta pieza, no `.glassEffect` ni un relleno propio: así
//  todas las pantallas que comparten la píldora, las cabeceras y el «?» tienen el mismo estilo.
//
//  Jürgen eligió esta (variante A, 5-dic) frente a la misma con el contorno fino de las tarjetas.
//

import SwiftUI

extension DS {
    enum ContentControl {
        /// Superficie de los temas oscuros: un poco más clara que el fondo.
        static let darkSurface = Color.white.opacity(0.12)
    }
}

extension View {
    /// Fondo de un control dentro del contenido que se desplaza. `tint` sustituye la superficie donde el control va
    /// sobre un fondo propio (la paleta de una tarjeta de cuenta).
    func contentControlFill<S: Shape>(_ shape: S, tint: Color? = nil) -> some View {
        modifier(ContentControlFillModifier(shape: shape, tint: tint))
    }
}

private struct ContentControlFillModifier<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.yalaTheme) private var theme

    func body(content: Content) -> some View {
        content.background {
            shape.fill(surface.shadow(.drop(color: shadowColor, radius: 6, y: 2)))
        }
    }

    private var dark: Bool { scheme == .dark }

    private var surface: Color {
        if let tint { return tint }
        return dark ? DS.ContentControl.darkSurface : theme.card
    }

    private var shadowColor: Color {
        if tint != nil { return .clear }
        return Color.black.opacity(dark ? 0.30 : 0.07)
    }
}
