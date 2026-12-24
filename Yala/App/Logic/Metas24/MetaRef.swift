//
//  MetaRef.swift
//  Yala — Metas 2.4 (lote P06)
//
//  Qué dice `TransactionItem.metaRef` de un registro, en un solo sitio.
//
//  · «uso:<id de la meta>»: el gasto salió de una meta («Usar»). Baja la meta y NO cuenta en el presupuesto
//    (decidido antes del lote: «Usar» no cuenta en el presupuesto). Lo lee `BudgetsViewModel.filterTransactions`, el
//    único punto por el que pasa lo gastado de un presupuesto (Planificación, Panel, alertas y widget).
//  · «interes»: el interés que «Registrar interés» apuntó. No se reparte entre las metas como lo que entra: se reparte
//    por lo que cada meta tiene en la cuenta (`MetasCalculo.repartoDeInteres`).
//  · «cuotaInteres:<ms>:<k>»: no es de metas. Es el interés de la cuota k de una compra en cuotas, que Yala apunta solo
//    el día del corte (card YAL-400); lo lee y lo escribe `InteresCuotasLogic`. Los dos de arriba no lo confunden.
//  · «saldoInicial:…» y «saldoEnCuotas:…»: tampoco son de metas. Qué partes tiene ya descontadas el saldo inicial de una
//    tarjeta y cuánto salió de él para cada una (card YAL-741); los lee y los escribe `SaldoInicialEnCuotasLogic`.
//

import Foundation

nonisolated enum MetaRef {
    static let usoPrefix = "uso:"
    static let interes = "interes"

    static func uso(_ metaID: UUID) -> String { usoPrefix + metaID.uuidString }

    /// La meta de la que salió un gasto, o `nil` si el registro no es un «Usar».
    static func metaDeUso(_ ref: String?) -> UUID? {
        guard let ref, ref.hasPrefix(usoPrefix) else { return nil }
        return UUID(uuidString: String(ref.dropFirst(usoPrefix.count)))
    }

    static func esUso(_ ref: String?) -> Bool { ref?.hasPrefix(usoPrefix) == true }
    static func esInteres(_ ref: String?) -> Bool { ref == interes }
}
