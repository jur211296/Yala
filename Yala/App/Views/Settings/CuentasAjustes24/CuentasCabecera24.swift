//
//  CuentasCabecera24.swift
//  Yala
//
//  Arriba de Ajustes › Cuentas (cuentas 2.4, punto 5): cuántas activas y la suma de lo que tienes en la divisa
//  preferida («5 activas · S/ 12,480.00 en total»). Suma solo lo que no está excluido (`CuentasAjustes24Logica.total`).
//

import SwiftData
import SwiftUI

struct CuentasCabecera24: View {
    let activas: Int
    let total: CuentasAjustes24Logica.Total

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState

    var body: some View {
        let divisa = appPreferences.defaultCurrencyCode.rawValue
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .lastTextBaseline, spacing: DS.Spacing.md) {
                izquierda(divisa: divisa)
                Spacer(minLength: DS.Spacing.sm)
                if !sessionState.isExpensesOnlyMode {
                    Text(L10n.Cuentas24.enTotal)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                izquierda(divisa: divisa)
                if !sessionState.isExpensesOnlyMode {
                    Text(L10n.Cuentas24.enTotal)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .solidCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("accounts_header_total")
    }

    private func izquierda(divisa: String) -> some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
            Text(L10n.Cuentas24.activas(activas))
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("accounts_header_count")
            if !sessionState.isExpensesOnlyMode {
                Text(appPreferences.currency(total.valor, currencyCode: divisa, isEstimate: total.esAproximado))
                    .font(DS.Typography.title2.bold())
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier("accounts_header_amount")
            }
        }
    }
}
