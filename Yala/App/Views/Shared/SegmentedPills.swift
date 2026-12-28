//
//  SegmentedPills.swift
//  Yala
//
//  Cápsula segmentada con texto sobre contenedor `.thCard`. Closures providers
//  para color/label/a11y permiten callsites theme-dependent (`theme.accent`) y
//  enum-dependent (`type.color`) sin acoplar el enum a SwiftUI environment.
//

import SwiftUI

struct GenericSegmentedPill<S: Hashable>: View {
    let options: [S]
    @Binding var selection: S
    let labelProvider: (S) -> String
    let selectedFillColorProvider: (S) -> Color
    var a11yLabelProvider: ((S) -> String)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.yalaTheme) private var theme

    /// Medio segundo con rebote (YAL-29); en las pruebas de interfaz, la curva de siempre.
    private var curva: Animation {
        Movimiento.activo(reduceMotion: reduceMotion) ? Movimiento.pildora : DS.Animation.selection
    }

    var body: some View {
        HStack(spacing: DS.Spacing.none) {
            ForEach(options, id: \.self) { option in
                Button {
                    guard option != selection else { return }
                    DS.Haptic.selection()
                    selection = option
                } label: {
                    Text(labelProvider(option))
                        .font(DS.Typography.label.weight(option == selection ? .semibold : .medium))
                        .foregroundStyle(option == selection ? Color.white : Color.primary)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Chip.paddingV)
                        .frame(maxWidth: .infinity)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(a11yLabelProvider?(option) ?? labelProvider(option))
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        // Una sola cápsula que se mueve. Con una por opción (`matchedGeometryEffect`), la que se iba y la que llegaba se
        // fundían: a mitad de camino se transparentaba, y el rebote no llegaba a verse.
        .background {
            if let puesto = options.firstIndex(of: selection) {
                CapsulaDeSeleccion(puesto: CGFloat(puesto), opciones: options.count)
                    .fill(selectedFillColorProvider(selection))
            }
        }
        .padding(DS.Spacing.xs)
        .background(Capsule().fill(.thCard))
        .overlay(Capsule().stroke(theme.cardBorder, lineWidth: 1))
        // Implícita: la píldora vive en pestañas (Estadísticas), donde un `withAnimation` no anima y la cápsula
        // saltaba en vez de deslizarse (card pjum). Solo la píldora: lo que cambia debajo con la selección, como siempre.
        .dsAnimation(curva, value: selection, reduceMotion: reduceMotion)
    }
}

/// La cápsula de la opción elegida, en un carril de opciones de igual ancho. Al rebotar no se sale del carril: el borde que
/// llega a la pared se queda en ella y la cápsula se encoge un instante, como si chocara.
struct CapsulaDeSeleccion: Shape {
    var puesto: CGFloat
    let opciones: Int

    var animatableData: CGFloat {
        get { puesto }
        set { puesto = newValue }
    }

    func marco(en rect: CGRect) -> CGRect {
        let ancho = rect.width / CGFloat(max(opciones, 1))
        let inicio = max(rect.minX, rect.minX + ancho * puesto)
        let fin = min(rect.maxX, rect.minX + ancho * (puesto + 1))
        return CGRect(x: inicio, y: rect.minY, width: max(fin - inicio, 0), height: rect.height)
    }

    func path(in rect: CGRect) -> Path {
        Capsule().path(in: marco(en: rect))
    }
}
