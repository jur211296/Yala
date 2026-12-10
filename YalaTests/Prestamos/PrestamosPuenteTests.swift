//
//  PrestamosPuenteTests.swift
//  YalaTests
//
//  Préstamos con personas (2.4), criterios 1, 2 y 5 de punta a punta: el préstamo y su devolución mueven la cuenta
//  elegida y NO cuentan como gasto ni como ingreso del mes. Pasa por el camino real: `GroupExpenseService.createLoan`
//  → puente de Grupos → (si el dinero entra) aprobación del borrador → `GroupBridgeStatsAdjustment.build(context:)`.
//
//  Molde del andamio: `GroupSettlementDeletionTests` (tres stores en disco, singletons con su `defer`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Préstamos con personas · puente y estadísticas", .serialized, .privateSessionMarksIsolated)
@MainActor
struct PrestamosPuenteTests {

    private static let ahora = Date(timeIntervalSince1970: 1_796_000_000)

    private func makeContext(_ dir: URL) throws -> ModelContext {
        let personal = ModelConfiguration("PPT-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("personal.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("PPT-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("groups.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("PPT-SyncMeta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("syncmeta.sqlite"), cloudKitDatabase: .none)
        let container = try ModelContainer(for: SwiftDataConfiguration.schema, configurations: personal, groups, meta)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private struct Fixture {
        let group: SplitGroup
        let me: SplitMember
        let diego: SplitMember
        let bcp: Account
    }

    private func makeFixture(_ context: ModelContext) throws -> Fixture {
        let group = SplitGroup(name: "Diego", currencyCode: "PEN")
        context.insert(group)
        let me = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Yo", isCurrentUser: true)
        context.insert(me)
        let diego = SplitMember(groupZoneID: group.cloudKitZoneID, displayName: "Diego")
        context.insert(diego)
        let bcp = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "bank")
        context.insert(bcp)
        try context.save()
        return Fixture(group: group, me: me, diego: diego, bcp: bcp)
    }

    private func withServices(_ context: ModelContext, _ body: () throws -> Void) rethrows {
        GroupExpenseService.shared.setContext(context)
        GroupService.shared.setContext(context)
        GroupTransactionBridge.shared.setContext(context)
        DraftService.shared.setContext(context)
        let previousPrivateSession = SessionState.shared.hasPrivateSession
        SessionState.shared.hasPrivateSession = true
        BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        defer {
            GroupExpenseService.shared._testResetContext()
            GroupService.shared._testResetContext()
            GroupTransactionBridge.shared._testClearContext()
            DraftService.shared.setContext(nil)
            SessionState.shared.hasPrivateSession = previousPrivateSession
            BridgeModeResolver.shared.invalidateCache(forZoneID: nil)
        }
        try body()
    }

    // MARK: - Lecturas

    private func transacciones(_ context: ModelContext) throws -> [TransactionItem] {
        try context.fetch(FetchDescriptor<TransactionItem>())
    }

    /// Lo que la cuenta movió: suma de sus registros.
    private func movimientoDe(_ cuenta: Account, _ context: ModelContext) throws -> Double {
        let id = cuenta.persistentModelID
        return try transacciones(context).filter { $0.account?.persistentModelID == id }.reduce(0) { $0 + $1.amount }
    }

    /// Ingresos y gastos del mes tal como los suman las superficies que separan los dos (accesor combinado).
    private func ingresosYGastos(_ context: ModelContext) throws -> (ingresos: Double, gastos: Double) {
        let todas = try transacciones(context)
        let ajuste = GroupBridgeStatsAdjustment.build(from: todas, context: context)
        var ingresos = 0.0, gastos = 0.0
        for tx in todas where tx.balanceAdjustmentType == nil {
            guard let monto = ajuste.incomeAwareNative(tx) else { continue }
            if monto > 0 { ingresos += monto } else { gastos += -monto }
        }
        return (ingresos, gastos)
    }

    private func prestamos(_ f: Fixture) throws -> [PrestamosLogic.Prestamo] {
        let settlements = try GroupExpenseService.shared.fetchSettlements(for: f.group)
        let pagos = PrestamosFichaDatos.pagos(settlements: settlements, myMemberID: f.me.id.uuidString,
                                             personMemberIDs: [f.diego.id.uuidString])
        return PrestamosLogic.prestamos(pagos)
    }

    // MARK: - Criterio 1

    @Test("Prestar 500 baja la cuenta y no es gasto del mes")
    func lePresto() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PPT-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withServices(context) {
            _ = try GroupExpenseService.shared.createLoan(
                in: f.group, sentido: .lePreste, personMemberID: f.diego.id.uuidString, amount: 500,
                currencyCode: "PEN", note: nil, date: Self.ahora, dueDate: nil, remindMe: false, account: f.bcp)

            #expect(try movimientoDe(f.bcp, context) == -500)
            let mes = try ingresosYGastos(context)
            #expect(mes.gastos == 0)
            #expect(mes.ingresos == 0)
            #expect(try prestamos(f).first?.pendienteCentimos == 50_000)
        }
    }

    // MARK: - Criterio 2

    @Test("Un abono de 150 entra en la cuenta, deja 350 y no es ingreso")
    func abonoParcial() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PPT-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withServices(context) {
            _ = try GroupExpenseService.shared.createLoan(
                in: f.group, sentido: .lePreste, personMemberID: f.diego.id.uuidString, amount: 500,
                currencyCode: "PEN", note: nil, date: Self.ahora, dueDate: nil, remindMe: false, account: f.bcp)
            let abono = try GroupExpenseService.shared.createSettlement(
                in: f.group, fromMemberID: f.diego.id.uuidString, toMemberID: f.me.id.uuidString, amount: 150,
                currencyCode: "PEN", note: nil, date: Self.ahora.addingTimeInterval(86_400),
                accountForCurrentUser: f.bcp, confirmed: true)
            GroupExpenseService.shared.registerIncomingLoanMoney(abono, in: f.bcp)

            #expect(try movimientoDe(f.bcp, context) == -350)
            let mes = try ingresosYGastos(context)
            #expect(mes.gastos == 0)
            #expect(mes.ingresos == 0)
            let prestamo = try #require(try prestamos(f).first)
            #expect(prestamo.pendienteCentimos == 35_000)
            #expect(abs(prestamo.fraccionAbonada - 0.3) < 0.0001)
        }
    }

    // MARK: - Criterio 5

    @Test("«Me prestó» 200 sube la cuenta y no es ingreso")
    func mePresto() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PPT-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withServices(context) {
            let prestamo = try GroupExpenseService.shared.createLoan(
                in: f.group, sentido: .mePresto, personMemberID: f.diego.id.uuidString, amount: 200,
                currencyCode: "PEN", note: nil, date: Self.ahora, dueDate: nil, remindMe: false, account: f.bcp)
            GroupExpenseService.shared.registerIncomingLoanMoney(prestamo, in: f.bcp)

            #expect(try movimientoDe(f.bcp, context) == 200)
            let mes = try ingresosYGastos(context)
            #expect(mes.gastos == 0)
            #expect(mes.ingresos == 0)
            #expect(try prestamos(f).first?.pendienteConSigno == -20_000)
        }
    }

