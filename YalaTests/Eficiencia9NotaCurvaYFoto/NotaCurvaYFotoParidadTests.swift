//
//  NotaCurvaYFotoParidadTests.swift
//  YalaTests / Eficiencia9NotaCurvaYFoto
//
//  Lote 9 de eficiencia (28-nov-2026). Tres bloques que no cedían el hilo con 16.004 movimientos en el iPhone 14:
//
//  - la nota de salud del Panel: el saldo de la cobertura de Compromisos (~204 ms) y los saldos de las cuentas en rojo de
//    las alertas (~140 ms) pasan a sumarse por tramos (`FinancialScoreCalculator.plan`, un paso por tramo);
//  - la curva de saldo (`TrendDataProcessor.fillBalanceBuckets`, ~178 ms) lee cada movimiento una vez;
//  - la proyección de la foto de los widgets (`ProjectedFlowBuilder.build`, ~153 ms) se arma en tres etapas
//    (`ProjectedFlowBuilder.ArmadoPorEtapas`).
//
//  Se fija que cada vía nueva da EXACTAMENTE lo mismo que la copia congelada del código previo
//  (`ReferenciaNotaCurvaYFotoPreLote9.swift`), sobre un historial con lo que separa las reglas: dos divisas, movimientos
//  en otra divisa que la de su cuenta, cuenta archivada, cuenta excluida, tarjeta de crédito, una cuenta en rojo,
//  movimientos sin cuenta, fechas futuras, ajustes de saldo, pagos planificados activos e inactivos y un presupuesto
//  pasado.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
enum NotaCurvaYFotoFixture {

