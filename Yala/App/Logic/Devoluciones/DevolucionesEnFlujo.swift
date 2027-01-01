//
//  DevolucionesEnFlujo.swift
//  Yala
//
//  Las devoluciones de un gasto con fecha por delante, en el saldo proyectado (propuesta E, 2.4). El Flujo de caja y «Ver
//  proyectado» cuentan solo «mi parte» en la fecha del gasto, así que una devolución de mañana no es ingreso ni gasto; pero
//  el dinero sí entrará en la cuenta. Aquí sale lo que falta para que el cierre sea el real: la devolución entera en su
//  día y, si el que va por delante es el gasto, lo que pagarás de más sobre tu parte. Es la única pieza para los dos.
//

import Foundation
import SwiftData

enum DevolucionesEnFlujo {

    /// De mañana a `hasta` (incluido), en las cuentas que suman en el saldo.
    static func fechados(
        _ transactions: [TransactionItem], divisa: String, adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting, ahora: Date, hasta: Date,
        cuentasDelSaldo: EntityFilter<PersistentIdentifier>, calendar: Calendar
    ) -> [PrestamosEnFlujo.Fechado] {
        guard adjustment.hasRefunds else { return [] }
        let mañana = LiveBalanceCalculator.TodayCutoff(asOf: ahora, calendar: calendar).startOfTomorrow
        let soloDevoluciones = adjustment.refundsOnly
        return transactions.compactMap { tx in
            guard tx.date >= mañana, tx.date <= hasta, soloDevoluciones.isAdjusted(tx),
                  let cuenta = tx.account, cuenta.sumsInBalance, cuentasDelSaldo.matches(cuenta.persistentModelID)
            else { return nil }
            let entero = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: divisa, adjustment: .none, converter: converter)
            let miParte = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: divisa, adjustment: soloDevoluciones, converter: converter)
            let importe = entero.value - miParte.value
            guard abs(importe) >= BolsaDelGastoLogic.mediaUnidad else { return nil }
            return PrestamosEnFlujo.Fechado(
                dia: calendar.startOfDay(for: tx.date), importe: importe,
                esAproximado: entero.approximateMagnitude + miParte.approximateMagnitude > 0 || tx.currencyCode != divisa,
                esDevolucion: true)
        }
        .sorted { ($0.dia, $0.importe) < ($1.dia, $1.importe) }
    }
}
