//
//  OrdenDeCategoriasTests.swift
//  YalaTests
//
//  El orden que la persona pone, aquí o en la web, manda en Ajustes y al registrar (YAL-848, CTA-52). El ejemplo del ticket:
//  Restaurantes antes que Café; la app lo respeta, y editar una de las dos no lo deshace.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite(.serialized)
@MainActor
struct OrdenDeCategoriasTests {

    private struct Mundo {
        let context: ModelContext
        let comida: YalaCategory
        let restaurantes: Subcategory
        let cafe: Subcategory
        let bar: Subcategory
    }

    /// Comida va después de Transporte, y dentro, Restaurantes (0), Café (1) y Bar (2): nada coincide con el orden por nombre.
    private func mundo() throws -> Mundo {
        let context = try makeTestContext()
        let comida = YalaCategory(name: "Comida", colorHex: "#FF9500", isIncome: false, sortOrder: 1)
        let transporte = YalaCategory(name: "Transporte", colorHex: "#0EA5E9", isIncome: false, sortOrder: 0)
        let ahorro = YalaCategory(name: "Ahorro", colorHex: "#34C759", isIncome: false, sortOrder: 2)
        for category in [comida, transporte, ahorro] { context.insert(category) }
        let restaurantes = Subcategory(name: "Restaurantes", isDefaultSeed: false, sortOrder: 0, category: comida)
        let cafe = Subcategory(name: "Café", isDefaultSeed: false, sortOrder: 1, category: comida)
        let bar = Subcategory(name: "Bar", isDefaultSeed: false, sortOrder: 2, category: comida)
        for subcategory in [restaurantes, cafe, bar] { context.insert(subcategory) }
        context.insert(Subcategory(name: "Taxi", isDefaultSeed: false, sortOrder: 0, category: transporte))
        context.insert(Subcategory(name: "Fondo", isDefaultSeed: false, sortOrder: 0, category: ahorro))
        try context.save()
        return Mundo(context: context, comida: comida, restaurantes: restaurantes, cafe: cafe, bar: bar)
    }

    private func lista(_ m: Mundo) -> CategoriesSettingsListViewModel {
        let vm = CategoriesSettingsListViewModel()
        vm.setContext(m.context, deletionService: EntityDeletionService.shared)
        return vm
    }

    private func detalle(_ m: Mundo) -> CategoryDetailViewModel {
        let vm = CategoryDetailViewModel(category: m.comida)
        vm.setContext(m.context, deletionService: EntityDeletionService.shared)
        return vm
    }

    @Test func alRegistrar_mandaElOrdenGuardado() throws {
        let m = try mundo()
        let vm = SubcategorySelectorViewModel()
        vm.setContext(m.context, transactionType: .expense)
        #expect(vm.groupedSubcategories.map(\.category.name) == ["Transporte", "Comida", "Ahorro"])
        #expect(vm.groupedSubcategories[1].subcategories.map(\.name) == ["Restaurantes", "Café", "Bar"])
    }

    @Test func enAjustes_mandaElOrdenGuardado() throws {
        let m = try mundo()
        #expect(lista(m).activeCategories.map(\.name) == ["Transporte", "Comida", "Ahorro"])
        #expect(detalle(m).visibleSubcategories.map(\.name) == ["Restaurantes", "Café", "Bar"])
    }

    @Test func moverRegistros_ofreceLosDestinosEnElMismoOrden() throws {
        let m = try mundo()
        let subcategories = try m.context.fetch(FetchDescriptor<Subcategory>())
        let ahorro = try #require(subcategories.first { $0.name == "Fondo" }?.category)
        let destinos = CategoryRecordsMoveService.destinations(for: ahorro, among: subcategories)
        #expect(destinos.map(\.category.name) == ["Transporte", "Comida"])
        #expect(destinos[1].subcategories.map(\.name) == ["Restaurantes", "Café", "Bar"])
        let transfer = SubcategoryTransferViewModel()
        transfer.setContext(m.context)
        #expect(transfer.availableDestinations(excluding: m.cafe)[1].subcategories.map(\.name) == ["Restaurantes", "Bar"])
    }

    @Test func arrastrarUnaCategoria_guardaSuLugar() throws {
        let m = try mundo()
        let vm = lista(m)
        vm.moveCategory(from: IndexSet(integer: 1), to: 0, inHidden: false)
        #expect(vm.activeCategories.map(\.name) == ["Comida", "Transporte", "Ahorro"])
        #expect(vm.activeCategories.map(\.sortOrder) == [0, 1, 2])
        #expect(!m.context.hasChanges)
    }

    @Test func arrastrarUnaSubcategoria_dejaLasOcultasDetras() throws {
        let m = try mundo()
        m.restaurantes.isVisible = false
        let vm = detalle(m)
        // A la vista, Café y Bar; Restaurantes, oculta.
        vm.moveSubcategory(from: IndexSet(integer: 1), to: 0, inHidden: false)
        #expect(vm.visibleSubcategories.map(\.name) == ["Bar", "Café"])
        #expect([m.bar, m.cafe, m.restaurantes].map(\.sortOrder) == [0, 1, 2])
    }

    @Test func aIgualdad_mandaElNombre_yUnaNuevaVaAlFinal() {
        #expect(CategoryOrderLogic.goesBefore((0, "café"), (0, "Restaurantes")))
        #expect(!CategoryOrderLogic.goesBefore((1, "Café"), (0, "Restaurantes")))
        #expect(CategoryOrderLogic.next(after: [0, 4, 2]) == 5)
        #expect(CategoryOrderLogic.next(after: []) == 0)
        #expect(CategoryOrderLogic.moving(from: IndexSet(integer: 0), to: 2, inHidden: true, visible: ["a"], hidden: ["b", "c"]) == ["a", "c", "b"])
    }

    /// Guardar una subcategoría renumeraba a todas por nombre. Ninguna de las dos altas vuelve a hacerlo.
    @Test func guardarUnaSubcategoria_noReordenaALasDemas() throws {
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for fichero in ["Yala/App/Views/Categories/SubcategoryDetailView.swift", "Yala/Services/Chat/Guiados/ChatGuidedCreateCreator.swift"] {
            let fuente = try String(contentsOf: raiz.appending(path: fichero), encoding: .utf8)
            #expect(!fuente.contains(".sortOrder = index"), "\(fichero) vuelve a renumerar a las hermanas")
            #expect(fuente.contains("CategoryOrderLogic.next(after:"), "\(fichero) no pone la nueva al final")
        }
    }
}
