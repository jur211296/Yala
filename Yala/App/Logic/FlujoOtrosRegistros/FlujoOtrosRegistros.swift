//
//  FlujoOtrosRegistros.swift
//  Yala
//
//  YAL-444 (14-dic-2026), pedido de Jürgen: en Flujo de caja › «Gastos no considerados», tocar una subcategoría enseña
//  en qué se gastó ese monto, para decidir si meterla al flujo. Son los registros del mes que el reparto del motor
//  (`FlujoMotorMes.Dueños`) deja en «otros» y caen en ESA partida (`FlujoProyeccionInteligente.base(de:)`), con las
//  mismas puertas que `FlujoMotorMesEntrada.movimientos`: la lista suma lo real y lo fechado de la fila. Lo que la fila
//  suma de más (pagos planificados pendientes y lo proyectado por sus fijos) no es un registro y no sale.
//

import Foundation
import SwiftData

enum FlujoOtrosRegistros {

    /// Los registros de la partida `base` de «otros» del lado `esIngreso` en el mes que empieza en `mes`, del más
    /// reciente al más antiguo. `lineas` en el orden del plan, como en el motor.
    static func registros(
        base: FlujoProyeccionInteligente.Clave.Base,
        esIngreso: Bool,
        mes: Date,
        lineas: [FlujoMotorMes.Linea],
        transactions: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        now: Date,
        calendar: Calendar
    ) -> [FlujoDetalleLineaLogica.Registro] {
        guard let intervalo = calendar.dateInterval(of: .month, for: mes) else { return [] }
        let dueños = FlujoMotorMes.Dueños(lineas: lineas)
        let startOfTomorrow = LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar).startOfTomorrow
        var result: [FlujoDetalleLineaLogica.Registro] = []
        for tx in transactions {
            guard !tx.isDeleted, tx.modelContext != nil,
                  tx.date >= intervalo.start, tx.date < intervalo.end,
                  tx.balanceAdjustmentType == nil, !adjustment.isSuppressed(tx),
                  TransactionClassificationLogic.isIncome(tx) == esIngreso else { continue }
            let categoriaID = tx.category?.persistentModelID
            let subcategoriaID = tx.subcategory?.persistentModelID
            guard dueños.dueño(
                esIngreso: esIngreso, categoriaID: categoriaID, subcategoriaID: subcategoriaID,
                pagoID: tx.scheduledPaymentID.flatMap(UUID.init(uuidString:))
            ) == .otros, partida(categoriaID: categoriaID, subcategoriaID: subcategoriaID) == base else { continue }
            let value = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            ).value
            result.append(FlujoDetalleLineaLogica.Registro(
                transaction: tx, importe: esIngreso ? value : -value, esFechado: tx.date >= startOfTomorrow
            ))
        }
        return result.sorted { $0.transaction.date > $1.transaction.date }
    }

    /// La partida de un registro: la misma regla que `FlujoProyeccionInteligente.base(de:)` sobre un movimiento.
    static func partida(
        categoriaID: PersistentIdentifier?, subcategoriaID: PersistentIdentifier?
    ) -> FlujoProyeccionInteligente.Clave.Base {
        if let sub = subcategoriaID { return .subcategoria(sub) }
        if let cat = categoriaID { return .categoria(cat) }
        return .sinCategoria
    }
}
