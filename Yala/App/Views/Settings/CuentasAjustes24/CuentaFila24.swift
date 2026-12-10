//
//  CuentaFila24.swift
//  Yala
//
//  La fila de una cuenta en Ajustes › Cuentas (cuentas 2.4, punto 5, diseño del 3-oct): icono con su color, el NOMBRE
//  (antes salía el número de cuenta si lo había), «tipo · moneda · ••4821» y, a la derecha, el saldo. Una tarjeta de
//  crédito se lee como deuda, con «41 % del límite» debajo (punto 2); una cuenta en otra divisa, con su equivalente en
//  la preferida.
//

import SwiftData
import SwiftUI

struct CuentaFila24: View {
    let account: Account
    /// El saldo de hoy de la cuenta, en su divisa (`AccountBalanceCalculator`).
    let saldo: Double
    var tieneLineas: Bool = false
    var muestraChevron: Bool = true

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(SessionState.self) private var sessionState
    @Environment(CurrencyConverter.self) private var currencyConverter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var divisa: String { normalizeCurrencyCode(account.currencyCode) }
    private var esTarjeta: Bool { AccountType(rawValue: account.type) == .creditCard && !account.isSystemAccount }

    var body: some View {
        let grande = dynamicTypeSize.isAccessibilitySize
        AdaptiveRowStack(spacing: DS.Spacing.md) {
            Circle()
                .fill(colorForHex(account.colorHex))
                .frame(width: DS.Icon.badgeMedium, height: DS.Icon.badgeMedium)
                .overlay(
                    Image(systemName: displayIconName(for: account))
                        .font(DS.Typography.subheadline)
                        // El círculo no crece con el texto: a AX5 el símbolo se salía de él.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(.white)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(account.name)
                    .font(DS.Typography.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(grande ? 2 : 1)
                Text(subtitulo)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(grande ? 2 : 1)
            }
        } trailing: {
            HStack(spacing: DS.Spacing.xs) {
                if !sessionState.isExpensesOnlyMode {
                    importes(grande: grande)
                }
                if muestraChevron {
                    Image(systemName: "chevron.right")
                        .font(DS.Typography.caption)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func importes(grande: Bool) -> some View {
        let mostrado = CuentasAjustes24Logica.importeMostrado(saldo: saldo, esTarjetaDeCredito: esTarjeta)
        return VStack(alignment: grande ? .leading : .trailing, spacing: DS.Spacing.xxs) {
            Text(appPreferences.currency(mostrado, currencyCode: divisa))
                .font(DS.Typography.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .fixedSize(horizontal: !grande, vertical: false)
                .minimumScaleFactor(grande ? 0.6 : 1)
                .accessibilityIdentifier("accounts_row_amount_\(account.name)")
            if let pie = pieDelImporte(mostrado) {
                Text(pie)
                    .font(DS.Typography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: !grande, vertical: false)
                    .minimumScaleFactor(grande ? 0.6 : 1)
                    .accessibilityIdentifier("accounts_row_caption_\(account.name)")
            }
        }
    }

    /// «41 % del límite» en una tarjeta con límite; «≈ S/ 1,850.00» en otra divisa; si no, nada.
    private func pieDelImporte(_ mostrado: Double) -> String? {
        if CuentasAjustes24Logica.muestraLimite(
            esTarjetaDeCredito: esTarjeta, tieneLineas: tieneLineas, soloGastos: sessionState.isExpensesOnlyMode),
           let uso = CuentasAjustes24Logica.usoDelLimite(saldo: saldo, limite: account.creditLimit) {
            return L10n.Cuentas24.delLimite(
                CuentasAjustes24Logica.porcentaje(uso.fraccionUsada, locale: LanguageManager.resolved.locale))
        }
        let destino = appPreferences.defaultCurrencyCode.rawValue
        guard divisa != destino else { return nil }
        let resultado = currencyConverter.convertCheckedWithLatestRate(Decimal(mostrado), from: divisa, to: destino)
        let valor = (resultado.amount as NSDecimalNumber).doubleValue
        return appPreferences.currency(valor, currencyCode: destino, isEstimate: true)
    }

    /// «Ahorros · PEN · ••4821».
    private var subtitulo: String {
        var partes = [tipo]
        // El código («PEN»), como la tarjeta del Panel: el nombre («Sol Peruano») cortaba la fila de una tarjeta.
        partes.append(divisa)
        if let numero = account.accountNumber?.trimmingCharacters(in: .whitespaces), numero.count >= 4 {
            partes.append("••" + String(numero.suffix(4)))
        }
        return partes.joined(separator: " · ")
    }

    private var tipo: String {
        if account.isSystemAccount { return L10n.Account.System.badge }
        if let accountType = AccountType(rawValue: account.type) { return accountType.localizedName }
        return account.type.replacing("_", with: " ").capitalized
    }
}
