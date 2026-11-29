//
//  SubscriptionBrandBadge.swift
//  Yala
//
//  El distintivo de un comercio conocido en los pagos planificados: su logo real, en un círculo del mismo tamaño que el
//  icono de la fila (card `scheduled-payments-real-brand-logos`, 2.3); sin imagen, sus iniciales sobre su color (card
//  9nn7). El logo viene empaquetado (`MerchantCatalog`): no se descarga nada.
//
//  Uso de marca (Jürgen, 2026-11-17): el logo no se deforma ni se recolorea. Se escala entero y se recorta al círculo
//  como el resto de iconos de la fila; los de fondo transparente ya llegan sobre blanco con su margen.
//

import SwiftUI

struct SubscriptionBrandBadge: View {
    let logo: PaymentLogo
    var diameter: CGFloat = DS.Icon.badgeLarge
    /// Junto al nombre del pago (lista, línea de tiempo) el distintivo es decorativo: VoiceOver ya lee el nombre.
    var isDecorative: Bool = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        Group {
            if let photo = logo.photo {
                // Logo propio: la foto ya viene cuadrada (`PagoLogoPropioFoto`), se recorta al círculo con su borde.
                Image(uiImage: photo)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: diameter, height: diameter)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color(.separator), lineWidth: 0.5))
            } else if let assetName = logo.assetName {
                Image(assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: diameter, height: diameter)
                    .clipShape(Circle())
                    // Un borde fino: un logo sobre blanco no se pierde contra la tarjeta clara.
                    .overlay(Circle().strokeBorder(Color(.separator), lineWidth: 0.5))
            } else {
                monogram
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement()
        .accessibilityLabel(logo.name)
        .accessibilityIdentifier("scheduled_brand_badge_\(logo.id)")
        .accessibilityHidden(isDecorative)
    }

    private var monogram: some View {
        let fill = Color(hex: logo.colorHex)
        return ZStack {
            Circle().fill(fill)
            Text(verbatim: logo.monogram)
                // A11Y-DT: el monograma es parte del distintivo y escala con el círculo, no con el texto.
                .font(.system(size: diameter * (logo.monogram.count > 1 ? 0.36 : 0.46), weight: .heavy, design: .rounded))
                .foregroundStyle(theme.onFill(fill))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(diameter * 0.12)
        }
    }
}

/// La marca de un pago en una celda del calendario (opción A, 29-nov-2026): el logo (o su inicial) a 26 pt si es el único
/// pago del día, o a 20 pt en el mosaico. Pagado, atenuado; el estado del día lo dice la marca de la celda, con forma.
struct PaymentLogoCalendarMark: View {
    let logo: PaymentLogo
    let diameter: CGFloat
    var isDimmed: Bool = false

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        ZStack {
            if let photo = logo.photo {
                Image(uiImage: photo)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: diameter, height: diameter)
                    .clipShape(Circle())
            } else if let assetName = logo.assetName {
                Image(assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: diameter, height: diameter)
                    .clipShape(Circle())
            } else {
                let fill = Color(hex: logo.colorHex)
                Circle().fill(fill).frame(width: diameter, height: diameter)
                Text(verbatim: String(logo.monogram.prefix(1)))
                    .font(.system(size: diameter * 0.5, weight: .heavy, design: .rounded)) // A11Y-DT: marca del calendario, escala con el círculo
                    .foregroundStyle(theme.onFill(fill))
            }
            Circle().strokeBorder(Color(.separator), lineWidth: 0.5).frame(width: diameter, height: diameter)
        }
        .frame(width: diameter, height: diameter)
        .opacity(isDimmed ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}

/// La marca de un pago SIN logo en una celda del calendario: el icono de su subcategoría sobre el color de su categoría,
/// del mismo tamaño que la del logo.
struct PaymentIconCalendarMark: View {
    let icon: String
    let colorHex: String
    let diameter: CGFloat
    var isDimmed: Bool = false

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: colorHex)).frame(width: diameter, height: diameter)
            Image(systemName: icon)
                .font(.system(size: diameter * 0.46, weight: .bold)) // A11Y-DT: marca del calendario, escala con el círculo
                .foregroundStyle(.white)
        }
        .frame(width: diameter, height: diameter)
        .opacity(isDimmed ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}