    // MARK: - Control: un pago de grupo que no es préstamo sigue contando

    @Test("Un pago normal a la persona, sin préstamos, sigue siendo gasto")
    func pagoNormalSigueContando() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PPT-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        try withServices(context) {
            _ = try GroupExpenseService.shared.createSettlement(
                in: f.group, fromMemberID: f.me.id.uuidString, toMemberID: f.diego.id.uuidString, amount: 40,
                currencyCode: "PEN", note: nil, date: Self.ahora, accountForCurrentUser: f.bcp, confirmed: true)
            #expect(try ingresosYGastos(context).gastos == 40)
        }
    }

    // MARK: - Criterio 7, por el almacén: el Flujo de caja lee los préstamos con su fecha y desde el usuario

    private struct Identidad: CurrencyConverting {
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount, .exact) }
    }

    @Test("El Flujo de caja lee del almacén los dos préstamos, cada uno en su fecha y con su sentido")
    func flujoLeeDelAlmacen() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PPT-\(UUID().uuidString)")
        defer { discardTestStoreDirectory(dir) }
        let context = try makeContext(dir)
        let f = try makeFixture(context)
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        let fechaMePresto = Self.ahora.addingTimeInterval(10 * 86_400)
        let fechaLePreste = Self.ahora.addingTimeInterval(20 * 86_400)
        try withServices(context) {
            // «Me prestó» primero: el que presta en el primer préstamo es Diego, no el usuario.
            let recibido = try GroupExpenseService.shared.createLoan(
                in: f.group, sentido: .mePresto, personMemberID: f.diego.id.uuidString, amount: 200,
                currencyCode: "PEN", note: nil, date: Self.ahora, dueDate: fechaMePresto, remindMe: false,
                account: f.bcp)
            GroupExpenseService.shared.registerIncomingLoanMoney(recibido, in: f.bcp)
            _ = try GroupExpenseService.shared.createLoan(
                in: f.group, sentido: .lePreste, personMemberID: f.diego.id.uuidString, amount: 500,
                currencyCode: "PEN", note: nil, date: Self.ahora.addingTimeInterval(60), dueDate: fechaLePreste,
                remindMe: false, account: f.bcp)

            let ocurrencias = PrestamosEnFlujo.ocurrencias(
                context: context, divisa: "PEN", converter: Identidad(), ahora: Self.ahora,
                ultimoMes: Self.ahora.addingTimeInterval(60 * 86_400), calendar: calendario)
            #expect(ocurrencias.count == 2)
            let salida = try #require(ocurrencias.first { $0.day == calendario.startOfDay(for: fechaMePresto) })
            #expect(salida.flow.expense == 200)
            #expect(salida.flow.income == 0)
            let entrada = try #require(ocurrencias.first { $0.day == calendario.startOfDay(for: fechaLePreste) })
            #expect(entrada.flow.income == 500)
            #expect(entrada.flow.expense == 0)
        }
    }
}