    nonisolated static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima") ?? .current
        return calendar
    }()

    /// El «ahora» de las pruebas: fijo, a mitad de mes (regla de `testing.md`).
    nonisolated static let ahora: Date = {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 19, hour: 15, minute: 30)) ?? .distantPast
    }()

    struct Datos {
        let cuentas: [Account]
        let movimientos: [TransactionItem]
        let presupuestos: [Budget]
        let pagos: [ScheduledPayment]
        let archivada: Account
    }

    /// Generador determinista (el mismo historial en cada corrida).
    struct Azar {
        var estado: UInt64
        mutating func siguiente() -> UInt64 {
            estado = estado &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return estado >> 33
        }
        mutating func entre(_ rango: ClosedRange<Int>) -> Int {
            rango.lowerBound + Int(siguiente() % UInt64(rango.count))
        }
    }

    /// `@Model` en memoria, sin contexto (como `RecalculoPanelParidadTests`). `hoy` desplaza el historial entero: la curva
    /// y la foto leen el reloj por dentro, y sus pruebas lo llevan a hoy para que todos los intervalos tengan datos.
    static func datos(count: Int = 3_100, hoy: Date = ahora) -> Datos {
        let banco = Account(name: "Banco", currencyCode: "PEN", colorHex: "#000", iconName: "x", type: "bank")
        let dolares = Account(name: "Dólares", currencyCode: "USD", colorHex: "#111", iconName: "x", type: "bank")
        let rojo = Account(name: "Rojo", currencyCode: "PEN", colorHex: "#222", iconName: "x", type: "cash")
        let tarjeta = Account(name: "Tarjeta", currencyCode: "PEN", colorHex: "#333", iconName: "x",
                              type: AccountType.creditCard.rawValue)
        let archivada = Account(name: "Archivada", currencyCode: "EUR", colorHex: "#444", iconName: "x", type: "cash",
                                isArchived: true)
        let excluida = Account(name: "Excluida", currencyCode: "PEN", colorHex: "#555", iconName: "x", type: "cash",
                               excludeFromStatistics: true)
        let cuentas = [banco, dolares, rojo, tarjeta, archivada, excluida]
        let comida = Yala.Category(name: "Comida", colorHex: "#F00", isIncome: false)
        let sueldo = Yala.Category(name: "Sueldo", colorHex: "#0F0", isIncome: true)

        let desplazamiento = hoy.timeIntervalSince(ahora)
        var azar = Azar(estado: 9)
        let inicio = calendar.date(from: DateComponents(year: 2023, month: 6, day: 1)) ?? .distantPast
        let dias = Int(ahora.timeIntervalSince(inicio) / 86_400) + 20  // hasta ~20 días en el futuro
        var movimientos: [TransactionItem] = []
        for i in 0..<count {
            var fecha = calendar.date(byAdding: .day, value: azar.entre(0...dias), to: inicio) ?? inicio
            fecha = i % 5 == 0 ? calendar.startOfDay(for: fecha) : fecha.addingTimeInterval(Double(azar.entre(0...86_399)))
            fecha = fecha.addingTimeInterval(desplazamiento)
            let cuenta: Account?
            switch i % 17 {
            case 0: cuenta = archivada
            case 1: cuenta = excluida
            case 2: cuenta = nil
            case 3, 4: cuenta = dolares
            case 5: cuenta = tarjeta
            default: cuenta = banco
            }
            let ingreso = i % 6 == 0
            var monto = Double(azar.entre(100...90_000)) / 100
            if !ingreso { monto = -monto }
            let divisaCuenta = cuenta?.currencyCode ?? "PEN"
            // Una de cada nueve en otra divisa que la de su cuenta.
            let divisa = i % 9 == 0 ? (divisaCuenta == "USD" ? "PEN" : "USD") : divisaCuenta
            let tx = TransactionItem(date: fecha, amount: monto, currencyCode: divisa,
                                     category: i % 23 == 0 ? nil : (ingreso ? sueldo : comida), account: cuenta,
                                     amountInPreferredCurrency: monto, preferredCurrencyCode: "PEN")
            tx.createdAt = fecha
            if i % 41 == 0 { tx.balanceAdjustmentType = InitialBalanceService.typeAdjustment }
            if i % 43 == 0 { tx.balanceAdjustmentType = TransactionItem.adjustmentTypeTransfer }
            movimientos.append(tx)
        }
        // La cuenta en rojo: un gasto grande hoy, y mañana un ingreso que la sacaría del rojo si se contara (las alertas
        // cortan en hoy; la cobertura cuenta todo lo apuntado).
        movimientos.append(TransactionItem(date: hoy.addingTimeInterval(-3_600), amount: -9_999, currencyCode: "PEN",
                                           category: comida, account: rojo, amountInPreferredCurrency: -9_999,
                                           preferredCurrencyCode: "PEN"))
        movimientos.append(TransactionItem(date: hoy.addingTimeInterval(86_400), amount: 20_000, currencyCode: "PEN",
                                           category: sueldo, account: rojo, amountInPreferredCurrency: 20_000,
                                           preferredCurrencyCode: "PEN"))
        movimientos.sort { $0.date > $1.date }

        let creado = calendar.date(from: DateComponents(year: 2023, month: 1, day: 1)) ?? .distantPast
        func presupuesto(_ nombre: String, limite: Double) -> Budget {
            let b = Budget(currencyCode: "PEN", limitAmount: limite, name: nombre, periodType: "monthly")
            b.createdAt = creado
            return b
        }
        func pago(_ nombre: String, _ monto: Double, _ divisa: String, tipo: String = "expense",
                  activo: Bool = true) -> ScheduledPayment {
            let p = ScheduledPayment(
                name: nombre, amount: monto, currencyCode: divisa, transactionType: tipo,
                isRecurring: true, recurrenceType: "monthly", recurrenceInterval: 1,
                nextDueDate: hoy.addingTimeInterval(6 * 86_400), paymentCategory: "recurring", isActive: activo
            )
            p.account = banco
            p.createdAt = creado
            return p
        }
        return Datos(
            cuentas: cuentas,
            movimientos: movimientos,
            presupuestos: [presupuesto("Ajustado", limite: 50), presupuesto("Holgado", limite: 9_000_000)],
            pagos: [pago("Alquiler", 800, "PEN"), pago("Streaming", 15, "USD"), pago("Viejo", 300, "PEN", activo: false),
                    pago("Sueldo", 4_000, "PEN", tipo: "income")],
            archivada: archivada
        )
    }

    static var conversor: ConversorFijoLote8 { ConversorFijoLote8(calidadHoy: .staticFallback) }
}

