//
//  Paridad3RegistrosFiltrosTests.swift
//  YalaTests
//
//  Registros filtra igual en la app y en Yala web (YAL-864): los ejemplos de REG-05, REG-24, REG-38 y PANEL-42. Los mismos
//  de la web están en `webapp/test/paridad3-registros-filtros/`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Registros: los mismos filtros que en la web (YAL-864)", .serialized)
struct Paridad3RegistrosFiltrosTests {
    private typealias Logic = RecordsQuickCategorySelectionLogic

    private struct World {
        let context: ModelContext
        let comida: YalaCategory
        let transporte: YalaCategory
        let restaurantes: Subcategory
        let snacks: Subcategory
        let taxi: Subcategory
        let bus: Subcategory
        let txs: [TransactionItem]
    }

    /// Comida: S/ 100 en Restaurantes, S/ 30 en Snacks (oculta) y S/ 7 sin subcategoría. Taxi, S/ 26; Bus, S/ 5.
    private func world() throws -> World {
        let context = try makeTestContext()
        let account = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let transporte = makeTestCategory(context: context, name: "Transporte", isIncome: false)
        let restaurantes = makeTestSubcategory(context: context, name: "Restaurantes", category: comida)
        let snacks = makeTestSubcategory(context: context, name: "Snacks", category: comida)
        snacks.isVisible = false
        let taxi = makeTestSubcategory(context: context, name: "Taxi", category: transporte)
        let bus = makeTestSubcategory(context: context, name: "Bus", category: transporte)
        func tx(_ amount: Double, _ category: YalaCategory?, _ sub: Subcategory?) -> TransactionItem {
            let item = TransactionItem(
                date: .now, amount: amount, currencyCode: "PEN", note: "", category: category, subcategory: sub,
                account: account, amountInPreferredCurrency: amount, preferredCurrencyCode: "PEN"
            )
            context.insert(item)
            return item
        }
        let txs = [
            tx(-100, comida, restaurantes), tx(-30, comida, snacks), tx(-7, comida, nil),
            tx(-26, transporte, taxi), tx(-5, transporte, bus),
        ]
        try context.save()
        return World(
            context: context, comida: comida, transporte: transporte, restaurantes: restaurantes, snacks: snacks,
            taxi: taxi, bus: bus, txs: txs
        )
    }

    /// Lo que la hoja «Más filtros» escribe al aplicar con esas subcategorías marcadas en «Mostrar solo».
    private func total(_ world: World, marking subs: [Subcategory]) -> Double {
        let model = RecordsFiltersViewModel()
        model.setContext(world.context)
        let written = Logic.committed(Set(subs.map(\.persistentModelID)), entries: model.categoryEntries)
        var criteria = FilterCriteria()
        criteria.selectedCategories = written.categories
        criteria.selectedSubcategories = written.subcategories
        return -FilterService.filter(transactions: world.txs, criteria: criteria).reduce(0) { $0 + $1.amount }
    }

    // MARK: - REG-05 · la categoría entera

    @Test("«Comida» entera trae también lo oculto y lo que no tiene subcategoría")
    func wholeCategory_includesHiddenAndUnclassified() throws {
        let world = try world()
        #expect(total(world, marking: [world.restaurantes, world.snacks]) == 137)
    }

    @Test("Entera junto a otra a medias: todo lo de Comida y solo el taxi")
    func wholeCategory_nextToAPartialOne() throws {
        let world = try world()
        #expect(total(world, marking: [world.restaurantes, world.snacks, world.taxi]) == 163)
    }

    @Test("Una categoría a medias solo trae lo marcado")
    func partialCategory_onlyWhatIsMarked() throws {
        let world = try world()
        #expect(total(world, marking: [world.taxi]) == 26)
    }

    @Test("«Sin Comida» quita también lo oculto y lo que no tiene subcategoría")
    func hidingAWholeCategory_hidesEverythingInIt() throws {
        let world = try world()
        let model = RecordsFiltersViewModel()
        model.setContext(world.context)
        let written = Logic.committedHidden(
            Set([world.restaurantes, world.snacks, world.taxi].map(\.persistentModelID)), entries: model.categoryEntries)
        #expect(written.categories == [world.comida.persistentModelID])
        #expect(written.subcategories == [world.taxi.persistentModelID])
        var criteria = FilterCriteria()
        criteria.excludedCategories = written.categories
        criteria.excludedSubcategories = written.subcategories
        #expect(FilterService.filter(transactions: world.txs, criteria: criteria).map(\.amount) == [-5])
    }

