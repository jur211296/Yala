//
//  PresupuestoRestaDevolucionesTests.swift
//  YalaTests
//
//  Lo gastado de un presupuesto resta las devoluciones (YAL-915, 31-dic-2026). Un importe positivo en una categoría de gasto
//  es una devolución: Registros, el Panel y Estadísticas ya lo restaban, y el presupuesto lo sumaba por valor absoluto
//  (276 de otros gastos + 100 gastados + 85 devueltos decía 461; son 291).
//
//  Recorre todo lo que sale de esa suma: la fila del Panel y la de Planificación, el widget de inicio, las alertas, el
//  desglose, los registros, la gráfica por día y lo que alimenta la propuesta de límite, la predicción y la historia.
//  Gemelos: `webapp/test/devoluciones-e-presupuesto/` y `mcp/test/devoluciones-e-presupuesto/`.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Presupuestos · las devoluciones restan", .serialized)
struct PresupuestoRestaDevolucionesTests {

    private struct AlTriple: CurrencyConverting {
        var quality: RateQuality = .exact
        func factor(_ from: String, _ to: String) -> Decimal { from == to ? 1 : 3 }
        func convert(_ amount: Decimal, from: String, to: String, on date: Date) -> Decimal { amount * factor(from, to) }
        func convertWithLatestRate(_ amount: Decimal, from: String, to: String) -> Decimal { amount * factor(from, to) }
        func convertChecked(_ amount: Decimal, from: String, to: String, on date: Date)
            -> (amount: Decimal, quality: RateQuality) { (amount * factor(from, to), quality) }
        func convertCheckedWithLatestRate(_ amount: Decimal, from: String, to: String)
            -> (amount: Decimal, quality: RateQuality) { (amount * factor(from, to), quality) }
    }

    @MainActor
    private final class Escenario {
        let context: ModelContext
        let cuenta: Account
        let transporte: Yala.Category
        let comida: Yala.Category
        let bus: Subcategory
        let cenas: Subcategory
        let presupuesto = Budget(currencyCode: "PEN", limitAmount: 1_000, name: "Mes", periodType: "monthly", isFavorite: true)
        var filas: [TransactionItem] = []

        init() throws {
            context = try makeTestContext()
            cuenta = Account(name: "BCP", currencyCode: "PEN", colorHex: "#111111", iconName: "banknote", type: "checking")
            transporte = Yala.Category(name: "Transporte", colorHex: "#0000FF", isIncome: false)
            comida = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
            context.insert(cuenta)
            context.insert(transporte)
            context.insert(comida)
            bus = Subcategory(name: "Bus", category: transporte)
            cenas = Subcategory(name: "Cenas", category: comida)
            context.insert(bus)
            context.insert(cenas)
            context.insert(presupuesto)
        }

        @discardableResult
        func tx(_ importe: Double, _ sub: Subcategory, _ fecha: Date = aMomentAgoToday(), divisa: String = "PEN",
                cuenta otra: Account? = nil, gastoDeGrupo: String? = nil) -> TransactionItem {
            let fila = TransactionItem(
                date: fecha, amount: importe, currencyCode: divisa, category: sub.safeCategory, subcategory: sub,
                account: otra ?? cuenta, amountInPreferredCurrency: importe, preferredCurrencyCode: "PEN")
            fila.splitExpenseID = gastoDeGrupo
            context.insert(fila)
            filas.append(fila)
            return fila
        }

        /// El caso del encargo.
        func delEncargo(_ fecha: Date = aMomentAgoToday()) {
            tx(-276, bus, fecha)
            tx(-100, cenas, fecha)
            tx(85, cenas, fecha)
        }

        func gastado(_ ajuste: GroupBridgeStatsAdjustment = .none, converter: CurrencyConverting? = nil)
            -> (spent: Double, approximateMagnitude: Double) {
            BudgetsViewModel.calculateSpendingChecked(
                budget: presupuesto, transactions: filas,
                interval: DateInterval(start: .distantPast, end: .distantFuture), adjustment: ajuste, converter: converter)
        }
    }

    private static let calendario = userConfiguredCalendar()

