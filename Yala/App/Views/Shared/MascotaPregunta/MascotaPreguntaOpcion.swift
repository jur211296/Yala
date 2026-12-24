//
//  MascotaPreguntaOpcion.swift
//  Yala
//
//  La fila de respuesta de «La Gota pregunta», la misma en la bienvenida, Primeros pasos, los asistentes «Nuevo…» y el
//  chat: a todo el ancho, con su icono en un cuadro de color, el título y una frase. La sugerida lleva el borde del
//  acento; la elegida, además, el fondo teñido y el ✓ (lo elegido va relleno, criterio permanente de Jürgen).
//

import SwiftUI

struct MascotaPreguntaOpcion: View {
    let titulo: String
    var detalle: String? = nil
    var icono: String? = nil
    /// El color del cuadro del icono; sin él, el acento.
    var tinte: Color? = nil
    var sugerida = false
    /// `nil` cuando tocarla contesta y avanza: no hay nada que marcar.
    var elegida: Bool? = nil
    /// En una fila con otra opción al lado, ocupa el alto de la fila (las dos miden lo mismo).
    var llenaAlto = false
    /// `false` cuando la respuesta guarda y vibra ella al guardar bien (un háptico por gesto).
    var vibra = true
    let id: String
    let accion: () -> Void

    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var tipoDeLetra
    @Environment(\.colorScheme) private var colorScheme

    /// La frase de la opción elegida en tema claro (pulido 2.3, 30-nov-2026): el gris secundario sobre el relleno lavanda
    /// medía 3,09:1 en el iPhone SE («Se renueva cada mes» bajo «Mensual»). Con el texto principal al 62 % pasa de 4,5:1
    /// (`AsistenteOpcionContrasteTests`). Sin elegir, y en oscuro, el secundario de siempre.
    static let opacidadDetalleElegidaClaro = 0.62

    private var marcada: Bool { elegida == true }

    private func colorDetalle(_ estilo: MascotaPreguntaEstilo) -> Color {
        guard marcada, colorScheme == .light else { return estilo.secundario }
        return Color.primary.opacity(Self.opacidadDetalleElegidaClaro)
    }

    var body: some View {
        ConEstiloMascotaPregunta { estilo in
            Button {
                if vibra { DS.Haptic.selection() }
                accion()
            } label: {
                fila(estilo)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(marcada ? [.isButton, .isSelected] : .isButton)
            .accessibilityIdentifier(id)
        }
    }

    private func fila(_ estilo: MascotaPreguntaEstilo) -> some View {
        HStack(spacing: DS.Spacing.md) {
            // A tamaños de accesibilidad el icono se va: el texto necesita el ancho.
            if let icono, !tipoDeLetra.isAccessibilitySize {
                MascotaPreguntaCuadro(icono: icono, color: tinte ?? estilo.acento, lado: 36)
            }
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(titulo)
                    .font(DS.Typography.headline)
                    .foregroundStyle(estilo.texto)
                    .fixedSize(horizontal: false, vertical: true)
                if let detalle, !detalle.isEmpty {
                    Text(detalle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(colorDetalle(estilo))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: DS.Spacing.none)
            if marcada {
                Image(systemName: "checkmark.circle.fill")
                    .font(DS.Typography.title3)
                    .foregroundStyle(theme.onAccent, estilo.acento)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: 58, maxHeight: llenaAlto ? .infinity : nil, alignment: .leading)
        .background(marcada ? estilo.elegida : estilo.tarjeta, in: forma)
        .overlay(forma.strokeBorder(marcada || sugerida ? estilo.acento : estilo.borde,
                                    lineWidth: marcada || sugerida ? 1.5 : 1))
        .contentShape(forma)
    }

    private var forma: RoundedRectangle { RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous) }
}

/// El icono en su cuadro de color. El dibujo va siempre en blanco: si el color es claro para eso (turquesa, naranja), se
/// oscurece un poco para que se distinga, como en las maquetas.
struct MascotaPreguntaCuadro: View {
    let icono: String
    let color: Color
    var lado: CGFloat = 40

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        let cabeElBlanco = theme.onFill(color) == .white
        Image(systemName: icono)
            .font(DS.Typography.body.weight(.semibold))
            // El cuadro no crece: con la letra al máximo el dibujo se salía de él.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .foregroundStyle(cabeElBlanco || color != theme.accent ? Color.white : theme.onAccent)
            .frame(width: lado, height: lado)
            .background(cabeElBlanco || color == theme.accent ? color : color.mix(with: .black, by: 0.15),
                        in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// El fondo de un campo que es la respuesta: tarjeta del tema con el borde del acento.
struct MascotaPreguntaCampoFondo: View {
    var body: some View {
        ConEstiloMascotaPregunta { estilo in
            let forma = RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous)
            forma.fill(estilo.tarjeta).overlay(forma.strokeBorder(estilo.acento, lineWidth: 1.5))
        }
    }
}

extension View {
    func mascotaPreguntaCampo() -> some View { background { MascotaPreguntaCampoFondo() } }
}
