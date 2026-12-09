//
//  FlujoDetalleMesPartidaFila.swift
//  Yala
//
//  La fila de la partida en la historia del mes (opción A, decisión de Jürgen del 6-dic-2026): lo que mueve el saldo de
//  tus cuentas sin ser entrada ni salida, con su motivo. Un motivo → la fila lleva su nombre («Tipo de cambio»). Varios →
//  «Otros movimientos del saldo» con un chevron, y al tocarla se abre el reparto debajo, un renglón por motivo. La cifra
//  de la fila es siempre el total de la partida: la suma del mes no cambia, se abra o no el reparto.
//

import SwiftUI

struct FlujoDetalleMesPartidaFila: View {
    /// Lo que la fila suma al mes (la diferencia de la historia; el total de la partida, por construcción).
    let total: Double
    let partida: FlujoPartidaDeSaldo.Partida?
    let currencyCode: String
    let isEstimate: Bool

    @State private var expandido = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rotulo: FlujoPartidaMotivoLogica.Rotulo { FlujoPartidaMotivoLogica.rotulo(partida) }

    var body: some View {
        let rotulo = rotulo
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            if rotulo == .varios {
                Button {
                    expandido.toggle()
                    DS.Haptic.selection()
                } label: {
                    fila(rotulo, chevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(expandido
                                   ? L10n.FlujoPartidaMotivo.ocultarReparto
                                   : L10n.FlujoPartidaMotivo.verReparto)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("cashflow_story_adjustment")
                if expandido {
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                        ForEach(FlujoPartidaMotivoLogica.reparto(partida), id: \.motivo) { parte in
                            renglon(parte)
                        }
                    }
                    .padding(.leading, DS.Spacing.md)
                    .transition(.opacity)
                }
            } else {
                fila(rotulo, chevron: false)
                    .accessibilityIdentifier("cashflow_story_adjustment")
            }
        }
        .dsAnimation(DS.Animation.appear, value: expandido, reduceMotion: reduceMotion)
    }

    private func fila(_ rotulo: FlujoPartidaMotivoLogica.Rotulo, chevron: Bool) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.xxs) {
            HStack(spacing: DS.Spacing.xs) {
                Text(FlujoPartidaMotivoLogica.texto(rotulo))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(expandido ? 90 : 0))
                        .accessibilityHidden(true)
                }
            }
        } trailing: {
            AmountText(
                value: total,
                currencyCode: currencyCode,
                font: DS.Typography.subheadlineEmphasized.monospacedDigit(),
                forceSign: true,
                isEstimate: isEstimate
            )
        }
        .accessibilityElement(children: .combine)
    }

    /// Un motivo del reparto, más pequeño y metido, como «Falta entrar» bajo «Entró».
    private func renglon(_ parte: FlujoPartidaMotivoLogica.Parte) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.xxs) {
            Text(L10n.FlujoPartidaMotivo.motivo(parte.motivo))
                .font(DS.Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } trailing: {
            AmountText(
                value: parte.importe,
                currencyCode: currencyCode,
                font: DS.Typography.caption.monospacedDigit(),
                tint: .secondary,
                forceSign: true,
                isEstimate: isEstimate
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cashflow_story_adjustment_part_\(FlujoPartidaMotivoLogica.clave(parte.motivo))")
    }
}
