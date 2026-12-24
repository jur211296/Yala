//
//  RepartosRepetidosEnEstadisticasTests.swift
//  YalaTests
//
//  Un merge del canal de Grupos puede dejar el mismo reparto dos veces (mismo `id`). Balances ya lo cuenta una vez;
//  las Estadísticas del grupo doblaban «Tu parte».
//

import Foundation
import Testing

@testable import Yala

@Suite("Dinero 2/2 · repartos repetidos en Estadísticas de grupo")
@MainActor
struct RepartosRepetidosEnEstadisticasTests {

    private let yo = SplitMember(displayName: "Yo")
    private let ana = SplitMember(displayName: "Ana")

    private func gasto(_ monto: Double, _ divisa: String = "PEN") -> SplitExpense {
        SplitExpense(groupZoneID: "zona", amount: monto, currencyCode: divisa, expenseDescription: "Cena",
                     paidByMemberID: ana.id.uuidString, subcategoryName: nil)
    }

    private func reparto(_ gasto: SplitExpense, _ monto: Double, id: UUID = UUID()) -> SplitShare {
        let share = SplitShare(expenseID: gasto.id, memberID: yo.id.uuidString, amount: monto)
        share.id = id
        return share
    }

    private func estadisticas(_ gastos: [SplitExpense], _ repartos: [SplitShare]) -> GroupStatsViewModel {
        let vm = GroupStatsViewModel()
        vm.selectedPeriod = .allTime
        vm.loadStats(expenses: gastos, shares: repartos, members: [yo, ana], settlements: [],
                     currentUserMemberID: yo.id.uuidString, currencyCode: "PEN", preferredCurrency: "PEN")
        return vm
    }

    @Test("El mismo reparto dos veces cuenta una en «Tu parte»")
    func repartoRepetido() {
        let cena = gasto(100)
        let id = UUID()
        let vm = estadisticas([cena], [reparto(cena, 50, id: id), reparto(cena, 50, id: id)])
        #expect(vm.totalSpent == 100)
        #expect(vm.myPortion == 50)
        #expect(vm.myPortionsByCurrency.first { $0.currencyCode == "PEN" }?.amount == 50)
    }

    @Test("Con el gasto también repetido, tampoco dobla")
    func gastoYRepartoRepetidos() {
        let cena = gasto(100)
        let copia = gasto(100)
        copia.id = cena.id
        let id = UUID()
        let vm = estadisticas([cena, copia], [reparto(cena, 50, id: id), reparto(cena, 50, id: id)])
        #expect(vm.totalSpent == 100)
        #expect(vm.myPortion == 50)
    }

    @Test("Control: dos repartos distintos siguen sumando")
    func repartosDistintosSuman() {
        let cena = gasto(100), taxi = gasto(40)
        let vm = estadisticas([cena, taxi], [reparto(cena, 50), reparto(taxi, 20)])
        #expect(vm.myPortion == 70)
    }
}
