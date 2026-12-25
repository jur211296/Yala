//
//  AjusteDelCierre.swift
//  Yala
//
//  El ajuste con el que «Ajustar» cierra un período de la conciliación y lo que se le deshace después (YAL-742).
//
//  Si al cerrar noviembre Yala tenía un gasto que el banco aún no había asentado, el ajuste lo sacó del saldo. Cuando el banco lo
//  asienta en diciembre y la persona dice «Sí, es el mismo», esa parte del ajuste sobra: sin deshacerla, la cuenta se queda con
//  ese dinero de más para siempre.
//
//  Qué parte ya se deshizo va en `metaRef` del ajuste, «conciliado:<ms>,<ms>», con el `createdAt` de cada registro: conciliar el
//  mismo período otra vez no la deshace dos veces.
//

import Foundation

enum AjusteDelCierre {
    static let prefijo = "conciliado:"

    /// Si este registro es el ajuste que «Ajustar» pone al cerrar el período anterior a `periodo`: su último día, a mediodía.
    /// Un ajuste hecho a mano en la cuenta no lo es: no se sabe con qué saldo se comparó.
    static func esDelPeriodoAnterior(_ tx: TransactionItem, a periodo: DateInterval, calendar: Calendar) -> Bool {
        guard tx.balanceAdjustmentType == InitialBalanceService.typeAdjustment else { return false }
        let ultimo = periodo.start.addingTimeInterval(-1)
        let cierre = ConciliadorTarjeta.fechaDelAjuste(DateInterval(start: ultimo, end: ultimo), calendar: calendar)
        return abs(tx.date.timeIntervalSince(cierre)) < 1
    }

    /// El ajuste que compensó a `tx`: el primero hecho después de apuntarlo y al que no se le ha deshecho ya. Al deshacer se marcan
    /// todos los del cierre, así que uno sin marca es posterior: la persona volvió a «Ajustar» ese período.
    static func elQueCompenso(_ tx: TransactionItem, entre ajustes: [TransactionItem]) -> TransactionItem? {
        ajustes.filter { ajuste in
            ajuste.createdAt >= tx.createdAt && !deshecho(ajuste.metaRef).contains { abs($0 - marca(tx)) <= 1 }
        }.min { $0.createdAt < $1.createdAt }
    }

    static func deshecho(_ metaRef: String?) -> [Int64] {
        guard let metaRef, metaRef.hasPrefix(prefijo) else { return [] }
        return metaRef.dropFirst(prefijo.count).split(separator: ",").compactMap { Int64($0) }
    }

    /// Apunta en `ajuste` que ya no compensa a `tx`.
    static func apuntar(_ tx: TransactionItem, en ajuste: TransactionItem) {
        ajuste.metaRef = prefijo + (deshecho(ajuste.metaRef) + [marca(tx)]).map(String.init).joined(separator: ",")
    }

    private static func marca(_ tx: TransactionItem) -> Int64 { InteresCuotasLogic.milisegundos(tx.createdAt) }
}
