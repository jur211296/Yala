//
//  SegundoQuitarConservaElRegistroTests.swift
//  YalaTests
//
//  Al desasociar una cuenta de Grupos, «Conservar» apunta en un registro los gastos que se quedan en el Panel, para no
//  volver a crearlos si la cuenta vuelve. Un segundo desasociar con «Quitar» lo vaciaba entero, y al volver a asociar
//  los conservados se duplicaban.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Dinero 2/2 · un segundo «Quitar» no vacía lo conservado", .serialized)
@MainActor
struct SegundoQuitarConservaElRegistroTests {

    private let sub = "sub-prueba"

    private func conAlmacen(_ body: (ModelContext, UserDefaults) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SQC-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let personal = ModelConfiguration("SQC-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("SQC-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("SQC-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(for: SwiftDataConfiguration.schema,
                                                      configurations: personal, groups, meta))
        context.autosaveEnabled = false
        let grupo = SplitGroup(name: "Viaje")
        grupo.cloudKitZoneID = "zona-1"
        grupo.isBackendGroup = true
        context.insert(grupo)
        let defaults = try #require(testDefaults(suiteName: "test.segundoQuitar.\(UUID().uuidString)"))
        try body(context, defaults)
    }

    private func puente(gasto: UUID? = nil, pago: UUID? = nil, _ context: ModelContext) {
        let cuenta = Account(name: "Efectivo", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote",
                             type: "cash")
        context.insert(cuenta)
        let tx = TransactionItem(date: .now, amount: -20, currencyCode: "PEN", account: cuenta)
        tx.splitExpenseID = gasto?.uuidString
        tx.splitSettlementID = pago?.uuidString
        tx.splitGroupZoneID = "zona-1"
        context.insert(tx)
    }

    private func desasociar(_ choice: GroupsAssociationDetach.BridgedRowsChoice, _ sub: String,
                            _ context: ModelContext, _ defaults: UserDefaults) {
        #expect(GroupsAssociationDetach.detachBridge(context: context, choice: choice, associatedSub: sub,
                                                     defaults: defaults) != nil)
    }

    @Test("«Conservar» y después «Quitar» lo nuevo: lo conservado sigue en el registro")
    func quitarDespuesDeConservar() throws {
        try conAlmacen { context, defaults in
            let conservado = UUID(), pagoConservado = UUID(), quitado = UUID(), pagoQuitado = UUID()
            puente(gasto: conservado, context)
            puente(pago: pagoConservado, context)
            try context.save()
            desasociar(.keep, sub, context, defaults)

            puente(gasto: quitado, context)
            puente(pago: pagoQuitado, context)
            try context.save()
            desasociar(.remove, sub, context, defaults)

            let registro = GroupsDetachedBridgeLedger.read(defaults: defaults)
            #expect(registro?.expenseIDs == [conservado.uuidString])
            #expect(registro?.settlementIDs == [pagoConservado.uuidString])
            #expect(try context.fetchCount(FetchDescriptor<TransactionItem>()) == 2, "«Quitar» se llevó lo suyo")
        }
    }

    @Test("Lo que «Quitar» se lleva sale del registro si estaba")
    func loQuitadoSaleDelRegistro() throws {
        try conAlmacen { context, defaults in
            let gasto = UUID()
            GroupsDetachedBridgeLedger.record(sub: sub, expenseIDs: [gasto.uuidString, "otro"], settlementIDs: [],
                                              defaults: defaults)
            puente(gasto: gasto, context)
            try context.save()
            desasociar(.remove, sub, context, defaults)
            #expect(GroupsDetachedBridgeLedger.read(defaults: defaults)?.expenseIDs == ["otro"])
        }
    }

    @Test("Control: el registro de otra cuenta sí se vacía")
    func registroDeOtraCuenta() throws {
        try conAlmacen { context, defaults in
            GroupsDetachedBridgeLedger.record(sub: "otra-cuenta", expenseIDs: ["viejo"], settlementIDs: [],
                                              defaults: defaults)
            puente(gasto: UUID(), context)
            try context.save()
            desasociar(.remove, sub, context, defaults)
            #expect(GroupsDetachedBridgeLedger.read(defaults: defaults) == nil)
        }
    }
}