// MARK: - Nota de salud

@Suite("Eficiencia 9 · la nota de salud por tramos da lo mismo que antes")
@MainActor
struct NotaDeSaludPorTramosParidadTests {

    typealias F = NotaCurvaYFotoFixture

    private func antes(_ d: F.Datos, _ period: DetailPeriod, cobertura: [Account]?,
                       indice: IndiceFechasMovimientos<TransactionItem>?) -> FinancialScore {
        NotaDeSaludPreLote9.calculate(
            transactions: d.movimientos, budgets: d.presupuestos, scheduledPayments: d.pagos, accounts: d.cuentas,
            paidAmounts: [:], period: period, preferredCurrencyCode: "PEN", converter: F.conversor, now: F.ahora,
            calendar: F.calendar, coverageAccounts: cobertura, indice: indice
        )
    }

    /// Como lo corre el Panel: paso a paso, con `resultado` al final.
    private func porPasos(_ d: F.Datos, _ period: DetailPeriod, cobertura: [Account]?,
                          indice: IndiceFechasMovimientos<TransactionItem>?, tramo: Int) -> FinancialScore {
        let plan = FinancialScoreCalculator.plan(
            transactions: d.movimientos, budgets: d.presupuestos, scheduledPayments: d.pagos, accounts: d.cuentas,
            paidAmounts: [:], period: period, preferredCurrencyCode: "PEN", converter: F.conversor, now: F.ahora,
            calendar: F.calendar, coverageAccounts: cobertura, indice: indice, movimientosPorTramo: tramo
        )
        for paso in plan.pasos { paso() }
        return plan.resultado()
    }

    @Test("Cada período, con y sin índice, en tramos de 7, de 1.024 y de una vez", arguments: [
        DetailPeriod.thisMonth, .lastMonth, .thisYear, .allTime, .last7Days
    ])
    func notaIgualQueAntes(period: DetailPeriod) {
        let d = F.datos()
        let indice = IndiceFechasMovimientos(d.movimientos, fecha: \.date)
        let cobertura = FinancialScoreCalculator.coverageAccounts(
            d.cuentas, scope: FinancialScoreCalculator.CoverageScope(includeGroupsInTotal: true, moneyOverrides: [:])
        )
        for usaIndice in [false, true] {
            let ind = usaIndice ? indice : nil
            let esperado = antes(d, period, cobertura: cobertura, indice: ind)
            let deUnaVez = FinancialScoreCalculator.calculate(
                transactions: d.movimientos, budgets: d.presupuestos, scheduledPayments: d.pagos, accounts: d.cuentas,
                paidAmounts: [:], period: period, preferredCurrencyCode: "PEN", converter: F.conversor, now: F.ahora,
                calendar: F.calendar, coverageAccounts: cobertura, indice: ind
            )
            #expect(deUnaVez == esperado, "\(period) índice=\(usaIndice): \(deUnaVez) ≠ \(esperado)")
            for tramo in [7, FinancialScoreCalculator.movimientosPorTramo, 1_000_000] {
                let nuevo = porPasos(d, period, cobertura: cobertura, indice: ind, tramo: tramo)
                #expect(nuevo == esperado, "\(period) índice=\(usaIndice) tramo=\(tramo): \(nuevo) ≠ \(esperado)")
            }
        }
    }

