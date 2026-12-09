//
//  FlujoMesQueNoCuadraSemillaTests.swift
//  YalaTests / FlujoMesQueNoCuadra
//
//  Hallazgo 1 del encargo «el mes que no cuadra» (6-dic-2026): con la semilla realista, el mes en curso de Flujo de caja
//  salía con «Ajustes de saldo» de S/ -649.83 sin explicar. Aquí se siembra la misma semilla, se calcula como el flujo
//  de caja (`CashFlowPlanViewModel.recalculate`) con sus tasas guardadas, y se fija que cada mes cuadra con su partida
//  por motivo. Con solo las cuentas en la divisa del plan, el tipo de cambio (el resto) es cero en todos los meses: la
//  diferencia no sale de un movimiento que el motor pierda.
//
//  La semilla siembra relativa al reloj (no admite un «ahora»): el `now` del cálculo es el del momento de sembrar, y
//  lo que se fija (cuadrar, resto cero) no depende del día.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

#if DEBUG

@MainActor
@Suite("Flujo de caja · el mes que no cuadra · semilla realista", .serialized)
struct FlujoMesQueNoCuadraSemillaTests {

    private static func near(_ a: Double?, _ b: Double, _ tolerancia: Double = 0.005) -> Bool {
        guard let a else { return false }
        return abs(a - b) < tolerancia
    }

    private struct Semilla {
        let context: ModelContext
        let accounts: [Account]
        let transactions: [TransactionItem]
        let scheduled: [ScheduledPayment]
        let plan: CashFlowPlan
        let currencyCode: String
        let converter: CurrencyConverter
        let now: Date
    }

    private func sembrar() async throws -> Semilla {
        // El centinela de la semilla de categorías vive en `UserDefaults.standard` (molde de
        // `DevSeedEarlyMonthHousingTests`): se baja para sembrar y se devuelve como estaba.
        let sentinelKey = CategorySeedSentinel.currentKey
        let previousSentinel = UserDefaults.standard.object(forKey: sentinelKey)
        UserDefaults.standard.removeObject(forKey: sentinelKey)
        defer { UserDefaults.standard.set(previousSentinel, forKey: sentinelKey) }

        let context = try makeTestContext()
        await DevSeedService().seed(in: context, profile: .realista)
        let now = Date()
        let transactions = try context.fetch(FetchDescriptor<TransactionItem>())
        let accounts = try context.fetch(FetchDescriptor<Account>())
        let scheduled = try context.fetch(FetchDescriptor<ScheduledPayment>())
        let plan = CashFlowPlan(name: "", startingBalance: 0)
        context.insert(plan)
        try context.save()
        // La divisa con la que la semilla convirtió cada movimiento.
        let currencyCode = try #require(transactions.first?.preferredCurrencyCode)
        // Un conversor propio con las tasas de la semilla y un centro de avisos propio (`testing.md`: un guardado vacía
        // el conversor compartido).
        let converter = CurrencyConverter(notificationCenter: NotificationCenter())
        converter.setContext(context)
        return Semilla(context: context, accounts: accounts, transactions: transactions, scheduled: scheduled,
                       plan: plan, currencyCode: currencyCode, converter: converter, now: now)
    }

    /// El cálculo del flujo de caja, con las cuentas que se le pasen como cuentas de la persona.
    private func proyeccion(_ s: Semilla, cuentas: [Account], divisa: String? = nil) throws -> CashFlowProjection {
        let currencyCode = divisa ?? s.currencyCode
        let calendar = Calendar.current
        let adjustment = GroupBridgeStatsAdjustment.build(from: s.transactions, context: s.context, converter: s.converter)
        let scope = try #require(FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: cuentas, transactions: s.transactions, includeGroups: true))
        let fuente = FlujoMotorMesEntrada.FuenteSaldo(
            accounts: scope.accounts, transactions: scope.transactions, currencyCode: currencyCode,
            converter: s.converter)
        let monthsBack = s.plan.defaultMonthsBack
        let monthsAhead = s.plan.defaultMonthsAhead
        let lastMonth = calendar.date(
            byAdding: .month, value: monthsAhead, to: calendar.dateInterval(of: .month, for: s.now)?.start ?? s.now
        ) ?? s.now
        let occurrences = FlujoMotorMesEntrada.ocurrencias(
            allTransactions: s.transactions, scheduledPayments: s.scheduled,
            paymentFilter: ProjectedFlowBuilder.PaymentFilter(
                accounts: EntityFilter(included: Set(scope.accounts.map(\.persistentModelID)))),
            currencyCode: currencyCode, adjustment: adjustment, converter: s.converter,
            lastMonth: lastMonth, now: s.now, calendar: calendar
        )
        return CashFlowProjectionCalculator.calculate(
            plan: s.plan, lines: [], transactions: scope.transactions, allExpenseCategories: [],
            scheduledPayments: s.scheduled, monthsBack: monthsBack, monthsAhead: monthsAhead,
            currencyCode: currencyCode, adjustment: adjustment, converter: s.converter, balance: fuente,
            occurrences: occurrences, historyTransactions: s.transactions, excludedFutureFixed: [],
            now: s.now, calendar: calendar
        )
    }

