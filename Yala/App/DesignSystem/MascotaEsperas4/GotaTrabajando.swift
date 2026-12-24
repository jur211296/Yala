//
//  GotaTrabajando.swift
//  Yala
//
//  La Gota grande de las esperas de la cuenta, iCloud, la divisa y la invitación (maquetas D3, C1, C2 y C6 de
//  `docs/propuestas/2026-12-22-maquetas-bandeja-y-esperas/`, card YAL-728).
//
//  Por qué no es `MascotaGota`: allí el gesto sigue el reloj de la app, y una espera corta puede caer en el tramo del ciclo
//  en que la Gota descansa sin su objeto. Aquí el gesto cuenta desde que empieza la espera, justo antes de que asome.
//
//  - `repite: true` mientras se espera; `false` al terminar: hace el gesto una vez y se queda como acabó.
//  - Con «Reducir movimiento», o dentro de `.mascotaSinAnimar()`, quieta con la cara y el objeto del gesto.
//  - Quien la monta pone `.mascotaContexto(.bienvenida)`: en una pantalla de uso se toparía en 64 pt.
//

import SwiftUI

/// Los tamaños de la Gota en estas pantallas, los de las maquetas.
enum GotaTrabajandoLado {
    static let cuenta: CGFloat = 180
    static let restaurar: CGFloat = 160
    static let divisa: CGFloat = 150
    static let invitacion: CGFloat = 190

    /// Con texto de accesibilidad el sitio es para el texto: la Gota baja al «grande» de siempre.
    static func visible(_ base: CGFloat, tipoDeLetra: DynamicTypeSize) -> CGFloat {
        tipoDeLetra.isAccessibilitySize ? min(base, MascotaLado.grande) : base
    }
}

/// El gesto contado desde su principio, como función pura.
enum GotaTrabajandoGesto {
    /// En qué segundo del ciclo empieza: el objeto asoma en el 0,77.
    static let arranque: Double = 0.7
    /// Dónde se detiene un gesto que se hace una vez: hecho el salto y con el objeto a la vista.
    static let final: Double = 3.5
    static let duracionUnaVez: Double = final - arranque

    static func pose(_ estado: MascotaEstado, segundo t: Double, repite: Bool) -> MascotaPose {
        let segundo = max(0, t) + arranque
        return MascotaPose.en(estado, segundo: repite ? segundo : min(segundo, final))
    }
}

struct GotaTrabajando: View {
    let estado: MascotaEstado
    let lado: CGFloat
    var repite: Bool = true
    /// En la bienvenida el fondo es fijo y la Gota va en el índigo de la marca; en lo demás, del color del tema.
    var enLaBienvenida: Bool = false

    @Environment(\.yalaTheme) private var theme
    @Environment(\.colorScheme) private var esquema
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.mascotaContexto) private var contexto

    private var cuerpo: Color { enLaBienvenida ? .electricIndigo : theme.accent }
    private var fondoOscuro: Bool { enLaBienvenida || esquema == .dark }

    var body: some View {
        if let visible = MascotaReglas.ladoVisible(
            base: GotaTrabajandoLado.visible(lado, tipoDeLetra: tipoDeLetra), contexto: contexto, tipoDeLetra: tipoDeLetra) {
            GotaTrabajandoLienzo(estado: estado, lado: visible, paleta: MascotaPaleta(cuerpo: cuerpo), repite: repite)
                // Cada gesto empieza su propia cuenta.
                .id(estado)
                .background {
                    EllipticalGradient(colors: [cuerpo.opacity(fondoOscuro ? 0.26 : 0.16), cuerpo.opacity(0)],
                                       center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                        .frame(width: visible * 1.7, height: visible * 1.2)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

private struct GotaTrabajandoLienzo: View {
    let estado: MascotaEstado
    let lado: CGFloat
    let paleta: MascotaPaleta
    let repite: Bool

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida
    @State private var desde = Date()
    @State private var terminado = false

    private var seMueve: Bool {
        MascotaGota.anima(pedida: true, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento)
    }

    var body: some View {
        Group {
            if !seMueve {
                lienzo(.quieta(estado))
            } else if terminado {
                lienzo(GotaTrabajandoGesto.pose(estado, segundo: GotaTrabajandoGesto.duracionUnaVez, repite: false))
            } else {
                TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                    lienzo(GotaTrabajandoGesto.pose(estado, segundo: linea.date.timeIntervalSince(desde), repite: repite))
                }
            }
        }
        .frame(width: lado, height: lado)
        .task(id: repite) {
            guard !repite else { return }
            do {
                try await Task.sleep(for: .seconds(GotaTrabajandoGesto.duracionUnaVez))
            } catch {
                return
            }
            terminado = true
        }
    }

    private func lienzo(_ pose: MascotaPose) -> some View {
        Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: estado, pose: pose, paleta: paleta, sombra: true,
                                 encuadre: .completo)
        }
        .frame(width: lado, height: lado)
    }
}
