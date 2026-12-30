//
//  CategoryOrderLogic.swift
//  Yala
//
//  El orden de categorías y subcategorías: el que guardó la persona (`sortOrder`), aquí o en la web, y a igualdad el nombre.
//  Hasta YAL-848 la app las listaba por nombre y, al guardar una subcategoría, renumeraba a todas sus hermanas por nombre:
//  deshacía también lo ordenado en la web. Es la regla de `listar_categorias` (`shared-core/src/toolCore.ts`).
//

import Foundation
import SwiftUI

enum CategoryOrderLogic {

    nonisolated static func goesBefore(_ lhs: (order: Int, name: String), _ rhs: (order: Int, name: String)) -> Bool {
        if lhs.order != rhs.order { return lhs.order < rhs.order }
        return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
    }

    static func sorted(_ categories: [Category]) -> [Category] {
        categories.sorted { goesBefore(($0.sortOrder, $0.name), ($1.sortOrder, $1.name)) }
    }

    static func sorted(_ subcategories: [Subcategory]) -> [Subcategory] {
        subcategories.sorted { goesBefore(($0.sortOrder, $0.name), ($1.sortOrder, $1.name)) }
    }

    /// El lugar de una nueva: al final.
    nonisolated static func next(after orders: [Int]) -> Int {
        (orders.max() ?? -1) + 1
    }

    /// La lista entera tras arrastrar una fila de uno de sus dos bloques: lo que se ve primero y lo oculto después, como en la
    /// web.
    nonisolated static func moving<Item>(
        from source: IndexSet, to destination: Int, inHidden: Bool, visible: [Item], hidden: [Item]
    ) -> [Item] {
        var visible = visible
        var hidden = hidden
        if inHidden {
            hidden.move(fromOffsets: source, toOffset: destination)
        } else {
            visible.move(fromOffsets: source, toOffset: destination)
        }
        return visible + hidden
    }
}
