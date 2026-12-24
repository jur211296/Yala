//
//  IntegracionComponentes.swift
//  Yala
//
//  Las piezas que comparten la página Integraciones y el detalle (2.4, parte 1): el texto de cada chip, el chip, el
//  ícono de cada integración (el mismo cuadrado de color que las filas de Ajustes) y su nombre y descripción.
//

import SwiftUI

extension IntegracionKind {
    /// El nombre de la fila. Apple Pay, Siri y las IA son marcas: no se traducen.
    var nombre: String {
        switch self {
        case .avisos: L10n.Integraciones24.nameAvisos
        case .applePay: "Apple Pay"
        case .correos: L10n.Integraciones24.nameCorreos
        case .siri: "Siri"
        case .claude, .chatgpt, .grok: ia?.displayName ?? ""
        }
    }

    /// Qué hace, en dos o tres frases (el detalle y la hoja «?»).
    var descripcion: String {
        switch self {
        case .avisos: L10n.Integraciones24.descAvisos
        case .applePay: L10n.Integraciones24.descApplePay
        case .correos: L10n.Integraciones24.descCorreos
        case .siri: L10n.Integraciones24.descSiri
        case .claude, .chatgpt, .grok: L10n.Integraciones24.descIA(nombre)
        }
    }

    /// Qué hace falta y cuánto tarda, para el detalle sin conectar.
    var queNecesitas: String {
        switch self {
        case .avisos: L10n.Integraciones24.needAvisos
        case .applePay: L10n.Integraciones24.needApplePay
        case .correos: L10n.Integraciones24.needCorreos
        case .siri: ""
        case .claude, .chatgpt, .grok: L10n.Integraciones24.needIA
        }
    }

    /// El color del cuadrado del ícono: los mismos colores del sistema que las demás filas de Ajustes (las cuatro filas
    /// viejas usaban teal, índigo, azul y morado). Sin colores nuevos.
    var color: Color {
        switch self {
        case .avisos: .teal
        case .applePay: .black
        case .correos: .indigo
        case .siri: .blue
        case .claude: .orange
        case .chatgpt: .green
        case .grok: .black
        }
    }

    /// La ruta de «Empezar» y de «Ver los pasos otra vez»: en esta parte, las pantallas que ya existen.
    var guia: ProfileDestination {
        switch self {
        case .avisos: .bankNotices
        case .applePay: .integracionGuiaApplePay
        case .correos: .bankEmail
        case .siri: .siriShortcuts
        case .claude, .chatgpt, .grok: .conectaTuIA
        }
    }
}

extension IntegracionChip {
    var texto: String {
        switch self {
        case .sinConectar: L10n.Integraciones24.chipSinConectar
        case .apps(let n): L10n.Integraciones24.chipApps(n)
        case .conectado: L10n.Integraciones24.chipConectado
        case .leyendoCorreos(let n): L10n.Integraciones24.chipLeyendo(n)
        case .enPausa: L10n.Integraciones24.chipEnPausa
        case .revisar: L10n.Integraciones24.chipRevisar
        case .vuelveAConectar: L10n.Integraciones24.chipVuelveAConectar
        case .necesitaTuCuenta: L10n.Integraciones24.chipNecesitaTuCuenta
        case .listo: L10n.Integraciones24.chipListo
        }
    }
}

/// El chip de estado: cápsula con el fondo del tono y el texto siempre en el color del texto (contraste AA).
struct IntegracionChipView: View {
    let chip: IntegracionChip
    var identifier: String?

    var body: some View {
        Text(chip.texto)
            .font(DS.Typography.captionSmall.weight(.semibold))
            .foregroundStyle(chip.tono == .neutro ? Color(uiColor: .secondaryLabel) : Color(uiColor: .label))
            .lineLimit(2)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, DS.Spacing.sm)
            .padding(.vertical, DS.Spacing.xxs)
            .background(Capsule().fill(fondo))
            .accessibilityIdentifier(identifier ?? "")
    }

    private var fondo: Color {
        switch chip.tono {
        case .neutro: Color(uiColor: .tertiarySystemFill)
        case .bien: DS.Semantic.successBackground
        case .pausa: DS.Semantic.neutralBackground
        case .aviso: DS.Semantic.warningBackground
        case .error: DS.Semantic.errorBackground
        }
    }
}

/// El ícono de una integración: el símbolo (o el logo del asistente) blanco sobre su color, del tamaño de las filas de Ajustes; con los íconos de
/// color apagados (o un tema que los fuerza en un tono), el símbolo solo, como las demás filas.
struct IntegracionIcono: View {
    let kind: IntegracionKind
    var lado: CGFloat = 28

    @Environment(\.yalaTheme) private var theme
    @Environment(AppPreferences.self) private var appPreferences

    private var deColor: Bool { theme.forcesMonochromeIcons ? false : appPreferences.colorfulIcons }

    /// Cuánto crece el texto: el logo suelto lo sigue como un símbolo, sin pasar de su columna.
    @ScaledMetric(relativeTo: .body) private var escala: CGFloat = 1

    private var esGrande: Bool { lado > 30 }

    var body: some View {
        if deColor {
            glifo(fuente: esGrande ? DS.Typography.title3 : DS.Typography.subheadline, ladoLogo: lado * 0.6)
                .fontWeight(.medium)
                .foregroundStyle(.white)
                // El símbolo no crece más que su cuadrado: a AX5 se salía de él (medido en el simulador, 8-dic).
                .dynamicTypeSize(...DynamicTypeSize.large)
                .frame(width: lado, height: lado)
                .background(RoundedRectangle(cornerRadius: esGrande ? DS.Radius.md : 6).fill(kind.color))
                .accessibilityHidden(true)
        } else {
            glifo(fuente: esGrande ? DS.Typography.title3 : DS.Typography.body,
                  ladoLogo: min(lado, (esGrande ? 24 : 20) * escala))
                .foregroundStyle(.primary)
                .frame(width: lado)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func glifo(fuente: Font, ladoLogo: CGFloat) -> some View {
        if let logo = kind.logo {
            Image(logo)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: ladoLogo, height: ladoLogo)
        } else {
            Image(systemName: kind.icono).font(fuente)
        }
    }
}

/// El interruptor de dentro del detalle. No escribe el dato: avisa con el valor nuevo y sigue a `encendido` cuando
/// quien lo dibuja lo cambia. La vista no arma un `Binding(get:set:)` en su `body`. Si el cambio no se aplica (un
/// «Desconectar» que se cancela), quien lo dibuja lo rehace con otro `.id` y vuelve a `encendido`. Reponerlo aquí
/// mismo, tras avisar, se medía en bucle: el valor viejo y el nuevo se pisaban en el mismo cuadro y la app se colgaba.
struct IntegracionInterruptor<Etiqueta: View>: View {
    let encendido: Bool
    let alCambiar: (Bool) -> Void
    @ViewBuilder let etiqueta: () -> Etiqueta

    @State private var valor = false

    var body: some View {
        Toggle(isOn: $valor) { etiqueta() }
            .onAppear { valor = encendido }
            .onChange(of: encendido) { _, nuevo in valor = nuevo }
            .onChange(of: valor) { _, nuevo in cambio(nuevo) }
    }

    private func cambio(_ nuevo: Bool) {
        guard nuevo != encendido else { return }
        alCambiar(nuevo)
    }
}
