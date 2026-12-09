//
//  FlujoEntradaPorTramosTests.swift
//  YalaTests / Rendimiento231b7
//
//  Tirones 2.3.1 · 7, traba 1: entrar en Flujo de caja congelaba ~900 ms el iPhone 14 con 3.100 registros. La proyección
//  de la entrada se calcula ahora por tramos que ceden el hilo (`CashFlowPlanViewModel.recalcularPorTramos`), y los
//  movimientos de la historia, lo más caro, llegan ya hechos al calculador (`movimientosCalculados`, `historiaCalculada`).
//  Estos casos fijan que las cifras no cambian, que un cálculo cortado o pisado no publica nada y el cableado.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · 7 · Flujo de caja por tramos", .serialized)
@MainActor
struct FlujoEntradaPorTramosTests {

    /// Hoy, un instante antes (`aMomentAgoToday`): el ViewModel lee el reloj, y con una fecha fija los meses que proyecta
    /// acabarían sin movimientos del escenario y las comparaciones darían igual con el bug dentro (revisor, ronda 1).
    private static let ahora = aMomentAgoToday()
    private static let calendario = Calendar(identifier: .gregorian)
    private static let conversor = MockCurrencyConverter(fixedRate: 3.5)

    private struct Escenario {
        let context: ModelContext
        let plan: CashFlowPlan
        let transactions: [TransactionItem]
        let accounts: [Account]
        let categories: [YalaCategory]
    }

    /// Dos cuentas (una fuera del saldo, para que lo real y la historia difieran), dos divisas, ingresos y gastos durante
    /// ocho meses, y un plan con una línea de ingreso por promedio y otra de gasto manual.
    private func escenario() throws -> Escenario {
        let context = try makeTestContext()
        let soles = makeTestAccount(context: context, name: "Soles", currencyCode: "PEN")
        let oculta = makeTestAccount(context: context, name: "Oculta", currencyCode: "USD")
        oculta.excludeFromStatistics = true
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)

