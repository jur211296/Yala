//
//  UnionDelGasto.swift
//  Yala
//
//  Lo que enseñan el detalle y la fila de un registro con devoluciones (propuesta E, pieza 8): cuál es el gasto, cuáles sus
//  devoluciones y cuánto te queda. La cifra sale de las mismas reglas que Estadísticas (`BolsaDelGastoLogic`,
//  `GroupBridgeStatsAdjustment.refundInExpenseCurrency`).
//

import Foundation
import SwiftData

@MainActor
struct UnionDelGasto {
    /// Lo que se pinta de un gasto con devoluciones, en la moneda del gasto.
    struct Cifras: Equatable {
        let resumen: BolsaDelGastoLogic.Resumen
        /// «≈» de cada número: lleva lo bastante de una tasa que no es la exacta, con el umbral de toda la app.
        let devueltoAproximado: Bool
        let miParteAproximado: Bool
        let deMasAproximado: Bool

        init(gasto: Double, devoluciones: [(importe: Double, duda: Double)]) {
            resumen = BolsaDelGastoLogic.resumen(gasto: gasto, devoluciones: devoluciones.map(\.importe))
            let duda = devoluciones.reduce(0) { $0 + abs($1.duda) }
            devueltoAproximado = ApproximateMarkThreshold.marks(approximate: duda, total: resumen.devuelto)
            miParteAproximado = ApproximateMarkThreshold.marks(approximate: duda, total: abs(resumen.miParte))
            deMasAproximado = ApproximateMarkThreshold.marks(approximate: duda, total: resumen.deMas)
        }
    }

    /// Qué es un registro dentro de su unión.
    enum Papel {
        case gasto(Cifras)
        case devolucion(de: TransactionItem)

        var cifras: Cifras? {
            if case .gasto(let cifras) = self { cifras } else { nil }
        }

        var gastoDevuelto: TransactionItem? {
            if case .devolucion(let gasto) = self { gasto } else { nil }
        }
    }

    let gasto: TransactionItem
    /// De la más antigua a la más nueva.
    let devoluciones: [TransactionItem]

    /// `filas`: los registros que comparten el `refundBagID`. `nil` sin gasto (aún no llegó por la nube) o sin devoluciones.
    init?(filas: [TransactionItem]) {
        let vivas = RecordPendingDeletion.shared.visible(filas.filter { !$0.isDeleted && $0.modelContext != nil })
        guard let gasto = DevolucionesService.elegirGasto(vivas) else { return nil }
        let devoluciones = vivas.filter(DevolucionesService.esPositivaSinTipo).sorted { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
        guard !devoluciones.isEmpty else { return nil }
        self.gasto = gasto
        self.devoluciones = devoluciones
    }

    func cifras(converter: CurrencyConverting = CurrencyConverter.shared) -> Cifras {
        Cifras(gasto: gasto.amount, devoluciones: devoluciones.map {
            let suya = GroupBridgeStatsAdjustment.refundInExpenseCurrency($0, expense: gasto, converter: converter)
            return (suya.value, suya.approximateMagnitude)
        })
    }

    /// `nil` para un segundo gasto de la misma unión: cuenta entero, como uno suelto. Y para un gasto de grupo, que se ve
    /// como siempre: su «Mi parte» es la del grupo, y restarle aquí solo las devoluciones daría una cifra que no es la de
    /// Estadísticas.
    func papel(de tx: TransactionItem, converter: CurrencyConverting = CurrencyConverter.shared) -> Papel? {
        if tx.persistentModelID == gasto.persistentModelID {
            return gasto.splitExpenseID == nil ? .gasto(cifras(converter: converter)) : nil
        }
        if devoluciones.contains(where: { $0.persistentModelID == tx.persistentModelID }) { return .devolucion(de: gasto) }
        return nil
    }
}
