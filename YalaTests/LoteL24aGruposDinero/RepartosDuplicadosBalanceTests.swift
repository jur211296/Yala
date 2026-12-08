//
//  RepartosDuplicadosBalanceTests.swift
//  YalaTests · lote L24a (card g4h4)
//
//  `GroupBalanceService` deduplicaba los gastos por `id` y no los repartos: con un reparto repetido por un merge de
//  sync, lo que «debe» cada miembro salía al doble (ticket `group-balance-service-shares-not-deduped`).
//

import Foundation
import Testing

@testable import Yala

@Suite("Lote L24a · g4h4 · un reparto repetido no dobla lo que se debe")
struct RepartosDuplicadosBalanceTests {

    /// Ana paga 300 y se reparte 150/150; el reparto de Bob llega dos veces con el MISMO `id`.
    private func escenario() -> (expense: SplitExpense, shares: [SplitShare], ana: String, bob: String) {
        let ana = UUID().uuidString
        let bob = UUID().uuidString
        let expense = SplitExpense(groupZoneID: "z", amount: 300, currencyCode: "PEN",
                                   expenseDescription: "Cena", paidByMemberID: ana)
        let shareAna = SplitShare(expenseID: expense.id, memberID: ana, amount: 150)
        let shareBob = SplitShare(expenseID: expense.id, memberID: bob, amount: 150)
        let copiaBob = SplitShare(expenseID: expense.id, memberID: bob, amount: 150)
        copiaBob.id = shareBob.id
        return (expense, [shareAna, shareBob, copiaBob], ana, bob)
    }

    @Test("Balances: Bob debe 150, no 300")
    func balancesNoDoblan() throws {
        let e = escenario()
        let result = GroupBalanceService.calculateBalances(
            expenses: [e.expense], shares: e.shares, members: [], settlements: [])
        let bob = try #require(result.first { $0.memberID == e.bob })
        let ana = try #require(result.first { $0.memberID == e.ana })
        #expect(bob.totalOwes == 150)
        #expect(bob.netBalance == -150)
        #expect(ana.netBalance == 150)
    }

    @Test("Deudas: una sola deuda de Bob a Ana por 150")
    func deudasNoDoblan() {
        let e = escenario()
        let debts = GroupBalanceService.calculateDebts(
            expenses: [e.expense], shares: e.shares, settlements: [], simplifyDebts: false)
        #expect(debts.count == 1)
        #expect(debts.first?.fromMemberID == e.bob)
        #expect(debts.first?.toMemberID == e.ana)
        #expect(debts.first?.amount == 150)
    }

    @Test("Control: dos repartos DISTINTOS del mismo miembro siguen sumando")
    func repartosDistintosSuman() throws {
        let ana = UUID().uuidString
        let bob = UUID().uuidString
        let expense = SplitExpense(groupZoneID: "z", amount: 300, currencyCode: "PEN",
                                   expenseDescription: "Cena", paidByMemberID: ana)
        let shares = [SplitShare(expenseID: expense.id, memberID: bob, amount: 100),
                      SplitShare(expenseID: expense.id, memberID: bob, amount: 200)]
        let result = GroupBalanceService.calculateBalances(
            expenses: [expense], shares: shares, members: [], settlements: [])
        let bobBalance = try #require(result.first { $0.memberID == bob })
        #expect(bobBalance.totalOwes == 300)
    }
}