        var transactions: [TransactionItem] = []
        for i in 0..<60 {
            let fecha = Self.calendario.date(byAdding: .day, value: -i * 4, to: Self.ahora) ?? Self.ahora
            let ingreso = i % 7 == 0
            let cuenta = i % 3 == 0 ? oculta : soles
            let tx = TransactionItem(
                date: fecha, amount: ingreso ? 2_000 + Double(i) : -(10 + Double(i * 3)),
                currencyCode: cuenta.currencyCode, note: i % 2 == 0 ? "Tambo \(i % 5)" : "",
                category: ingreso ? sueldo : comida, account: cuenta, tags: []
            )
            context.insert(tx)
            transactions.append(tx)
        }
        let plan = CashFlowPlan(name: "", startingBalance: 1_000)
        context.insert(plan)
        let lineaSueldo = CashFlowLine(name: "Sueldo", isIncome: true, sortOrder: 0, category: sueldo)
        let lineaComida = CashFlowLine(name: "Comida", sortOrder: 1, estimationMethod: .manual, manualAmount: 300,
                                       category: comida)
        for linea in [lineaSueldo, lineaComida] {
            context.insert(linea)
            linea.plan = plan
        }
        try context.save()
        return Escenario(context: context, plan: plan, transactions: transactions,
                         accounts: [soles, oculta], categories: [comida, sueldo])
    }

    /// Lo que se ve de cada mes: si dos proyecciones dan esto igual, la pantalla enseña los mismos números.
    private func cifras(_ projection: CashFlowProjection?) -> [String] {
        (projection?.months ?? []).map { mes in
            let lineas = (mes.incomeLines + mes.expenseLines)
                .map { "\($0.name):\($0.plannedAmount):\($0.realAmount ?? -1)" }.joined(separator: ",")
            let otros = [mes.otherExpenses, mes.otherIncome]
                .map { "\($0?.plannedAmount ?? -1):\($0?.realAmount ?? -1)" }.joined(separator: ",")
            return "\(mes.monthKey)|\(mes.totalIncome)|\(mes.totalExpense)|\(mes.netFlow)|"
                + "\(mes.accumulatedBalance ?? -1)|\(lineas)|\(otros)"
        }
    }

    private func firma(_ e: Escenario, planRevision: Int = 0) -> FlujoRecalculoFirma {
        FlujoRecalculoFirma(
            planRevision: planRevision, dataVersion: 0, storeSaves: StoreSaveCounter.shared.count,
            transacciones: e.transactions.count, pagosProgramados: 0, cuentas: e.accounts.count,
            categorias: e.categories.count, currencyCode: "PEN", includeGroups: true,
            dia: Self.calendario.startOfDay(for: Self.ahora)
        )
    }

    // MARK: - El calculador

    private func calcular(
        _ e: Escenario,
        movimientos: (movimientos: [FlujoMotorMes.Movimiento], aproximado: Bool)? = nil,
        historia: [FlujoMotorMes.Movimiento]? = nil,
        pasarNil: Bool = false
    ) -> CashFlowProjection {
        let alcance = FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: e.accounts, transactions: e.transactions, includeGroups: true
        )
        let reales = alcance?.transactions ?? e.transactions
        if pasarNil || movimientos != nil || historia != nil {
            return CashFlowProjectionCalculator.calculate(
                plan: e.plan, lines: e.plan.lines ?? [], transactions: reales, allExpenseCategories: [],
                scheduledPayments: [], monthsBack: 3, monthsAhead: 3, currencyCode: "PEN", converter: Self.conversor,
                historyTransactions: e.transactions, movimientosCalculados: movimientos, historiaCalculada: historia,
                now: Self.ahora, calendar: Self.calendario
            )
        }
        return CashFlowProjectionCalculator.calculate(
            plan: e.plan, lines: e.plan.lines ?? [], transactions: reales, allExpenseCategories: [],
            scheduledPayments: [], monthsBack: 3, monthsAhead: 3, currencyCode: "PEN", converter: Self.conversor,
            historyTransactions: e.transactions, now: Self.ahora, calendar: Self.calendario
        )
    }

    @Test("Sin lo precalculado (nil), el calculador da lo mismo que antes")
    func calculadorConNil_daLoDeSiempre() throws {
        let e = try escenario()
        let deSiempre = cifras(calcular(e))
        #expect(!deSiempre.isEmpty)
        #expect(deSiempre.contains { !$0.contains("|0.0|0.0|") }, "el escenario tiene meses con movimientos")
        #expect(cifras(calcular(e, pasarNil: true)) == deSiempre)
    }

    @Test("Con los movimientos y la historia ya calculados, el calculador da lo mismo")
    func calculadorConPrecalculados_daLoMismo() throws {
        let e = try escenario()
        let alcance = try #require(FlujoMotorMesEntrada.alcanceDelSaldo(
            accounts: e.accounts, transactions: e.transactions, includeGroups: true
        ))
        #expect(alcance.transactions.count < e.transactions.count, "lo real y la historia difieren")
        let manana = LiveBalanceCalculator.TodayCutoff(asOf: Self.ahora, calendar: Self.calendario).startOfTomorrow
        let movimientos = FlujoMotorMesEntrada.movimientos(
            alcance.transactions, currencyCode: "PEN", adjustment: .none, converter: Self.conversor,
            startOfTomorrow: manana, calendar: Self.calendario
        )
        let historia = FlujoMotorMesEntrada.movimientos(
            e.transactions, currencyCode: "PEN", adjustment: .none, converter: Self.conversor,
            startOfTomorrow: manana, calendar: Self.calendario
        ).movimientos
        #expect(cifras(calcular(e, movimientos: movimientos, historia: historia)) == cifras(calcular(e)))
        // Control: los precalculados se usan de verdad (una historia vacía cambia los promedios del sueldo).
        #expect(cifras(calcular(e, movimientos: movimientos, historia: [])) != cifras(calcular(e)))
    }

    @Test("Los movimientos por tramos son los mismos y en el mismo orden que de una vez")
    func movimientosPorTramos_igualQueDeUnaVez() async throws {
        let e = try escenario()
        let manana = LiveBalanceCalculator.TodayCutoff(asOf: Self.ahora, calendar: Self.calendario).startOfTomorrow
        let deUnaVez = FlujoMotorMesEntrada.movimientos(
            e.transactions, currencyCode: "PEN", adjustment: .none, converter: Self.conversor,
            startOfTomorrow: manana, calendar: Self.calendario
        )
        let cesion = CesionDelHilo(limite: .zero, sigue: { true })
        let porTramos = try await CashFlowPlanViewModel.movimientosPorTramos(
            e.transactions, currencyCode: "PEN", adjustment: .none, converter: Self.conversor,
            startOfTomorrow: manana, calendar: Self.calendario, cesion: cesion, tamano: 7
        )
        func huella(_ m: FlujoMotorMes.Movimiento) -> String {
            "\(m.mes.timeIntervalSince1970)|\(m.importe)|\(m.esIngreso)|\(String(describing: m.categoriaID))|\(m.esFechado)|\(m.dia)|\(m.nota ?? "")"
        }
        #expect(porTramos.movimientos.map(huella) == deUnaVez.movimientos.map(huella))
        #expect(porTramos.aproximado == deUnaVez.aproximado)
        #expect(cesion.cesiones >= 8, "60 registros en tramos de 7 ceden entre tramo y tramo")
    }

    // MARK: - El ViewModel

    private func recalcularDeUnaVez(_ vm: CashFlowPlanViewModel, _ e: Escenario, firma: FlujoRecalculoFirma? = nil) {
        vm.recalculate(
            transactions: e.transactions, allExpenseCategories: [e.categories[0]], allIncomeCategories: [e.categories[1]],
            scheduledPayments: [], currencyCode: "PEN", converter: Self.conversor, accounts: e.accounts, firma: firma
        )
    }

    private func recalcularPorTramos(
        _ vm: CashFlowPlanViewModel, _ e: Escenario, firma: FlujoRecalculoFirma? = nil,
        sigue: @escaping @MainActor () -> Bool = { true }
    ) async {
        await vm.recalcularPorTramos(
            transactions: e.transactions, allExpenseCategories: [e.categories[0]], allIncomeCategories: [e.categories[1]],
            scheduledPayments: [], currencyCode: "PEN", converter: Self.conversor, accounts: e.accounts, firma: firma,
            sigue: sigue
        )
    }

    private func viewModel(_ e: Escenario) -> CashFlowPlanViewModel {
        let vm = CashFlowPlanViewModel()
        vm.setContext(e.context)
        return vm
    }

    @Test("Por tramos publica las mismas cifras y el mismo «Al 30 tendrías» que de una vez")
    func porTramos_mismasCifrasQueDeUnaVez() async throws {
        let e = try escenario()
        let deUnaVez = viewModel(e)
        recalcularDeUnaVez(deUnaVez, e)
        let porTramos = viewModel(e)
        await recalcularPorTramos(porTramos, e)
        #expect(!cifras(deUnaVez.projection).isEmpty)
        // Control: algún mes trae lo real del escenario; sin esto la igualdad se sostendría con las columnas vacías.
        #expect((deUnaVez.projection?.months ?? []).contains { mes in
            (mes.incomeLines + mes.expenseLines).contains { ($0.realAmount ?? 0) != 0 }
                || (mes.otherExpenses?.realAmount ?? 0) != 0
        })
        #expect(cifras(porTramos.projection) == cifras(deUnaVez.projection))
        let a = try #require(deUnaVez.monthEnd)
        let b = try #require(porTramos.monthEnd)
        #expect(a.today == b.today && a.incomeLeft == b.incomeLeft && a.expenseLeft == b.expenseLeft)
        #expect(porTramos.proyeccionesCalculadas == 1)
    }

    @Test("Con la misma firma no repite, como de una vez")
    func porTramos_mismaFirma_noRepite() async throws {
        let e = try escenario()
        let vm = viewModel(e)
        // La firma se lee en cada aparición, como en la vista (lo que guardó el propio cálculo ya va dentro).
        await recalcularPorTramos(vm, e, firma: firma(e))
        await recalcularPorTramos(vm, e, firma: firma(e))
        #expect(vm.proyeccionesCalculadas == 1)
        await recalcularPorTramos(vm, e, firma: firma(e, planRevision: 1))
        #expect(vm.proyeccionesCalculadas == 2)
    }

    @Test("Un cálculo cortado no publica nada ni deja firma")
    func cortado_noPublicaNiDejaFirma() async throws {
        let e = try escenario()
        let vm = viewModel(e)
        let f = firma(e)
        await recalcularPorTramos(vm, e, firma: f, sigue: { false })
        #expect(vm.projection == nil && vm.monthEnd == nil)
        #expect(vm.proyeccionesCalculadas == 0)
        // Sin firma apuntada, la misma firma vuelve a calcular.
        await recalcularPorTramos(vm, e, firma: f)
        #expect(vm.proyeccionesCalculadas == 1)
        #expect(vm.projection != nil)
    }

    @Test("Si otro cálculo empieza mientras cede, el de tramos no pisa su resultado")
    func otroCalculoEnMedio_noPisa() async throws {
        let e = try escenario()
        let vm = viewModel(e)
        let pisado = Pisado()
        await recalcularPorTramos(vm, e, sigue: {
            if !pisado.ya {
                pisado.ya = true
                self.recalcularDeUnaVez(vm, e)
            }
            return true
        })
        #expect(pisado.ya)
        #expect(vm.proyeccionesCalculadas == 1, "solo cuenta el de una vez")
        let referencia = viewModel(e)
        recalcularDeUnaVez(referencia, e)
        #expect(cifras(vm.projection) == cifras(referencia.projection))
    }

    @MainActor private final class Pisado { var ya = false }

    // MARK: - Cableado (source-scan)

    private static var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static func code(_ path: String) throws -> String {
        let text = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n")
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") { return "" }
                if let range = trimmed.range(of: " //") { return String(trimmed[..<range.lowerBound]) }
                return trimmed
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func body(of signature: String, in code: String) -> String? {
        guard let start = code.range(of: signature) else { return nil }
        var depth = 0
        var opened = false
        var result = ""
        for char in code[start.lowerBound...] {
            result.append(char)
            if char == "{" { depth += 1; opened = true }
            if char == "}" { depth -= 1; if opened && depth == 0 { break } }
        }
        return result
    }

    @Test("La entrada calcula por tramos, salir la cancela y el cálculo de una vez cancela la entrada")
    func cableado_tabla() throws {
        let code = try Self.code("Yala/App/Views/Reports/CashFlow/CashFlowTableView.swift")
        #expect(code.contains(".onAppear { recalcularPorTramos() }"))
        #expect(code.contains(".onDisappear { calculoDeEntrada?.cancel() calculoDeEntrada = nil }"))
        let deUnaVez = try #require(Self.body(of: "private func recalculate() {", in: code))
        #expect(deUnaVez.hasPrefix("private func recalculate() { calculoDeEntrada?.cancel()"))
        let entrada = try #require(Self.body(of: "private func recalcularPorTramos() {", in: code))
        #expect(entrada.contains("calculoDeEntrada?.cancel()"))
        #expect(entrada.contains("calculoDeEntrada = Task { await viewModel.recalcularPorTramos("))
        #expect(entrada.contains("firma: firma"))
    }

    @Test("La configuración espera a saber si hay plan antes de calcular sus sugerencias")
    func cableado_configuracion() throws {
        let setup = try Self.code("Yala/App/Views/Reports/CashFlow/CashFlowSetupView.swift")
        let tarea = try #require(Self.body(of: ".task(id: viewModel.planCargado) {", in: setup))
        let guardia = try #require(tarea.range(of: "guard viewModel.planCargado, !viewModel.hasPlan else { return }"))
        let sugerencias = try #require(tarea.range(of: "viewModel.generateSuggestions("))
        #expect(guardia.lowerBound < sugerencias.lowerBound)
        #expect(!setup.contains(".onAppear { refreshTodayBalance()"))

        let vm = try Self.code("Yala/App/ViewModels/CashFlowPlanViewModel.swift")
        let carga = try #require(Self.body(of: "func loadPlan() {", in: vm))
        let leer = try #require(carga.range(of: "plan = plans.first"))
        let marca = try #require(carga.range(of: "planCargado = true"))
        #expect(leer.lowerBound < marca.lowerBound)
    }

    @Test("Con plan, la configuración no llega a calcular sugerencias; sin plan, sí")
    func configuracion_planCargado() throws {
        let e = try escenario()
        let vm = CashFlowPlanViewModel()
        #expect(!vm.planCargado, "sin contexto todavía no se miró")
        vm.setContext(e.context)
        #expect(vm.planCargado && vm.hasPlan)

        let vacio = try makeTestContext()
        let sinPlan = CashFlowPlanViewModel()
        sinPlan.setContext(vacio)
        #expect(sinPlan.planCargado && !sinPlan.hasPlan)
    }
}
