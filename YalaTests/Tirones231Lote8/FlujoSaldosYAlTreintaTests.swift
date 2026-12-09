//
//  FlujoSaldosYAlTreintaTests.swift
//  YalaTests / Tirones231Lote8
//
//  Tirones 2.3.1 · 8: al entrar en Flujo de caja quedaban tres cálculos lentos (pilas de TestFlight 2.3.1 (2) con la
//  cuenta real). Dos se arreglan aquí sin cambiar ninguna cifra: los saldos por mes se suman en UNA pasada acumulada
//  (antes, cada registro una vez por mes) y por tramos, y «Al 30 tendrías» reusa lo ya convertido y arma por etapas.
//  Estos casos fijan que las cifras son las de antes.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · 8 · Saldos del flujo de caja y «Al 30» por etapas", .serialized)
@MainActor
struct FlujoSaldosYAlTreintaTests {

    private static let calendario = Calendar(identifier: .gregorian)
    /// Un «ahora» fijo: el 15 del mes pasado a las 12:00. Todo lo que se prueba aquí recibe `now` y `calendar`, y con el
    /// reloj el último día del mes no queda nada por proyectar y el caso con plan caería (revisor, ronda 1).
    private static let ahora: Date = {
        let cal = Calendar(identifier: .gregorian)
        let mesPasado = cal.date(byAdding: .month, value: -1, to: Date()) ?? Date()
        var c = cal.dateComponents([.year, .month], from: mesPasado)
        c.day = 15
        c.hour = 12
        return cal.date(from: c) ?? mesPasado
    }()
    private static let conversor = MockCurrencyConverter(fixedRate: 3.5)

    private struct Escenario {
        let context: ModelContext
        let accounts: [Account]
        let transactions: [TransactionItem]
    }

    /// Tres cuentas (una en dólares y una fuera del saldo), ingresos y gastos durante siete meses, y movimientos EXACTAMENTE
    /// en el inicio de un mes: sin ellos, contar `<=` en vez de `<` en el instante daría lo mismo.
    private func escenario(conPlan: Bool) throws -> Escenario {
        let context = try makeTestContext()
        let soles = makeTestAccount(context: context, name: "Soles", currencyCode: "PEN")
        let dolares = makeTestAccount(context: context, name: "Dólares", currencyCode: "USD")
        let oculta = makeTestAccount(context: context, name: "Oculta", currencyCode: "PEN")
        oculta.excludeFromStatistics = true
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        let cal = Self.calendario
        let inicioMes = try #require(cal.dateInterval(of: .month, for: Self.ahora)?.start)

        var transactions: [TransactionItem] = []
        func alta(_ fecha: Date, _ monto: Double, _ cuenta: Account, ingreso: Bool) {
            let tx = TransactionItem(
                date: fecha, amount: monto, currencyCode: cuenta.currencyCode, note: "",
                category: ingreso ? sueldo : comida, account: cuenta, tags: []
            )
            context.insert(tx)
            transactions.append(tx)
        }
        for i in 0..<70 {
            let fecha = cal.date(byAdding: .day, value: -i * 3, to: Self.ahora) ?? Self.ahora
            let ingreso = i % 6 == 0
            let cuenta = [soles, dolares, oculta][i % 3]
            alta(fecha, ingreso ? 1_800 + Double(i) : -(12 + Double(i * 2)), cuenta, ingreso: ingreso)
        }
        // Justo en el inicio del mes en curso y de dos meses atrás: el cierre del mes anterior NO los cuenta.
        alta(inicioMes, -77, soles, ingreso: false)
        if let haceDos = cal.date(byAdding: .month, value: -2, to: inicioMes) {
            alta(haceDos, 500, dolares, ingreso: true)
        }
        if conPlan {
            let plan = CashFlowPlan(name: "", startingBalance: 1_000)
            context.insert(plan)
            let linea = CashFlowLine(name: "Comida", sortOrder: 0, estimationMethod: .manual, manualAmount: 400,
                                     category: comida)
            context.insert(linea)
            linea.plan = plan
        }
        try context.save()
        return Escenario(context: context, accounts: [soles, dolares, oculta], transactions: transactions)
    }

