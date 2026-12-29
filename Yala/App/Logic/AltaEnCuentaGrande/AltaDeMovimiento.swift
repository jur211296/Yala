//
//  AltaDeMovimiento.swift
//  Yala
//
//  Guardar un movimiento nuevo en una cuenta con miles, sin congelar la app (card YAL-120).
//

import Foundation
import SwiftData

/// Inserta un movimiento NUEVO y lo enlaza a su cuenta, categoría, subcategoría y etiquetas sin cargar sus listas de
/// movimientos.
///
/// Medido el 25-dic-2026 (simulador, 20.000 movimientos en disco): `tx.account = cuenta` hace que SwiftData lea de disco
/// la lista entera `Account.transactions` para añadirle uno, y la categoría repite el coste. Con los movimientos sin
/// cargar en memoria, guardar desde el formulario bloqueaba 460 ms. Aquí se escribe solo el lado del movimiento, que es el
/// único que tiene columna; la lista de la cuenta sale de esa columna y ya lo trae después de guardar.
///
/// Las etiquetas igual (medido el 27-dic-2026: 350-400 ms con una que ya llevan 20.000). Van en una tabla aparte y no en una
/// columna, pero el historial del almacén, que es de donde leen iCloud y la nube, queda idéntico al de la asignación normal.
/// Tampoco marca la cuenta ni las demás dueñas como cambiadas, y por eso guardar no reescribe su fila: un cambio que otro
/// guardó en ellas mientras tanto se conserva (es lo que usa la importación).
///
/// Dos límites:
/// - **hasta el `save()`, `cuenta.transactions` no incluye el movimiento**. Entre el alta y el guardado no se lee esa lista;
/// - **solo vale para un alta.** Un movimiento que ya está en disco, o un dueño sin guardar, va por la asignación normal.
///   La excepción es AÑADIR etiquetas a uno guardado (`etiquetar`). Quitarlas así no llega al disco (medido): la que se
///   quita va por la asignación normal y sigue cargando su lista.
nonisolated enum AltaDeMovimiento {

    /// Cuántos enlaces fueron por el camino directo. Solo lo leen las pruebas.
    @MainActor static var _testEnlacesDirectos = 0

    @MainActor
    static func insertar(
        _ movimiento: TransactionItem,
        cuenta: Account?,
        categoria: Category?,
        subcategoria: Subcategory?,
        etiquetas: [Tag] = [],
        en context: ModelContext
    ) {
        context.insert(movimiento)
        enlazar(movimiento, a: categoria, por: \.category, en: context)
        enlazar(movimiento, a: subcategoria, por: \.subcategory, en: context)
        enlazar(movimiento, a: cuenta, por: \.account, en: context)
        if !etiquetas.isEmpty { etiquetar(movimiento, con: etiquetas, en: context) }
    }

    /// Las etiquetas de un movimiento recién insertado o que se está editando, con su espejo `tagIDs`: lo que deja
    /// `setTags(from:)`.
    @MainActor
    static func etiquetar(_ movimiento: TransactionItem, con etiquetas: [Tag], en context: ModelContext) {
        if ponerEtiquetasDirecto(movimiento, etiquetas, en: context) {
            _testEnlacesDirectos += 1
        } else {
            movimiento.setTags(from: etiquetas)
        }
    }

    /// Muchos movimientos recién insertados, cada uno con su dueño (la importación). Los que no pueden ir por el camino
    /// directo, porque su dueño también es nuevo, van de una vez por la lista del dueño.
    static func enlazarEnLote<Dueno: PersistentModel>(
        _ cambios: [(registro: TransactionItem, a: Dueno?)],
        uno: ReferenceWritableKeyPath<TransactionItem, Dueno?>,
        muchos: ReferenceWritableKeyPath<Dueno, [TransactionItem]?>,
        en context: ModelContext
    ) {
        RelacionesEnLote.reasignar(
            cambios.filter { cambio in
                guard let dueno = cambio.a else { return true }
                return !enlazarDirecto(cambio.registro, a: dueno, por: uno, en: context)
            },
            uno: uno, muchos: muchos)
    }

    /// Una subcategoría recién insertada en una categoría que ya existía (la importación), sin marcar la categoría como
    /// cambiada: guardar reescribiría su fila y se perdería el nombre o el color que otro le puso mientras tanto. Hasta el
    /// `save()`, `categoria.subcategories` no la incluye. Con la categoría también nueva, la asignación normal.
    static func colgar(_ subcategoria: Subcategory, de categoria: Category, en context: ModelContext) {
        guard esNuevo(subcategoria, en: context), subcategoria.category == nil, estaGuardado(categoria, en: context) else {
            subcategoria.category = categoria
            return
        }
        subcategoria.persistentBackingData.setValue(forKey: \.category, to: categoria)
    }

    /// Lo mismo con las etiquetas de cada uno.
    static func etiquetarEnLote(_ cambios: [(registro: TransactionItem, etiquetas: [Tag])], en context: ModelContext) {
        RelacionesEnLote.ponerEtiquetas(
            cambios.filter { !ponerEtiquetasDirecto($0.registro, $0.etiquetas, en: context) })
    }

    @MainActor
    private static func enlazar<Dueno: PersistentModel>(
        _ movimiento: TransactionItem,
        a dueno: Dueno?,
        por relacion: ReferenceWritableKeyPath<TransactionItem, Dueno?>,
        en context: ModelContext
    ) {
        guard let dueno else { return }
        if enlazarDirecto(movimiento, a: dueno, por: relacion, en: context) {
            _testEnlacesDirectos += 1
        } else {
            movimiento[keyPath: relacion] = dueno
        }
    }

    /// `false` si no es un alta limpia: no tocó nada y quien llama lo enlaza por la asignación normal.
    private static func enlazarDirecto<Dueno: PersistentModel>(
        _ movimiento: TransactionItem,
        a dueno: Dueno,
        por relacion: ReferenceWritableKeyPath<TransactionItem, Dueno?>,
        en context: ModelContext
    ) -> Bool {
        guard esNuevo(movimiento, en: context), movimiento[keyPath: relacion] == nil, estaGuardado(dueno, en: context)
        else { return false }
        movimiento.persistentBackingData.setValue(forKey: relacion, to: dueno)
        return true
    }

    private static func ponerEtiquetasDirecto(
        _ movimiento: TransactionItem, _ etiquetas: [Tag], en context: ModelContext
    ) -> Bool {
        guard !etiquetas.isEmpty, etiquetas.allSatisfy({ estaGuardado($0, en: context) }) else { return false }
        var vistas: Set<PersistentIdentifier> = []
        let distintas = etiquetas.filter { vistas.insert($0.persistentModelID).inserted }
        let actuales = movimiento.tags ?? []
        if esNuevo(movimiento, en: context) {
            guard actuales.isEmpty else { return false }
        } else {
            // En uno guardado, solo si hay algo que añadir. Lo que se quita va antes y por la asignación normal.
            guard estaGuardado(movimiento, en: context),
                  !vistas.isSubset(of: Set(actuales.map(\.persistentModelID)))
            else { return false }
            let quedan = actuales.filter { vistas.contains($0.persistentModelID) }
            if quedan.count < actuales.count { movimiento.tags = quedan }
        }
        movimiento.persistentBackingData.setValue(forKey: \.tags, to: distintas)
        movimiento.tagIDs = CSVMirrorCodec.encode(etiquetas.map(\.id))
        return true
    }

    /// `storeIdentifier` es `nil` mientras el objeto no se ha guardado nunca.
    private static func esNuevo<Registro: PersistentModel>(_ registro: Registro, en context: ModelContext) -> Bool {
        registro.persistentModelID.storeIdentifier == nil && registro.modelContext === context
    }

    private static func estaGuardado<Dueno: PersistentModel>(_ dueno: Dueno, en context: ModelContext) -> Bool {
        dueno.persistentModelID.storeIdentifier != nil && dueno.modelContext === context && !dueno.isDeleted
    }
}
