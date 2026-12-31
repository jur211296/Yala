//
//  Paridad4RegistrosTests.swift
//  YalaTests
//
//  Lo que Yala web ya tenía en Registros y el iPhone no (YAL-887): «Transferencia» en el tipo (REG-25), lo archivado, oculto
//  e inactivo en los filtros (REG-26) y la hora, las metas y lo que falta en el detalle (REG-46).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Registros: Transferencia en el filtro de tipo (REG-25)")
struct Paridad4TipoTests {
    private typealias Logic = RecordsTypeSelectionLogic

    @Test("Lo marcado vuelve a salir marcado al abrir la hoja otra vez", arguments: [
        ([], false), ([.expense], false), ([.income], false), ([.expense, .income], false),
        ([], true), ([.expense], true), ([.income], true),
    ] as [(Set<TransactionNature>, Bool)])
    func roundTrip(natures: Set<TransactionNature>, transfers: Bool) {
        let marked = Logic.Marked(natures: natures, includesTransfers: transfers)
        let written = Logic.written(marked)
        #expect(Logic.shown(natures: written.natures, type: written.type) == marked)
    }

    @Test("Los tres marcados son «todo»: no queda ningún filtro puesto")
    func allThree_isNoFilter() {
        let written = Logic.written(.init(natures: [.expense, .income], includesTransfers: true))
        #expect(written.natures.isEmpty)
        #expect(written.type == .all)
    }

    @Test("Los dos lados que llegan de otra pantalla no marcan nada: ahí no filtran")
    func bothNaturesFromTheSession_meanEverything() {
        #expect(Logic.shown(natures: [.expense, .income], type: .all) == .init(natures: [], includesTransfers: false))
    }

    /// Gasto 26, ingreso 40, las dos patas de una transferencia de 500, un ajuste de 5 y un saldo inicial de 900.
    private func amounts(_ natures: Set<TransactionNature>, transfers: Bool) throws -> [Double] {
        let context = try makeTestContext()
        func tx(_ amount: Double, type: String? = nil, pair: String? = nil) -> TransactionItem {
            let item = TransactionItem(date: .now, amount: amount, currencyCode: "PEN")
            item.balanceAdjustmentType = type
            item.transferPairID = pair
            context.insert(item)
            return item
        }
        let txs = [
            tx(-26), tx(40), tx(-500, type: "transfer", pair: "P"), tx(500, type: "transfer", pair: "P"),
            tx(-5, type: "adjustment"), tx(900, type: "initial_balance"),
        ]
        let written = Logic.written(.init(natures: natures, includesTransfers: transfers))
        var criteria = FilterCriteria()
        criteria.selectedTransactionNatures = written.natures
        criteria.transactionTypeFilter = written.type
        return FilterService.filter(transactions: txs, criteria: criteria).map(\.amount)
    }

    @Test("«Transferencia» con los dos lados marcados desde otra pestaña sigue enseñando solo transferencias, como dice la hoja")
    func transfersWithBothNaturesFromTheSession_onlyTransfers() throws {
        let context = try makeTestContext()
        let expense = TransactionItem(date: .now, amount: -26, currencyCode: "PEN")
        let transfer = TransactionItem(date: .now, amount: -500, currencyCode: "PEN")
        transfer.balanceAdjustmentType = "transfer"
        [expense, transfer].forEach(context.insert)
        var criteria = FilterCriteria()
        criteria.selectedTransactionNatures = [.expense, .income]
        criteria.transactionTypeFilter = .transfer
        #expect(FilterService.filter(transactions: [expense, transfer], criteria: criteria).map(\.amount) == [-500])
        #expect(Logic.shown(natures: [.expense, .income], type: .transfer) == .init(natures: [], includesTransfers: true))
    }

    @Test("Sale lo que sea de cualquiera de los marcados, como en Yala web")
    func filter_isTheUnionOfWhatIsMarked() throws {
        #expect(try amounts([], transfers: true) == [-500, 500])
        #expect(try amounts([.expense], transfers: true) == [-26, -500, 500])
        #expect(try amounts([.income], transfers: true) == [40, -500, 500])
        #expect(try amounts([.expense, .income], transfers: false) == [-26, 40])
        #expect(try amounts([.expense], transfers: false) == [-26])
        #expect(try amounts([.expense, .income], transfers: true).count == 6)
        #expect(try amounts([], transfers: false).count == 6)
    }

    @Test("Solo la hoja abierta desde Registros ofrece «Transferencia»")
    func onlyRecordsOffersTransfers() throws {
        let views = Paridad4Repo.root.appending(path: "Yala/App/Views")
        let files = try #require(FileManager.default.enumerator(at: views, includingPropertiesForKeys: nil))
        var offering: [String: Int] = [:]
        for case let url as URL in files where url.pathExtension == "swift" {
            let code = try String(contentsOf: url, encoding: .utf8)
            let count = code.components(separatedBy: "offersTransfers: true").count - 1
            if count > 0 { offering[url.lastPathComponent] = count }
        }
        #expect(offering == ["DetailContainerView.swift": 1, "RecordsStandaloneView.swift": 1])
    }
}

@MainActor
@Suite("Registros: lo archivado, oculto e inactivo se puede filtrar (REG-26)", .serialized)
struct Paridad4FiltrosTests {
    private typealias Logic = RecordsQuickCategorySelectionLogic

