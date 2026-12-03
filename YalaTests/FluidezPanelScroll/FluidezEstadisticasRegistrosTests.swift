//
//  FluidezEstadisticasRegistrosTests.swift
//  YalaTests
//
//  Encargo «Fluidez del scroll en el Panel y las pantallas más pesadas» (2-dic-2026), bloque B. Cuatro arreglos que
//  quitan trabajo repetido del hilo principal sin cambiar ninguna cifra, medidos en el iPhone 14 con 16.004 movimientos:
//  1. Estadísticas › Resumen calcula la nota de salud con el índice de fechas, como el Panel (4,5 s bloqueado).
//  2. Registros guarda «Tu dinero hoy» del hero con su firma, como Estadísticas (~0,4 s por entrada).
//  3. El rango de fechas que Registros lee en su `body` se guarda por `dataGeneration` (~26 ms por repintado).
//  4. La selección de cuentas que pintan los chips no lee todas las cuentas con ninguna o una elegida (0,1-0,15 s por
//     cambio de pestaña).
//

import Foundation
import SwiftData
import Testing

@testable import Yala

// MARK: - 1 · La nota de Resumen con índice

@MainActor
@Suite("Fluidez · la nota de salud de Resumen con índice da la misma nota que sin él y que la del Panel", .serialized)
struct FluidezNotaResumenConIndiceTests {

    typealias F = NotaCurvaYFotoFixture

    /// Lo que pinta Resumen: `InsightsViewModel.calculateFinancialScore`, con o sin índice.
    private func resumen(_ d: F.Datos, _ period: DetailPeriod,
                         indice: IndiceFechasMovimientos<TransactionItem>?) -> FinancialScore? {
        let vm = InsightsViewModel()
        vm.calculateFinancialScore(
            transactions: d.movimientos, budgets: d.presupuestos, scheduledPayments: d.pagos, accounts: d.cuentas,
            paidAmounts: [:], period: period, customRange: nil, preferredCurrencyCode: "PEN", indice: indice,
            now: F.ahora
        )
        return vm.financialScore
    }

