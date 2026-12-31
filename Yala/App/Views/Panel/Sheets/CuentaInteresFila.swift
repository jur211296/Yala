//
//  CuentaInteresFila.swift
//  Yala
//
//  La TREA y el vencimiento de una cuenta de ahorro en su hoja, solo para leer, como en Yala web (YAL-888, CTA-42). Se
//  escriben en Metas › el interés de la cuenta; aquí no se cambian.
//

import SwiftUI

enum CuentaInteresLogica {

    struct Contenido: Equatable {
        /// «TREA 7%». `nil` = la cuenta no tiene tasa.
        let tasa: String?
        /// «15 mar 2027». `nil` = no es un depósito a plazo.
        let vence: String?
    }

    /// `nil` = nada que enseñar.
    static func contenido(tasa: Double?, vence: Date?) -> Contenido? {
        let tasaValida = tasa.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        guard tasaValida != nil || vence != nil else { return nil }
        return Contenido(
            tasa: tasaValida.map { Metas24Text.accountRate(Metas24Text.percent($0)) },
            vence: vence.map { Metas24Text.day($0) })
    }
}

struct CuentaInteresFila: View {
    let contenido: CuentaInteresLogica.Contenido

    @Environment(\.yalaTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            if let tasa = contenido.tasa {
                Text(verbatim: tasa)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(theme.primaryText)
            }
            if let vence = contenido.vence {
                AdaptiveRowStack(alignment: .firstTextBaseline, spacing: DS.Spacing.sm, minSpacerLength: DS.Spacing.sm) {
                    Text(Metas24Text.interestHasMaturity)
                        .foregroundStyle(theme.secondaryText)
                } trailing: {
                    Text(verbatim: "\(Metas24Text.interestMaturity): \(vence)")
                        .foregroundStyle(theme.primaryText)
                }
                .font(DS.Typography.subheadline)
            }
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("account_detail_interest")
    }
}
