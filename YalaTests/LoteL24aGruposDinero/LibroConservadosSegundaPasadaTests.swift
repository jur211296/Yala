//
//  LibroConservadosSegundaPasadaTests.swift
//  YalaTests · lote L24a (card pdau)
//
//  Un segundo desasociar con la MISMA cuenta reemplazaba el libro de conservados: los gastos que la persona conservó
//  la primera vez salían del libro y, al re-asociar, el puente los volvía a crear junto a su movimiento
//  (ticket `detach-second-pass-replaces-the-conserved-ledger`). Con el mismo `sub`, `record` suma; con otro, reemplaza.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote L24a · pdau · la segunda pasada suma al libro de conservados", .serialized)
@MainActor
struct LibroConservadosSegundaPasadaTests {

    private func defaultsAislados() -> UserDefaults {
        testDefaults(suiteName: "test.l24a.ledger.\(UUID().uuidString)")!
    }

    private func movimiento(_ context: ModelContext, amount: Double) throws -> GroupsDetachedBridgeLedger.Movement {
        let tx = TransactionItem(date: Date(timeIntervalSince1970: 1_790_000_000), amount: amount, currencyCode: "PEN")
        context.insert(tx)
        try context.save()
        return GroupsDetachedBridgeLedger.Movement(tx)
    }

    @Test("Misma cuenta: lo conservado en la primera pasada sigue conservado tras la segunda")
    func mismaCuentaSuma() throws {
        let context = try makeTestContext()
        let defaults = defaultsAislados()
        let m1 = try movimiento(context, amount: -40)
        let m2 = try movimiento(context, amount: -25)

        GroupsDetachedBridgeLedger.record(sub: "sub-a", expenseIDs: ["g1"], settlementIDs: ["s1"],
                                          expenseMovements: ["g1": [m1]], defaults: defaults)
        GroupsDetachedBridgeLedger.record(sub: "sub-a", expenseIDs: ["g2"], settlementIDs: [],
                                          expenseMovements: ["g2": [m2]], defaults: defaults)

        let libro = try #require(GroupsDetachedBridgeLedger.read(defaults: defaults))
        #expect(libro.expenseIDs == ["g1", "g2"])
        #expect(libro.settlementIDs == ["s1"])
        #expect(libro.expenseMovements?["g1"] == [m1])
        #expect(libro.expenseMovements?["g2"] == [m2])
        #expect(GroupsDetachedBridgeLedger.isConserved(expenseID: "g1", associatedSub: "sub-a", defaults: defaults))
        #expect(GroupsDetachedBridgeLedger.isConserved(settlementID: "s1", associatedSub: "sub-a", defaults: defaults))
    }

    @Test("Misma cuenta y mismo gasto: los movimientos se juntan sin repetirse")
    func mismoGastoJuntaMovimientos() throws {
        let context = try makeTestContext()
        let defaults = defaultsAislados()
        let m1 = try movimiento(context, amount: -40)
        let m2 = try movimiento(context, amount: -25)

        GroupsDetachedBridgeLedger.record(sub: "sub-a", expenseIDs: ["g1"], settlementIDs: [],
                                          expenseMovements: ["g1": [m1]], defaults: defaults)
        // La segunda pasada trae el mismo gasto con otro movimiento; la tercera, ese mismo otra vez.
        GroupsDetachedBridgeLedger.record(sub: "sub-a", expenseIDs: ["g1"], settlementIDs: [],
                                          expenseMovements: ["g1": [m2]], defaults: defaults)
        GroupsDetachedBridgeLedger.record(sub: "sub-a", expenseIDs: ["g1"], settlementIDs: [],
                                          expenseMovements: ["g1": [m2]], defaults: defaults)

        let libro = try #require(GroupsDetachedBridgeLedger.read(defaults: defaults))
        #expect(libro.expenseMovements?["g1"]?.count == 2, "ni se pierde m1 ni se repite m2")
        #expect(Set(libro.expenseMovements?["g1"]?.map(\.amount) ?? []) == [-40, -25])
    }

    @Test("Otra cuenta: el libro se reemplaza, como antes")
    func otraCuentaReemplaza() throws {
        let defaults = defaultsAislados()
        GroupsDetachedBridgeLedger.record(sub: "sub-a", expenseIDs: ["g1"], settlementIDs: [], defaults: defaults)
        GroupsDetachedBridgeLedger.record(sub: "sub-b", expenseIDs: ["g2"], settlementIDs: [], defaults: defaults)

        let libro = try #require(GroupsDetachedBridgeLedger.read(defaults: defaults))
        #expect(libro.sub == "sub-b")
        #expect(libro.expenseIDs == ["g2"])
        #expect(!GroupsDetachedBridgeLedger.isConserved(expenseID: "g1", associatedSub: "sub-a", defaults: defaults))
    }
}
