//
//  LecturaFallidaEnEstadisticasTests.swift
//  YalaTests
//
//  Si las ventas o los préstamos no se dejan leer, sus cobros no pasan a ingresos (`PrestamosEnEstadisticas`), y el
//  fallo deja rastro.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Dinero 2/2 · una lectura que falla no convierte cobros en ingresos", .serialized)
@MainActor
struct LecturaFallidaEnEstadisticasTests {

    private let ahora = Date(timeIntervalSince1970: 1_792_000_000)

    private func conAlmacen(_ body: (ModelContext, Account) throws -> Void) throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LFE-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let personal = ModelConfiguration("LFE-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("LFE-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("LFE-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let context = ModelContext(try ModelContainer(for: SwiftDataConfiguration.schema,
                                                      configurations: personal, groups, meta))
        context.autosaveEnabled = false
        PrestamosEnEstadisticas._testReset()
        defer { PrestamosEnEstadisticas._testReset() }
        let cuenta = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "bank")
        context.insert(cuenta)
        try body(context, cuenta)
    }

    @discardableResult
    private func registro(_ monto: Double, _ cuenta: Account, _ context: ModelContext) -> TransactionItem {
        let tx = TransactionItem(date: ahora, amount: monto, currencyCode: "PEN", account: cuenta)
        context.insert(tx)
        return tx
    }

    /// Una venta que cuenta como «Me están devolviendo», con un cobro de 300.
    private func venta(_ cuenta: Account, _ context: ModelContext) {
        let pago = ScheduledPayment(name: "iPhone 13", amount: 300, currencyCode: "PEN", transactionType: "income",
                                    nextDueDate: ahora)
        pago.saleTotal = 1_800
        pago.saleCountsAs = VentaCuotasLogic.Modo.devolucion.rawValue
        context.insert(pago)
        registro(300, cuenta, context).scheduledPaymentID = pago.id.uuidString
    }

    /// Un préstamo que me hicieron: entraron 500 en mi cuenta.
    private func prestamo(_ cuenta: Account, _ context: ModelContext) -> SplitSettlement {
        let pago = SplitSettlement(groupZoneID: "zona-1", fromMemberID: "diego", toMemberID: "yo", amount: 500,
                                   currencyCode: "PEN", date: ahora)
        pago.isLoan = true
        pago.isConfirmed = true
        context.insert(pago)
        return pago
    }

    private func ingresos(_ context: ModelContext) throws -> Double {
        let todas = try context.fetch(FetchDescriptor<TransactionItem>())
        let ajuste = GroupBridgeStatsAdjustment.build(from: todas, context: context)
        return todas.reduce(0) { suma, tx in
            guard let monto = ajuste.incomeAwareNative(tx), monto > 0 else { return suma }
            return suma + monto
        }
    }

    @Test("Ventas: si falla la lectura, vale la última buena y el sueldo sigue contando")
    func ventasConMemoria() throws {
        try conAlmacen { context, cuenta in
            venta(cuenta, context)
            registro(2_000, cuenta, context).scheduledPaymentID = UUID().uuidString
            try context.save()
            #expect(try ingresos(context) == 2_000)
            PrestamosEnEstadisticas._testFallaAlLeer = [.ventas]
            #expect(try ingresos(context) == 2_000)
            #expect(PrestamosEnEstadisticas._testFallosAnotados == ["ventas:ultima-lectura"])
        }
    }

    @Test("Ventas: si falla la primera lectura, el cobro no pasa a ingresos")
    func ventasSinMemoria() throws {
        try conAlmacen { context, cuenta in
            venta(cuenta, context)
            registro(80, cuenta, context)
            try context.save()
            PrestamosEnEstadisticas._testFallaAlLeer = [.ventas]
            #expect(try ingresos(context) == 80)
            #expect(PrestamosEnEstadisticas._testFallosAnotados == ["ventas:sin-memoria"])
            PrestamosEnEstadisticas._testFallaAlLeer = []
            #expect(try ingresos(context) == 80)
        }
    }

    @Test("Préstamos: ni al leer los marcados ni al leer su grupo, con y sin lectura anterior",
          arguments: [PrestamosEnEstadisticas.Lectura.prestamos, .pagosDelGrupo], [true, false])
    func prestamos(falla: PrestamosEnEstadisticas.Lectura, conMemoria: Bool) throws {
        try conAlmacen { context, cuenta in
            let pago = prestamo(cuenta, context)
            registro(500, cuenta, context).splitSettlementID = pago.id.uuidString
            registro(80, cuenta, context)
            try context.save()
            if conMemoria { #expect(try ingresos(context) == 80) }
            PrestamosEnEstadisticas._testFallaAlLeer = [falla]
            #expect(try ingresos(context) == 80)
            #expect(PrestamosEnEstadisticas._testFallosAnotados
                == ["prestamos:" + (conMemoria ? "ultima-lectura" : "sin-memoria")])
        }
    }

    @Test("Préstamos: el dinero aprobado desde la Bandeja tampoco, aunque no se lean sus marcas",
          arguments: [PrestamosEnEstadisticas.Lectura.marcas, .prestamos])
    func entradaAprobadaDesdeLaBandeja(falla: PrestamosEnEstadisticas.Lectura) throws {
        try conAlmacen { context, cuenta in
            let pago = prestamo(cuenta, context)
            let entrada = registro(500, cuenta, context)
            let marca = InboxDraft(note: "Préstamo", sourceType: .groupSettlement, status: .approved,
                                   splitGroupZoneID: "zona-1", splitSettlementID: pago.id.uuidString)
            context.insert(marca)
            marca.approvedTransaction = entrada
            registro(80, cuenta, context)
            try context.save()
            PrestamosEnEstadisticas._testFallaAlLeer = [falla]
            #expect(try ingresos(context) == 80)
            #expect(!PrestamosEnEstadisticas._testFallosAnotados.isEmpty)
        }
    }

    @Test("La última lectura es de su almacén: en otro no vale")
    func otroAlmacen() throws {
        try conAlmacen { context, cuenta in
            try context.save()
            #expect(try ingresos(context) == 0)
            try conAlmacen { otro, otraCuenta in
                venta(otraCuenta, otro)
                try otro.save()
                PrestamosEnEstadisticas._testFallaAlLeer = [.ventas]
                #expect(try ingresos(otro) == 0)
                #expect(PrestamosEnEstadisticas._testFallosAnotados == ["ventas:sin-memoria"])
            }
        }
    }
}
