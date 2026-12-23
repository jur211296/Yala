//
//  ConciliadorAvisoSignos.swift
//  Yala
//
//  «Revisa los signos»: al conciliar una tarjeta, casi todo lo leído entró como ingreso (card YAL-732). Va antes de los
//  botones que guardan, en el resultado y en «no hay registros de ese mes».
//

import SwiftUI

struct ConciliadorAvisoSignos: View {
    let modelo: ConciliadorModelo

    var body: some View {
        if ConciliadorSignosTarjeta.avisa(
            esTarjeta: AccountType(rawValue: modelo.cuenta.type) == .creditCard,
            paginas: modelo.lector.respuestas.map { $0.transactions.compactMap(\.amount) }) {
            HStack(alignment: .top, spacing: DS.Spacing.md) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(DS.Typography.body)
                    .foregroundStyle(Color.conciliadorAmbarTexto)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(LoteChicoConciliacionBandejaTexto.signosTitulo)
                        .font(DS.Typography.bodyBold)
                        .foregroundStyle(.thPrimaryText)
                    Text(LoteChicoConciliacionBandejaTexto.signosTexto)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(DS.Spacing.md)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.lg, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("conciliador_signos_aviso")
        }
    }
}
