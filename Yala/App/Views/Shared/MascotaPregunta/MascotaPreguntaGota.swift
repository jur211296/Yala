//
//  MascotaPreguntaGota.swift
//  Yala
//
//  La Gota de «La Gota pregunta»: se mueve una vez al aparecer (y con cada pregunta nueva) y se queda quieta. Con
//  «Reducir movimiento» no se mueve. Para VoiceOver es decoración: lo que dice está en su globo.
//

import SwiftUI

struct MascotaPreguntaGota: View {
    let momento: MascotaPreguntaMomento
    var lado: CGFloat = MascotaPreguntaLogic.lado

    @Environment(\.accessibilityReduceMotion) private var reducirMovimiento
    @Environment(\.mascotaAnimacionPermitida) private var animacionPermitida
    @State private var desde: Date?

    var body: some View {
        ConEstiloMascotaPregunta { estilo in
            Group {
                if let desde {
                    TimelineView(.animation(minimumInterval: MascotaGota.intervalo)) { linea in
                        lienzo(momento.pose(segundo: linea.date.timeIntervalSince(desde)), paleta: estilo.paleta)
                    }
                } else {
                    lienzo(momento.pose(segundo: nil), paleta: estilo.paleta)
                }
            }
        }
        .frame(width: lado, height: lado)
        .accessibilityHidden(true)
        .task { await moverUnaVez() }
    }

    private func lienzo(_ pose: MascotaPose, paleta: MascotaPaleta) -> some View {
        Canvas { ctx, _ in
            MascotaDibujo.pintar(&ctx, lado: lado, estado: momento.estado, pose: pose, paleta: paleta, sombra: true,
                                 encuadre: .completo)
        }
    }

    private func moverUnaVez() async {
        guard MascotaGota.anima(pedida: true, permitida: animacionPermitida, reducirMovimiento: reducirMovimiento) else {
            return
        }
        desde = Date()
        do {
            try await Task.sleep(for: .seconds(momento.duracion))
        } catch {
            return
        }
        desde = nil
    }
}

/// La Gota al lado de su globo, con lo que sea dentro.
struct MascotaPreguntaGlobo<Contenido: View>: View {
    let momento: MascotaPreguntaMomento
    var lado: CGFloat = MascotaPreguntaLogic.lado
    /// Cambia con cada pregunta: la Gota vuelve a saludar.
    let identidad: String
    @ViewBuilder let contenido: () -> Contenido

    var body: some View {
        ConEstiloMascotaPregunta { estilo in
            HStack(alignment: .top, spacing: DS.Spacing.xxs) {
                MascotaPreguntaGota(momento: momento, lado: lado)
                    .id(identidad)
                contenido()
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.vertical, DS.Spacing.md)
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .padding(.leading, GloboConCola.colaAncho)
                    .background(estilo.tarjeta, in: GloboConCola(colaCentroY: lado / 2))
                    .overlay(GloboConCola(colaCentroY: lado / 2).stroke(estilo.borde, lineWidth: 1))
            }
        }
        .mascotaContexto(.bienvenida)
    }
}
