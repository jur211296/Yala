//
//  MascotaPreguntaEstilo.swift
//  Yala
//
//  Los colores de «La Gota pregunta»: los del tema en toda la app y los de la bienvenida, que siempre es oscura y no
//  depende del tema.
//

import SwiftUI

struct MascotaPreguntaEstilo {
    let texto: Color
    let secundario: Color
    let tarjeta: Color
    let borde: Color
    let acento: Color
    let elegida: Color
    let vacio: Color
    let paleta: MascotaPaleta

    static func delTema(_ theme: YalaTheme) -> MascotaPreguntaEstilo {
        MascotaPreguntaEstilo(
            texto: .primary, secundario: .secondary, tarjeta: theme.card, borde: theme.cardBorder,
            acento: theme.accent, elegida: theme.accent.opacity(0.14), vacio: Color.primary.opacity(0.15),
            paleta: MascotaPaleta(tema: theme)
        )
    }

    static let bienvenida = MascotaPreguntaEstilo(
        texto: .white, secundario: .white.opacity(0.7), tarjeta: .white.opacity(0.1), borde: .white.opacity(0.14),
        acento: .electricIndigo, elegida: .white.opacity(0.18), vacio: .white.opacity(0.18),
        paleta: MascotaPaleta(cuerpo: .electricIndigo)
    )
}

extension EnvironmentValues {
    /// `true` dentro de la bienvenida: las piezas van con sus colores fijos y no con los del tema.
    @Entry var mascotaPreguntaEnBienvenida: Bool = false
}

/// Da a una pieza sus colores, los del tema o los de la bienvenida.
struct ConEstiloMascotaPregunta<Contenido: View>: View {
    @ViewBuilder let contenido: (MascotaPreguntaEstilo) -> Contenido

    @Environment(\.yalaTheme) private var theme
    @Environment(\.mascotaPreguntaEnBienvenida) private var enBienvenida

    var body: some View {
        contenido(enBienvenida ? .bienvenida : .delTema(theme))
    }
}
