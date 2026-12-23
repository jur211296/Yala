//
//  PasosDeEspera.swift
//  Yala
//
//  La tarjeta de pasos de una espera con la Gota: todos a la vista desde el principio, el que está en curso en negrita y
//  con un detalle debajo (maquetas B1 y U1, card YAL-725). Solo pinta: qué paso va lo decide cada pantalla.
//

import SwiftUI

struct PasoDeEspera: Identifiable, Equatable {
    enum Estado: Equatable { case hecho, activo, falta, aviso }
    let id: String
    let texto: String
    var detalle: String?
    let estado: Estado
    /// El identificador de accesibilidad, si la pantalla ya tenía uno que leen sus pruebas.
    var identificador: String?
}

struct PasosDeEspera: View {
    let pasos: [PasoDeEspera]

    @Environment(\.yalaTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var anchoMarca: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var altoLinea: CGFloat = 22

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.none) {
            ForEach(pasos) { paso in
                if paso.id != pasos.first?.id { Divider() }
                fila(paso)
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.xl, style: .continuous).stroke(theme.cardBorder, lineWidth: 1))
    }

    private func fila(_ paso: PasoDeEspera) -> some View {
        HStack(alignment: .top, spacing: DS.Spacing.md) {
            marca(paso.estado)
                .frame(width: anchoMarca, height: altoLinea)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(paso.texto)
                    .font(paso.estado == .activo ? DS.Typography.headline : DS.Typography.body)
                    .foregroundStyle(paso.estado == .falta ? AnyShapeStyle(ThemeColor.thSecondaryText)
                                                           : AnyShapeStyle(ThemeColor.thPrimaryText))
                    .fixedSize(horizontal: false, vertical: true)
                if let detalle = paso.detalle {
                    Text(detalle)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, DS.Spacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(paso.estado == .activo ? .updatesFrequently : [])
        .accessibilityIdentifier(paso.identificador ?? "paso_espera_\(paso.id)")
    }

    @ViewBuilder
    private func marca(_ estado: PasoDeEspera.Estado) -> some View {
        switch estado {
        case .hecho:
            Image(systemName: "checkmark.circle.fill")
                .font(DS.Typography.body)
                .foregroundStyle(DS.Semantic.successForeground)
        case .activo:
            ProgressView()
                .controlSize(.small)
        case .falta:
            Image(systemName: "circle")
                .font(DS.Typography.body)
                .foregroundStyle(.thSecondaryText)
        case .aviso:
            Image(systemName: "exclamationmark.circle.fill")
                .font(DS.Typography.body)
                .foregroundStyle(DS.Semantic.warningForeground)
        }
    }
}
