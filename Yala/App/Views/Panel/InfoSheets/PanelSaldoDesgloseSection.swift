//
//  PanelSaldoDesgloseSection.swift
//  Yala
//
//  PANEL-33 (YAL-891): en la hoja del «?», lo que pone cada cuenta en «Tu saldo hoy» y las que no suman, con su motivo.
//  Son montos de la persona: el ojo de «Ocultar montos» los tapa.
//

import SwiftUI

struct PanelSaldoDesgloseSection: View {
    let desglose: DesgloseDelSaldo
    let currencyCode: String

    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Leído en vivo: la lista de «Elegir qué cuentas suman» se abre desde esta misma hoja.
        let cambios = PanelMoneyScopeLogic.decode(appPreferences.panelMoneyAccountOverrides)
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            titulo(L10n.SaldoPanel.accountsTitle)
            tarjeta {
                ForEach(desglose.suman) { aporte in
                    fila(aporte, esDinero: aporte.esDinero(cambios))
                    Divider()
                }
                total
            }
            .accessibilityIdentifier("panel_saldo_info_breakdown")

            if !desglose.fuera.isEmpty {
                titulo(L10n.SaldoPanel.Breakdown.notCounted)
                    .padding(.top, DS.Spacing.sm)
                tarjeta {
                    ForEach(desglose.fuera) { cuenta in
                        filaFuera(cuenta)
                        if cuenta.id != desglose.fuera.last?.id { Divider() }
                    }
                }
                .accessibilityIdentifier("panel_saldo_info_not_counted")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func titulo(_ texto: String) -> some View {
        Text(texto)
            .font(DS.Typography.headline)
            .foregroundStyle(.thPrimaryText)
            .accessibilityAddTraits(.isHeader)
    }

    private func tarjeta(@ViewBuilder _ filas: () -> some View) -> some View {
        VStack(spacing: DS.Spacing.none, content: filas)
            .padding(.horizontal, DS.Spacing.md)
            .background(.thCard, in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
            .accessibilityElement(children: .contain)
    }

    private func fila(_ aporte: DesgloseDelSaldo.Aporte, esDinero: Bool) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.xxs) {
            VStack(alignment: .leading, spacing: DS.Spacing.xxs) {
                Text(aporte.nombre)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.thPrimaryText)
                if !esDinero {
                    Text(L10n.SaldoPanel.Breakdown.notMoney)
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        } trailing: {
            // Apilada (letra de accesibilidad), la fila va toda al margen izquierdo.
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: DS.Spacing.xxs) {
                AmountText(
                    value: aporte.importe,
                    currencyCode: currencyCode,
                    font: DS.Typography.subheadline,
                    secondaryFont: DS.Typography.caption,
                    isEstimate: aporte.esAproximado
                )
                if let nativo = aporte.nativo {
                    Text(appPreferences.currency(
                        nativo.importe, currencyCode: nativo.divisa, isEstimate: nativo.esAproximado))
                        .font(DS.Typography.caption)
                        .foregroundStyle(.thSecondaryText)
                }
            }
        }
        .padding(.vertical, DS.Spacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("panel_saldo_info_account_\(aporte.nombre)")
    }

    private var total: some View {
        AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.xxs) {
            Text(L10n.Panel.Hero.haveToday)
                .font(DS.Typography.subheadlineEmphasized)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        } trailing: {
            AmountText(
                value: desglose.total,
                currencyCode: currencyCode,
                font: DS.Typography.headline,
                secondaryFont: DS.Typography.caption,
                isEstimate: desglose.totalEsAproximado
            )
        }
        .padding(.vertical, DS.Spacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("panel_saldo_info_total")
    }

    private func filaFuera(_ cuenta: DesgloseDelSaldo.Fuera) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.sm, stackedSpacing: DS.Spacing.xxs) {
            Text(cuenta.nombre)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.thPrimaryText)
                .fixedSize(horizontal: false, vertical: true)
        } trailing: {
            Text(motivo(cuenta.motivo))
                .font(DS.Typography.caption)
                .foregroundStyle(.thSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, DS.Spacing.sm)
        .accessibilityElement(children: .combine)
    }

    private func motivo(_ motivo: DesgloseDelSaldo.Motivo) -> String {
        switch motivo {
        case .archivada: L10n.SaldoPanel.Breakdown.archived
        case .excluida: L10n.SaldoPanel.Breakdown.excluded
        case .gruposApagados: L10n.SaldoPanel.Breakdown.groupsOff
        }
    }
}