    /// El primer instante del mes de hace `atras` meses. Relativo a hoy: `loadData` solo carga del último año.
    private static func mes(_ atras: Int) -> Date {
        let este = calendario.dateInterval(of: .month, for: .now)?.start ?? .now
        return calendario.date(byAdding: .month, value: -atras, to: este) ?? este
    }

    private static func dia(_ atras: Int, _ dia: Int) -> Date {
        calendario.date(byAdding: DateComponents(day: dia - 1, hour: 12), to: mes(atras)) ?? mes(atras)
    }

    // MARK: - La cifra

    @Test("276 + 100 − 85 son 291 en el Panel, Planificación, el widget y las alertas")
    func elCasoDelEncargoEnTodasLasPantallas() throws {
        let e = try Escenario()
        e.delEncargo()

        let panel = PanelViewModel()
        panel.calculateBudgetsWidget(budgets: [e.presupuesto], transactions: e.filas, defaultCurrencyCode: "PEN")
        #expect(panel.budgetsWidget.topBudgetSummaries.first?.spent == 291)

        let planificacion = BudgetsViewModel()
        planificacion.calculateBudgetData(
            budgets: [e.presupuesto], transactions: e.filas, accounts: [], defaultCurrencyCode: "PEN")
        let fila = try #require(planificacion.groupedBudgets.flatMap(\.budgets).first)
        #expect(fila.spent == 291)
        #expect(abs(fila.percentage - 29.1) < 0.001)

        #expect(WidgetDataCache.calculateBudgetSpent(budget: e.presupuesto, transactions: e.filas).spent == 291)

        let periodo = BudgetAlertService.shared.getCurrentPeriodInterval(for: e.presupuesto)
        #expect(BudgetsViewModel.calculateSpendingChecked(
            budget: e.presupuesto, transactions: e.filas, interval: periodo).spent == 291)
    }

    @Test("100 gastados y 85 devueltos cuentan 15")
    func cienMenosOchentaYCinco() throws {
        let e = try Escenario()
        e.tx(-100, e.cenas)
        e.tx(85, e.cenas)
        #expect(e.gastado().spent == 15)
    }

    @Test("Si devolvieron más de lo gastado, sale negativo y no vuelve a sumar")
    func devolvieronMasDeLoGastado() throws {
        let e = try Escenario()
        e.tx(-100, e.cenas)
        e.tx(130, e.cenas)
        #expect(e.gastado().spent == -30)
        #expect(BudgetsViewModel.combinedBreakdown(
            budget: e.presupuesto, transactions: e.filas, interval: DateInterval(start: .distantPast, end: .distantFuture)
        ).parentCategories.map(\.amount) == [-30])
        // Devuelto entero es 0, no «-0».
        #expect(BudgetsViewModel.spentContribution(0).sign == .plus)
    }

    @Test("Sin devoluciones, la cifra es la suma de siempre")
    func sinDevolucionesNadaCambia() throws {
        let e = try Escenario()
        e.tx(-276, e.bus)
        e.tx(-100, e.cenas)
        #expect(e.gastado().spent == 376)
    }

    // MARK: - Otra divisa y grupos

    @Test("En otra divisa resta lo convertido, y lo dudoso se suma en magnitud")
    func otraDivisa() throws {
        let e = try Escenario()
        e.tx(-100, e.cenas)
        e.tx(10, e.cenas, divisa: "USD")
        #expect(e.gastado(converter: AlTriple()).spent == 70)

        e.tx(-10, e.cenas, divisa: "USD")
        let dudoso = e.gastado(converter: AlTriple(quality: .staticFallback))
        #expect(dudoso.spent == 100)
        #expect(dudoso.approximateMagnitude == 60, "Una devolución dudosa no compensa la duda de un gasto")
    }

    @Test("De un gasto de grupo cuenta tu parte, y lo que te devuelven resta de ella")
    func gastoDeGrupo() throws {
        let e = try Escenario()
        let id = UUID().uuidString
        let grupos = makeTestAccount(context: e.context, name: "Grupos")
        grupos.isSystemAccount = true
        let deSistema = makeTestCategory(context: e.context, name: "SistemaGrupos", isIncome: true)
        let prestamo = makeTestSubcategory(context: e.context, name: "loanToGroups", category: deSistema)
        prestamo.isSystem = true
        e.tx(-300, e.cenas, gastoDeGrupo: id)
        e.tx(200, prestamo, cuenta: grupos, gastoDeGrupo: id)
        try e.context.save()
        #expect(e.gastado(GroupBridgeStatsAdjustment.build(from: e.filas)).spent == 100, "Como antes: la pata del préstamo no entra")

        e.tx(85, e.cenas)
        try e.context.save()
        #expect(e.gastado(GroupBridgeStatsAdjustment.build(from: e.filas)).spent == 15)
    }

    // MARK: - Lo que se ve dentro del presupuesto

    @Test("El desglose y los registros suman lo gastado, y la gráfica baja el día de la devolución")
    func elDetalleCuadra() throws {
        let e = try Escenario()
        e.tx(-276, e.bus, Self.dia(1, 3))
        e.tx(-100, e.cenas, Self.dia(1, 5))
        e.tx(85, e.cenas, Self.dia(1, 8))
        let periodo = BudgetPeriodInterval.month(startingAt: Self.mes(1), calendar: Self.calendario)

        let desglose = BudgetsViewModel.combinedBreakdown(budget: e.presupuesto, transactions: e.filas, interval: periodo)
        #expect(desglose.parentCategories.map(\.name) == ["Transporte", "Comida"])
        #expect(desglose.parentCategories.map(\.amount) == [276, 15])
        #expect(desglose.subcategories.map(\.amount) == [276, 15])

        let registros = RegistrosQueCuentan.calcular(budget: e.presupuesto, transactions: e.filas, interval: periodo)
        #expect(registros.map(\.importe) == [-85, 100, 276])
        #expect(registros.allSatisfy { $0.original == nil }, "Misma divisa y mismo importe: no hay original que enseñar")

        try e.context.save()
        let vm = BudgetsViewModel()
        vm.setContext(e.context)
        let curva = vm.getDailyCumulativeSpending(budget: e.presupuesto, in: periodo).map(\.cumulative)
        #expect(curva.last == 291)
        #expect(curva.max() == 376)
    }

    // MARK: - Lo que se propone a partir de lo gastado

    @Test("La historia, la propuesta de límite y la predicción parten de lo que de verdad se gastó")
    func lasPropuestas() throws {
        let e = try Escenario()
        for mes in [3, 2, 1] {
            e.tx(-500, e.bus, Self.dia(mes, 1))
            e.tx(-400, e.cenas, Self.dia(mes, 10))
            e.tx(300, e.cenas, Self.dia(mes, 12))
        }
        let ahora = Self.dia(0, 15)

        let historia = HistoriaDelPresupuesto.meses(
            de: e.presupuesto, transacciones: e.filas, now: ahora, calendar: Self.calendario)
        #expect(historia.map(\.total) == [600, 600, 600])

        let esteMes = BudgetPeriodInterval.month(startingAt: Self.mes(0), calendar: Self.calendario)
        let deLimite = LimiteDelPresupuestoEntrada.mesesDeGasto(
            budget: e.presupuesto, historia: e.filas, mes: esteMes, primerMes: Self.mes(3), adjustment: .none,
            converter: nil, calendar: Self.calendario)
        #expect(deLimite.map(\.total) == [600, 600, 600])

        let ventana = try #require(PrediccionGastoEntrada.ventanaDePresupuesto(now: ahora, calendar: Self.calendario))
        let movimientos = PrediccionGastoEntrada.movimientos(
            de: e.presupuesto, en: e.filas, intervalo: ventana, adjustment: .none, calendar: Self.calendario)
        #expect(movimientos.reduce(0) { $0 + $1.importe } == 1_800)
    }

    /// Una suma nueva de lo gastado que vuelva al valor absoluto cuenta la devolución al revés.
    @Test("Nadie toma el valor absoluto de lo que cuenta en un presupuesto")
    func sinValorAbsoluto() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yala")
        let ficheros = try #require(FileManager.default.enumerator(at: raiz, includingPropertiesForKeys: nil))
        var mirados = 0
        for caso in ficheros {
            guard let url = caso as? URL, url.pathExtension == "swift" else { continue }
            let codigo = try String(contentsOf: url, encoding: .utf8)
            guard codigo.contains("budgetAmount(") || codigo.contains("budgetAmountChecked(")
                    || codigo.contains("spentContribution(") else { continue }
            mirados += 1
            #expect(!codigo.contains("abs(budgetAmount("), "\(url.lastPathComponent)")
            #expect(!codigo.contains("abs(BudgetsViewModel.budgetAmount("), "\(url.lastPathComponent)")
            #expect(!codigo.contains("+= abs("), "\(url.lastPathComponent)")
            #expect(!codigo.contains("= abs(checked.value)"), "\(url.lastPathComponent)")
            #expect(!codigo.contains("= abs(resuelto.value)"), "\(url.lastPathComponent)")
        }
        #expect(mirados >= 5, "Control: el barrido encuentra los que suman en un presupuesto")
    }

    // MARK: - Una compra aislada y su devolución

    private func mesDeGasto(_ n: Int, _ gastos: [(Double, String, Double)]) throws -> LimiteDelPresupuesto.MesDeGasto {
        let inicio = try #require(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: n, day: 1)))
        return .init(mes: inicio, total: gastos.reduce(0) { $0 + $1.0 },
                     gastos: gastos.map { .init(importe: $0.0, grupo: $0.1, aproximado: $0.2) })
    }

    /// Los mismos casos que `webapp/test/devoluciones-e-presupuesto/aislados-devueltos.test.ts`.
    @Test func limiteSegunGasto_quitaElAisladoConSuDevolucion() throws {
        let devuelta = [try mesDeGasto(11, [(600, "c", 0), (3_000, "tv", 0), (-3_000, "tv", 0)]),
                        try mesDeGasto(10, [(600, "c", 0)]), try mesDeGasto(9, [(400, "c", 0)])]
        #expect(LimiteDelPresupuesto.gastoTipico(devuelta)?.valor == 600)

        let deOtroGrupo = [try mesDeGasto(11, [(600, "c", 0), (3_000, "tv", 0), (-500, "c", 0)]),
                           try mesDeGasto(10, [(600, "c", 0)]), try mesDeGasto(9, [(400, "c", 0)])]
        #expect(LimiteDelPresupuesto.gastoTipico(deOtroGrupo)?.valor == 400)

        let dudoso = [try mesDeGasto(11, [(100, "c", 100)]), try mesDeGasto(10, [(100, "c", 100)]),
                      try mesDeGasto(9, [(-500, "c", 500)])]
        #expect(LimiteDelPresupuesto.gastoTipico(dudoso)?.valor == 100)
        #expect(LimiteDelPresupuesto.gastoTipico(dudoso)?.aproximado == 100, "Sin «≈», un límite dudoso parecería exacto.")
    }

    @Test func prediccion_elAisladoYSuDevolucion_noCambianElCierre() throws {
        let calendar = PrediccionGastoTests.calendar
        var historia: [FlujoMotorMes.Movimiento] = []
        for mes in 8...11 {
            for dia in 1...30 { historia.append(PrediccionGastoTests.movimiento(PrediccionGastoTests.date(2026, mes, dia), 30)) }
        }
        func cierre(_ extra: [FlujoMotorMes.Movimiento]) throws -> Double {
            try #require(PrediccionGasto.predecir(
                gastado: 400, historia: historia + extra, primerMes: PrediccionGastoTests.mes(2026, 8),
                hoy: PrediccionGastoTests.hoy, calendar: calendar).prediccion).cierre
        }
        let conDevolucion = try cierre([PrediccionGastoTests.movimiento(PrediccionGastoTests.date(2026, 10, 5), 6_000),
                                        PrediccionGastoTests.movimiento(PrediccionGastoTests.date(2026, 10, 28), -6_000)])
        #expect(abs(conDevolucion - (try cierre([]))) < 0.001)
    }
}
