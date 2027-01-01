//
//  FlujoPartidaDeSaldo.swift
//  Yala
//
//  Lo que mueve el saldo de tus cuentas y no es entrada ni salida del mes (hallazgos 1 y 2 del encargo «el mes que no
//  cuadra», 6-dic-2026). El motor del mes cuenta lo que entró y salió con las reglas del flujo —sin ajustes de saldo ni
//  transferencias, con «mi parte» de un gasto de grupo, cada movimiento a la tasa de su día—, y el saldo de cada cierre
//  sale de las cuentas tal cual, cada divisa a la tasa de ese cierre. La diferencia es legítima, pero tiene que tener
//  nombre: con ella, «empezaste + entró − salió ± partida = cierre» se cumple siempre, por construcción.
//
//  Lógica pura sobre los movimientos del alcance del saldo (`FlujoMotorMesEntrada.alcanceDelSaldo`): lo que explica
//  cada movimiento se suma aquí; el tipo de cambio es lo que queda (`cuadrar`), y con una sola divisa es cero.
//

import Foundation
import SwiftData

enum FlujoPartidaDeSaldo {

    /// La partida de un mes, por motivo. Todas con el signo del saldo: positiva sube el cierre.
    struct Partida: Equatable {
        /// Saldo inicial y ajustes de saldo de las cuentas que suman.
        var ajustes: Double = 0
        /// Transferencias. Entre dos cuentas que suman se anulan; queda la que entra o sale de una cuenta que no suma, y
        /// lo que difieren las dos patas cuando van en monedas distintas.
        var transferencias: Double = 0
        /// Gastos de grupo: el saldo mueve lo que pagaste; el flujo cuenta solo tu parte, y no la pata de préstamo.
        var grupos: Double = 0
        /// Cuotas de una venta «Me están devolviendo», cobradas o por cobrar: suben tu cuenta y no son ingreso (YAL-740).
        var ventas: Double = 0
        /// Devoluciones de tus gastos: el flujo cuenta «mi parte» en el mes del gasto, y el saldo mueve lo que pagaste ese
        /// día y cada devolución el día que llegó (propuesta E).
        var devoluciones: Double = 0
        /// Préstamos con personas que el mes espera cobrar o devolver y el saldo ya cuenta en la cuenta de Grupos: entran
        /// en Ingresos o Gastos y no mueven el cierre (YAL-126).
        var prestamos: Double = 0
        /// El resto: el saldo valora cada divisa a la tasa de su cierre, y lo que entró y salió va a la tasa de su día.
        /// Con una sola divisa, cero.
        var tipoDeCambio: Double = 0

        /// Lo que la partida suma al cierre.
        var total: Double { ajustes + transferencias + grupos + ventas + devoluciones + prestamos + tipoDeCambio }

        /// Los motivos que se ven (los que no se pintarían como cero), en orden fijo.
        var motivos: [Motivo] {
            Motivo.allCases.filter { !CurrencyFormattingHelper.isShownAsZero(importe(de: $0)) }
        }

        /// Nada que enseñar: el mes cuadra solo con lo que entró y salió.
        var esCero: Bool { CurrencyFormattingHelper.isShownAsZero(total) && motivos.isEmpty }

        func importe(de motivo: Motivo) -> Double {
            switch motivo {
            case .ajustes: return ajustes
            case .transferencias: return transferencias
            case .grupos: return grupos
            case .ventas: return ventas
            case .devoluciones: return devoluciones
            case .prestamos: return prestamos
            case .tipoDeCambio: return tipoDeCambio
            }
        }
    }

    enum Motivo: CaseIterable, Equatable {
        case ajustes, transferencias, grupos, ventas, devoluciones, prestamos, tipoDeCambio
    }

    /// Lo que explica cada movimiento, por mes (sin el tipo de cambio): los movimientos de una cuenta que suma, desde
    /// `desde` y antes de `hasta` (el inicio de mañana: lo fechado por delante no está en el saldo de hoy ni en lo real).
    /// Un recorrido por la lista; cada movimiento lee su fecha y, solo si cae dentro, lo demás.
    static func explicadoPorMes(
        transacciones: [TransactionItem],
        cuentas: [Account],
        desde: Date,
        hasta: Date,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        calendar: Calendar
    ) -> [Date: Partida] {
        guard desde < hasta else { return [:] }
        let elegibles = Set(cuentas.filter(\.sumsInBalance).map(\.persistentModelID))
        var buckets = MonthBucketer(calendar: calendar)
        var result: [Date: Partida] = [:]
        let soloDevoluciones = adjustment.refundsOnly
        for tx in transacciones {
            let fecha = tx.date
            guard fecha >= desde, fecha < hasta else { continue }
            guard let account = tx.account, account.sumsInBalance, elegibles.contains(account.persistentModelID),
                  let mes = buckets.monthStart(of: fecha) else { continue }
            let tipo = tx.balanceAdjustmentType
            let suprimida = adjustment.isSuppressed(tx)
            let ajustada = adjustment.isAdjusted(tx)
            // Un movimiento corriente que no es de grupo entra igual en el saldo y en el flujo: no explica nada.
            guard tipo != nil || suprimida || ajustada else { continue }
            let entero = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: .none, converter: converter
            ).value
            var partida = result[mes] ?? Partida()
            if tipo == TransactionItem.adjustmentTypeTransfer {
                partida.transferencias += entero
            } else if tipo != nil {
                // Saldo inicial, ajuste o cualquier otro tipo: el motor deja fuera todo lo que lleva tipo.
                partida.ajustes += entero
            } else if adjustment.isSaleRepayment(tx) {
                partida.ventas += entero
            } else if adjustment.isLinkedRefund(tx) {
                partida.devoluciones += entero
            } else if suprimida {
                partida.grupos += entero
            } else {
                let miParte = CashFlowCalculator.resolvedAmount(
                    tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                ).value
                var fuera = entero - miParte
                if adjustment.isRefundedExpense(tx) {
                    // En un gasto de grupo con devoluciones, cada motivo se lleva lo suyo.
                    let sinDevoluciones = CashFlowCalculator.resolvedAmount(
                        tx, currencyCode: currencyCode, adjustment: soloDevoluciones, converter: converter
                    ).value
                    partida.devoluciones += entero - sinDevoluciones
                    fuera = sinDevoluciones - miParte
                }
                partida.grupos += fuera
            }
            result[mes] = partida
        }
        return result
    }

    /// La partida entera de un mes: lo explicado más el tipo de cambio, que es lo que falta para `diferencia` (el
    /// cierre menos empezaste, entró y salió). Así la partida suma exactamente la diferencia.
    static func cuadrar(_ explicado: Partida, diferencia: Double) -> Partida {
        var partida = explicado
        partida.tipoDeCambio = diferencia
            - (explicado.ajustes + explicado.transferencias + explicado.grupos + explicado.ventas
                + explicado.devoluciones + explicado.prestamos)
        return partida
    }
}
