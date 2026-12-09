//
//  IntegracionGuiaDibujoView.swift
//  Yala
//
//  El dibujo de un paso de las guías de Integraciones (2.4, parte 2): un iPhone esquemático con la pieza que se toca
//  resaltada y un círculo donde va el dedo. Sin texto dentro, como pidió la ronda 2: lo que se toca se nombra en el texto
//  del paso, que se traduce. Es decorativo: VoiceOver lo salta.
//

import SwiftUI

struct IntegracionGuiaDibujoView: View {
    let dibujo: IntegracionGuiaDibujo
    let app: IntegracionGuiaApp
    /// «Aprende Yala» (tutoriales 2.4): el símbolo de lo que se toca, en vez del del dibujo. `nil` en Integraciones.
    var simbolo: String? = nil

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .title) private var alto: CGFloat = 150 // A11Y-DT: @ScaledMetric

    var body: some View {
        let tinte = Self.color(app, acento: theme.accent)
        ZStack {
            RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                .fill(.thCard)
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous)
                        .strokeBorder(.quaternary, lineWidth: 3)
                )
                .frame(width: min(alto * 0.62, 120), height: alto)
            VStack(spacing: DS.Spacing.sm) {
                ForEach(0..<3, id: \.self) { fila in
                    if fila == filaResaltada {
                        HStack(spacing: DS.Spacing.xs) {
                            Image(systemName: simbolo ?? Self.simbolo(dibujo))
                                .font(DS.Typography.bodyBold)
                                .foregroundStyle(tinte)
                            Capsule().fill(tinte.opacity(0.35)).frame(height: 8)
                        }
                        .frame(width: min(alto * 0.5, 96))
                        .overlay(alignment: .trailing) { dedo.offset(x: 10) }
                    } else {
                        Capsule().fill(.quaternary).frame(width: min(alto * 0.5, 96) * (fila == 0 ? 0.7 : 1), height: 8)
                    }
                }
            }
        }
        .frame(height: alto)
        .accessibilityHidden(true)
    }

    /// El dedo: dos círculos, el amarillo de la maqueta para que se lea sobre cualquier tema.
    private var dedo: some View {
        ZStack {
            Circle().strokeBorder(Color.yellow, lineWidth: 3).frame(width: 28, height: 28)
            Circle().fill(Color.yellow).frame(width: 9, height: 9)
        }
    }

    /// El + de Atajos está abajo; lo demás, en medio.
    private var filaResaltada: Int { dibujo == .mas ? 2 : 1 }

    static func simbolo(_ dibujo: IntegracionGuiaDibujo) -> String {
        switch dibujo {
        case .elegirApp: "bell.badge"
        case .previsualizacion: "text.bubble"
        case .mas: "plus.circle.fill"
        case .notificacion: "bell"
        case .appDelAviso: "app.badge.checkmark"
        case .accion: "magnifyingglass"
        case .variable: "character.cursor.ibeam"
        case .campoApp: "chevron.right.circle"
        case .cartera: "wallet.pass"
        case .cantidad: "number"
        case .comercio: "storefront"
        case .tarjeta: "creditcard"
        case .remitentes: "person.2"
        case .elegirCorreo: "envelope"
        case .direccion: "doc.on.doc"
        case .escritorio: "desktopcomputer"
        case .reenvio: "arrowshape.turn.up.right"
        case .confirmar: "checkmark.seal"
        case .filtro: "line.3.horizontal.decrease"
        case .abrirCorreo: "safari"
        case .regla: "list.bullet.rectangle"
        case .elegirIA: "sparkles"
        case .conector: "link"
        case .permiso: "checkmark.shield"
        case .decir: "waveform"
        case .misAtajos: "square.grid.2x2"
        case .escucha: "tray.and.arrow.down"
        }
    }

    /// El color de cada app, de la paleta del sistema (como los iconos de las filas de Integraciones): Yala con el acento.
    static func color(_ app: IntegracionGuiaApp, acento: Color) -> Color {
        switch app {
        case .yala: acento
        case .ajustes: .gray
        case .atajos: .pink
        case .safari: .blue
        case .claude: .orange
        case .chatgpt: .green
        case .grok: .primary
        }
    }
}
