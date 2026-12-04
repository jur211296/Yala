//
//  ResumenAproximadosTests.swift
//  YalaTests / ResumenAproximadosYEstabilidad
//
//  Card `tablero-en-el-resumen-total-de-gastos-hormiga-lo-x5b0` (encargo del 29-nov-2026). Con una tasa aproximada, el
//  total de gastos hormiga, lo que falta pagar y las cifras de un presupuesto del Resumen salían sin «≈», y Planificación
//  tampoco marcaba lo gastado. Ahora cada una lleva su magnitud dudosa y la marca se decide con
//  `ApproximateMarkThreshold` contra la cifra que se enseña.
//
//  Cada caso tiene su control exacto: las mismas filas con la tasa exacta dan la misma cifra y ninguna marca. Así el
//  caso aproximado no puede pasar por una marca que saliera siempre, y el exacto no puede pasar por una que no saliera
//  nunca.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("«≈» en el Resumen y en Planificación", .serialized)
struct ResumenAproximadosTests {

    private let calendar = Calendar.current

    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour)) ?? Date()
    }

    private var abril: DateInterval {
        let start = calendar.startOfDay(for: day(2026, 4, 1))
        let end = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: start) ?? start
        return DateInterval(start: start, end: end)
    }

    private let cuenta = Account(
        name: "Principal", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "bank"
    )
    private let cuentaUSD = Account(
        name: "Dólares", currencyCode: "USD", colorHex: "#000000", iconName: "creditcard", type: "bank"
    )
    private let comida = YalaCategory(name: "Comida", colorHex: "#FF0000", isIncome: false)

    private func conversor(_ quality: RateQuality) -> MockCurrencyConverter {
        MockCurrencyConverter(fixedRate: 3.7, quality: quality)
    }

    private func cerca(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }

    // MARK: - Gastos hormiga

    /// Tres cafés de 5 USD (18,50 en soles) y cuatro compras distintas de 100 soles: la mediana es 100, así que todo es
    /// «pequeño», y solo el café se repite tres veces. Total hormiga: 55,50, todo en dólares.
    private func mesConCafes(provisional: Bool) -> [TransactionItem] {
        var txs: [TransactionItem] = (1...3).map { d in
            TransactionItem(
                date: day(2026, 4, d), amount: -5, currencyCode: "USD", note: "Café", category: comida,
                account: cuentaUSD, amountInPreferredCurrency: -18.5, preferredCurrencyCode: "PEN",
                isExchangeRateProvisional: provisional)
        }
        for (i, nota) in ["Mercado", "Ferretería", "Farmacia", "Librería"].enumerated() {
            txs.append(TransactionItem(
                date: day(2026, 4, 10 + i), amount: -100, currencyCode: "PEN", note: nota, category: comida,
                account: cuenta, amountInPreferredCurrency: -100, preferredCurrencyCode: "PEN"))
        }
        return txs
    }

    private func hormiga(_ txs: [TransactionItem], _ quality: RateQuality = .exact) -> AntExpensesSummary? {
        InsightsCalculator.calculate(
            transactions: txs, accounts: [cuenta, cuentaUSD], categories: [comida], budgets: [],
            scheduledPayments: [], period: .custom, criteria: FilterCriteria(), currencyCode: "PEN",
            customRange: abril, converter: conversor(quality), now: day(2026, 4, 30)
        ).quickStats.antExpenses
    }

    @Test("Hormiga: con la tasa del guardado aproximada, el total lleva «≈»; con la exacta, no")
    func hormiga_guardadoAproximado_marca() throws {
        let aprox = try #require(hormiga(mesConCafes(provisional: true)))
        #expect(cerca(aprox.total, 55.5), "total \(aprox.total)")
        #expect(cerca(aprox.approximateMagnitude, 55.5))
        #expect(aprox.isApproximate, "con el bug: sin «≈»")

        let exacto = try #require(hormiga(mesConCafes(provisional: false)))
        #expect(cerca(exacto.total, 55.5), "la marca no cambia la cifra")
        #expect(exacto.approximateMagnitude == 0)
        #expect(!exacto.isApproximate)
    }

    @Test("Hormiga: reconvertido desde el nativo, manda la calidad de ESA conversión")
    func hormiga_reconvertido_mandaLaCalidad() throws {
        // Convertido sin escribir (0): se reconvierte con el conversor (5 × 3,7 = 18,5), y la marca es la de su tasa.
        let sinConvertir = mesConCafes(provisional: false).map { tx -> TransactionItem in
            if tx.currencyCode == "USD" { tx.amountInPreferredCurrency = 0 }
            return tx
        }
        let aprox = try #require(hormiga(sinConvertir, .staticFallback))
        #expect(cerca(aprox.total, 55.5))
        #expect(aprox.isApproximate)
        let exacto = try #require(hormiga(sinConvertir, .exact))
        #expect(cerca(exacto.total, 55.5))
        #expect(!exacto.isApproximate)
    }

    @Test("Hormiga: una sola compra aproximada de 55,50 no pesa: sin «≈» (umbral del 5 %)")
    func hormiga_parteAproximadaPequeña_noMarca() {
        let summary = AntExpensesSummary(
            total: 2_000, count: 30, groups: [], threshold: 80, monthlyEstimate: nil, approximateMagnitude: 55.5)
        #expect(!summary.isApproximate, "55,5 de 2.000 es el 2,8 %")
        let pesa = AntExpensesSummary(
            total: 1_000, count: 30, groups: [], threshold: 80, monthlyEstimate: nil, approximateMagnitude: 55.5)
        #expect(pesa.isApproximate, "55,5 de 1.000 es el 5,6 %")
    }

    // MARK: - Lo que falta pagar

    private var noviembre: Date { day(2026, 11, 20) }

    private func pago(_ nombre: String, _ importe: Double, divisa: String, dia d: Int,
                      categoria: PaymentCategory = .recurring) -> ScheduledPayment {
        let p = ScheduledPayment(name: nombre, amount: importe, currencyCode: divisa,
                                 transactionType: TransactionType.expense.rawValue, isRecurring: true,
                                 recurrenceType: "monthly", nextDueDate: day(2026, 11, d),
                                 paymentCategory: categoria.rawValue)
        p.createdAt = day(2026, 1, 1)
        return p
    }

    private func compromisos(_ pagos: [ScheduledPayment], _ quality: RateQuality) -> Commitments {
        InsightsCalculator.calculate(
            transactions: [], accounts: [cuenta], categories: [comida], budgets: [],
            scheduledPayments: pagos, period: .thisMonth, criteria: FilterCriteria(), currencyCode: "PEN",
            customRange: nil, converter: conversor(quality), now: noviembre
        ).commitments
    }

    @Test("Lo que falta pagar: un pago en dólares con tasa aproximada pone «≈»; con la exacta, no")
    func faltaPagar_marca() {
        let pagos = [pago("Alquiler", 500, divisa: "PEN", dia: 28), pago("Hosting", 100, divisa: "USD", dia: 25)]
        let aprox = compromisos(pagos, .carriedForward(fromDateKey: "2026-11-19"))
        #expect(cerca(aprox.pendingOtherPaymentsAmount, 870), "500 + 100 × 3,7")
        #expect(cerca(aprox.pendingOtherPaymentsApproximate, 370))
        let accion = ResumenAccion(kind: .toPay, amount: aprox.pendingOtherPaymentsAmount, count: 2)
        let marcada = aprox.markingApproximate([accion], showsPayments: true, showsSubscriptions: true)
        #expect(marcada.first?.isApproximate == true, "con el bug: sin «≈»")

        let exacto = compromisos(pagos, .exact)
        #expect(cerca(exacto.pendingOtherPaymentsAmount, 870), "la marca no cambia la cifra")
        #expect(exacto.pendingOtherPaymentsApproximate == 0)
        let sinMarca = exacto.markingApproximate([accion], showsPayments: true, showsSubscriptions: true)
        #expect(sinMarca.first?.isApproximate == false)
    }

    @Test("Lo que falta pagar: la duda de las suscripciones no cuenta si el ajuste las oculta")
    func faltaPagar_suscripcionOculta_noMarca() {
        let pagos = [pago("Alquiler", 500, divisa: "PEN", dia: 28),
                     pago("Streaming", 100, divisa: "USD", dia: 25, categoria: .subscription)]
        let c = compromisos(pagos, .staticFallback)
        #expect(cerca(c.pendingSubscriptionsApproximate, 370))
        #expect(c.pendingOtherPaymentsApproximate == 0)
        let soloPagos = ResumenAccion(kind: .toPay, amount: c.pendingOtherPaymentsAmount, count: 1)
        #expect(c.markingApproximate([soloPagos], showsPayments: true, showsSubscriptions: false)
            .first?.isApproximate == false, "lo que se enseña son solo los 500 en soles")
        let todo = ResumenAccion(kind: .toPay, amount: c.pendingOtherPaymentsAmount + c.pendingSubscriptionsAmount,
                                 count: 2)
        #expect(c.markingApproximate([todo], showsPayments: true, showsSubscriptions: true)
            .first?.isApproximate == true)
    }

    // MARK: - Lo gastado de un presupuesto

    private func presupuesto() -> Budget {
        Budget(currencyCode: "PEN", limitAmount: 1_000, name: "Mes", periodType: "monthly",
               isFavorite: true, includeSharedExpenses: true)
    }

    /// 300 soles y 100 dólares (370 soles con el doble): lo gastado son 670, 370 de ellos convertidos.
    private func gastosDelMes() -> [TransactionItem] {
        let fecha = aMomentAgoToday()
        return [
            TransactionItem(date: fecha, amount: -300, currencyCode: "PEN", note: "Mercado", category: comida,
                            account: cuenta, amountInPreferredCurrency: -300, preferredCurrencyCode: "PEN"),
            TransactionItem(date: fecha, amount: -100, currencyCode: "USD", note: "Hotel", category: comida,
                            account: cuentaUSD, amountInPreferredCurrency: -370, preferredCurrencyCode: "PEN"),
        ]
    }

    @Test("Presupuesto: lo gastado dice cuánto salió de una tasa aproximada, sin cambiar la cifra")
    func presupuesto_gastadoChecked() {
        let budget = presupuesto()
        let interval = InsightsCalculator.currentBudgetInterval(for: budget)
        let aprox = BudgetsViewModel.calculateSpendingChecked(
            budget: budget, transactions: gastosDelMes(), interval: interval, converter: conversor(.staticFallback))
        #expect(cerca(aprox.spent, 670))
        #expect(cerca(aprox.approximateMagnitude, 370))
        let exacto = BudgetsViewModel.calculateSpendingChecked(
            budget: budget, transactions: gastosDelMes(), interval: interval, converter: conversor(.exact))
        #expect(cerca(exacto.spent, 670))
        #expect(exacto.approximateMagnitude == 0)
        // `calculateSpending` sigue dando la misma cifra que antes.
        #expect(cerca(BudgetsViewModel.calculateSpending(
            budget: budget, transactions: gastosDelMes(), interval: interval, converter: conversor(.staticFallback)),
            670))
    }

    @Test("Resumen: lo que queda de un presupuesto lleva «≈» con la tasa aproximada; con la exacta, no")
    func presupuesto_resumen_marca() throws {
        func compromisos(_ quality: RateQuality) -> Commitments {
            InsightsCalculator.calculate(
                transactions: gastosDelMes(), accounts: [cuenta, cuentaUSD], categories: [comida],
                budgets: [presupuesto()], scheduledPayments: [], period: .thisMonth, criteria: FilterCriteria(),
                currencyCode: "PEN", customRange: nil, converter: conversor(quality)
            ).commitments
        }
        let aprox = compromisos(.staticFallback)
        let fila = try #require(aprox.budgets.first)
        #expect(cerca(fila.spent, 670))
        #expect(cerca(fila.spentApproximateMagnitude, 370))
        // «Te quedan S/ 330»: 370 dudosos sobre 330 enseñados.
        let resumen = ResumenPresupuesto(fila)
        let accion = ResumenAccion(kind: .budgetAtRisk(fila.name), budget: resumen, amount: resumen.remaining)
        #expect(aprox.markingApproximate([accion], showsPayments: true, showsSubscriptions: true)
            .first?.isApproximate == true, "con el bug: sin «≈»")

        let exacto = compromisos(.exact)
        let filaExacta = try #require(exacto.budgets.first)
        #expect(cerca(filaExacta.spent, 670))
        #expect(filaExacta.spentApproximateMagnitude == 0)
        #expect(exacto.markingApproximate([accion], showsPayments: true, showsSubscriptions: true)
            .first?.isApproximate == false)
    }

    @Test("Resumen: la marca de «Te quedan» se mide contra lo que queda, no contra lo gastado")
    func presupuesto_denominadorEsLoQueQueda() throws {
        // Límite 1.000, gastado 960, de ello 30 dudosos: sobre lo gastado es el 3,1 % (sin marca); sobre los 40 que
        // quedan, el 75 % (marca). Con el denominador equivocado, las dos reglas dan veredictos distintos.
        let fila = BudgetAtRisk(
            id: presupuesto().persistentModelID, name: "Mes", icon: "x", usagePercent: 96, spent: 960, limit: 1_000,
            colorHex: nil, currencyCode: "PEN", daysRemaining: 5, periodEnd: nil, spentApproximateMagnitude: 30)
        #expect(!fila.marksApproximate(shown: fila.spent), "control: sobre lo gastado no pesa")
        let resumen = ResumenPresupuesto(fila)
        let accion = ResumenAccion(kind: .budgetAtRisk(fila.name), budget: resumen, amount: resumen.remaining)
        let c = Commitments(
            pendingPaymentsCount: 0, pendingPaymentsAmount: 0, activeSubscriptionsCount: 0,
            activeSubscriptionsMonthly: 0, activeRecurringCount: 0, activeRecurringMonthly: 0, budgetsAtRisk: [fila],
            budgets: [fila])
        #expect(c.markingApproximate([accion], showsPayments: true, showsSubscriptions: true).first?.isApproximate == true,
                "«Te quedan S/ 40» con 30 dudosos lleva «≈»")
    }

    @Test("Planificación: «Te quedan» se marca contra lo que queda y lo gastado contra lo gastado")
    func planificacion_fila_denominadorPorCifra() {
        // El mismo escenario que el Resumen: límite 1.000, gastado 960, 30 dudosos.
        let marcas = BudgetsViewModel.rowApproximateMarks(limit: 1_000, spent: 960, approximateMagnitude: 30)
        #expect(!marcas.spent, "30 de 960 gastados es el 3,1 %: sin «≈»")
        #expect(marcas.remaining, "30 sobre los 40 que quedan es el 75 %: con «≈», como en el Resumen")
        let pasado = BudgetsViewModel.rowApproximateMarks(limit: 1_000, spent: 1_200, approximateMagnitude: 30)
        #expect(pasado.remaining, "30 sobre los 200 que te pasaste es el 15 %: con «≈»")
        let exacto = BudgetsViewModel.rowApproximateMarks(limit: 1_000, spent: 960, approximateMagnitude: 0)
        #expect(!exacto.spent && !exacto.remaining, "sin nada dudoso, ninguna marca")
    }

    @Test("Resumen: dos presupuestos con el mismo nombre y límite no se prestan la marca")
    func presupuesto_mismoNombreYLimite_noSeConfunden() {
        let exacto = BudgetAtRisk(
            id: presupuesto().persistentModelID, name: "Comida", icon: "x", usagePercent: 90, spent: 450, limit: 500,
            colorHex: nil, currencyCode: "PEN", daysRemaining: 5, periodEnd: nil, spentApproximateMagnitude: 0)
        let dudoso = BudgetAtRisk(
            id: presupuesto().persistentModelID, name: "Comida", icon: "x", usagePercent: 85, spent: 425, limit: 500,
            colorHex: nil, currencyCode: "PEN", daysRemaining: 5, periodEnd: nil, spentApproximateMagnitude: 300)
        let c = Commitments(
            pendingPaymentsCount: 0, pendingPaymentsAmount: 0, activeSubscriptionsCount: 0,
            activeSubscriptionsMonthly: 0, activeRecurringCount: 0, activeRecurringMonthly: 0, budgetsAtRisk: [],
            budgets: [exacto, dudoso])
        let delDudoso = ResumenPresupuesto(dudoso)
        let accion = ResumenAccion(kind: .budgetAtRisk("Comida"), budget: delDudoso, amount: delDudoso.remaining)
        #expect(c.markingApproximate([accion], showsPayments: true, showsSubscriptions: true).first?.isApproximate == true,
                "con el bug: tomaba el primero, el exacto, y salía sin «≈»")
    }

    @Test("Hormiga: la fila de un comercio lleva la misma marca que su parte del total")
    func hormiga_filaDelComercio_marca() throws {
        let aprox = try #require(hormiga(mesConCafes(provisional: true)))
        #expect(aprox.groups.first { $0.label == "Café" }?.isApproximate == true)
        let exacto = try #require(hormiga(mesConCafes(provisional: false)))
        #expect(exacto.groups.first { $0.label == "Café" }?.isApproximate == false)
    }

    @Test("Resumen: el promedio diario conserva la marca que trae; las demás acciones no la inventan")
    func resumen_promedioDiario_seConserva() {
        let c = compromisos([], .exact)
        let sube = ResumenAccion(kind: .spendingUp, amount: 50, percent: 10, isApproximate: true)
        #expect(c.markingApproximate([sube], showsPayments: true, showsSubscriptions: true).first?.isApproximate == true)
    }

    @Test("Planificación: lo gastado de la fila lleva «≈» con la tasa aproximada; con la exacta, no")
    func planificacion_marca() throws {
        let budget = presupuesto()
        let aprox = BudgetsViewModel()
        aprox.calculateBudgetData(budgets: [budget], transactions: gastosDelMes(), accounts: [],
                                  defaultCurrencyCode: "PEN", converter: conversor(.staticFallback))
        #expect(aprox.groupedBudgets.flatMap(\.budgets).first.map { cerca($0.spent, 670) } == true)
        let magnitud = aprox.spentApproximateMagnitudes[budget.persistentModelID] ?? 0
        #expect(cerca(magnitud, 370), "con el bug: la fila no sabía cuánto era dudoso")
        #expect(ApproximateMarkThreshold.marks(approximate: magnitud, total: 670), "lo gastado lleva «≈»")

        let exacto = BudgetsViewModel()
        exacto.calculateBudgetData(budgets: [budget], transactions: gastosDelMes(), accounts: [],
                                   defaultCurrencyCode: "PEN", converter: conversor(.exact))
        #expect(exacto.groupedBudgets.flatMap(\.budgets).first.map { cerca($0.spent, 670) } == true)
        #expect(exacto.spentApproximateMagnitudes.isEmpty)
    }
}
