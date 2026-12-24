//
//  MascotaPregunta.swift
//  Yala
//
//  «La Gota pregunta» (maquetas E1–E4, card YAL-726): la pieza común de los marcos que preguntan paso a paso.
//
//   · Arriba, `MascotaPreguntaCabecera`: lo que se arma, «2 de 4» y los tramos.
//   · Debajo, la tarjeta de lo que se crea, siempre a la vista (la pone cada marco; en el chat, `MascotaPreguntaTira`).
//   · `MascotaPregunta`: la Gota de 72 pt con la pregunta en su globo. Curiosa al preguntar; en el resumen, propone.
//   · Las respuestas, con `MascotaPreguntaOpcion`.
//   · Al final, `MascotaPreguntaFinal`: la Gota celebra.
//
//  Con la mascota apagada, o con un tamaño de texto de accesibilidad, la pregunta va sola y a todo el ancho; lo demás no
//  cambia. Dentro de la bienvenida, que siempre es oscura, `.mascotaPreguntaEnBienvenida` cambia los colores.
//

import SwiftUI

struct MascotaPregunta: View {
    var sitio: MascotaSitio = .bienvenida
    var momento: MascotaPreguntaMomento = .pregunta
    /// Lo que la Gota dice antes de preguntar («¡Mucho gusto, Ana!»).
    var entrada: [String] = []
    let pregunta: String
    var detalle: String? = nil
    /// Cambia con cada pregunta.
    let identidad: String
    /// El identificador del texto de la pregunta.
    let identificador: String
    /// Para llevar VoiceOver a la pregunta nueva.
    var foco: AccessibilityFocusState<Bool>.Binding? = nil

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        if MascotaPreguntaLogic.seVe(muestraMascota: appPreferences.muestraMascota(en: sitio), tipoDeLetra: tipoDeLetra) {
            MascotaPreguntaGlobo(momento: momento, identidad: identidad) { textos(enGlobo: true) }
        } else {
            textos(enGlobo: false)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func textos(enGlobo: Bool) -> some View {
        ConEstiloMascotaPregunta { estilo in
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                ForEach(Array(entrada.enumerated()), id: \.offset) { _, linea in
                    Text(linea)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(estilo.secundario)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(pregunta)
                    .font(enGlobo ? DS.Typography.title3.weight(.bold) : DS.Typography.title2.weight(.bold))
                    .foregroundStyle(estilo.texto)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(MascotaPreguntaFoco(foco: foco))
                    .accessibilityIdentifier(identificador)
                if let detalle, !detalle.isEmpty {
                    Text(detalle)
                        .font(enGlobo ? DS.Typography.subheadline : DS.Typography.body)
                        .foregroundStyle(estilo.secundario)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// El final: la Gota celebra sola y grande, con lo que se logró debajo. Sin mascota, los textos solos.
struct MascotaPreguntaFinal: View {
    var sitio: MascotaSitio = .bienvenida
    let titulo: String
    var detalle: String? = nil
    let identificador: String
    var foco: AccessibilityFocusState<Bool>.Binding? = nil

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        let conGota = MascotaPreguntaLogic.seVe(muestraMascota: appPreferences.muestraMascota(en: sitio),
                                                tipoDeLetra: tipoDeLetra)
        ConEstiloMascotaPregunta { estilo in
            VStack(alignment: conGota ? .center : .leading, spacing: DS.Spacing.sm) {
                if conGota {
                    MascotaPreguntaGota(momento: .logrado, lado: MascotaPreguntaLogic.ladoFinal)
                        .padding(.top, DS.Spacing.xl)
                }
                Text(titulo)
                    .font(DS.Typography.title2.weight(.bold))
                    .foregroundStyle(estilo.texto)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(MascotaPreguntaFoco(foco: foco))
                    .accessibilityIdentifier(identificador)
                if let detalle, !detalle.isEmpty {
                    Text(detalle)
                        .font(DS.Typography.body)
                        .foregroundStyle(estilo.secundario)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(conGota ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: conGota ? .center : .leading)
        }
        .mascotaContexto(.bienvenida)
    }
}

private struct MascotaPreguntaFoco: ViewModifier {
    let foco: AccessibilityFocusState<Bool>.Binding?

    func body(content: Content) -> some View {
        if let foco { content.accessibilityFocused(foco) } else { content }
    }
}
