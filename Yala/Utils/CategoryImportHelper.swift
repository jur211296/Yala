//
//  CategoryImportHelper.swift
//  Yala
//
//  Helpers de categorías y subcategorías para importaciones.
//  Lógica centralizada para crear / reutilizar categorías.
//
//  No modificar la firma pública de este helper sin aprobación explícita.
//

import Foundation
import SwiftData

/// Helper centralizado para resolver o crear categorías y subcategorías
/// durante procesos de importación (CSV u otros).
///
/// Importante:
/// - No realiza `context.save()`. El llamador es responsable de persistir.
/// - Evita duplicados por nombre dentro de la misma categoría.
/// - Todas las categorías/subcategorías creadas desde aquí NO son semilla.
nonisolated enum CategoryImportHelper {

    // MARK: - Categorías

    /// Devuelve una categoría existente con ese nombre o crea una nueva.
    ///
    /// - Parameters:
    ///   - name: Nombre de la categoría según viene en el CSV.
    ///   - isIncome: Indica si la categoría es de ingresos o de gastos.
    ///   - context: ModelContext de SwiftData.
    /// - Returns: Category resuelta o creada.
    ///
    /// - Note: Busca primero por nombre exacto (ignorando isIncome) para soportar
    ///   categorías "neutrales" como "Otros" que contienen subcategorías de transferencias.
    ///   Esto permite importar transferencias correctamente independiente del signo del monto.
    static func fetchOrCreateCategory(
        named name: String,
        isIncome: Bool,
        in context: ModelContext
    ) throws -> Category {

        // Normalizamos nombre para evitar duplicados triviales por espacios.
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        // Buscamos una categoría ya existente con el mismo nombre (sin filtrar por isIncome).
        // Esto permite que categorías "neutrales" como "Otros" funcionen para transferencias
        // que tienen montos positivos (entrada) y negativos (salida).
        // El nombre casa sin mayúsculas, tildes ni espacios de más (`ImportNameMatching`, H16): se filtra en memoria
        // porque `#Predicate` no sabe plegar tildes.
        let fetchedCategories: [Category]
        do {
            fetchedCategories = try context.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))
                .filter { ImportNameMatching.matches($0.name, trimmedName) }
        } catch {
            #if DEBUG
            print("CategoryImportHelper: Error fetching category by name: \(error)")
            #endif
            fetchedCategories = []
        }
        if let existing = fetchedCategories.first {
            // Si existe, simplemente la reutilizamos.
            return existing
        }

        // Si no existe, creamos una nueva categoría.
        let defaultColorHex = AppConstants.defaultColorHex

        // sortOrder se coloca al final según el máximo actual.
        let allCategoriesDescriptor = FetchDescriptor<Category>()
        let allCategories: [Category]
        do {
            allCategories = try context.fetch(allCategoriesDescriptor)
        } catch {
            #if DEBUG
            print("CategoryImportHelper: Error fetching all categories: \(error)")
            #endif
            allCategories = []
        }
        let nextSortOrder = (allCategories.map { $0.sortOrder }.max() ?? 0) + 1

        let newCategory = Category(
            name: trimmedName,
            colorHex: defaultColorHex,
            isIncome: isIncome,
            isDefaultSeed: false,
            isVisible: true,
            sortOrder: nextSortOrder,
            subcategories: []
        )

        context.insert(newCategory)
        return newCategory
    }

    // MARK: - Resolver por naturaleza (ticket `csv-import-leaves-no-origin-mark-and-reuses-opposite-categories`)

    /// Resuelve la categoría y la subcategoría de una fila importada mirando su naturaleza, no solo el nombre.
    ///
    /// Hasta el 2026-10-25 el importador cogía la primera categoría con ese nombre (`.first`, sin orden), así que con
    /// «Otros» de gasto y de ingreso a la vez una «Bonificación» de +1.500 podía caer en la de gasto, y con solo la de
    /// gasto se le creaba la subcategoría ahí: un ingreso que Registros y Estadísticas restaban de los gastos como un
    /// reembolso. El orden de preferencia lo decide `CategoryImportNatureLogic.choose`.
    static func resolveForImport(
        categoryName: String,
        subcategoryName: String,
        isIncome: Bool,
        allowCreating: Bool,
        in context: ModelContext
    ) throws -> ImportCategoryResolution {
        // Ordenadas por `sortOrder`: con dos candidatas igual de buenas gana siempre la misma.
        // Los nombres casan sin mayúsculas, tildes ni espacios de más (H16, card YAL-87): «comida» usa la «Comida» que
        // ya existe, con su nombre, en vez de rechazar la fila o crear otra. En memoria: `#Predicate` no pliega tildes.
        let categories = try context.fetch(FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)]))
            .filter { ImportNameMatching.matches($0.name, categoryName) }
        // Por nombre y luego por categoría en memoria: las relaciones dentro de `#Predicate` dan problemas.
        let namedSubcategories = try context.fetch(FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\.sortOrder)]))
            .filter { ImportNameMatching.matches($0.name, subcategoryName) }
        func subcategory(in category: Category) -> Subcategory? {
            namedSubcategories.first { $0.category === category }
        }

        let candidates = categories.enumerated().map { index, category in
            CategoryImportNatureLogic.Candidate(
                index: index, isIncome: category.isIncome, hasSubcategory: subcategory(in: category) != nil)
        }

        let category: Category
        switch CategoryImportNatureLogic.choose(candidates: candidates, isIncome: isIncome, allowCreating: allowCreating) {
        case .unknownCategory:
            return .unknownCategory
        case .use(let index):
            category = categories[index]
        case .createWithRowNature:
            category = createCategory(named: categoryName, isIncome: isIncome, in: context)
        }

        if let existing = subcategory(in: category) {
            return .resolved(category, existing)
        }
        guard allowCreating else { return .unknownSubcategory }
        return .resolved(category, try fetchOrCreateSubcategory(
            named: subcategoryName, in: category, isIncome: category.isIncome, in: context))
    }

    private static func createCategory(named name: String, isIncome: Bool, in context: ModelContext) -> Category {
        let allCategories: [Category]
        do {
            allCategories = try context.fetch(FetchDescriptor<Category>())
        } catch {
            #if DEBUG
            print("CategoryImportHelper: Error fetching all categories: \(error)")
            #endif
            allCategories = []
        }
        let category = Category(
            name: name,
            colorHex: AppConstants.defaultColorHex,
            isIncome: isIncome,
            isDefaultSeed: false,
            isVisible: true,
            sortOrder: (allCategories.map { $0.sortOrder }.max() ?? 0) + 1,
            subcategories: []
        )
        context.insert(category)
        return category
    }

    // MARK: - Subcategorías

    /// Devuelve una subcategoría existente dentro de la categoría padre
    /// o crea una nueva si no existe.
    ///
    /// - Parameters:
    ///   - name: Nombre de la subcategoría desde el CSV.
    ///   - parentCategory: Categoría padre a la que pertenece.
    ///   - isIncome: Naturaleza de ingreso o gasto, alineada con la categoría.
    ///   - context: ModelContext de SwiftData.
    /// - Returns: Subcategory resuelta o creada.
    static func fetchOrCreateSubcategory(
        named name: String,
        in parentCategory: Category,
        isIncome: Bool,
        in context: ModelContext
    ) throws -> Subcategory {

        // Nombre normalizado para evitar duplicados triviales.
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        // Buscamos subcategorías con el mismo nombre y luego filtramos
        // por categoría padre en memoria para evitar problemas con el
        // uso de relaciones dentro de #Predicate.
        // Sin mayúsculas, tildes ni espacios de más (H16), en memoria como las categorías.
        let fetched: [Subcategory]
        do {
            fetched = try context.fetch(FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\.sortOrder)]))
                .filter { ImportNameMatching.matches($0.name, trimmedName) }
        } catch {
            #if DEBUG
            print("CategoryImportHelper: Error fetching subcategory by name: \(error)")
            #endif
            fetched = []
        }
        if let existing = fetched.first(where: { $0.category === parentCategory }) {
            // Reutilizamos la subcategoría si ya existe en esta categoría.
            return existing
        }

        // sortOrder dentro de la categoría padre.
        let allSubcategoriesDescriptor = FetchDescriptor<Subcategory>()
        let allSubcategories: [Subcategory]
        do {
            allSubcategories = try context.fetch(allSubcategoriesDescriptor)
        } catch {
            #if DEBUG
            print("CategoryImportHelper: Error fetching all subcategories: \(error)")
            #endif
            allSubcategories = []
        }
        let siblings = allSubcategories.filter { $0.category == parentCategory }
        let nextSortOrder = (siblings.map { $0.sortOrder }.max() ?? -1) + 1

        let newSubcategory = Subcategory(
            name: trimmedName,
            colorHex: nil,  // Hereda del padre (definido en modelo/vista)
            isDefaultSeed: false,
            isVisible: true,
            sortOrder: nextSortOrder,
            natureRawValue: nil,
            category: nil
        )

        context.insert(newSubcategory)
        // Sin tocar la categoría: marcada como cambiada, guardar pisaría lo que otro dispositivo le cambió.
        AltaDeMovimiento.colgar(newSubcategory, de: parentCategory, en: context)
        return newSubcategory
    }
}

