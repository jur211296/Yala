//
//  MarcasAproximadasL19Tests.swift
//  YalaTests
//
//  Lote L19: la marca «≈» llega a las cifras que no la llevaban, medida con lo suyo, y el saldo del widget cuadra con su
//  gasto. Cada caso trae su control (todo exacto ⇒ sin marca): marcar siempre pasaría la mitad de la suite.
//

import Foundation
import SwiftData
import Testing
@testable import Yala

@MainActor
@Suite("Lote L19 · marcas ≈ y cifras que cuadran", .serialized)
struct MarcasAproximadasL19Tests {

    // MARK: - YAL-67 · «Gasto promedio por día»

    @Test("El promedio por día lleva ≈ cuando una conversión dudosa pesa en él")
    func promedioPorDia_conversionDudosa_marca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let abril = MarcasL19.month(2026, 4)
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 6), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 100, on: MarcasL19.day(2026, 4, 7), category: comida, account: cuenta),
        ]

        let dias = WeekdaySpendingCalculator.calculate(
            transactions: txs, interval: abril, currencyCode: "PEN", converter: MarcasL19.dudoso
        )

        // 400 dudosos de 1.400 en el período: pesan en el promedio, que es la suma de las medias de cada día.
        #expect(dias.weeklyAverageIsApproximate)
        #expect(dias.weeklyAverage > 0)
    }

    @Test("Con las dos conversiones exactas el promedio por día no lleva ≈")
    func promedioPorDia_todoExacto_noMarca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 6), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 100, on: MarcasL19.day(2026, 4, 7), category: comida, account: cuenta),
        ]

        let dias = WeekdaySpendingCalculator.calculate(
            transactions: txs, interval: MarcasL19.month(2026, 4), currencyCode: "PEN", converter: MarcasL19.exacto
        )

        #expect(!dias.weeklyAverageIsApproximate)
    }

    @Test("En un período corto, el total del gasto por día lleva la ≈ de lo que suma; exacto, no")
    func gastoPorDia_periodoCorto_totalConSuMarca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        // Doce días: menos de cuatro semanas, así que Estadísticas pinta lo gastado en esos días, no la semana tipo.
        let start = MarcasL19.day(2026, 4, 1, hour: 0)
        let end = MarcasL19.calendar.date(byAdding: DateComponents(day: 12, second: -1), to: start) ?? start
        let doceDias = DateInterval(start: start, end: end)
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 3), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 100, on: MarcasL19.day(2026, 4, 7), category: comida, account: cuenta),
        ]

        let dudoso = WeekdaySpendingCalculator.calculate(
            transactions: txs, interval: doceDias, currencyCode: "PEN", converter: MarcasL19.dudoso
        )
        let exacto = WeekdaySpendingCalculator.calculate(
            transactions: txs, interval: doceDias, currencyCode: "PEN", converter: MarcasL19.exacto
        )

        #expect(WeekdayDataSufficiency.shortPeriodDays(dudoso) != nil, "premisa: es un período corto")
        #expect(WeekdayDataSufficiency.periodTotal(dudoso) == 1_400)
        #expect(WeekdayDataSufficiency.periodTotalIsApproximate(dudoso))
        #expect(!WeekdayDataSufficiency.periodTotalIsApproximate(exacto))
    }

    // MARK: - YAL-69 · filas del desglose de categorías

    @Test("Una categoría exacta no hereda la ≈ del total; la dudosa sí la lleva")
    func desgloseCategorias_cadaFilaConSuMarca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let viajes = makeTestCategory(context: context, name: "Viajes")
        let abril = MarcasL19.month(2026, 4)
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 10), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 50, on: MarcasL19.day(2026, 4, 12), category: viajes, account: cuenta),
        ]

        let filas = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: txs, interval: abril, currencyCode: "PEN", converter: MarcasL19.dudoso
        )
        let total = filas.reduce(0) { $0 + $1.amount }
        let dudoso = filas.filter(\.isApproximate).reduce(0) { $0 + $1.amount }

        // Premisa: el total del desglose SÍ marca (200 de 1.200).
        #expect(ApproximateMarkThreshold.marks(approximate: 200, total: total))
        #expect(dudoso == 200)
        #expect(filas.first { $0.category?.name == "Comida" }?.isApproximate == false)
        #expect(filas.first { $0.category?.name == "Viajes" }?.isApproximate == true)
    }

    @Test("Con una devolución, la fila se mide contra lo que enseña (el neto), no contra lo que se movió")
    func desgloseCategorias_conDevolucion_midenContraLoMostrado() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let abril = MarcasL19.month(2026, 4)
        // 1.000 gastados, 950 devueltos (importe positivo en una categoría de gasto) y 10 USD dudosos = 40: la fila
        // enseña 90, de los que 40 son dudosos (44 %). Contra lo movido (1.990) serían el 2 % y no marcaría.
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 10), category: comida, account: cuenta),
            MarcasL19.gastoEnSoles(context, -950, on: MarcasL19.day(2026, 4, 11), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 10, on: MarcasL19.day(2026, 4, 12), category: comida, account: cuenta),
        ]

        let dudoso = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: txs, interval: abril, currencyCode: "PEN", converter: MarcasL19.dudoso
        )
        let exacto = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: txs, interval: abril, currencyCode: "PEN", converter: MarcasL19.exacto
        )

        let fila = try #require(dudoso.first { $0.category?.name == "Comida" })
        #expect(fila.amount == 90, "premisa: la fila enseña el neto")
        #expect(fila.isApproximate)
        #expect(exacto.first { $0.category?.name == "Comida" }?.isApproximate == false)
    }

    @Test("Un día con ingreso y gasto marca su neto pequeño contra el neto, no contra lo que se movió")
    func flujoPorDia_netoPequeno_seMideContraElNeto() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        let abril = MarcasL19.month(2026, 4)
        // Ingreso 1.000, gasto 900 y 10 USD dudosos (40) el mismo día: neto 60, con 40 dudosos (67 %). Contra lo movido
        // (1.940) serían el 2 % y el neto saldría sin marca.
        let txs = [
            MarcasL19.gastoEnSoles(context, -1_000, on: MarcasL19.day(2026, 4, 15, hour: 9), category: sueldo, account: cuenta),
            MarcasL19.gastoEnSoles(context, 900, on: MarcasL19.day(2026, 4, 15, hour: 10), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 10, on: MarcasL19.day(2026, 4, 15, hour: 11), category: comida, account: cuenta),
        ]

        func dia15(_ converter: MockCurrencyConverter) -> CashFlowData? {
            CashFlowCalculator.calculateCashFlow(
                transactions: txs, interval: abril, grouping: .day, currencyCode: "PEN", converter: converter
            ).chartData.first { Calendar.current.isDate($0.date, inSameDayAs: MarcasL19.day(2026, 4, 15)) }
        }

        let dudoso = try #require(dia15(MarcasL19.dudoso))
        #expect(dudoso.net == 60, "premisa: el día enseña un neto pequeño")
        #expect(dudoso.netIsApproximate)
        #expect(dia15(MarcasL19.exacto)?.netIsApproximate == false)
    }

    @Test("Widget: las filas de categoría llevan su propia marca, no la del gasto del período")
    func widgetCategorias_cadaFilaConSuMarca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let viajes = makeTestCategory(context: context, name: "Viajes")
        let abril = MarcasL19.month(2026, 4)
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 10), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 50, on: MarcasL19.day(2026, 4, 12), category: viajes, account: cuenta),
        ]

        let foto = WidgetDataCache.buildPeriodSummary(
            transactions: txs, periodStart: abril.start, periodEnd: abril.end,
            currencyCode: "PEN", converter: MarcasL19.dudoso
        )

        #expect(foto.expenseIsApproximate == true, "premisa: el gasto del período marca")
        // `Bool?` en la foto: comparar contra true/false distingue «no marca» de «el campo no viajó».
        #expect(foto.topCategories.first { $0.name == "Comida" }?.isApproximate == false)
        #expect(foto.topCategories.first { $0.name == "Viajes" }?.isApproximate == true)
    }

    // MARK: - YAL-70 · el día del flujo de caja

    @Test("Un día exacto dentro de un mes marcado no lleva ≈; el día dudoso sí")
    func flujoPorDia_cadaBucketConSuMarca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let abril = MarcasL19.month(2026, 4)
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 10), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 50, on: MarcasL19.day(2026, 4, 12), category: comida, account: cuenta),
        ]

        let flujo = CashFlowCalculator.calculateCashFlow(
            transactions: txs, interval: abril, grouping: .day, currencyCode: "PEN", converter: MarcasL19.dudoso
        )
        let dia10 = flujo.chartData.first { Calendar.current.isDate($0.date, inSameDayAs: MarcasL19.day(2026, 4, 10)) }
        let dia12 = flujo.chartData.first { Calendar.current.isDate($0.date, inSameDayAs: MarcasL19.day(2026, 4, 12)) }

        #expect(flujo.expenseAmountsAreApproximate, "premisa: el mes marca")
        #expect(dia10?.expense == 1_000)
        #expect(dia10?.expenseIsApproximate == false)
        #expect(dia10?.netIsApproximate == false)
        #expect(dia12?.expenseIsApproximate == true)
        #expect(dia12?.netIsApproximate == true)
    }

    @Test("Al agrupar días en barras, la marca se vuelve a medir con lo que suma cada barra")
    func flujoAgrupado_conservaLaMagnitudDudosa() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let abril = MarcasL19.month(2026, 4)
        let txs = [
            MarcasL19.gastoEnSoles(context, 1_000, on: MarcasL19.day(2026, 4, 20), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 50, on: MarcasL19.day(2026, 4, 7), category: comida, account: cuenta),
        ]
        let flujo = CashFlowCalculator.calculateCashFlow(
            transactions: txs, interval: abril, grouping: .day, currencyCode: "PEN", converter: MarcasL19.dudoso
        )

        let barras = CashFlowSmallBinner.bin(chartData: flujo.chartData, interval: abril, firstWeekday: 2).bins
        let conDolares = barras.first { $0.expense == 200 }
        let conSoles = barras.first { $0.expense == 1_000 }

        #expect(conDolares?.expenseApproximateMagnitude == 200)
        #expect(conDolares?.expenseIsApproximate == true)
        #expect(conSoles?.expenseIsApproximate == false)
    }

    // MARK: - YAL-71 · el importe del período anterior

    @Test("El importe anterior lleva la marca de SU período, no la del actual")
    func importeAnterior_viajaConSuSenal() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let now = MarcasL19.day(2026, 5, 20)
        let mayo = MarcasL19.month(2026, 5)
        // Abril (el anterior) con un gasto dudoso; mayo (el actual) solo exacto.
        let txs = [
            MarcasL19.gastoEnSoles(context, 300, on: MarcasL19.day(2026, 4, 5), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 50, on: MarcasL19.day(2026, 4, 12), category: comida, account: cuenta),
            MarcasL19.gastoEnSoles(context, 400, on: MarcasL19.day(2026, 5, 6), category: comida, account: cuenta),
        ]

        let analisis = AccountAnalysisBuilder.build(
            transactions: txs, entries: [], series: [], period: .thisMonth, customRange: nil,
            interval: mayo, currencyCode: "PEN", isExpensesOnlyMode: true,
            now: now, calendar: MarcasL19.calendar, converter: MarcasL19.dudoso
        )

        #expect(analisis.previousCashFlowAmount == 500, "premisa: el anterior suma los dos gastos de abril")
        #expect(!analisis.cashFlow.expenseAmountsAreApproximate, "premisa: el actual es exacto")
        #expect(analisis.previousCashFlowIsApproximate)
    }

    @Test("Con el período anterior exacto, su importe no lleva ≈ aunque el actual la lleve")
    func importeAnterior_exacto_noMarca() throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let comida = makeTestCategory(context: context, name: "Comida")
        let now = MarcasL19.day(2026, 5, 20)
        let mayo = MarcasL19.month(2026, 5)
        let txs = [
            MarcasL19.gastoEnSoles(context, 300, on: MarcasL19.day(2026, 4, 5), category: comida, account: cuenta),
            MarcasL19.gastoEnDolares(context, 50, on: MarcasL19.day(2026, 5, 6), category: comida, account: cuenta),
        ]

        let analisis = AccountAnalysisBuilder.build(
            transactions: txs, entries: [], series: [], period: .thisMonth, customRange: nil,
            interval: mayo, currencyCode: "PEN", isExpensesOnlyMode: true,
            now: now, calendar: MarcasL19.calendar, converter: MarcasL19.dudoso
        )

        #expect(analisis.cashFlow.expenseAmountsAreApproximate, "premisa: el actual marca")
        #expect(analisis.previousCashFlowAmount == 300)
        #expect(!analisis.previousCashFlowIsApproximate)
    }

    @Test("La marca del resumen sigue a la métrica que se pinta")
    func resumen_marcaSegunLaMetrica() {
        let resumen = CashFlowSummary(
            totalIncome: 1_000, totalExpense: 400, netFlow: 600, chartData: [], currencyCode: "PEN",
            incomeAmountsAreApproximate: false, expenseAmountsAreApproximate: true, amountsAreApproximate: false
        )
        #expect(resumen.isApproximate(showing: .expense))
        #expect(!resumen.isApproximate(showing: .income))
        #expect(!resumen.isApproximate(showing: .balance))
        #expect(!resumen.isApproximate(showing: nil))
    }

    // MARK: - YAL-84 · saldo del período del widget y su gasto

    @Test("Widget: con un gasto de grupo con pata de préstamo, el saldo del período cuadra con el gasto")
    func widgetSaldo_gastoDeGrupo_cuadraConElGasto() throws {
        let context = try makeTestContext()
        let diaria = makeTestAccount(context: context, name: "Diaria", currencyCode: "PEN")
        let grupos = makeTestAccount(context: context, name: "Grupos", currencyCode: "PEN")
        grupos.isSystemAccount = true
        let comida = makeTestCategory(context: context, name: "Comida")
        let prestamo = makeTestCategory(context: context, name: "Préstamo a grupos", isIncome: true)
        let fecha = MarcasL19.day(2026, 4, 10)
        let eid = UUID().uuidString

        // Pagué 1.000 por el grupo y presté 900: mi parte son 100.
        let real = MarcasL19.gastoEnSoles(context, 1_000, on: fecha, category: comida, account: diaria)
        real.splitExpenseID = eid
        let lent = TransactionItem(
            date: fecha, amount: 900, currencyCode: "PEN", note: "",
            category: prestamo, account: grupos, tags: [],
            amountInPreferredCurrency: 900, preferredCurrencyCode: "PEN",
            isExchangeRateProvisional: false
        )
        lent.splitExpenseID = eid
        context.insert(lent)
        try context.save()

        let abril = MarcasL19.month(2026, 4)
        let foto = WidgetDataCache.buildPeriodSummary(
            transactions: [real, lent], periodStart: abril.start, periodEnd: abril.end, currencyCode: "PEN",
            allTransactionsForBalance: [real, lent],
            adjustment: GroupBridgeStatsAdjustment.build(from: [real, lent]),
            converter: MarcasL19.exacto
        )

        #expect(foto.totalExpense == 100, "el gasto cuenta mi parte")
        #expect(foto.totalIncome == 0, "la pata de préstamo no es un ingreso")
        // El saldo es el de las cuentas (paridad con la curva y el saldo vivo): las dos patas, sin el ajuste. Movió
        // −1.000 en Diaria y +900 en Grupos, así que bajó lo mismo que el gasto.
        #expect(foto.periodBalance == -100)
        #expect(foto.periodBalance == foto.netCashFlow)
    }
}
