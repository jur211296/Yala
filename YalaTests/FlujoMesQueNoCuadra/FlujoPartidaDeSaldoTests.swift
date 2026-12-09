//
//  FlujoPartidaDeSaldoTests.swift
//  YalaTests / FlujoMesQueNoCuadra
//
//  Hallazgos 1 y 2 del encargo «el mes que no cuadra» (6-dic-2026): con ajustes de saldo, transferencias o gastos de
//  grupo en un mes, «empezaste + entró − salió» no daba el cierre. Ahora cada mes lleva su partida de saldo, por motivo
//  (`CashFlowMonth.balanceAdjustment`), y «empezaste + entró − salió + partida = cierre» se cumple siempre. Con una sola
//  divisa, el tipo de cambio (el resto) es cero: si el motor perdiera un movimiento, saldría ahí.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Flujo de caja · el mes que no cuadra · partida de saldo", .serialized)
struct FlujoPartidaDeSaldoTests {

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .gmt
        return calendar
    }()

    /// Un «ahora» fijo a mitad de noviembre: quedan días por proyectar y nada depende del reloj.
    private static let ahora = fecha(2026, 11, 15, 12)
    private static let conversor = MockCurrencyConverter(fixedRate: 1)

    private static func fecha(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h)) ?? .distantPast
    }

    private static func near(_ a: Double?, _ b: Double) -> Bool {
        guard let a else { return false }
        return abs(a - b) < 0.005
    }

    private struct Escenario {
        let context: ModelContext
        let accounts: [Account]
        let transactions: [TransactionItem]
        let plan: CashFlowPlan
    }

    /// Una cuenta principal y otra de ahorro que suman, una fuera del saldo y la de sistema de Grupos. En noviembre: un
    /// sueldo, un gasto, un ajuste de +50, una transferencia de 300 a la cuenta que no suma, otra de 100 entre las dos que
    /// suman, un gasto de grupo de 300 del que me tocan 100 y un gasto fechado por delante (no es real todavía).
    private func escenario() throws -> Escenario {
        let context = try makeTestContext()
        let principal = makeTestAccount(context: context, name: "Principal")
        let ahorro = makeTestAccount(context: context, name: "Ahorro")
        let oculta = makeTestAccount(context: context, name: "Oculta")
        oculta.excludeFromStatistics = true
        let grupos = makeTestAccount(context: context, name: "Grupos")
        grupos.isSystemAccount = true
        let comida = makeTestCategory(context: context, name: "Comida")
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        let plan = CashFlowPlan(name: "", startingBalance: 0)
        context.insert(plan)

        var txs: [TransactionItem] = []
        @discardableResult
        func alta(
            _ fecha: Date, _ monto: Double, _ cuenta: Account, _ categoria: YalaCategory? = nil,
            tipo: String? = nil, grupo: String? = nil
        ) -> TransactionItem {
            let tx = TransactionItem(
                date: fecha, amount: monto, currencyCode: "PEN", category: categoria, account: cuenta,
                amountInPreferredCurrency: monto, preferredCurrencyCode: "PEN"
            )
            tx.balanceAdjustmentType = tipo
            tx.splitExpenseID = grupo
            context.insert(tx)
            txs.append(tx)
            return tx
        }
        alta(Self.fecha(2026, 9, 1, 0), 5_000, principal, tipo: InitialBalanceService.typeInitialBalance)
        alta(Self.fecha(2026, 10, 10), 2_000, principal, sueldo)
        alta(Self.fecha(2026, 10, 12), -300, principal, comida)
        alta(Self.fecha(2026, 11, 3), 1_000, principal, sueldo)
        alta(Self.fecha(2026, 11, 5), -200, principal, comida)
        alta(Self.fecha(2026, 11, 6), 50, principal, tipo: InitialBalanceService.typeAdjustment)
        alta(Self.fecha(2026, 11, 7), -300, principal, tipo: TransactionItem.adjustmentTypeTransfer)
        alta(Self.fecha(2026, 11, 7), 300, oculta, tipo: TransactionItem.adjustmentTypeTransfer)
        alta(Self.fecha(2026, 11, 8), -100, principal, tipo: TransactionItem.adjustmentTypeTransfer)
        alta(Self.fecha(2026, 11, 8), 100, ahorro, tipo: TransactionItem.adjustmentTypeTransfer)
        alta(Self.fecha(2026, 11, 9), -300, principal, comida, grupo: "g1")
        alta(Self.fecha(2026, 11, 9), 200, grupos, grupo: "g1")
        alta(Self.fecha(2026, 11, 20), -999, principal, comida)
        try context.save()
        return Escenario(context: context, accounts: [principal, ahorro, oculta, grupos], transactions: txs, plan: plan)
    }

    /// El cálculo como lo hace el flujo de caja (`CashFlowPlanViewModel.recalculate`).
    private func proyeccion(_ e: Escenario, includeGroups: Bool) throws -> CashFlowProjection {
        let adjustment = GroupBridgeStatsAdjustment.build(from: e.transactions, context: e.context, converter: Self.conversor)
        let scope = try #require(FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: e.accounts, transactions: e.transactions, includeGroups: includeGroups))
        let fuente = FlujoMotorMesEntrada.FuenteSaldo(
            accounts: scope.accounts, transactions: scope.transactions, currencyCode: "PEN", converter: Self.conversor)
        return CashFlowProjectionCalculator.calculate(
            plan: e.plan, lines: [], transactions: scope.transactions, allExpenseCategories: [],
            scheduledPayments: [], monthsBack: 2, monthsAhead: 1, currencyCode: "PEN", adjustment: adjustment,
            converter: Self.conversor, balance: fuente, historyTransactions: e.transactions,
            now: Self.ahora, calendar: Self.calendar
        )
    }

    /// «Empezaste + entró − salió + partida = cierre», en todos los meses, y la partida es la fila «Ajustes de saldo»
    /// que ya enseña el detalle del mes.
    private func cuadraCadaMes(_ p: CashFlowProjection) throws {
        #expect(p.months.count == 4)
        for month in p.months {
            let partida = try #require(month.balanceAdjustment, "\(month.monthKey) sin partida")
            let opening = try #require(month.openingBalance)
            let closing = try #require(month.accumulatedBalance)
            #expect(Self.near(opening + month.totalIncome - month.totalExpense + partida.total, closing),
                    "\(month.monthKey) no cuadra")
            // Una sola divisa: no hay tipo de cambio. Si el motor perdiera un movimiento, saldría aquí.
            #expect(Self.near(partida.tipoDeCambio, 0), "\(month.monthKey): resto sin explicar \(partida.tipoDeCambio)")
            let ajusteDelDetalle = FlujoDetalleMesLogica.historia(month).ajuste ?? 0
            #expect(Self.near(ajusteDelDetalle, partida.total), "\(month.monthKey): la fila del detalle dice otra cosa")
        }
    }

    @Test func cadaMesCuadra_conSuPartidaPorMotivo() throws {
        let p = try proyeccion(try escenario(), includeGroups: false)
        try cuadraCadaMes(p)
        let sep = try #require(p.months.first)
        #expect(Self.near(sep.balanceAdjustment?.ajustes, 5_000), "El saldo inicial es un ajuste")
        let nov = try #require(p.months.first { $0.isCurrent })
        let partida = try #require(nov.balanceAdjustment)
        #expect(Self.near(partida.ajustes, 50))
        #expect(Self.near(partida.transferencias, -300), "La de 100 entre dos cuentas que suman se anula")
        #expect(Self.near(partida.grupos, -200), "Pagaste 300, tu parte es 100")
        #expect(partida.motivos == [.ajustes, .transferencias, .grupos])
        // Lo real del mes no cambia: el sueldo, y lo gastado con tu parte del grupo.
        #expect(Self.near(nov.realIncome, 1_000))
        #expect(Self.near(nov.realExpense, 300))
        // El fechado por delante no entra en la partida (no está en el saldo de hoy ni en lo real).
        #expect(Self.near(partida.total, -450))
        // Un mes que viene encadena: no tiene partida.
        let dic = try #require(p.months.last)
        #expect(dic.balanceAdjustment?.esCero == true)
    }

    /// Con las cuentas de Grupos en el saldo, la pata de préstamo vuelve a sumar y el gasto de grupo ya no explica nada.
    @Test func conLasCuentasDeGrupos_elGastoDeGrupoNoDescuadra() throws {
        let p = try proyeccion(try escenario(), includeGroups: true)
        try cuadraCadaMes(p)
        let nov = try #require(p.months.first { $0.isCurrent })
        #expect(Self.near(nov.balanceAdjustment?.grupos, 0))
        #expect(Self.near(nov.balanceAdjustment?.total, -250))
    }

    /// Sin cuentas que sumen, ni saldo ni partida.
    @Test func sinSaldo_sinPartida() throws {
        let e = try escenario()
        let p = CashFlowProjectionCalculator.calculate(
            plan: e.plan, lines: [], transactions: e.transactions, allExpenseCategories: [], scheduledPayments: [],
            monthsBack: 1, monthsAhead: 1, currencyCode: "PEN", converter: Self.conversor,
            now: Self.ahora, calendar: Self.calendar
        )
        #expect(p.months.allSatisfy { $0.balanceAdjustment == nil })
    }

    @Test func cuadrar_elTipoDeCambioEsElResto() {
        var explicado = FlujoPartidaDeSaldo.Partida()
        explicado.ajustes = 10
        explicado.transferencias = -4
        explicado.grupos = 1
        let partida = FlujoPartidaDeSaldo.cuadrar(explicado, diferencia: 20)
        #expect(Self.near(partida.tipoDeCambio, 13))
        #expect(Self.near(partida.total, 20))
        #expect(partida.motivos == [.ajustes, .transferencias, .grupos, .tipoDeCambio])
        #expect(FlujoPartidaDeSaldo.cuadrar(FlujoPartidaDeSaldo.Partida(), diferencia: 0.000_1).esCero)
    }
}