/// Cómo casa un nombre del archivo con uno de la app (H16 de la auditoría del import, card YAL-87): sin distinguir
/// mayúsculas, tildes ni espacios de más. «comida», «Comida » y «COMIDA» son la misma categoría, y «Cafe» es «Café».
/// La «ñ» no se pliega: «Año» y «Ano» siguen siendo dos nombres.
nonisolated enum ImportNameMatching {

    private static let posix = Locale(identifier: "en_US_POSIX")

    /// La clave de comparación de un nombre.
    static func key(_ name: String) -> String {
        let collapsed = name.precomposedStringWithCanonicalMapping
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .lowercased()
        return collapsed
            .components(separatedBy: "ñ")
            .map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: posix) }
            .joined(separator: "ñ")
    }

    static func matches(_ lhs: String, _ rhs: String) -> Bool { key(lhs) == key(rhs) }
}

/// Lo que resolvió `CategoryImportHelper.resolveForImport` para una fila.
nonisolated enum ImportCategoryResolution {
    case resolved(Category, Subcategory)
    /// Modo estricto sin ninguna categoría con ese nombre.
    case unknownCategory
    /// Modo estricto: la categoría elegida no tiene esa subcategoría.
    case unknownSubcategory
}

/// Qué categoría usa una fila importada cuando hay varias con su nombre, o solo una de la naturaleza contraria.
/// Lógica pura: el signo de la fila (`isIncome`) frente a la naturaleza de cada candidata.
nonisolated enum CategoryImportNatureLogic {

    struct Candidate: Equatable {
        /// Posición en la lista que se le pasó a `choose`.
        let index: Int
        let isIncome: Bool
        /// La categoría ya tiene una subcategoría con el nombre de la fila.
        let hasSubcategory: Bool
    }

    enum Choice: Equatable {
        case use(index: Int)
        /// Ninguna sirve: se crea una categoría con ese nombre y la naturaleza del signo (solo con `allowCreating`).
        case createWithRowNature
        case unknownCategory
    }

    /// En este orden:
    /// 1. La de la naturaleza del signo que ya tiene la subcategoría.
    /// 2. La contraria que ya la tiene: es un reembolso («Comida › Restaurantes» con +20) o una transferencia en
    ///    «Otros», que vive en la «Otros» de gasto y lleva los dos signos. Yala los modela así y no se tocan.
    /// 3. La de la naturaleza del signo, aunque aún no tenga la subcategoría (se le crea en modo «crear»).
    /// 4. Solo la contraria, sin la subcategoría: en modo «crear» se crea la de la naturaleza correcta —una
    ///    «Bonificación» de +1.500 en «Otros» ya no se cuelga de la «Otros» de gasto—; en modo estricto se usa la que
    ///    hay y la fila sale con «subcategoría desconocida», como antes.
    static func choose(candidates: [Candidate], isIncome: Bool, allowCreating: Bool) -> Choice {
        guard !candidates.isEmpty else { return allowCreating ? .createWithRowNature : .unknownCategory }
        let sameNature = candidates.filter { $0.isIncome == isIncome }
        let opposite = candidates.filter { $0.isIncome != isIncome }
        if let match = sameNature.first(where: \.hasSubcategory) { return .use(index: match.index) }
        if let refund = opposite.first(where: \.hasSubcategory) { return .use(index: refund.index) }
        if let match = sameNature.first { return .use(index: match.index) }
        if allowCreating { return .createWithRowNature }
        return .use(index: candidates[0].index)
    }
}