    /// `saldos(antesDe:)` tal como era hasta el lote 8: cada movimiento, una vez por instante posterior.
    private func saldosComoAntes(
        _ fuente: FlujoMotorMesEntrada.FuenteSaldo, instantes: [Date], now: Date
    ) -> [Date: Double] {
        let eligible = Set(fuente.accounts.filter(\.sumsInBalance).map(\.persistentModelID))
        var natives: [Date: [String: Decimal]] = Dictionary(uniqueKeysWithValues: Set(instantes).map { ($0, [:]) })
        var currencies: Set<String> = []
        for tx in fuente.transactions {
            guard LiveBalanceCalculator.entersBalance(tx), let account = tx.account,
                  eligible.contains(account.persistentModelID) else { continue }
            currencies.insert(tx.currencyCode)
            for instante in Set(instantes) where tx.date < instante {
                LiveBalanceCalculator.addNative(tx, to: &natives[instante, default: [:]])
            }
        }
        let valuation = BalanceValuation(
            currencies: currencies, to: fuente.currencyCode, closingDates: instantes.map { $0.addingTimeInterval(-1) },
            converter: fuente.converter, now: now, calendar: Self.calendario
        )
        var result: [Date: Double] = [:]
        for instante in Set(instantes) {
            result[instante] = valuation.doubleValue(natives[instante] ?? [:], at: instante.addingTimeInterval(-1))
        }
        return result
    }

    private func fuente(_ e: Escenario) throws -> FlujoMotorMesEntrada.FuenteSaldo {
        let alcance = try #require(FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: e.accounts, transactions: e.transactions, includeGroups: true))
        return FlujoMotorMesEntrada.FuenteSaldo(
            accounts: alcance.accounts, transactions: alcance.transactions, currencyCode: "PEN",
            converter: Self.conversor)
    }

    @Test("Los saldos de una pasada son los de antes, también con un movimiento justo en el instante")
    func saldosDeUnaPasada_sonLosDeAntes() throws {
        let e = try escenario(conPlan: false)
        let fuente = try fuente(e)
        let instantes = CashFlowProjectionCalculator.instantesDeSaldo(
            monthsBack: 4, monthsAhead: 3, now: Self.ahora, calendar: Self.calendario)
        #expect(instantes.count >= 5)
        let antes = saldosComoAntes(fuente, instantes: instantes, now: Self.ahora)
        let ahora = fuente.saldos(antesDe: instantes, now: Self.ahora, calendar: Self.calendario)
        #expect(ahora == antes)
        // Control: los meses no dan todos lo mismo (si no, el acumulado no se distinguiría de no acumular).
        #expect(Set(antes.values).count > 2)
        // Y con instantes repetidos, igual.
        let repetidos = fuente.saldos(antesDe: instantes + Array(instantes.prefix(2)), now: Self.ahora, calendar: Self.calendario)
        #expect(repetidos == antes)
    }

    @Test("El precálculo por tramos da los mismos cierres y el mismo saldo de hoy")
    func precalculoPorTramos_daLoMismo() async throws {
        let e = try escenario(conPlan: false)
        let fuente = try fuente(e)
        let instantes = CashFlowProjectionCalculator.instantesDeSaldo(
            monthsBack: 4, monthsAhead: 3, now: Self.ahora, calendar: Self.calendario)
        // Un límite de cero cede en cada tramo: la suma sigue siendo la misma.
        let cesion = CesionDelHilo(limite: .zero, sigue: { true })
        let hecho = try await fuente.precalcular(
            instantes: instantes, now: Self.ahora, calendar: Self.calendario, cesion: cesion)
        #expect(hecho.pasados == fuente.saldos(antesDe: instantes, now: Self.ahora, calendar: Self.calendario))
        #expect(hecho.saldoDeHoy == fuente.saldoDeHoy(Self.ahora))
        #expect(hecho.saldoDeHoy != 0)
    }