    /// Lo que pinta el Panel: el plan por pasos, con su índice y la cobertura de «Tu dinero hoy».
    private func panel(_ d: F.Datos, _ period: DetailPeriod,
                       indice: IndiceFechasMovimientos<TransactionItem>) -> FinancialScore {
        let includeBridged = (UserDefaults.standard.object(
            forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
        let plan = FinancialScoreCalculator.plan(
            transactions: d.movimientos, budgets: d.presupuestos, scheduledPayments: d.pagos, accounts: d.cuentas,
            paidAmounts: [:], period: period, customRange: nil, preferredCurrencyCode: "PEN", now: F.ahora,
            includeBridgedGroupTx: includeBridged,
            coverageAccounts: FinancialScoreCalculator.coverageAccounts(d.cuentas, scope: .fromDefaults()),
            countsSavings: !SessionState.shared.isExpensesOnlyMode,
            indice: indice
        )
        plan.pasos.forEach { $0() }
        return plan.resultado()
    }

    @Test("Resumen con índice = Resumen sin índice = Panel", arguments: [
        DetailPeriod.thisMonth, .lastMonth, .last30Days, .thisYear
    ])
    func mismaNota(period: DetailPeriod) throws {
        // «Ahora» fijo (19-nov, 15:30) en el fixture y en las tres notas: con el reloj, una corrida que cruza la
        // medianoche de fin de mes calculaba cada nota sobre otro mes (revisor de la checklist, 2-dic).
        let d = F.datos()
        let indice = IndiceFechasMovimientos(d.movimientos, fecha: \.date)
        let sinIndice = try #require(resumen(d, period, indice: nil))
        let conIndice = try #require(resumen(d, period, indice: indice))
        #expect(conIndice == sinIndice)
        #expect(conIndice == panel(d, period, indice: indice))
    }

    @Test("Control del fixture: el presupuesto ajustado pesa en la nota (sin él la nota cambia)")
    func controlPresupuesto() throws {
        let d = F.datos()
        let indice = IndiceFechasMovimientos(d.movimientos, fecha: \.date)
        let conPresupuestos = try #require(resumen(d, .thisMonth, indice: indice))
        let sinAjustado = F.Datos(cuentas: d.cuentas, movimientos: d.movimientos,
                                  presupuestos: Array(d.presupuestos.dropFirst()), pagos: d.pagos,
                                  archivada: d.archivada)
        let otra = try #require(resumen(sinAjustado, .thisMonth, indice: indice))
        #expect(conPresupuestos.budget != nil)
        #expect(conPresupuestos.budget != otra.budget)
    }

    @Test("Cableado: la pasada de Estadísticas le pasa el índice a la nota")
    func estadisticasPasaElIndice() throws {
        let code = try FluidezFuente.codeOnly(FluidezFuente.repoFile("Yala/App/ViewModels/StatisticsRecalculation.swift"))
        let llamada = try FluidezFuente.block(after: "insights.calculateFinancialScore(", in: code, open: "(", close: ")")
        #expect(llamada.contains("indice: IndiceFechasMovimientos(inputs.transactions, fecha: \\.date)"))
        let vm = try FluidezFuente.codeOnly(FluidezFuente.repoFile("Yala/App/ViewModels/InsightsViewModel.swift"))
        let calculo = try FluidezFuente.block(after: "FinancialScoreCalculator.calculate(", in: vm, open: "(", close: ")")
        #expect(calculo.contains("indice: indice"))
    }
}

// MARK: - 2 · Registros guarda «Tu dinero hoy»

@Suite("Fluidez · Registros le da al hero su memoria de «Tu dinero hoy»")
struct FluidezRegistrosMemoriaHeroTests {

    @Test("La vista de Registros guarda la memoria en su estado y la pone en el entorno de la lista")
    func registrosInyectaLaMemoria() throws {
        let code = try FluidezFuente.codeOnly(FluidezFuente.repoFile("Yala/App/Views/Records/RecordsStandaloneView.swift"))
        #expect(code.contains("@State private var moneyTodayMemory = StatsMoneyTodayMemory()"))
        let lista = try FluidezFuente.block(after: "private var listColumn: some View", in: code, open: "{", close: "}")
        #expect(lista.contains(".environment(\\.statsMoneyTodayMemory, moneyTodayMemory)"))
    }

    @MainActor
    @Test("Con la misma firma, la memoria no vuelve a calcular; con otra generación, sí")
    func memoriaPorFirma() {
        let memoria = StatsMoneyTodayMemory()
        let dia = Date(timeIntervalSince1970: 1_790_000_000)
        func entradas(_ generacion: Int) -> StatsHeroMoneyInputs {
            StatsHeroMoneyInputs(needed: true, generation: generacion, transactionCount: 10, accountScopes: [],
                                 currencyCode: "PEN", includeGroups: true, overrides: "", selectedAccountIDs: [],
                                 excludedAccountIDs: [], closedAt: nil)
        }
        let figura = StatsMoneyTodayLogic.Figure(value: 100, isApproximate: false)
        _ = memoria.figure(for: entradas(1), day: dia) { figura }
        _ = memoria.figure(for: entradas(1), day: dia) { figura }
        #expect(memoria.computations == 1)
        _ = memoria.figure(for: entradas(2), day: dia) { figura }
        #expect(memoria.computations == 2)
    }
}

// MARK: - 3 · El rango de fechas, guardado por generación

@MainActor
@Suite("Fluidez · el rango de fechas de Registros se recorre una vez por generación", .serialized)
struct FluidezRangoDeFechasTests {

    @Test("Repintar con los mismos datos no recorre el historial; una recarga que cambia una fecha, sí")
    func rangoPorGeneracion() throws {
        let context = try makeTestContext()
        let early = Date(timeIntervalSince1970: 1_700_000_000)
        let late = Date(timeIntervalSince1970: 1_720_000_000)
        let tx = TransactionItem(date: late, amount: -10, currencyCode: "PEN")
        context.insert(TransactionItem(date: early, amount: -5, currencyCode: "PEN"))
        context.insert(tx)
        try context.save()

        let viewModel = DetailContainerViewModel()
        viewModel.setContext(context)
        let primero = viewModel.computeTransactionDateRange()
        _ = viewModel.computeTransactionDateRange()
        _ = viewModel.computeTransactionDateRange()
        #expect(primero.start == early && primero.end == late)
        #expect(viewModel.dateRangeComputations == 1)

        // Edición EN SITIO (las mismas filas): la recarga la ve por `dataVersion` y el rango cambia.
        let later = Date(timeIntervalSince1970: 1_730_000_000)
        tx.date = later
        try context.save()
        viewModel.loadData(dataVersion: 987_654)
        let tras = viewModel.computeTransactionDateRange()
        #expect(tras.end == later)
        #expect(viewModel.dateRangeComputations == 2)
    }

    @Test("Sin movimientos devuelve hoy y no guarda nada")
    func sinMovimientos() throws {
        let context = try makeTestContext()
        let viewModel = DetailContainerViewModel()
        viewModel.setContext(context)
        _ = viewModel.computeTransactionDateRange()
        _ = viewModel.computeTransactionDateRange()
        #expect(viewModel.dateRangeComputations == 0)
    }
}

// MARK: - 4 · La selección que se pinta, sin leer cuentas con 0 o 1

@MainActor
@Suite("Fluidez · la selección de cuentas que se pinta no lee las cuentas con ninguna o una elegida", .serialized)
struct FluidezSeleccionPintadaTests {

    @Test("Con 0 y 1 elegidas no llama a la fuente; con 2 sí, y quita la línea de la tarjeta elegida")
    func soloConDosOMas() throws {
        let context = try makeTestContext()
        let tarjeta = Account(name: "Visa", currencyCode: "PEN", colorHex: "#000", iconName: "x", type: "bank")
        let linea = Account(name: "Visa USD", currencyCode: "USD", colorHex: "#000", iconName: "x", type: "bank")
        context.insert(tarjeta)
        context.insert(linea)
        try context.save()
        let head = tarjeta.persistentModelID
        let line = linea.persistentModelID

        let session = SessionState()
        var lecturas = 0
        session.accountLinesByHead = {
            lecturas += 1
            return [head: [line]]
        }
        #expect(session.shownAccountSelection([]) == [])
        #expect(session.shownAccountSelection([head]) == [head])
        #expect(session.shownAccountSelection([line]) == [line])
        #expect(lecturas == 0)
        #expect(session.shownAccountSelection([head, line]) == [head])
        #expect(lecturas == 1)
    }
}

// MARK: - Lectura del código

enum FluidezFuente {

    static func repoFile(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    /// El código sin comentarios, con los espacios colapsados.
    static func codeOnly(_ text: String) -> String {
        text.split(separator: "\n")
            .map { line -> String in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("//") || trimmed.hasPrefix("///") { return "" }
                if let range = trimmed.range(of: " //") { return String(trimmed[..<range.lowerBound]) }
                return trimmed
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Lo que va entre el primer `open` tras `marker` y su cierre.
    static func block(after marker: String, in code: String, open: Character, close: Character) throws -> String {
        let start = try #require(code.range(of: marker), "No está «\(marker)».")
        let tail = code[start.upperBound...]
        var depth = marker.last == open ? 1 : 0
        var begin = marker.last == open ? tail.startIndex : nil
        for index in tail.indices {
            let char = tail[index]
            if char == open {
                if depth == 0 { begin = tail.index(after: index) }
                depth += 1
            } else if char == close {
                depth -= 1
                if depth == 0, let begin { return String(tail[begin..<index]) }
            }
        }
        Issue.record("«\(marker)» sin cierre")
        return ""
    }
}
