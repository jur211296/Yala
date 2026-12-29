//
//  TarjetaDeCambioSoloGastosTests.swift
//  YalaTests / ParidadSoloGastos
//
//  Con «Solo gastos», la tarjeta de tipo de cambio no sale en el Panel, igual que en la web (PANEL-30, YAL-831).
//

import Foundation
import Testing

@testable import Yala

@MainActor
@Suite("Paridad · tarjeta de tipo de cambio en «Solo gastos»")
struct TarjetaDeCambioSoloGastosTests {

    /// 1,000 dólares comprados a 3.50; hoy, a `rate`.
    private func thousandDollars(at rate: Decimal) -> FXPnLLogic.Summary {
        let row = FXPnLLogic.CurrencyRow(
            code: "USD", nativeBalance: 1_000, averageEntryRate: 3.5, currentRate: rate,
            valueToday: 1_000 * rate, costBasis: 3_500, isApproximate: false)
        return FXPnLLogic.Summary(
            rows: [row], totalPnL: row.pnl, exposedBase: 3_500, preferredCurrencyCode: "PEN")
    }

    @Test("Con 1,000 dólares y «Solo gastos» encendido no sale; apagado, sí", arguments: [Decimal(3), Decimal(4)])
    func thousandDollarsCard(rate: Decimal) {
        let summary = thousandDollars(at: rate)
        #expect(!FXPnLCard.isShown(summary, isExpensesOnlyMode: true))
        #expect(FXPnLCard.isShown(summary, isExpensesOnlyMode: false))
    }

    @Test("Apagar el modo no enseña una ganancia que no llega al umbral")
    func belowThresholdStaysHidden() {
        #expect(!FXPnLCard.isShown(thousandDollars(at: 3.5), isExpensesOnlyMode: false))
    }
}