    private func describir(_ month: CashFlowMonth) -> String {
        let p = month.balanceAdjustment ?? FlujoPartidaDeSaldo.Partida()
        func f(_ v: Double?) -> String { String(format: "%.2f", v ?? .nan) }
        return "\(month.monthKey): empezaste \(f(month.openingBalance)) · entró real \(f(month.realIncome)) "
            + "· salió real \(f(month.realExpense)) · terminas \(f(month.accumulatedBalance)) · partida \(f(p.total)) "
            + "[ajustes \(f(p.ajustes)) · transferencias \(f(p.transferencias)) · grupos \(f(p.grupos)) "
            + "· tipo de cambio \(f(p.tipoDeCambio))]"
    }

    @Test func conLaSemillaRealista_cadaMesCuadraConSuPartida() async throws {
        let s = try await sembrar()
        let p = try proyeccion(s, cuentas: s.accounts)
        for month in p.months where month.balanceAdjustment != nil {
            print("FlujoMesQueNoCuadra: \(describir(month)) · entró \(month.totalIncome) · salió \(month.totalExpense)")
        }
        // Control del escenario: la semilla tiene cuentas en otra divisa y transferencias entre ellas.
        #expect(s.accounts.contains { $0.currencyCode != s.currencyCode && $0.sumsInBalance })
        #expect(s.transactions.contains { $0.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer })
        for month in p.months {
            let partida = try #require(month.balanceAdjustment, "\(month.monthKey) sin partida")
            let opening = try #require(month.openingBalance)
            let closing = try #require(month.accumulatedBalance)
            #expect(Self.near(opening + month.totalIncome - month.totalExpense + partida.total, closing),
                    "No cuadra: \(describir(month))")
            let ajusteDelDetalle = FlujoDetalleMesLogica.historia(month).ajuste ?? 0
            #expect(Self.near(ajusteDelDetalle, partida.total, 0.01), "El detalle dice otra cosa: \(describir(month))")
        }
    }

    /// Solo con las cuentas en la divisa del plan, cada movimiento que mueve el saldo y no el flujo tiene su motivo: el
    /// resto es cero en todos los meses. Si el motor dejara fuera un movimiento real, saldría aquí.
    @Test func conLaSemillaRealista_enLaDivisaDelPlan_noQuedaRestoSinExplicar() async throws {
        let s = try await sembrar()
        let cuentas = s.accounts.filter { $0.currencyCode == s.currencyCode }
        #expect(!cuentas.isEmpty)
        let p = try proyeccion(s, cuentas: cuentas)
        for month in p.months {
            let partida = try #require(month.balanceAdjustment)
            #expect(Self.near(partida.tipoDeCambio, 0, 0.01), "Resto sin explicar: \(describir(month))")
        }
        let enCurso = try #require(p.months.first { $0.isCurrent })
        print("FlujoMesQueNoCuadra (solo \(s.currencyCode)): \(describir(enCurso))")
    }

    /// El mismo control del otro lado: solo las cuentas en la otra divisa, con el plan en esa divisa. Tampoco queda resto:
    /// lo que en soles sale como «tipo de cambio» es la revaluación de esas cuentas, no un movimiento perdido.
    @Test func conLaSemillaRealista_enLaOtraDivisa_noQuedaRestoSinExplicar() async throws {
        let s = try await sembrar()
        let otra = try #require(s.accounts.first { $0.currencyCode != s.currencyCode && $0.sumsInBalance }?.currencyCode)
        let cuentas = s.accounts.filter { $0.currencyCode == otra }
        let p = try proyeccion(s, cuentas: cuentas, divisa: otra)
        for month in p.months {
            let partida = try #require(month.balanceAdjustment)
            #expect(Self.near(partida.tipoDeCambio, 0, 0.01), "Resto sin explicar: \(describir(month))")
        }
        let enCurso = try #require(p.months.first { $0.isCurrent })
        print("FlujoMesQueNoCuadra (solo \(otra)): \(describir(enCurso))")
    }
}

#endif