    @Test("Quitar una visible después no deja elegida la oculta; una oculta elegida sola se queda")
    func hiddenOnes_followTheWholeCategory() {
        let comida = Logic.Entry(id: "comida", subcategories: ["restaurantes", "super"], hidden: ["snacks"])
        let ocio = Logic.Entry(id: "ocio", subcategories: ["cine"], hidden: ["bar"])
        let entries = [comida, ocio]
        let written = Logic.committed(["restaurantes", "super"], entries: entries)
        #expect(written.categories == ["comida"])
        let mixed = Logic.committed(["restaurantes", "super", "bar"], entries: entries)
        #expect(mixed.categories.isEmpty)
        #expect(mixed.subcategories == ["restaurantes", "super", "snacks", "bar"])

        // Se vuelve a abrir la hoja y se quita «super»: Snacks, que no se ve, no queda elegida.
        let reopened = Logic.expanded(selectedCategories: Set<String>(), selectedSubcategories: mixed.subcategories, entries: entries)
        #expect(reopened == ["restaurantes", "super", "bar"])
        let without = Logic.togglingSubcategory("super", in: reopened)
        #expect(Logic.committed(without, entries: entries).subcategories == ["restaurantes", "bar"])
    }

    // MARK: - REG-24 · transferencias

    @Test("Con «Gastos» o «Ingresos» no salen transferencias, ajustes ni saldos iniciales")
    func naturesLeaveInternalMovementsOut() throws {
        let world = try world()
        let context = world.context
        func tx(_ amount: Double, type: String?, pair: String? = nil) -> TransactionItem {
            let item = TransactionItem(date: .now, amount: amount, currencyCode: "PEN")
            item.balanceAdjustmentType = type
            item.transferPairID = pair
            context.insert(item)
            return item
        }
        let gasto = tx(-26, type: nil)
        let ingreso = tx(40, type: nil)
        let txs = [
            gasto, ingreso, tx(-500, type: "transfer", pair: "P"), tx(500, type: "transfer", pair: "P"),
            tx(-5, type: "adjustment"), tx(900, type: "initial_balance"),
        ]
        func amounts(_ change: (inout FilterCriteria) -> Void) -> [Double] {
            var criteria = FilterCriteria()
            change(&criteria)
            return FilterService.filter(transactions: txs, criteria: criteria).map(\.amount)
        }
        #expect(amounts { $0.selectedTransactionNatures = [.expense] } == [-26])
        #expect(amounts { $0.selectedTransactionNatures = [.income] } == [40])
        #expect(amounts { $0.transactionTypeFilter = .expense } == [-26])
        #expect(amounts { $0.transactionTypeFilter = .income } == [40])
        // Sin elegir tipo, o con los dos, siguen saliendo todos.
        #expect(amounts { _ in }.count == 6)
        #expect(amounts { $0.selectedTransactionNatures = [.expense, .income] }.count == 6)
    }

    // MARK: - REG-38 · buscar por la necesidad

    @Test("«Todo» encuentra un registro por su necesidad, sin tildes ni mayúsculas")
    func searchFindsTheNeed() {
        let fields = RecordsListSearchLogic.Fields(note: "Bodega", need: "Esencial", signedAmount: -12)
        #expect(RecordsListSearchLogic.matches(fields, query: RecordsListSearchLogic.query("esencial")))
        #expect(!RecordsListSearchLogic.matches(fields, query: RecordsListSearchLogic.query("opcional")))
    }

    // MARK: - PANEL-42 · ⌘K

    @Test("⌘K y ⌘F abren la búsqueda, y Yala IA va en ⇧⌘K")
    func commandK_searches() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let code = try String(contentsOf: root.appending(path: "Yala/App/Commands/YalaCommands.swift"), encoding: .utf8)
        let search = "root?.perform(.search) }\n                .keyboardShortcut("
        #expect(code.contains(search + "\"k\", modifiers: .command)"))
        #expect(code.contains(search + "\"f\", modifiers: .command)"))
        #expect(code.contains("root?.perform(.yalaAI) }\n                .keyboardShortcut(\"k\", modifiers: [.command, .shift])"))
    }
}
