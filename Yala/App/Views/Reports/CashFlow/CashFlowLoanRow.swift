//
//  CashFlowLoanRow.swift
//  Yala
//
//  La fila de un préstamo con una persona en el mes del flujo de caja (YAL-126): «Diego te devuelve» con su día en
//  Ingresos y «A mamá» en Gastos. Sin fecha acordada va al final de la sección, en gris: informa y no suma.
//

import SwiftUI

struct CashFlowLoanRow: View {
    let fila: PrestamosEnFlujo.Fila
    let currencyCode: String

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            Image(systemName: "person")
                .font(DS.Typography.label)
                .foregroundStyle(.secondary)
                .frame(width: 40, height: 40)
                .background(Circle().fill(DS.Semantic.neutralBackground))
                .accessibilityHidden(true)
            AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.xxs) {
                VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                    Text(titulo)
                        .font(DS.Typography.subheadlineEmphasized)
                        .foregroundStyle(fila.cuenta ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(fila.fechaAcordada.map { PrestamosFichaDatos.fechaCorta($0) } ?? PrestamosTexto.sinFecha)
                        .font(DS.Typography.captionSmall)
                        .foregroundStyle(.secondary)
                }
            } trailing: {
                AmountText(
                    value: fila.importe,
                    currencyCode: currencyCode,
                    font: DS.Typography.headline.monospacedDigit(),
                    tint: fila.cuenta ? .primary : .secondary,
                    isEstimate: fila.esAproximado
                )
                .layoutPriority(1)
            }
        }
        .padding(DS.Spacing.lg)
        .solidCard(radius: DS.Radius.md)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(fila.cuenta ? "cashflow_loan_row" : "cashflow_loan_row_undated")
    }

    private var titulo: String {
        fila.sentido == .lePreste ? PrestamosTexto.teDevuelve(fila.persona) : PrestamosTexto.aPersona(fila.persona)
    }
}