    @Test("Control del fixture: Compromisos cuenta y las alertas traen la cuenta en rojo y el presupuesto pasado")
    func controlDelFixture() {
        let d = F.datos()
        let nota = antes(d, .thisMonth, cobertura: d.cuentas, indice: nil)
        #expect(nota.bills != nil, "sin Compromisos la paridad del saldo de la cobertura no prueba nada")
        #expect(nota.alerts.negativeAccounts.contains("Rojo"))
        #expect(!nota.alerts.negativeAccounts.contains("Tarjeta"), "en una tarjeta de crédito el negativo es la deuda")
        #expect(!nota.alerts.negativeAccounts.contains("Excluida") && !nota.alerts.negativeAccounts.contains("Archivada"))
        #expect(nota.alerts.overBudgets == ["Ajustado"])
        // El saldo de la cobertura cuenta lo fechado en el futuro: sin eso, Compromisos cambia (no da igual por azar).
        let sinFuturo = F.Datos(cuentas: d.cuentas, movimientos: d.movimientos.filter { $0.date <= F.ahora },
                                presupuestos: d.presupuestos, pagos: d.pagos, archivada: d.archivada)
        #expect(antes(sinFuturo, .thisMonth, cobertura: d.cuentas, indice: nil).bills != nota.bills)
        // Más de dos tramos de 1.024, el último a medias.
        #expect(d.movimientos.count > 2 * FinancialScoreCalculator.movimientosPorTramo)
        #expect(d.movimientos.count % FinancialScoreCalculator.movimientosPorTramo != 0)
    }

    @Test("La cobertura cuenta lo apuntado en el futuro, igual que antes, con un saldo cerca de lo pendiente")
    func coberturaConFuturoIgualQueAntes() {
        // Con el saldo lejos de lo pendiente la cobertura se satura (0 o 100) y cortar en hoy no cambiaría la nota: aquí
        // 1.000 hoy, +500 fechados la semana que viene y 800 por pagar dan 70 + 0,875 × 30; cortando en hoy, 77,5.
        let cuenta = Account(name: "Banco", currencyCode: "PEN", colorHex: "#000", iconName: "x", type: "bank")
        let sueldo = Yala.Category(name: "Sueldo", colorHex: "#0F0", isIncome: true)
        func tx(_ monto: Double, _ dias: Double) -> TransactionItem {
            TransactionItem(date: F.ahora.addingTimeInterval(dias * 86_400), amount: monto, currencyCode: "PEN",
                            category: sueldo, account: cuenta, amountInPreferredCurrency: monto,
                            preferredCurrencyCode: "PEN")
        }
        let movimientos = [tx(500, 7), tx(-200, -1), tx(1_200, -40)]
        let alquiler = ScheduledPayment(
            name: "Alquiler", amount: 800, currencyCode: "PEN", transactionType: "expense", isRecurring: true,
            recurrenceType: "monthly", recurrenceInterval: 1, nextDueDate: F.ahora.addingTimeInterval(6 * 86_400),
            paymentCategory: "recurring", isActive: true
        )
        alquiler.account = cuenta
        alquiler.createdAt = F.ahora.addingTimeInterval(-400 * 86_400)
        func antes(_ movs: [TransactionItem]) -> FinancialScore {
            NotaDeSaludPreLote9.calculate(
                transactions: movs, budgets: [], scheduledPayments: [alquiler], accounts: [cuenta], paidAmounts: [:],
                period: .thisMonth, preferredCurrencyCode: "PEN", converter: F.conversor, now: F.ahora,
                calendar: F.calendar, coverageAccounts: [cuenta]
            )
        }
        let esperado = antes(movimientos)
        // Control: sin lo fechado en el futuro la nota de Compromisos cambia.
        #expect(antes(Array(movimientos.dropFirst())).bills != esperado.bills)
        for tramo in [1, 2, 1_024] {
            let plan = FinancialScoreCalculator.plan(
                transactions: movimientos, budgets: [], scheduledPayments: [alquiler], accounts: [cuenta],
                paidAmounts: [:], period: .thisMonth, preferredCurrencyCode: "PEN", converter: F.conversor,
                now: F.ahora, calendar: F.calendar, coverageAccounts: [cuenta], movimientosPorTramo: tramo
            )
            for paso in plan.pasos { paso() }
            #expect(plan.resultado() == esperado, "tramo \(tramo)")
        }
    }

