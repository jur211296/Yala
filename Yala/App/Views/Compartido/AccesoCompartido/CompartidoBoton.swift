//
//  CompartidoBoton.swift
//  Yala
//
//  Compartido estándar (encargo del 29-nov-2026): el único acceso al gasto compartido, igual en todos los registros. Va
//  arriba de la descripción (Jürgen eligió la opción B tras ver las capturas): «👤 Yo» sin nada elegido; con un grupo o
//  una persona elegidos, su avatar y su nombre. Relleno índigo suave para que se vea sin gritar (Paso 0, D9). Apagado, en
//  gris: quien lo presenta dice por qué debajo de las acciones.
//

import SwiftUI

/// Lo elegido que enseña el botón: un grupo o una persona, ya leído del modelo.
struct CompartidoEleccion: Equatable {
    let nombre: String
    let esPersona: Bool
    let colorHex: String
    let iconName: String
    /// La clave estable del avatar de una persona (`cloudKitZoneID`).
    let semilla: String

    init(nombre: String, esPersona: Bool, colorHex: String, iconName: String, semilla: String) {
        self.nombre = nombre
        self.esPersona = esPersona
        self.colorHex = colorHex
        self.iconName = iconName
        self.semilla = semilla
    }

    init(_ group: SplitGroup) {
        self.init(nombre: group.name, esPersona: group.isPerson, colorHex: group.colorHex,
                  iconName: group.iconName, semilla: group.cloudKitZoneID)
    }
}

struct CompartidoBoton: View {
    @Environment(\.yalaTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var avatarSize: CGFloat = 20

    var eleccion: CompartidoEleccion?
    var apagado = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.plain)
        .disabled(apagado)
        .accessibilityLabel(L10n.AccesoCompartido.boton)
        .accessibilityValue(eleccion?.nombre ?? L10n.AccesoCompartido.yo)
        .accessibilityHint(L10n.AccesoCompartido.botonHint)
        .accessibilityAddTraits(eleccion != nil ? .isSelected : [])
    }

    /// Sin nada elegido, «👤 Yo»: el gasto es tuyo y se toca para compartirlo (Jürgen, 29-nov-2026, opción B con «Yo»;
    /// «Compartido» era largo y un ícono solo se veía suelto). Con algo elegido, su avatar y su nombre.
    private var label: some View {
        HStack(spacing: DS.Spacing.sm) {
            icono
            Text(eleccion?.nombre ?? L10n.AccesoCompartido.yo)
                .font(DS.Typography.label)
                .foregroundStyle(apagado ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.thAccentText))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        }
        .padding(.horizontal, DS.FormRow.paddingV)
        .padding(.vertical, DS.Spacing.sm)
        .background(fondo, in: Capsule())
        .contentShape(Capsule())
    }

    @ViewBuilder
    private var icono: some View {
        if let eleccion {
            CompartidoAvatar(eleccion: eleccion, size: avatarSize)
                .opacity(apagado ? 0.5 : 1)
        } else {
            Image(systemName: "person.fill")
                .font(DS.Typography.labelSmall)
                .foregroundStyle(apagado ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.thAccentText))
                .accessibilityHidden(true)
        }
    }

    /// El acento del tema al 16 %: se lee como índigo en claro y en oscuro, y el texto en `accentText` encima pasa AA.
    /// Apagado, la cápsula neutra de los otros chips.
    private var fondo: AnyShapeStyle {
        apagado ? AnyShapeStyle(.thCard) : AnyShapeStyle(theme.accent.opacity(0.16))
    }
}

/// El avatar de un grupo (su ícono y su color) o de una persona (sus iniciales), al tamaño pedido.
struct CompartidoAvatar: View {
    let eleccion: CompartidoEleccion
    let size: CGFloat

    var body: some View {
        if eleccion.esPersona {
            Text(DividirBoletaImageBuilder.initials(eleccion.nombre))
                .font(.system(size: size * 0.4, weight: .semibold)) // A11Y-DT: escala con el avatar, que ya es @ScaledMetric
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: size, height: size)
                .background(Circle().fill(Color(
                    hex: DividirBoletaPalette.avatar(at: CompartidoPersonAvatar.index(for: eleccion.semilla)))))
                .accessibilityHidden(true)
        } else {
            GroupIconBadge(
                colorHex: eleccion.colorHex,
                iconName: eleccion.iconName,
                size: size,
                iconFont: .system(size: size * 0.42, weight: .semibold) // A11Y-DT: escala con el avatar
            )
            .accessibilityHidden(true)
        }
    }
}
