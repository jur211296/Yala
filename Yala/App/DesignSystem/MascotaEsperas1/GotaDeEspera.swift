//
//  GotaDeEspera.swift
//  Yala
//
//  La Gota grande de una espera: un gesto por paso (maquetas B1 y U1 de
//  `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/`, card YAL-725).
//
//  Por qué no es `MascotaGota`: allí el gesto sigue el reloj de la app, así que un paso de 0,8 s puede caer en el tramo del
//  ciclo en que la Gota está en reposo y sin su objeto. Aquí cada gesto empieza a contar al cambiar de estado, justo antes
//  de que aparezca el objeto (`MascotaEsperaPose.adelanto`).
//
//  - `sigue: true` (mientras se espera): repite el gesto. `sigue: false` (ya terminó): lo hace una vez y se queda quieta.
//  - Con «Reducir movimiento», o dentro de `.mascotaSinAnimar()`, quieta con la cara y el objeto del gesto.
//  - Para VoiceOver es decoración. Va con `.mascotaContexto(.bienvenida)`: en una pantalla de uso se topa en 64 pt.
//

import SwiftUI

/// Los tamaños de la Gota de estas pantallas.
enum MascotaEsperas1Lado {
    /// La Bandeja vacía y «Conciliar con tu banco».
    static let enorme: CGFloat = 160
    /// «Empieza con tu último mes», que además lleva la tarjeta del archivo.
    static let conArchivo: CGFloat = 150

    /// Con texto de accesibilidad el sitio es para el texto: la Gota baja al «grande» de siempre.
    static func visible(_ base: CGFloat, tipoDeLetra: DynamicTypeSize) -> CGFloat {
        tipoDeLetra.isAccessibilitySize ? min(base, MascotaLado.grande) : base
    }
}

/// Las poses de la Gota de espera, como función pura.
enum MascotaEsperaPose {
    /// En qué segundo de su ciclo empieza el gesto: el objeto asoma en el 0,77 y ya está entero en el 1,25.
    static let adelanto: Double = 0.7
    /// Dónde se detiene un gesto que se hace una vez: hecho el salto y con el objeto a la vista.
    static let reposoDelGesto: Double = 3.5

    /// La pose `t` segundos después de empezar el gesto.
    static func pose(_ estado: MascotaEstado, segundo t: Double, sigue: Bool) -> MascotaPose {
        let segundo = max(0, t) + adelanto
        return MascotaPose.en(estado, segundo: sigue ? segundo : min(segundo, reposoDelGesto))
    }

    /// Cuánto se mueve un gesto que se hace una vez.
    static let duracionUnaVez: Double = reposoDelGesto - adelanto
}

struct GotaDeEspera: View {
    let estado: MascotaEstado
    var lado: CGFloat = MascotaEsperas1Lado.enorme
    var sigue: Bool = true

    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto

    var body: some View {
        if let visible = MascotaReglas.ladoVisible(
            base: MascotaEsperas1Lado.visible(lado, tipoDeLetra: tipoDeLetra), contexto: contexto, tipoDeLetra: tipoDeLetra) {
            GotaDeEsperaGesto(estado: estado, lado: visible, sigue: sigue)
                // Cada gesto, su propio reloj.
                .id(estado)
                .background { HaloDeLaGota(ancho: visible * 1.75, alto: visible * 1.25) }
                .accessibilityHidden(true)
        }
    }
}

/// Un gesto desde su principio.
private struct GotaDeEsperaGesto: View {
    let estado: MascotaEstado
    let lado: CGFloat
    let sigue: Bool

    @Environment(\.yalaTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida
    @State private var desde = Date()
    @State private var terminado = false

    /// Terminado el gesto, se queda como acabó; si no se movió, la pose quieta.
    private var poseParada: MascotaPose {
        guard terminado, animacionPermitida, !reducirMovimiento else { return .quieta(estado) }
        return MascotaEsperaPose.pose(estado, segundo: MascotaEsperaPose.duracionUnaVez, sigue: false)
    }

    var body: some View {
        Group {
            if MascotaGota.anima(pedida: !terminado, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento) {
                TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                    LienzoDeLaGota(estado: estado, lado: lado, paleta: MascotaPaleta(tema: theme),
                                   pose: MascotaEsperaPose.pose(estado, segundo: linea.date.timeIntervalSince(desde),
                                                                sigue: sigue))
                }
            } else {
                LienzoDeLaGota(estado: estado, lado: lado, paleta: MascotaPaleta(tema: theme), pose: poseParada)
            }
        }
        .frame(width: lado, height: lado)
        .task(id: sigue) {
            guard !sigue else { return }
            do {
                try await Task.sleep(for: .seconds(MascotaEsperaPose.duracionUnaVez))
            } catch {
                return
            }
            terminado = true
        }
    }
}

/// La Gota en una pose dada.
struct LienzoDeLaGota: View {
    let estado: MascotaEstado
    let lado: CGFloat
    let paleta: MascotaPaleta
    let pose: MascotaPose

    var body: some View {
        Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: estado, pose: pose, paleta: paleta, sombra: true,
                                 encuadre: .completo)
        }
        .frame(width: lado, height: lado)
    }
}

/// La luz suave detrás de la Gota grande, del color del tema.
struct HaloDeLaGota: View {
    let ancho: CGFloat
    let alto: CGFloat

    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var esquema

    var body: some View {
        EllipticalGradient(colors: [theme.accent.opacity(esquema == .dark ? 0.26 : 0.16), theme.accent.opacity(0)],
                           center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
            .frame(width: ancho, height: alto)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