    @Test("Las cuentas archivadas salen al final; las activas, como siempre")
    func archivedAccounts_goLast() throws {
        let context = try makeTestContext()
        let old = makeTestAccount(context: context, name: "Ahorros viejos", currencyCode: "PEN")
        old.isArchived = true
        _ = makeTestAccount(context: context, name: "BCP", currencyCode: "PEN")
        _ = makeTestAccount(context: context, name: "Efectivo", currencyCode: "PEN")
        try context.save()
        let model = RecordsFiltersViewModel()
        model.setContext(context)
        #expect(Set(model.filterAccounts(selected: []).dropLast().map(\.name)) == ["BCP", "Efectivo"])
        #expect(model.filterAccounts(selected: []).last?.name == "Ahorros viejos")
    }

    @Test("Las etiquetas inactivas y las categorías ocultas salen al final")
    func inactiveTagsAndHiddenCategories_goLast() throws {
        let context = try makeTestContext()
        context.insert(Tag(name: "Antigua", isActive: false))
        context.insert(Tag(name: "Viaje"))
        let hidden = makeTestCategory(context: context, name: "Autos", isIncome: false)
        hidden.isVisible = false
        let food = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let snacks = makeTestSubcategory(context: context, name: "Snacks", category: food)
        snacks.isVisible = false
        _ = makeTestSubcategory(context: context, name: "Super", category: food)
        try context.save()
        let model = RecordsFiltersViewModel()
        model.setContext(context)
        #expect(model.filterTags.map(\.name) == ["Viaje", "Antigua"])
        #expect(model.filterCategories.map(\.name) == ["Comida", "Autos"])
        #expect(model.subcategories(for: food).map(\.name) == ["Super", "Snacks"])
    }

    @Test("Quitar la oculta deja fuera lo suyo, y el resumen no dice la categoría entera")
    func droppingAHiddenSubcategory_leavesItOut() throws {
        let context = try makeTestContext()
        let food = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let market = makeTestSubcategory(context: context, name: "Super", category: food)
        let snacks = makeTestSubcategory(context: context, name: "Snacks", category: food)
        snacks.isVisible = false
        try context.save()
        let model = RecordsFiltersViewModel()
        model.setContext(context)

        let whole = Logic.committed([market.persistentModelID, snacks.persistentModelID], entries: model.categoryEntries)
        #expect(whole.categories == [food.persistentModelID])
        let partial = Logic.committed([market.persistentModelID], entries: model.categoryEntries)
        #expect(partial.categories.isEmpty)
        #expect(partial.subcategories == [market.persistentModelID])
        #expect(model.selectedCategoriesText(selectedSubcategories: partial.subcategories, isExcludeMode: false) == "Super")
        // Volver a abrir la hoja con la categoría entera marca también la oculta.
        #expect(Logic.expanded(
            selectedCategories: whole.categories, selectedSubcategories: [], entries: model.categoryEntries
        ) == [market.persistentModelID, snacks.persistentModelID])
    }
}

@MainActor
@Suite("Detalle de un registro: hora y metas (REG-46)")
struct Paridad4DetalleTests {
    @Test("Un registro de solo fecha no enseña hora; uno con hora, sí")
    func time_onlyWhenThereIsOne() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Lima"))
        let midnight = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 30)))
        #expect(!TransactionDetailSheetLogic.showsTime(of: midnight, calendar: calendar))
        #expect(TransactionDetailSheetLogic.showsTime(of: midnight.addingTimeInterval(7.75 * 3600), calendar: calendar))
        #expect(TransactionDetailSheetLogic.showsTime(of: midnight.addingTimeInterval(30), calendar: calendar))
    }

    @Test("La meta de la que salió manda; si no, las que se llenan con su cuenta y siguen abiertas")
    func goals_sameRuleAsTheWeb() {
        let account = UUID()
        let trip = SavingsGoal(name: " Vacaciones ", targetAmount: 1, accountIDs: [account])
        let house = SavingsGoal(name: "Casa", targetAmount: 1, accountIDs: [account, UUID()])
        let closed = SavingsGoal(name: "Laptop", targetAmount: 1, accountIDs: [account])
        closed.isArchived = true
        let other = SavingsGoal(name: "Auto", targetAmount: 1, accountIDs: [UUID()])
        let goals = [trip, house, closed, other]
        func names(_ ref: String?, _ id: UUID?) -> [String] {
            TransactionDetailSheetLogic.goalNames(metaRef: ref, accountID: id, goals: goals)
        }
        #expect(names(nil, account) == ["Vacaciones", "Casa"])
        #expect(names(MetaRef.uso(closed.id), account) == ["Laptop"])
        #expect(names(MetaRef.uso(UUID()), account) == ["Vacaciones", "Casa"])
        #expect(names(nil, nil).isEmpty)
    }
}

@Suite("Filtros de Registros: las marcas en los 16 idiomas")
struct Paridad4TextosTests {
    private static let locales = [
        "es-419", "es", "es-AR", "es-ES", "en", "en-GB", "pt-BR", "pt-PT", "pt",
        "fr", "de", "it", "ja", "nl", "pl", "zh-Hans",
    ]

    private static func table(_ locale: String) throws -> [String: String] {
        let url = Paridad4Repo.root.appending(path: "Yala/Resources/\(locale).lproj/RegistrosFiltros24.strings")
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test("Cada idioma trae las dos marcas", arguments: locales)
    func everyLocale(locale: String) throws {
        let table = try Self.table(locale)
        #expect(Set(table.keys) == ["registrosFiltros24.hidden", "registrosFiltros24.inactive"])
        #expect(Set(table.values).count == 2 && table.values.allSatisfy { !$0.isEmpty })
    }

    @Test("Los alias son copia de su base")
    func aliases() throws {
        #expect(try Self.table("es") == Self.table("es-419"))
        #expect(try Self.table("pt") == Self.table("pt-BR"))
    }
}

private enum Paridad4Repo {
    static var root: URL {
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }
}