    @Test("El calculador con los saldos precalculados da los mismos meses")
    func calculadorConSaldosPrecalculados_daLoMismo() async throws {
        let e = try escenario(conPlan: true)
        let fuente = try fuente(e)
        let plan = try #require(try e.context.fetch(FetchDescriptor<CashFlowPlan>()).first)
        func calcular(_ saldos: FlujoMotorMesEntrada.SaldosCalculados?) -> [String] {
            CashFlowProjectionCalculator.calculate(
                plan: plan, lines: plan.lines ?? [], transactions: fuente.transactions, allExpenseCategories: [],
                scheduledPayments: [], monthsBack: 4, monthsAhead: 3, currencyCode: "PEN", converter: Self.conversor,
                balance: fuente, historyTransactions: e.transactions, saldosCalculados: saldos,
                now: Self.ahora, calendar: Self.calendario
            ).months.map { "\($0.monthKey)|\($0.accumulatedBalance ?? -1)|\($0.openingBalance ?? -1)|\($0.netFlow)" }
        }
        let deSiempre = calcular(nil)
        #expect(deSiempre.contains { !$0.contains("|-1.0|") }, "el escenario tiene saldos")
        let saldos = try await fuente.precalcular(
            instantes: CashFlowProjectionCalculator.instantesDeSaldo(
                monthsBack: 4, monthsAhead: 3, now: Self.ahora, calendar: Self.calendario),
            now: Self.ahora, calendar: Self.calendario, cesion: CesionDelHilo(sigue: { true }))
        #expect(calcular(saldos) == deSiempre)
    }

    @Test("«Al 30» por etapas con lo ya convertido da lo mismo que de una vez, con plan y sin plan",
          arguments: [true, false])
    func alTreintaPorEtapas_daLoMismo(conPlan: Bool) async throws {
        let e = try escenario(conPlan: conPlan)
        let fuente = try fuente(e)
        let deUnaVez = try #require(MonthEndBalanceLogic.compute(
            accounts: e.accounts, transactions: e.transactions, scheduledPayments: [], currencyCode: "PEN",
            includeGroups: true, adjustment: .none, converter: Self.conversor, context: e.context,
            now: Self.ahora, calendar: Self.calendario))
        let manana = LiveBalanceCalculator.TodayCutoff(asOf: Self.ahora, calendar: Self.calendario).startOfTomorrow
        let contados = FlujoMotorMesEntrada.movimientos(
            fuente.transactions, currencyCode: "PEN", adjustment: .none, converter: Self.conversor,
            startOfTomorrow: manana, calendar: Self.calendario)
        let historia = FlujoMotorMesEntrada.movimientos(
            e.transactions, currencyCode: "PEN", adjustment: .none, converter: Self.conversor,
            startOfTomorrow: manana, calendar: Self.calendario).movimientos
        let hoy = try await fuente.precalcular(
            instantes: [], now: Self.ahora, calendar: Self.calendario, cesion: CesionDelHilo(sigue: { true })).hoy
        let porEtapas = try await MonthEndBalanceLogic.compute(
            accounts: e.accounts, transactions: e.transactions, scheduledPayments: [], currencyCode: "PEN",
            includeGroups: true, adjustment: .none, converter: Self.conversor, context: e.context,
            motor: ProjectedFlowBuilder.MovimientosMotor(contados: contados, historia: historia), hoy: hoy,
            cesion: CesionDelHilo(limite: .zero, sigue: { true }), now: Self.ahora, calendar: Self.calendario)
        #expect(porEtapas == deUnaVez)
        if conPlan { #expect(deUnaVez.source == .plan, "con plan, manda el plan") }
    }

    @Test("Una cesión cortada en «Al 30» lanza y no devuelve una cifra a medias")
    func alTreintaCortado_lanza() async throws {
        let e = try escenario(conPlan: true)
        await #expect(throws: CancellationError.self) {
            _ = try await MonthEndBalanceLogic.compute(
                accounts: e.accounts, transactions: e.transactions, scheduledPayments: [], currencyCode: "PEN",
                includeGroups: true, adjustment: .none, converter: Self.conversor, context: e.context,
                motor: nil, hoy: nil, cesion: CesionDelHilo(limite: .zero, sigue: { false }),
                now: Self.ahora, calendar: Self.calendario)
        }
    }
}
