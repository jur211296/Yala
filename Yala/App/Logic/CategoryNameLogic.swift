//
//  CategoryNameLogic.swift
//  Yala
//
//  Dos categorías o dos subcategorías con el mismo nombre no se distinguen al registrar (YAL-871, CTA-58). La regla es la de
//  Yala web (`escrituraCatalogos.ts`): no se guarda un nombre que ya lleva otra del mismo lado o de la misma categoría.
//

import Foundation
import SwiftData

enum CategoryNameLogic {

    /// ¿Lo lleva ya otra? Sin distinguir mayúsculas ni espacios a los lados. `initial`: el nombre con que se abrió la pantalla;
    /// dos que ya eran iguales se pueden seguir editando mientras no se toque el nombre.
    nonisolated static func isTaken(_ name: String, initial: String, others: [String]) -> Bool {
        let wanted = key(name)
        guard !wanted.isEmpty, wanted != key(initial) else { return false }
        return others.contains { key($0) == wanted }
    }

    nonisolated private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Los nombres de las demás categorías de su lado (gasto o ingreso).
    static func names(besides category: Category, in context: ModelContext) -> [String] {
        do {
            return try context.fetch(FetchDescriptor<Category>())
                .filter { $0 !== category && !$0.isDeleted && $0.isIncome == category.isIncome }
                .map(\.name)
        } catch {
            #if DEBUG
            print("CategoryNameLogic: Error reading the categories: \(error)")
            #endif
            return []
        }
    }

    /// Los nombres de sus hermanas dentro de la misma categoría.
    static func names(besides subcategory: Subcategory?, of parent: Category, in context: ModelContext) -> [String] {
        do {
            return try context.fetch(FetchDescriptor<Subcategory>())
                .filter { $0 !== subcategory && !$0.isDeleted && $0.category == parent }
                .map(\.name)
        } catch {
            #if DEBUG
            print("CategoryNameLogic: Error reading the subcategories: \(error)")
            #endif
            return []
        }
    }
}
