//
//  BandejaTituloConInfo.swift
//  Yala
//
//  El título grande de la Bandeja con su (i) al lado (encabezado B y punto 6 de la mascota «Yala IA», card YAL-457).
//  El botón es el «?» de siempre (`InfoAyudaEtiqueta`, opción 3A de la revisión profunda de la mascota, card YAL-621), y
//  con la mascota encendida el globo que abre empieza con la Gota que habla diciendo el texto que explica la Bandeja
//  (que tras las tres primeras aperturas ya no sale debajo del título). Con la mascota apagada, el globo de siempre.
//
//  No pasa por `InfoHintButton` a propósito: ese botón se esconde con «Mostrar ayudas» apagado, y aquí el (i) es el
//  único sitio del texto.
//

import SwiftUI

/// El «?» del título: siempre a la vista, con o sin «Mostrar ayudas».
struct BandejaInfoTitulo: View {
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.yalaTheme) private var theme
    @State private var muestraGlobo = false

    var body: some View {
        Button {
            DS.Haptic.light()
            muestraGlobo.toggle()
        } label: {
            InfoAyudaEtiqueta()
                // El círculo se ve de 22 pt, como los demás (i); el dedo tiene 44.
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(MascotaBandejaText.infoEtiqueta)
        .accessibilityIdentifier("inbox_title_info")
        .popover(isPresented: $muestraGlobo, arrowEdge: .top) {
            HintPopoverContent(
                iconName: "info.circle.fill",
                iconColor: theme.accent,
                title: MascotaBandejaText.infoEtiqueta,
                message: L10n.Inbox.explainer,
                conMascota: appPreferences.muestraMascota(en: .ayuda)
            )
            .accessibilityIdentifier("inbox_title_info_popover")
            .presentationCompactAdaptation(.popover)
        }
    }
}

/// «Bandeja de Entrada» y su (i): la primera fila del encabezado de la Bandeja, con la letra del título grande.
struct BandejaTituloConInfo: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .center, spacing: DS.Spacing.xs) {
            Text(L10n.Inbox.title)
                .font(DS.Typography.largeTitle)
                .fontWeight(.bold)
                .foregroundStyle(.primary)
                // Una línea: con dos permitidas y el encogido, en el iPhone SE unas veces partía y otras no. A tamaños de
                // accesibilidad sí parte, que encogerlo tanto no se lee.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.8 : 0.7)
                .accessibilityAddTraits(.isHeader)
            BandejaInfoTitulo()
            Spacer(minLength: DS.Spacing.none)
        }
    }
}