    @Test("Con un gasto de grupo, Compromisos cuenta mi parte igual que antes (el ajuste llega al cierre)")
    func gastoDeGrupoIgualQueAntes() {
        // Ingresos del mes cerca de lo pendiente: sin el ajuste, la pata de préstamo (+2.700) contaría como ingreso y la
        // carga de Compromisos saldría otra (800 / 1.000 frente a 800 / 3.700).
        let banco = Account(name: "Banco", currencyCode: "PEN", colorHex: "#000", iconName: "x", type: "bank")
        let grupos = Account(name: "Grupos", currencyCode: "PEN", colorHex: "#666", iconName: "x", type: "cash")
        grupos.isSystemAccount = true
        let sueldo = Yala.Category(name: "Sueldo", colorHex: "#0F0", isIncome: true)
        let cena = Yala.Category(name: "Cena", colorHex: "#F00", isIncome: false)
        let prestamo = Yala.Category(name: "Préstamo a grupos", colorHex: "#0F0", isIncome: true)
        func tx(_ monto: Double, _ dias: Double, _ categoria: Yala.Category, _ cuenta: Account) -> TransactionItem {
            TransactionItem(date: F.ahora.addingTimeInterval(dias * 86_400), amount: monto, currencyCode: "PEN",
                            category: categoria, account: cuenta, amountInPreferredCurrency: monto,
                            preferredCurrencyCode: "PEN")
        }
        let real = tx(-3_000, -2, cena, banco)
        let pataPrestamo = tx(2_700, -2, prestamo, grupos)
        real.splitExpenseID = "gasto-de-grupo"
        pataPrestamo.splitExpenseID = "gasto-de-grupo"
        let movimientos = [real, pataPrestamo, tx(1_000, -3, sueldo, banco), tx(5_000, -60, sueldo, banco)]
        let cuentas = [banco, grupos]
        let alquiler = ScheduledPayment(
            name: "Alquiler", amount: 800, currencyCode: "PEN", transactionType: "expense", isRecurring: true,
            recurrenceType: "monthly", recurrenceInterval: 1, nextDueDate: F.ahora.addingTimeInterval(6 * 86_400),
            paymentCategory: "recurring", isActive: true
        )
        alquiler.account = banco
        alquiler.createdAt = F.ahora.addingTimeInterval(-400 * 86_400)
        let ajuste = GroupBridgeStatsAdjustment.build(from: movimientos, converter: F.conversor)
        func antes(_ adjustment: GroupBridgeStatsAdjustment) -> FinancialScore {
            NotaDeSaludPreLote9.calculate(
                transactions: movimientos, budgets: [], scheduledPayments: [alquiler], accounts: cuentas,
                paidAmounts: [:], period: .thisMonth, preferredCurrencyCode: "PEN", converter: F.conversor,
                now: F.ahora, calendar: F.calendar, adjustment: adjustment, coverageAccounts: [banco]
            )
        }
        let esperado = antes(ajuste)
        // Controles: el ajuste suprime la pata de préstamo y cambia Compromisos (si no, `.none` daría lo mismo).
        #expect(ajuste.isSuppressed(pataPrestamo))
        #expect(esperado.bills != nil)
        #expect(esperado.bills != antes(.none).bills)
        for tramo in [1, 3, FinancialScoreCalculator.movimientosPorTramo] {
            let plan = FinancialScoreCalculator.plan(
                transactions: movimientos, budgets: [], scheduledPayments: [alquiler], accounts: cuentas,
                paidAmounts: [:], period: .thisMonth, preferredCurrencyCode: "PEN", converter: F.conversor,
                now: F.ahora, calendar: F.calendar, adjustment: ajuste, coverageAccounts: [banco],
                movimientosPorTramo: tramo
            )
            for paso in plan.pasos { paso() }
            #expect(plan.resultado() == esperado, "tramo \(tramo)")
        }
    }

