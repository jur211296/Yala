//
//  GrupoEditarConCategoriaDeBandejaTests.swift
//  YalaTests
//
//  Lote L09 (card «Gasto compartido con categoría asignada en la Bandeja aparece sin categoría al editarlo», Jürgen
//  1-dic): Pia crea «Tiendita» sin categoría, Jürgen la clasifica en la Bandeja («Farmacia y botiquín») y el detalle la
//  enseña; «Editar» salía con «Categoría» vacía porque solo leía la del gasto del grupo. Ahora enseña la de tu registro,
//  y guardar sin tocarla no le pone tu categoría al gasto de los demás.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite(.serialized)
struct GrupoEditarConCategoriaDeBandejaTests {

    private struct Fixture {
        let context: ModelContext
        let me: SplitMember
        let pia: SplitMember
        let pharmacy: Subcategory
        let food: Subcategory
        let sales: Subcategory
    }

    private func makeFixture() throws -> Fixture {
        let context = try makeTestContext()
        let health = Category(name: "Salud", colorHex: "#FF0000", isIncome: false)
        let pharmacy = Subcategory(name: "Farmacia y botiquín", category: health)
        let eating = Category(name: "Comida", colorHex: "#00FF00", isIncome: false)
        let food = Subcategory(name: "Restaurantes", category: eating)
        let income = Category(name: "Ingresos", colorHex: "#0000FF", isIncome: true)
        let sales = Subcategory(name: "Ventas", category: income)
        [health, eating, income].forEach(context.insert)
        [pharmacy, food, sales].forEach(context.insert)
        let me = SplitMember(displayName: "Jürgen", isCurrentUser: true)
        let pia = SplitMember(displayName: "Pia")
        try context.save()
        return Fixture(context: context, me: me, pia: pia, pharmacy: pharmacy, food: food, sales: sales)
    }

    private func viewModel(_ fixture: Fixture) -> GroupExpenseViewModel {
        let group = SplitGroup(name: "Jurpi", currencyCode: "PEN")
        let members = [fixture.me, fixture.pia]
        let lookup = Dictionary(uniqueKeysWithValues: members.map { ($0.id.uuidString, $0.displayName) })
        let vm = GroupExpenseViewModel(group: group, members: members, memberNameLookup: lookup)
        vm.isGroupsOnlyOverride = false
        vm.setContext(fixture.context)
        return vm
    }

    @discardableResult
    private func personalLeg(for expense: SplitExpense, subcategory: Subcategory?, in context: ModelContext) throws
        -> TransactionItem {
        let leg = TransactionItem(date: expense.date, amount: -140.36, currencyCode: "PEN",
                                  category: subcategory?.safeCategory, subcategory: subcategory)
        leg.splitExpenseID = expense.id.uuidString
        context.insert(leg)
        try context.save()
        return leg
    }

    @Test("Un gasto de Pia sin categoría, clasificado en la Bandeja: «Editar» enseña la tuya y el gasto del grupo no cambia")
    func expenseWithoutCategory_showsYourLegCategory() throws {
        let fixture = try makeFixture()
        let expense = SplitExpense(amount: 280.72, currencyCode: "PEN", expenseDescription: "Tiendita",
                                   paidByMemberID: fixture.pia.id.uuidString, subcategoryName: nil)
        fixture.context.insert(expense)
        try personalLeg(for: expense, subcategory: fixture.pharmacy, in: fixture.context)

        let vm = viewModel(fixture)
        vm.prefill(from: expense, shares: [])
        #expect(vm.selectedSubcategory?.persistentModelID == fixture.pharmacy.persistentModelID)
        #expect(vm.subcategoryName == nil, "guardar sin tocar no le pone tu categoría al gasto del grupo")
        #expect(vm.formSnapshot.subcategoryName == nil)
    }

    @Test("Con categoría en el gasto y otra en tu registro, «Editar» enseña la tuya, como el detalle")
    func expenseWithCategory_showsYourLegCategoryButKeepsTheShared() throws {
        let fixture = try makeFixture()
        let expense = SplitExpense(amount: 280.72, currencyCode: "PEN", expenseDescription: "Tiendita",
                                   paidByMemberID: fixture.pia.id.uuidString, subcategoryName: "Restaurantes")
        fixture.context.insert(expense)
        try personalLeg(for: expense, subcategory: fixture.pharmacy, in: fixture.context)

        let vm = viewModel(fixture)
        vm.prefill(from: expense, shares: [])
        #expect(vm.selectedSubcategory?.persistentModelID == fixture.pharmacy.persistentModelID)
        #expect(vm.subcategoryName == "Restaurantes")
    }

    @Test("Sin registro tuyo, o con uno de sistema, se queda la categoría del gasto")
    func withoutAPersonalCategory_keepsTheExpenseOne() throws {
        let fixture = try makeFixture()
        let expense = SplitExpense(amount: 280.72, currencyCode: "PEN", expenseDescription: "Tiendita",
                                   paidByMemberID: fixture.pia.id.uuidString, subcategoryName: "Restaurantes")
        fixture.context.insert(expense)
        let system = Subcategory(name: "Préstamo a grupos", isSystem: true, category: fixture.food.safeCategory)
        fixture.context.insert(system)
        try personalLeg(for: expense, subcategory: system, in: fixture.context)

        let vm = viewModel(fixture)
        vm.prefill(from: expense, shares: [])
        #expect(vm.selectedSubcategory?.persistentModelID == fixture.food.persistentModelID)

        let bare = SplitExpense(amount: 10, currencyCode: "PEN", expenseDescription: "Pan",
                                paidByMemberID: fixture.pia.id.uuidString, subcategoryName: nil)
        fixture.context.insert(bare)
        try fixture.context.save()
        let empty = viewModel(fixture)
        empty.prefill(from: bare, shares: [])
        #expect(empty.selectedSubcategory == nil)
    }

    @Test("Pagaste tú con una categoría de ingreso en tu registro: se queda la del gasto, que es la que decide la venta")
    func saleLeg_keepsTheExpenseCategory() throws {
        let fixture = try makeFixture()
        let expense = SplitExpense(amount: 280.72, currencyCode: "PEN", expenseDescription: "Tiendita",
                                   paidByMemberID: fixture.me.id.uuidString, subcategoryName: "Restaurantes")
        fixture.context.insert(expense)
        try personalLeg(for: expense, subcategory: fixture.sales, in: fixture.context)

        let vm = viewModel(fixture)
        vm.prefill(from: expense, shares: [])
        #expect(vm.selectedSubcategory?.persistentModelID == fixture.food.persistentModelID)
        #expect(vm.isSale == false)
    }
}
