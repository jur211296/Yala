//
//  MascotaPreguntaCabecera.swift
//  Yala
//
//  La cabecera de «La Gota pregunta»: el botón de volver o cerrar, lo que se arma con «2 de 4» debajo, lo que haga falta
//  a la derecha («Usar formulario») y los tramos.
//

import SwiftUI

/// Los tramos del avance: los hechos y el actual, en el acento.
struct MascotaPreguntaTramos: View {
    let avance: MascotaPreguntaAvance

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ConEstiloMascotaPregunta { estilo in
            HStack(spacing: DS.Spacing.xs) {
                ForEach(0..<avance.total, id: \.self) { tramo in
                    Capsule()
                        .fill(estilo.vacio)
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(estilo.acento)
                                .scaleEffect(x: avance.lleno(tramo) ? 1 : 0, anchor: .leading)
                        }
                        .clipShape(Capsule())
                        .frame(height: 5)
                }
            }
        }
        .animation(reduceMotion ? nil : DS.Animation.appear, value: avance)
        .accessibilityHidden(true)
    }
}

struct MascotaPreguntaCabecera<Inicio: View, Lateral: View>: View {
    let titulo: String
    let subtitulo: String
    let avance: MascotaPreguntaAvance
    /// Lo que lee VoiceOver en el título y los tramos («Tu primera cuenta, parte 2 de 4»).
    let etiqueta: String
    let identificador: String
    @ViewBuilder let inicio: () -> Inicio
    @ViewBuilder let lateral: () -> Lateral

    @Environment(\.dynamicTypeSize) private var tipoDeLetra

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            // A tamaños de accesibilidad el título baja a su línea: entre los dos botones se partía por letras.
            if tipoDeLetra.isAccessibilitySize {
                HStack(spacing: DS.Spacing.sm) {
                    inicio()
                    Spacer(minLength: DS.Spacing.sm)
                    lateral()
                }
                textos
            } else {
                HStack(spacing: DS.Spacing.sm) {
                    inicio()
                    textos
                    Spacer(minLength: DS.Spacing.none)
                    lateral()
                }
                // El mismo alto con y sin el botón de volver: la cabecera no salta entre preguntas.
                .frame(minHeight: 44)
            }
            MascotaPreguntaTramos(avance: avance)
        }
        // Va fija arriba, como la barra de navegación a la que sustituye: con la letra al máximo se quedaba con media
        // pantalla y la pregunta no se veía.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.sm)
        .padding(.bottom, DS.Spacing.sm)
    }

    private var textos: some View {
        ConEstiloMascotaPregunta { estilo in
            VStack(alignment: .leading, spacing: 0) {
                Text(titulo)
                    .font(DS.Typography.headline)
                    .foregroundStyle(estilo.texto)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitulo)
                    .font(DS.Typography.caption)
                    .foregroundStyle(estilo.secundario)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiqueta)
        .accessibilityIdentifier(identificador)
    }
}

extension MascotaPreguntaCabecera where Lateral == EmptyView {
    init(titulo: String, subtitulo: String, avance: MascotaPreguntaAvance, etiqueta: String, identificador: String,
         @ViewBuilder inicio: @escaping () -> Inicio) {
        self.init(titulo: titulo, subtitulo: subtitulo, avance: avance, etiqueta: etiqueta,
                  identificador: identificador, inicio: inicio, lateral: { EmptyView() })
    }
}

/// El botón redondo de la cabecera (volver o cerrar). Va fuera de una barra del sistema, así que lleva su propio fondo.
struct MascotaPreguntaBotonCabecera: View {
    let icono: String
    let etiqueta: String
    let accion: () -> Void

    @Environment(\.mascotaPreguntaEnBienvenida) private var enBienvenida

    var body: some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(DS.Typography.headline)
                .foregroundStyle(enBienvenida ? Color.white : Color.primary)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(etiqueta)
    }
}

/// El botón de texto de la cabecera («Usar formulario»).
struct MascotaPreguntaBotonTexto: View {
    let titulo: String
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Text(titulo)
                .font(DS.Typography.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, DS.Spacing.md)
                .frame(minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}