    @Test("Los tramos cubren el recorrido entero, en orden y sin huecos")
    func tramosSinHuecos() {
        #expect(FinancialScoreCalculator.tramos(de: 0, tamano: 1_024).isEmpty)
        #expect(FinancialScoreCalculator.tramos(de: 5, tamano: 1_024) == [0..<5])
        #expect(FinancialScoreCalculator.tramos(de: 2_049, tamano: 1_024) == [0..<1_024, 1_024..<2_048, 2_048..<2_049])
        #expect(FinancialScoreCalculator.tramos(de: 2_048, tamano: 1_024) == [0..<1_024, 1_024..<2_048])
        #expect(FinancialScoreCalculator.tramos(de: 3, tamano: 0) == [0..<1, 1..<2, 2..<3])
    }

    @Test("Las alertas de una vez y por tramos dan lo mismo que antes", arguments: [
        DetailPeriod.thisMonth, .lastMonth
    ])
    func alertasIgualQueAntes(period: DetailPeriod) {
        let d = F.datos()
        let intervalo = period.dateInterval(now: F.ahora)
        let esperado = AlertasNotaPreLote9.alerts(
            transactions: d.movimientos, budgets: d.presupuestos, accounts: d.cuentas, periodInterval: intervalo,
            now: F.ahora, calendar: F.calendar, adjustment: .none, converter: F.conversor
        )
        let deUnaVez = FinancialScoreAlertsLogic.alerts(
            transactions: d.movimientos, budgets: d.presupuestos, accounts: d.cuentas, periodInterval: intervalo,
            now: F.ahora, calendar: F.calendar, adjustment: .none, converter: F.conversor
        )
        #expect(deUnaVez == esperado)
        var porTramos = FinancialScoreAlertsLogic.AlertasPorTramos(
            transactions: d.movimientos, budgets: d.presupuestos, accounts: d.cuentas, periodInterval: intervalo,
            now: F.ahora, calendar: F.calendar, adjustment: .none, converter: F.conversor
        )
        for corte in FinancialScoreCalculator.tramos(de: d.movimientos.count, tamano: 500) {
            for tx in d.movimientos[corte] { porTramos.sumar(tx) }
        }
        #expect(porTramos.resultado() == esperado)
        #expect(FinancialScoreAlertsLogic.negativeAccounts(
            accounts: d.cuentas, transactions: d.movimientos, now: F.ahora, converter: F.conversor
        ) == AlertasNotaPreLote9.negativeAccounts(
            accounts: d.cuentas, transactions: d.movimientos, now: F.ahora, converter: F.conversor
        ))
    }
}

// MARK: - Curva de saldo

@Suite("Eficiencia 9 · la curva de saldo leída una vez da lo mismo que antes")
@MainActor
struct CurvaDeSaldoParidadTests {

    typealias F = NotaCurvaYFotoFixture

