//
//  DevolucionesAlEliminar.swift
//  Yala
//
//  Eliminar un gasto con devoluciones pregunta qué hacer con ellas (propuesta E, regla 8): su dinero sí llegó a la cuenta.
//  Aquí va lo que dice la pregunta y lo que hace falta para deshacer «Eliminar solo el gasto».
//

import Foundation
import SwiftData

/// Las devoluciones que se quedarían sin su gasto. Se mide al pedir el borrado y se copia: la alerta se vuelve a evaluar al
/// cerrarse, con el registro ya borrado.
@MainActor
struct DevolucionesAlEliminar: Equatable {
    let cuantas: Int
    /// «Reembolsos», con el nombre que tenga. `nil` si la persona la borró.
    let subcategoria: String?
    /// Hay más de un registro elegido: «solo lo elegido» en vez de «solo el gasto».
    var enLote = false

    /// `nil` si no hay nada que preguntar: ninguno es un gasto con devoluciones, o las suyas también se eliminan.
    static func medir(_ registros: [TransactionItem], context: ModelContext) -> DevolucionesAlEliminar? {
        do {
            let quedan = try DevolucionesService.devolucionesQueQuedan(alEliminar: registros, context: context)
            guard !quedan.isEmpty else { return nil }
            return DevolucionesAlEliminar(
                cuantas: quedan.count,
                subcategoria: try DevolucionesService.subcategoriaDeReembolsos(context: context)?.name,
                enLote: registros.count > 1)
        } catch {
            #if DEBUG
            print("DevolucionesAlEliminar: Error: \(error)")
            #endif
            return nil
        }
    }

    var mensaje: String {
        DevolucionesEEdicionText.pregunta(cuantas, subcategoria: subcategoria, enLote: enLote)
    }
}

/// Las devoluciones que pasaron a «Reembolsos» al eliminar solo su gasto. «Deshacer» las une otra vez, con la categoría que
/// tenían, salvo las que alguien cambió en esos segundos.
@MainActor
struct DevolucionesSueltas {
    private struct Fila {
        let registro: TransactionItem
        let bolsa: String
        let categoria: Category?
        let subcategoria: Subcategory?
        var reembolsos: PersistentIdentifier?
    }

    private var filas: [Fila]

    var estaVacia: Bool { filas.isEmpty }

    /// La foto de antes, tomada justo antes de soltarlas.
    init(_ devoluciones: [TransactionItem]) {
        filas = devoluciones.compactMap { tx in
            tx.refundBagID.map { Fila(registro: tx, bolsa: $0, categoria: tx.category, subcategoria: tx.subcategory) }
        }
    }

    /// Dónde quedaron, tras soltarlas.
    mutating func sellar() {
        for i in filas.indices { filas[i].reembolsos = filas[i].registro.subcategory?.persistentModelID }
    }

    /// Las une otra vez y guarda.
    func unirDeNuevo(context: ModelContext) {
        var volvio = false
        for fila in filas {
            let tx = fila.registro
            guard !tx.isDeleted, tx.modelContext != nil, tx.refundBagID == nil, tx.amount > 0,
                  tx.subcategory?.persistentModelID == fila.reembolsos,
                  Self.sigue(fila.categoria), Self.sigue(fila.subcategoria)
            else { continue }
            tx.refundBagID = fila.bolsa
            tx.subcategory = fila.subcategoria
            tx.category = fila.categoria
            volvio = true
        }
        guard volvio else { return }
        do {
            try context.save()
        } catch {
            #if DEBUG
            print("DevolucionesSueltas: Error: \(error)")
            #endif
            context.rollback()
        }
    }

    private static func sigue(_ modelo: (any PersistentModel)?) -> Bool {
        guard let modelo else { return true }
        return !modelo.isDeleted && modelo.modelContext != nil
    }
}
