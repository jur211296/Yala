//
//  MetasEntradas.swift
//  Yala — Metas 2.4 (lote P06)
//
//  Qué registros son «lo que entra» a una cuenta de metas (`reparto_cuando: A`: se reparte solo, al entrar).
//
//  Entra y se reparte:
//  · un ingreso (la categoría manda, `TransactionClassificationLogic.isIncome`) con importe positivo en una cuenta de
//    metas;
//  · la pata que ENTRA de una transferencia desde una cuenta que no es de metas (mover tu sueldo a la cuenta de ahorros
//    llena la meta). Hace falta que `filas` traiga también la pata que SALE, aunque su cuenta no sea de metas: sin ella
//    no se sabe el origen y no se reparte (YAL-557; `MetasServicio.patasDeOrigen`).
//
//  No se reparte:
//  · un saldo inicial o un ajuste de saldo: corrigen el saldo, no son dinero que llega (se compara contra los dos tipos,
//    nunca contra `nil`: `.claude/rules/ingreso-gasto.md`);
//  · el interés que apuntó «Registrar interés» (`MetaRef.interes`): se reparte por lo que cada meta tiene en la cuenta;
//  · una transferencia entre dos cuentas de metas: el dinero ya estaba apartado o sin asignar, solo cambia de cuenta;
//  · lo fechado después de `hasta` (un ingreso futuro aún no llegó).
//

import Foundation

nonisolated enum MetasEntradas {

    /// Lo que hace falta de un registro para decidir, sin SwiftData.
    struct Fila: Equatable, Sendable {
        let cuenta: UUID?
        let monto: Double
        let fecha: Date
        let creado: Date
        let esIngreso: Bool
        let tipoAjuste: String?
        let parTransferencia: String?
        let metaRef: String?
    }

    /// Las entradas que se reparten, en céntimos de la cuenta.
    static func entradas(_ filas: [Fila], cuentasDeMetas: Set<UUID>, hasta: Date) -> [MetasCalculo.Entrada] {
        // La cuenta de cada pata de transferencia, para saber de dónde viene la que entra.
        var cuentasPorPar: [String: Set<UUID>] = [:]
        for fila in filas where fila.tipoAjuste == TransactionItem.adjustmentTypeTransfer {
            guard let par = fila.parTransferencia, let cuenta = fila.cuenta else { continue }
            cuentasPorPar[par, default: []].insert(cuenta)
        }

        var resultado: [MetasCalculo.Entrada] = []
        for fila in filas {
            guard let cuenta = fila.cuenta, cuentasDeMetas.contains(cuenta) else { continue }
            guard fila.fecha <= hasta, fila.monto > 0 else { continue }
            guard !MetaRef.esInteres(fila.metaRef) else { continue }
            switch fila.tipoAjuste {
            case InitialBalanceService.typeInitialBalance, InitialBalanceService.typeAdjustment:
                continue
            case TransactionItem.adjustmentTypeTransfer:
                // Una transferencia sin par legible no se reparte: no se sabe si viene de otra cuenta de metas.
                guard let par = fila.parTransferencia, let cuentas = cuentasPorPar[par] else { continue }
                let origen = cuentas.subtracting([cuenta])
                guard !origen.isEmpty, origen.isDisjoint(with: cuentasDeMetas) else { continue }
            default:
                guard fila.esIngreso else { continue }
            }
            let centimos = MetasCalculo.cents(fila.monto)
            guard centimos > 0 else { continue }
            resultado.append(MetasCalculo.Entrada(cuenta: cuenta, monto: centimos, fecha: fila.fecha, orden: fila.creado))
        }
        return resultado
    }

    /// Los gastos «Usar» de cada meta, como ajustes. Se DERIVAN del registro (`MetaRef.uso`) y no se guardan en la meta:
    /// borrar o editar el gasto corrige la meta sola, igual que lo que entra. Solo cuentan en una cuenta de la meta y
    /// fechados hasta `hasta`; un «Usar» de una meta borrada se queda como gasto normal de la cuenta.
    static func usos(_ filas: [Fila], metas: [MetasCalculo.Meta], hasta: Date) -> [UUID: [MetasCalculo.Ajuste]] {
        let cuentasPorMeta = Dictionary(uniqueKeysWithValues: metas.map { ($0.id, Set($0.cuentas)) })
        var resultado: [UUID: [MetasCalculo.Ajuste]] = [:]
        for fila in filas {
            guard let metaID = MetaRef.metaDeUso(fila.metaRef), let cuenta = fila.cuenta,
                  cuentasPorMeta[metaID]?.contains(cuenta) == true, fila.fecha <= hasta else { continue }
            let centimos = MetasCalculo.cents(fila.monto)
            guard centimos != 0 else { continue }
            resultado[metaID, default: []].append(
                MetasCalculo.Ajuste(tipo: .usar, cuenta: cuenta, monto: centimos, fecha: fila.fecha)
            )
        }
        return resultado
    }
}

extension MetasEntradas.Fila {
    /// La fila de un registro. El importe va en la divisa de su cuenta, con la misma conversión que el saldo de la
    /// cuenta (`AccountBalanceCalculator.amountInAccountCurrency`): las metas cuentan en la divisa de cada cuenta.
    @MainActor init(_ tx: TransactionItem, converter: CurrencyConverting = CurrencyConverter.shared) {
        let monto: Double
        if let account = tx.account {
            let enCuenta = AccountBalanceCalculator.amountInAccountCurrency(
                Decimal(tx.amount), currencyCode: tx.currencyCode, accountCurrencyCode: account.currencyCode,
                date: tx.date, converter: converter
            )
            monto = NSDecimalNumber(decimal: enCuenta).doubleValue
        } else {
            monto = tx.amount
        }
        self.init(
            cuenta: tx.account?.shortcutID,
            monto: monto,
            fecha: tx.date,
            creado: tx.createdAt,
            esIngreso: TransactionClassificationLogic.isIncome(tx),
            tipoAjuste: tx.balanceAdjustmentType,
            parTransferencia: tx.transferPairID,
            metaRef: tx.metaRef
        )
    }
}