    @Test("Saldo, por día, semana y mes, en cuatro intervalos y con dos divisas", arguments: [
        TrendGrouping.day, .week, .month
    ])
    func curvaIgualQueAntes(grouping: TrendGrouping) {
        let hoy = Date.now
        let d = F.datos(hoy: hoy)
        let cal = Calendar.current
        let intervalos: [(DetailPeriod, DateInterval)] = [
            (.allTime, DateInterval(start: .distantPast, end: hoy)),
            (.thisMonth, DetailPeriod.thisMonth.dateInterval(now: hoy)),
            (.lastYear, DetailPeriod.lastYear.dateInterval(now: hoy)),
            // Un rango propio que acaba en el futuro: la curva corta en hoy.
            (.custom, DateInterval(start: cal.date(byAdding: .month, value: -8, to: hoy) ?? hoy,
                                   end: cal.date(byAdding: .day, value: 30, to: hoy) ?? hoy))
        ]
        // Del más nuevo al más viejo (como el Panel), al revés y salteados: la clave del día se reutiliza solo dentro de
        // su día, venga la fecha antes o después.
        var azar = F.Azar(estado: 3)
        var salteados = d.movimientos
        for i in stride(from: salteados.count - 1, to: 0, by: -1) {
            salteados.swapAt(i, Int(azar.siguiente() % UInt64(i + 1)))
        }
        for (orden, movimientos) in [("desc", d.movimientos), ("asc", Array(d.movimientos.reversed())),
                                     ("salteados", salteados)] {
            for (period, intervalo) in intervalos {
                let viejo = CurvaPreLote9.processTrendData(
                    transactions: movimientos, accounts: d.cuentas, metric: .balance, period: period,
                    grouping: grouping, interval: intervalo, currencyCode: "PEN", converter: F.conversor
                )
                let nuevo = TrendDataProcessor.processTrendData(
                    transactions: movimientos, accounts: d.cuentas, metric: .balance, period: period,
                    grouping: grouping, interval: intervalo, currencyCode: "PEN", converter: F.conversor
                )
                #expect(!viejo.rawPoints.isEmpty, "\(period): sin puntos la paridad no prueba nada")
                if period == .allTime { #expect(viejo.rawPoints.count > 10) }
                #expect(nuevo.rawPoints.map(\.date) == viejo.rawPoints.map(\.date), "\(orden) \(period)")
                #expect(nuevo.rawPoints.map(\.value) == viejo.rawPoints.map(\.value), "\(orden) \(period) \(grouping)")
                #expect(nuevo.points.map(\.value) == viejo.points.map(\.value), "\(period) \(grouping): suavizado")
                #expect(nuevo.yDomain == viejo.yDomain)
                #expect(nuevo.finalBalance == viejo.finalBalance)
                #expect(nuevo.finalBalanceIsApproximate == viejo.finalBalanceIsApproximate)
                #expect(nuevo.totalIncome == viejo.totalIncome && nuevo.totalExpense == viejo.totalExpense)
            }
        }
    }

    @Test("Control: la cuenta archivada pesa en el historial (quitarla de la curva no da lo mismo por azar)")
    func controlArchivada() {
        let hoy = Date.now
        let d = F.datos(hoy: hoy)
        let intervalo = DateInterval(start: .distantPast, end: hoy)
        func curva() -> [Double] {
            TrendDataProcessor.processTrendData(
                transactions: d.movimientos, accounts: d.cuentas, metric: .balance, period: .allTime, grouping: .month,
                interval: intervalo, currencyCode: "PEN", converter: F.conversor
            ).rawPoints.map(\.value)
        }
        let sinArchivada = curva()
        d.archivada.isArchived = false
        defer { d.archivada.isArchived = true }
        #expect(curva() != sinArchivada, "contada como una cuenta más, la curva cambia")
    }
}

// MARK: - Proyección de la foto

@Suite("Eficiencia 9 · la proyección armada por etapas da lo mismo que antes", .serialized)
@MainActor
struct ProyeccionPorEtapasParidadTests {

    typealias F = NotaCurvaYFotoFixture

    /// Los de la foto de los widgets: del inicio del mes a fin de año (al menos una semana por delante).
    private func inputs(_ d: F.Datos, hoy: Date, calendar cal: Calendar) -> ProjectedFlowBuilder.Inputs {
        let mes = cal.dateInterval(of: .month, for: hoy) ?? DateInterval(start: hoy, duration: 1)
        let anio = cal.dateInterval(of: .year, for: hoy) ?? mes
        let semana = cal.date(byAdding: .day, value: 8, to: cal.startOfDay(for: hoy)) ?? hoy
        let horizonte = DateInterval(start: mes.start, end: max(anio.end, semana).addingTimeInterval(-1))
        return ProjectedFlowBuilder.Inputs(
            today: hoy, calendar: cal, overdueWindowStart: mes.start,
            days: ProjectedFlowCalculator.futureDays(in: horizonte, today: hoy, calendar: cal),
            allTransactions: d.movimientos,
            countedTransactions: d.movimientos.filter { $0.account != nil && $0.account?.isArchivedByThePerson != true },
            hasSessionFilters: false, scheduledPayments: d.pagos, paymentFilter: .none, currencyCode: "PEN",
            adjustment: .none, converter: F.conversor
        )
    }

