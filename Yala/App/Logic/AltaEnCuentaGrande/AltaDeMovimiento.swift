//
//  AltaDeMovimiento.swift
//  Yala
//
//  Guardar un movimiento nuevo en una cuenta con miles, sin congelar la app (card YAL-120).
//

import Foundation
import SwiftData

/// Inserta un movimiento NUEVO y lo enlaza a su cuenta, categoría y subcategoría sin cargar sus listas de movimientos.
///
/// Medido el 25-dic-2026 (simulador, 20.000 movimientos en disco): `tx.account = cuenta` hace que SwiftData lea de disco
/// la lista entera `Account.transactions` para añadirle uno, y la categoría repite el coste. Con los movimientos sin
/// cargar en memoria, guardar desde el formulario bloqueaba 460 ms. Aquí se escribe solo el lado del movimiento, que es el
/// único que tiene columna; la lista de la cuenta sale de esa columna y ya lo trae después de guardar.
///
/// Dos límites:
/// - **hasta el `save()`, `cuenta.transactions` no incluye el movimiento**. Entre el alta y el guardado no se lee esa lista;
/// - **solo vale para un alta.** Un movimiento que ya está en disco, o un dueño sin guardar, va por la asignación normal.
@MainActor
enum AltaDeMovimiento {

    /// Cuántos enlaces fueron por el camino directo. Solo lo leen las pruebas.
    static var _testEnlacesDirectos = 0

    static func insertar(
        _ movimiento: TransactionItem,
        cuenta: Account?,
        categoria: Category?,
        subcategoria: Subcategory?,
        en context: ModelContext
    ) {
        context.insert(movimiento)
        enlazar(movimiento, a: categoria, por: \.category, en: context)
        enlazar(movimiento, a: subcategoria, por: \.subcategory, en: context)
        enlazar(movimiento, a: cuenta, por: \.account, en: context)
    }

    private static func enlazar<Dueno: PersistentModel>(
        _ movimiento: TransactionItem,
        a dueno: Dueno?,
        por relacion: ReferenceWritableKeyPath<TransactionItem, Dueno?>,
        en context: ModelContext
    ) {
        guard let dueno else { return }
        guard esAltaDirecta(movimiento, dueno: dueno, relacion: relacion, en: context) else {
            movimiento[keyPath: relacion] = dueno
            return
        }
        movimiento.persistentBackingData.setValue(forKey: relacion, to: dueno)
        _testEnlacesDirectos += 1
    }

    /// `storeIdentifier` es `nil` mientras el objeto no se ha guardado nunca.
    private static func esAltaDirecta<Dueno: PersistentModel>(
        _ movimiento: TransactionItem,
        dueno: Dueno,
        relacion: KeyPath<TransactionItem, Dueno?>,
        en context: ModelContext
    ) -> Bool {
        movimiento.persistentModelID.storeIdentifier == nil
            && movimiento.modelContext === context
            && movimiento[keyPath: relacion] == nil
            && dueno.persistentModelID.storeIdentifier != nil
            && dueno.modelContext === context
            && !dueno.isDeleted
    }
}
