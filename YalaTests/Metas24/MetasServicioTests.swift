//
//  MetasServicioTests.swift
//  YalaTests
//
//  Metas 2.4 de punta a punta sobre SwiftData en memoria: la meta sube con lo que entra a su cuenta (criterio 7), «Usar»
//  la baja y no cuenta en el presupuesto (criterio 9), el interés proyectado no toca saldos hasta «Registrar interés»
//  (criterio 10) y la cuenta que baja por un gasto ajeno pregunta de qué meta sale (`saldo_baja: A`).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Metas 2.4 · servicio", .serialized)
@MainActor
struct MetasServicioTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func cuenta(_ context: ModelContext, nombre: String = "Ahorros Interbank") -> Account {
        let account = Account(name: nombre, currencyCode: "PEN", colorHex: "#6366F1", iconName: "banknote", type: "savings")
        context.insert(account)
        return account
    }

    @discardableResult
    private func movimiento(_ context: ModelContext, _ account: Account, _ monto: Double, _ fecha: Date,
                            ref: String? = nil) -> TransactionItem {
        let tx = TransactionItem(date: fecha, amount: monto, currencyCode: "PEN")
        tx.amountInPreferredCurrency = monto
        tx.preferredCurrencyCode = "PEN"
        tx.exchangeRate = 1
        tx.account = account
        tx.metaRef = ref
        tx.createdAt = fecha
        context.insert(tx)
        return tx
    }

    private func meta(_ context: ModelContext, _ account: Account, objetivo: Double = 12_000, mensual: Double = 500,
                      inicial: Double = 0) -> SavingsGoal {
        let goal = SavingsGoal(name: "Fondo de emergencia", targetAmount: objetivo, monthlyAmount: mensual,
                               currencyCode: "PEN", accountIDs: [account.shortcutID], createdAt: date(2026, 11, 1, 0))
        if inicial > 0 { goal.initialAllocations = [account.shortcutID: MetasCalculo.cents(inicial)] }
        context.insert(goal)
        return goal
    }

    private func foto(_ context: ModelContext, hoy: Date) throws -> MetasServicio.Foto {
        MetasServicio.foto(
            metas: try context.fetch(FetchDescriptor<SavingsGoal>()),
            cuentas: try context.fetch(FetchDescriptor<Account>()),
            transacciones: try context.fetch(FetchDescriptor<TransactionItem>()),
            hoy: hoy, calendar: calendar
        )
    }

    // MARK: - Criterio 7

    @Test func criterio7_unIngresoALaCuenta_subeLaMeta_yLoQueSobraQuedaSinAsignar() throws {
        let context = try makeTestContext()
        let ahorros = cuenta(context)
        movimiento(context, ahorros, 7_400, date(2026, 10, 1))
        let goal = meta(context, ahorros, inicial: 7_400)
        movimiento(context, ahorros, 2_000, date(2026, 12, 1))
        try context.save()

        let antes = try foto(context, hoy: date(2026, 11, 30))
        #expect(antes.filas.first?.actual == 7_400)

        let despues = try foto(context, hoy: date(2026, 12, 9))
        let fila = try #require(despues.filas.first { $0.id == goal.id })
        #expect(fila.actual == 7_900)
        #expect(despues.sinAsignar[ahorros.shortcutID] == MetasCalculo.cents(1_500))
        #expect(despues.baja == nil)
    }

    // MARK: - Criterio 9

    @Test func criterio9_usar380_bajaLaMeta_yNoCuentaEnElPresupuesto() throws {
        let context = try makeTestContext()
        let ahorros = cuenta(context)
        movimiento(context, ahorros, 3_000, date(2026, 10, 1))
        let goal = meta(context, ahorros, objetivo: 3_000, mensual: 300, inicial: 1_250)
        try context.save()

        let uso = try #require(MetasServicio.usar(goal, monto: 380, cuenta: ahorros, subcategoria: nil, nota: "Pasajes",
                                                   fecha: date(2026, 12, 5), context: context))
        #expect(uso.amount == -380)
        #expect(uso.metaRef == MetaRef.uso(goal.id))

        let ahora = try foto(context, hoy: date(2026, 12, 9))
        #expect(ahora.filas.first { $0.id == goal.id }?.actual == 870)
        #expect(ahora.baja == nil, "el gasto salió de la meta: no hay nada que preguntar")
        #expect(ahora.sinAsignar[ahorros.shortcutID] == MetasCalculo.cents(1_750))

        let normal = movimiento(context, ahorros, -100, date(2026, 12, 6))
        let budget = Budget(currencyCode: "PEN", limitAmount: 1_000)
        let interval = DateInterval(start: date(2026, 12, 1, 0), end: date(2026, 12, 31, 23))
        let cuentan = BudgetsViewModel.filterTransactions([uso, normal], forBudget: budget, in: interval)
        #expect(!cuentan.contains { $0 === uso })
        #expect(cuentan.contains { $0 === normal })
    }

    // MARK: - Criterio 10

    @Test func criterio10_elInteresProyectado_noTocaSaldos_hastaRegistrarlo() throws {
        let context = try makeTestContext()
        let ahorros = cuenta(context)
        ahorros.annualYieldRate = 0.035
        movimiento(context, ahorros, 9_580, date(2026, 10, 1))
        let goal = meta(context, ahorros, inicial: 7_400)
        try context.save()

        let antes = try foto(context, hoy: date(2026, 12, 9))
        let proyectado = MetasCalculo.interesDelMes(saldo: antes.saldos[ahorros.shortcutID] ?? 0, trea: 0.035)
        #expect(proyectado > 0)
        let otraVez = try foto(context, hoy: date(2026, 12, 9))
        #expect(otraVez.saldos == antes.saldos)
        #expect(otraVez.filas.first { $0.id == goal.id }?.actual == 7_400)

        let tx = try #require(MetasServicio.registrarInteres(
            monto: 27.50, cuenta: ahorros, metas: [goal], foto: antes, fecha: date(2026, 12, 9),
            subcategoria: nil, nota: "Intereses", context: context))
        #expect(tx.metaRef == MetaRef.interes)
        let despues = try foto(context, hoy: date(2026, 12, 9))
        #expect(despues.saldos[ahorros.shortcutID] == MetasCalculo.cents(9_607.50))
        let parte = try #require(despues.filas.first { $0.id == goal.id }?.actual)
        #expect(parte > 7_400 && parte < 7_427.50, "la meta se lleva su parte en proporción, no todo")
    }

    // MARK: - saldo_baja: A

    @Test func unGastoAjeno_primeroUsaLoSinAsignar_yLuegoPregunta() throws {
        let context = try makeTestContext()
        let ahorros = cuenta(context)
        movimiento(context, ahorros, 1_000, date(2026, 10, 1))
        _ = meta(context, ahorros, inicial: 800)
        movimiento(context, ahorros, -150, date(2026, 12, 2))
        try context.save()

        let conHolgura = try foto(context, hoy: date(2026, 12, 9))
        #expect(conHolgura.baja == nil)
        #expect(conHolgura.sinAsignar[ahorros.shortcutID] == MetasCalculo.cents(50))

        movimiento(context, ahorros, -250, date(2026, 12, 3))
        try context.save()
        let baja = try #require(try foto(context, hoy: date(2026, 12, 9)).baja)
        #expect(baja.cuenta == ahorros.shortcutID)
        #expect(baja.faltan == MetasCalculo.cents(200))
    }

    // MARK: - El formulario de una meta nueva

    /// «Para empezar, de lo que ya hay» dice cuánto se puede apartar de cada cuenta. Una cuenta sin meta todavía tiene
    /// que traer su saldo: con la foto limitada a las cuentas de metas, el formulario decía «hasta S/ 0.00».
    @Test func unaCuentaSinMeta_traeSuSaldo_paraElFormulario() throws {
        let context = try makeTestContext()
        let ahorros = cuenta(context)
        let sueldo = cuenta(context, nombre: "Sueldo BCP")
        movimiento(context, ahorros, 1_000, date(2026, 10, 1))
        movimiento(context, sueldo, 2_500, date(2026, 10, 1))
        _ = meta(context, ahorros, inicial: 800)
        try context.save()

        let paraElFormulario = MetasServicio.leer(context: context, hoy: date(2026, 12, 9), todasLasCuentas: true).foto
        #expect(paraElFormulario.saldos[sueldo.shortcutID] == MetasCalculo.cents(2_500))
        #expect(paraElFormulario.sinAsignar[sueldo.shortcutID] == nil, "lo «sin asignar» es solo de las cuentas de metas")
        #expect(paraElFormulario.saldos[ahorros.shortcutID] == MetasCalculo.cents(1_000))

        let paraLaLista = MetasServicio.leer(context: context, hoy: date(2026, 12, 9)).foto
        #expect(paraLaLista.saldos[sueldo.shortcutID] == nil, "la lista no lee los registros de cuentas sin meta")
        #expect(paraLaLista.sinAsignar[ahorros.shortcutID] == MetasCalculo.cents(200))
    }
}