    @Test("De una vez y por etapas, igual que el armado de antes")
    func armadoIgualQueAntes() {
        let d = F.datos()
        let entrada = inputs(d, hoy: F.ahora, calendar: F.calendar)
        let esperado = ArmadoProyeccionPreLote9.build(entrada, context: nil, motor: nil)
        // Control del fixture: hay pagos planificados, fechados por delante y lo no planificado.
        #expect(esperado.expenseSource == .rhythm, "sin «otros» la tercera etapa no se mide")
        #expect(!ProjectedFlowBuilder.futureDatedFlows(entrada).flows.isEmpty)
        #expect(!ProjectedFlowBuilder.scheduledOccurrences(entrada).isEmpty)

        #expect(ProjectedFlowBuilder.build(entrada, context: nil, motor: nil) == esperado)

        let armado = ProjectedFlowBuilder.ArmadoPorEtapas(entrada, context: nil, motor: nil)
        var falsos = 0
        while !armado.avanzar() { falsos += 1 }
        #expect(falsos == 2, "tres etapas: dos `false` y un `true`")
        #expect(armado.resultado == esperado)
        #expect(armado.avanzar(), "terminado, sigue terminado")
        #expect(armado.resultado == esperado)

        // Con los movimientos del motor ya convertidos (lo que hace la foto).
        let precalculo = ProjectedFlowBuilder.PrecalculoMotor(entrada, context: nil)
        while !precalculo.avanzar() {}
        #expect(ProjectedFlowBuilder.build(entrada, context: nil, motor: precalculo.resultado)
                == ArmadoProyeccionPreLote9.build(entrada, context: nil, motor: precalculo.resultado))

        // Sin días: lo vacío de siempre, de una vez.
        let sinDias = ProjectedFlowBuilder.Inputs(
            today: F.ahora, calendar: F.calendar, overdueWindowStart: F.ahora, days: [], allTransactions: [],
            countedTransactions: [], hasSessionFilters: false, scheduledPayments: [], paymentFilter: .none,
            currencyCode: "PEN", adjustment: .none, converter: F.conversor
        )
        #expect(ProjectedFlowBuilder.build(sinDias, context: nil, motor: nil)
                == ArmadoProyeccionPreLote9.build(sinDias, context: nil, motor: nil))
        #expect(ProjectedFlowBuilder.ArmadoPorEtapas(sinDias, context: nil, motor: nil).avanzar())
    }

    @Test("La proyección de la foto, etapa a etapa, da los mismos días que el armado de antes")
    func fotoIgualQueAntes() throws {
        let context = try makeTestContext()
        let hoy = Date.now
        let d = F.datos(hoy: hoy)
        let elegibles = d.movimientos.filter { $0.account != nil }
        let proyeccion = WidgetDataCache.ProyeccionFoto(
            allTransactions: d.movimientos, eligibleTransactions: elegibles, scheduledPayments: d.pagos,
            currencyCode: "PEN", adjustment: .none, converter: F.conversor, context: context, now: hoy
        )
        var vueltas = 0
        while !proyeccion.avanzar() { vueltas += 1 }
        #expect(vueltas >= 3, "las tres etapas del armado van en vueltas propias")
        let nuevo = try #require(proyeccion.resultado())

        let entrada = inputs(d, hoy: hoy, calendar: Calendar.current)
        let congelado = ArmadoProyeccionPreLote9.build(entrada, context: context, motor: nil)
        #expect(nuevo.days.map(\.date) == entrada.days)
        #expect(nuevo.days.map(\.income) == entrada.days.map { congelado.flows[$0]?.income ?? 0 })
        #expect(nuevo.days.map(\.expense) == entrada.days.map { congelado.flows[$0]?.expense ?? 0 })
        #expect(nuevo.isApproximate == congelado.isApproximate)
        #expect(nuevo.days.contains { $0.expense != 0 }, "sin flujos la paridad no prueba nada")
    }
}
