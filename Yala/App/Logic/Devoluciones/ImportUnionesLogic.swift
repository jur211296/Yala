//
//  ImportUnionesLogic.swift
//  Yala
//
//  La unión de un gasto con sus devoluciones en el archivo exportado: la columna `refund_id` (YAL-928). Solo une; los importes
//  son los del archivo, así que no puede sumar ni restar dinero.
//
//  `nonisolated`: la importación corre fuera del hilo principal (`ImportFueraDelHilo`). Por lo mismo solo escribe en las filas
//  que acaba de crear, nunca en las que ya estaban.
//

import Foundation
import SwiftData

nonisolated enum ImportUnionesLogic {

    static func exportID(of tx: TransactionItem) -> String {
        tx.balanceAdjustmentType == nil ? tx.refundBagID ?? "" : ""
    }

    /// Une las filas recién creadas (`registro`, con el `refund_id` de su fila). Conserva el del archivo, así que un gasto y su
    /// devolución exportados en archivos distintos se encuentran. Estrenan otro las filas de un gasto cuya unión ya tiene aquí
    /// su gasto: es una copia, y juntas descontarían dos veces.
    static func unir(_ filas: [(registro: TransactionItem, id: String)], in context: ModelContext) throws {
        let grupos = Dictionary(grouping: filas.filter { !$0.id.isEmpty }, by: \.id)
        guard !grupos.isEmpty else { return }
        let conGastoAqui = try idsConGasto(Set(grupos.keys), in: context)
        for (id, suyas) in grupos {
            let traeGasto = suyas.contains { $0.registro.amount < 0 }
            let nuevo = nuevoID(id, yaTieneGasto: conGastoAqui.contains(id), traeGasto: traeGasto, filas: suyas.count)
            for fila in suyas { fila.registro.refundBagID = nuevo }
        }
    }

    /// El identificador con que entra una unión. Uno escrito a mano («cena») no vale para toda la vida de la cuenta: otro archivo
    /// podría traer el mismo para otra cosa. Se cambia por uno propio, y solo si une algo.
    static func nuevoID(_ id: String, yaTieneGasto: Bool, traeGasto: Bool, filas: Int) -> String? {
        let esPropio = UUID(uuidString: id) != nil
        if esPropio, !(yaTieneGasto && traeGasto) { return id }
        return traeGasto && filas > 1 ? UUID().uuidString : nil
    }

    private static func idsConGasto(_ ids: Set<String>, in context: ModelContext) throws -> Set<String> {
        let buscados = ids.map(Optional.some)
        return Set(try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate { buscados.contains($0.refundBagID) && $0.amount < 0 })).compactMap(\.refundBagID))
    }
}
