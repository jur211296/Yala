//
//  CifraGrandeMenu.swift
//  Yala
//
//  Cómo se cambia la cifra grande (YAL-24): tocando su nombre en el Panel y en Estadísticas, o en «Configurar Panel». Los
//  dos sitios abren las mismas opciones y escriben la misma preferencia (`CifraGrandeStore`).
//
//  Cada opción es un `Toggle` con dos textos: iOS pinta el segundo en chico debajo del primero, y la marca en la elegida.
//  Un `Picker` en línea se queda solo con el primero, y la explicación no salía (medido en la maqueta).
//

import SwiftUI

/// Las tres opciones, con su explicación debajo.
struct CifraGrandeOpciones: View {
    /// El período de la pantalla, para que cada opción se llame como se verá en grande. Sin él, los nombres sueltos.
    var period: DetailPeriod?
    var isClosed = false
    var enElPanel = false

    @Bindable private var store = CifraGrandeStore.shared

    init(period: DetailPeriod? = nil, isClosed: Bool = false, enElPanel: Bool = false) {
        self.period = period
        self.isClosed = isClosed
        self.enElPanel = enElPanel
    }

    var body: some View {
        Section(CifraGrandeText.menuTitle) {
            ForEach(CifraGrande.allCases) { cifra in
                Toggle(isOn: $store[esElegida: cifra]) {
                    Text(nombre(cifra))
                    Text(cifra.explicacion)
                    Image(systemName: cifra.icono)
                }
            }
        }
    }

    private func nombre(_ cifra: CifraGrande) -> String {
        guard let period else { return CifraGrandeLogic.nombreSinPeriodo(cifra) }
        return CifraGrandeLogic.nombre(cifra, period: period, isClosed: isClosed, enElPanel: enElPanel)
    }
}

/// El nombre de la cifra, con la flechita que dice que se puede cambiar. El nombre se pinta fuera del `Menu` y el `Menu`
/// va encima, transparente: el label de un `Menu` cambia de tamaño a saltos (`diseno/animacion-y-fluidez.md`), y así el
/// rótulo sigue siendo un texto para VoiceOver y las pruebas.
struct CifraGrandeRotulo: View {
    let text: String
    let period: DetailPeriod
    let isClosed: Bool
    var enElPanel = false
    let textIdentifier: String
    let menuIdentifier: String

    var body: some View {
        HStack(spacing: DS.Spacing.xxs) {
            HeroHeaderLabel(text: text)
                .accessibilityIdentifier(textIdentifier)
            Image(systemName: "chevron.down")
                .font(DS.Typography.captionSmall)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .overlay {
            Menu {
                CifraGrandeOpciones(period: period, isClosed: isClosed, enElPanel: enElPanel)
            } label: {
                Color.clear
                    .contentShape(Rectangle())
            }
            // El rótulo mide ~20 pt de alto: la zona de toque crece hacia arriba y abajo sin mover nada.
            .padding(.vertical, -DS.Spacing.md)
            .accessibilityLabel(CifraGrandeText.menuTitle)
            .accessibilityValue(text)
            .accessibilityIdentifier(menuIdentifier)
        }
    }
}

/// La fila «Cifra principal» de «Configurar Panel»: icono, nombre y, a la derecha, la elegida.
struct CifraGrandeFilaDeAjuste: View {
    private var store: CifraGrandeStore { .shared }

    var body: some View {
        let elegida = CifraGrandeLogic.nombreSinPeriodo(store.elegida)
        Menu {
            CifraGrandeOpciones()
        } label: {
            HStack(spacing: DS.Spacing.md) {
                Image(systemName: "textformat.size")
                    .font(DS.Typography.body)
                    .foregroundStyle(.thAccentText)
                    .frame(width: 28)
                AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.xxs) {
                    Text(CifraGrandeText.Config.title)
                        .font(DS.Typography.body)
                        .foregroundStyle(.thPrimaryText)
                } trailing: {
                    HStack(spacing: DS.Spacing.xs) {
                        Text(elegida)
                            .font(DS.Typography.body)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(DS.Typography.caption)
                    }
                    // Color fijo: dentro de un `Menu`, `.secondary` sale del tinte y se vería índigo.
                    .foregroundStyle(.thSecondaryText)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CifraGrandeText.Config.title)
        .accessibilityValue(elegida)
        .accessibilityIdentifier("panel_sections_config_main_figure")
    }
}
