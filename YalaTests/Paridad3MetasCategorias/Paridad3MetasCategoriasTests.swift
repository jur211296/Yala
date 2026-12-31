//
//  Paridad3MetasCategoriasTests.swift
//  YalaTests
//
//  Categorías y etiquetas iguales en la app y en la web (YAL-871), con los ejemplos de los tickets y de
//  `webapp/test/paridad3-metas-categorias/`: un nombre repetido no se guarda (CTA-58) y el orden de las etiquetas viaja en la
//  cuenta (CTA-64).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Un nombre repetido no se guarda", .serialized)
@MainActor
struct NombreRepetidoTests {

    @Test("La regla: sin mayúsculas ni espacios de más; la propia y una que ya estaba repetida, sí")
    func rule() {
        #expect(CategoryNameLogic.isTaken(" comida ", initial: "", others: ["Ocio", "Comida"]))
        #expect(!CategoryNameLogic.isTaken("Comidas", initial: "", others: ["Comida"]))
        #expect(!CategoryNameLogic.isTaken("Casa", initial: "Casa", others: ["casa "]))
        #expect(!CategoryNameLogic.isTaken("  ", initial: "Casa", others: [""]))
    }

    @Test("Una categoría con el nombre de otra no se guarda; con otro, sí")
    func category() throws {
        let context = try makeTestContext()
        let comida = YalaCategory(name: "Comida", colorHex: "#FF9500", isIncome: false)
        let ocio = YalaCategory(name: "Ocio", colorHex: "#FF9500", isIncome: false)
        let ingresos = YalaCategory(name: "Ventas", colorHex: "#22C55E", isIncome: true)
        for category in [comida, ocio, ingresos] { context.insert(category) }
        try context.save()

        let viewModel = CategoryDetailViewModel(category: ocio)
        viewModel.setContext(context, deletionService: .shared)
        #expect(!viewModel.isNameTaken)
        viewModel.name = "comida "
        #expect(viewModel.isNameTaken)
        #expect(!viewModel.canSave)
        #expect(!viewModel.saveCategory())
        #expect(ocio.name == "Ocio")
        // Del otro lado no choca, como en la web.
        viewModel.name = "Ventas"
        #expect(viewModel.canSave)
        #expect(viewModel.saveCategory())
        #expect(ocio.name == "Ventas")
    }

    @Test("Dos que ya eran iguales se siguen editando mientras no se toque el nombre")
    func alreadyRepeated() throws {
        let context = try makeTestContext()
        let one = YalaCategory(name: "Casa", colorHex: "#FF9500", isIncome: false)
        let two = YalaCategory(name: "casa", colorHex: "#FF9500", isIncome: false)
        context.insert(one)
        context.insert(two)
        try context.save()
        let viewModel = CategoryDetailViewModel(category: two)
        viewModel.setContext(context, deletionService: .shared)
        viewModel.iconName = "house.fill"
        #expect(viewModel.canSave)
        #expect(viewModel.saveCategory())
        #expect(two.iconName == "house.fill")
    }

    @Test("Una subcategoría solo choca con sus hermanas")
    func subcategory() throws {
        let context = try makeTestContext()
        let comida = YalaCategory(name: "Comida", colorHex: "#FF9500", isIncome: false)
        let ocio = YalaCategory(name: "Ocio", colorHex: "#FF9500", isIncome: false)
        context.insert(comida)
        context.insert(ocio)
        let cafe = Subcategory(name: "Café", colorHex: "#FF9500", isDefaultSeed: false, category: comida)
        let bar = Subcategory(name: "Bar", colorHex: "#FF9500", isDefaultSeed: false, category: ocio)
        context.insert(cafe)
        context.insert(bar)
        try context.save()
        #expect(CategoryNameLogic.names(besides: nil, of: comida, in: context) == ["Café"])
        #expect(CategoryNameLogic.names(besides: cafe, of: comida, in: context).isEmpty)
        #expect(CategoryNameLogic.names(besides: nil, of: ocio, in: context) == ["Bar"])
    }
}

@Suite("El orden de las etiquetas viaja en la cuenta")
@MainActor
struct OrdenDeEtiquetasEnLaCuentaTests {

    @Test("La clave es la que ya usaba el teléfono y la que lee la web; una lista vacía no borra la de nadie")
    func key() {
        #expect(PrefSyncKey.tagsSortOrderNames.rawValue == AppPreferences.Keys.tagsSortOrderNames)
        #expect(PrefSyncKey.tagsSortOrderNames.family == .stringGuardNonEmpty)
        #expect(PreferenceMergeLogic.decide(key: .tagsSortOrderNames, remote: .string("Viaje|Casa"), local: .string("Casa|Viaje"))
            == PrefMergeDecision(write: .set(.string("Viaje|Casa")), signal: nil))
        #expect(PreferenceMergeLogic.decide(key: .tagsSortOrderNames, remote: .string(""), local: .string("Casa")) == .skip)
    }

    @Test("Lo ordenado en la web se lee igual, también un nombre con coma")
    func readsTheWebOrder() {
        let defaults = makeIsolatedDefaults(prefix: "etiquetas")
        defaults.set("Viaje|Comida, casa|Trabajo", forKey: AppPreferences.Keys.tagsSortOrderNames)
        #expect(AppPreferences(defaults: defaults).tagsSortOrderNames == ["Viaje", "Comida, casa", "Trabajo"])
    }

    private func upload(_ order: [String], _ defaults: UserDefaults, canPublish: Bool = true) -> [String] {
        var sent: [String] = []
        TagOrderUpload.uploadOnce(order: order, defaults: defaults, canPublish: canPublish) { sent.append($0) }
        return sent
    }

    @Test("El orden que ya tenía el teléfono sube una vez, y sin cuenta a mano espera al siguiente arranque")
    func uploadsOnce() {
        let defaults = makeIsolatedDefaults(prefix: "etiquetas")
        #expect(upload(["Viaje", "Casa"], defaults, canPublish: false).isEmpty)
        #expect(upload(["Viaje", "Casa"], defaults) == ["Viaje|Casa"])
        #expect(upload(["Viaje", "Casa"], defaults).isEmpty)
    }

    @Test("Si llegó el de la cuenta, el del teléfono no lo pisa; ordenar sin sesión deja la subida pendiente")
    func arrivedOrPending() {
        let defaults = makeIsolatedDefaults(prefix: "etiquetas")
        TagOrderUpload.noteOrderArrived(defaults: defaults)
        #expect(upload(["Viaje"], defaults).isEmpty)
        TagOrderUpload.noteOrderSaved(defaults: defaults, sent: false)
        #expect(upload(["Viaje"], defaults) == ["Viaje"])
        // Sin nada ordenado no hay nada que subir, y tampoco se vuelve a mirar.
        let empty = makeIsolatedDefaults(prefix: "etiquetas")
        #expect(upload([], empty).isEmpty)
        #expect(upload(["Viaje"], empty).isEmpty)
    }
}
