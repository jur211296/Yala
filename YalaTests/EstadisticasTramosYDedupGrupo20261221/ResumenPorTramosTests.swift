//
//  ResumenPorTramosTests.swift
//  YalaTests / EstadisticasTramosYDedupGrupo20261221
//
//  Card YAL-122 · los datos de Estadísticas › Resumen (`InsightsCalculator.calculate`) ceden el hilo principal entre sus
//  calculadoras en la primera pasada. Se fija:
//
//  1. que por tramos salen EXACTAMENTE las cifras de una vez, en cada período, sobre un libro que toca todas las
//     calculadoras (hormiga, presupuestos, pagos, grupos, otra divisa) y con las cifras gordas escritas a mano;
//  2. que cede entre todos sus tramos;
//  3. que cortado a medias no publica nada y la pasada siguiente calcula;
//  4. que la primera pasada de Estadísticas va por ahí, con la misma Salud Financiera.
//
//  Mutantes que tumba: que `calculateInSteps` llame a `calculate`, quitarle una cesión, darle a «hormiga» o a
//  «observaciones» los datos de otro tramo, guardar la firma antes de terminar, y que `runInSteps` vuelva al cálculo de
//  una vez.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("YAL-122 · Resumen de Estadísticas por tramos", .serialized)
struct ResumenPorTramosTests {

    private static let ahora = Calendar.current.date(
        from: DateComponents(year: 2026, month: 12, day: 15, hour: 12)) ?? .now

    // MARK: - Las cifras

    @Test("Por tramos salen las mismas cifras que de una vez, en cada período",
          arguments: [DetailPeriod.thisMonth, .lastMonth, .thisYear, .allTime])
    func porTramos_mismasCifras(periodo: DetailPeriod) async throws {
        let entrada = libro(periodo)
        let deUnaVez = InsightsCalculator.calculate(entrada)
        let cesion = CesionDelHilo(sigue: { true })
        let porTramos = try await InsightsCalculator.calculateInSteps(entrada, cesion: cesion)

        for (campo, valor) in campos(porTramos) {
            #expect(valor == campos(deUnaVez)[campo], "\(periodo) · \(campo): por tramos da otra cifra")
        }
        #expect(cesion.cesiones == 7, "Resumen son ocho tramos con una cesión entre cada dos")
    }

    @Test("El libro de prueba llega a todas las calculadoras, con sus cifras")
    func elLibroDaLoEsperado() async throws {
        let data = try await InsightsCalculator.calculateInSteps(
            libro(.thisMonth), cesion: CesionDelHilo(sigue: { true }))
        let resumen = data.periodSummary
        // Diciembre: súper 400 + 4 cafés de 8 + hotel 50 USD a 4 + cena de grupo 120.
        #expect(resumen.totalExpense == 752)
        #expect(resumen.totalIncome == 3_000)
        #expect(resumen.netBalance == 2_248)
        #expect(data.quickStats.antExpenses?.total == 32)
        #expect(data.quickStats.topCategories.first?.amount == 552)
        #expect(data.quickStats.highestExpense?.amount == 400)
        #expect(data.commitments.pendingPaymentsAmount == 90)
        // Lo gastado de un presupuesto y la comparación anual no se fijan: su período sale del reloj, no del «ahora» del
        // libro.
        #expect(data.commitments.budgets.map(\.limit) == [700])
        #expect(data.groupInsightsContext?.totalSharedExpense == 120)
        #expect(!data.ruleBasedInsights.isEmpty)
    }

    // MARK: - Ceder y cortar

    @Test("Entre tramo y tramo corre otro trabajo de la cola principal")
    func cedeElHilo() async throws {
        let latido = LatidoHiloPrincipal()
        latido.empezar()
        _ = try await InsightsCalculator.calculateInSteps(libro(.thisMonth), cesion: CesionDelHilo(sigue: { true }))
        latido.parar()
        #expect(latido.latidos >= 3, "la cola principal latió \(latido.latidos) veces: no cedió")
    }

    @Test("Cortado a medias no publica, y la pasada siguiente sí calcula")
    func cortado_noPublicaYLaSiguienteCalcula() async throws {
        let entrada = libro(.thisMonth)
        let vm = InsightsViewModel()
        var vueltas = 0
        await #expect(throws: CancellationError.self) {
            try await calcular(vm, entrada, cesion: CesionDelHilo(sigue: { vueltas += 1; return vueltas < 7 }))
        }
        #expect(vueltas == 7)
        #expect(vm.insightData == nil)
        #expect(vm.lastInputsSignature == 0, "con la firma guardada, la pasada siguiente no calcularía")

        try await calcular(vm, entrada, cesion: CesionDelHilo(sigue: { true }))
        #expect(vm.insightData != nil)
    }

    @Test("La primera pasada de Estadísticas calcula Resumen por tramos: misma nota de salud, y se corta si cambian los datos")
    func primeraPasada_vaPorTramos() async throws {
        let context = try makeTestContext()
        // Esta pasada lee el reloj de verdad: el libro va en el mes en curso.
        let entrada = libro(.thisMonth, ahora: aMomentAgoToday())
        let session = SessionState.shared
        let periodoAntes = session.selectedPeriod
        session.selectedPeriod = .thisMonth
        defer { session.selectedPeriod = periodoAntes }
        func inputs(dataVersion: Int) -> StatisticsRecalculation.Inputs {
            StatisticsRecalculation.Inputs(
                transactions: entrada.transactions, accounts: entrada.accounts, categories: [], tags: [],
                budgets: entrada.budgets, scheduledPayments: entrada.scheduledPayments, period: .thisMonth,
                customRange: nil, comparisonMode: .month, currencyCode: "PEN", dataVersion: dataVersion,
                includeGroupTransactionsInStats: true)
        }
        func tendencias() -> StatisticsViewModel {
            StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth))
        }

        let deUnaVez = InsightsViewModel()
        StatisticsRecalculation().run(
            inputs(dataVersion: session.dataVersion), records: RecordsViewModel(), trends: tendencias(),
            insights: deUnaVez, context: context)
        let porTramos = InsightsViewModel()
        #expect(await StatisticsRecalculation().runInSteps(
            inputs(dataVersion: session.dataVersion), records: RecordsViewModel(), trends: tendencias(),
            insights: porTramos, context: context))
        #expect(porTramos.financialScore == deUnaVez.financialScore)
        #expect(porTramos.insightData?.periodSummary.totalExpense == deUnaVez.insightData?.periodSummary.totalExpense)
        #expect(porTramos.insightData?.periodSummary.totalIncome == 3_000, "el libro no cae en el mes en curso")

        // Los datos ya son otros: lo que tiene en la mano puede estar borrado, así que no sigue ni publica.
        let cambiados = InsightsViewModel()
        #expect(await StatisticsRecalculation().runInSteps(
            inputs(dataVersion: session.dataVersion - 1), records: RecordsViewModel(), trends: tendencias(),
            insights: cambiados, context: context) == false)
        #expect(cambiados.insightData == nil)
    }

    // MARK: - Ayudantes

    private func calcular(
        _ vm: InsightsViewModel, _ e: InsightsCalculator.Entrada, cesion: CesionDelHilo
    ) async throws {
        try await vm.calculateInsightsDataInSteps(
            transactions: e.transactions, accounts: e.accounts, budgets: e.budgets,
            scheduledPayments: e.scheduledPayments, period: e.period, criteria: e.criteria,
            currencyCode: e.currencyCode, customRange: e.customRange, cesion: cesion)
    }

    /// Un libro chico, con fecha fija, que da trabajo a cada calculadora. Sin empates: dos categorías con el mismo total
    /// saldrían en un orden distinto en cada pasada.
    private func libro(_ periodo: DetailPeriod, ahora elegido: Date? = nil) -> InsightsCalculator.Entrada {
        let ahora = elegido ?? Self.ahora
        let calendar = Calendar.current
        // Las fechas se escriben como si «ahora» fuera diciembre de 2026 y se corren al mes de `ahora`.
        let meses = calendar.dateComponents(
            [.month], from: calendar.dateInterval(of: .month, for: Self.ahora)?.start ?? Self.ahora,
            to: calendar.dateInterval(of: .month, for: ahora)?.start ?? ahora).month ?? 0
        func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m + meses, day: d, hour: 0)) ?? ahora
        }
        let cuenta = Account(name: "Principal", currencyCode: "PEN", colorHex: "#000000", iconName: "creditcard", type: "bank")
        let comida = Yala.Category(name: "Comida", colorHex: "#FF0000", isIncome: false)
        let viajes = Yala.Category(name: "Viajes", colorHex: "#0000FF", isIncome: false)
        let sueldo = Yala.Category(name: "Sueldo", colorHex: "#00FF00", isIncome: true)
        let mercado = Subcategory(name: "Mercado", category: comida)
        let hoteles = Subcategory(name: "Hoteles", category: viajes)
        func tx(_ monto: Double, _ fecha: Date, _ categoria: Yala.Category, _ sub: Subcategory?,
                _ nota: String, divisa: String = "PEN") -> TransactionItem {
            TransactionItem(
                date: fecha, amount: monto, currencyCode: divisa, note: nota, category: categoria, subcategory: sub,
                account: cuenta, amountInPreferredCurrency: divisa == "PEN" ? monto : 0, preferredCurrencyCode: "PEN")
        }
        let cena = tx(-120, dia(2026, 12, 6), comida, mercado, "Cena")
        cena.splitExpenseID = "gasto-1"
        cena.splitGroupZoneID = "zona-1"
        let movimientos = [
            tx(3_000, dia(2026, 12, 1), sueldo, nil, "Sueldo"),
            tx(-400, dia(2026, 12, 2), comida, mercado, "Súper"),
            tx(-8, dia(2026, 12, 3), comida, nil, "Café"), tx(-8, dia(2026, 12, 4), comida, nil, "Café"),
            tx(-8, dia(2026, 12, 7), comida, nil, "Café"), tx(-8, dia(2026, 12, 8), comida, nil, "Café"),
            tx(-50, dia(2026, 12, 9), viajes, hoteles, "Hotel", divisa: "USD"),
            cena,
            tx(2_800, dia(2026, 11, 1), sueldo, nil, "Sueldo"),
            tx(-310, dia(2026, 11, 5), comida, mercado, "Súper"),
            tx(-7, dia(2026, 11, 6), comida, nil, "Café"), tx(-7, dia(2026, 11, 9), comida, nil, "Café"),
            tx(-7, dia(2026, 11, 20), comida, nil, "Café"),
            tx(-600, dia(2026, 6, 10), viajes, hoteles, "Vuelo"),
            tx(-250, dia(2025, 12, 5), comida, mercado, "Súper"),
        ]
        let presupuesto = Budget(
            currencyCode: "PEN", limitAmount: 700, category: comida, name: "Comida", periodType: "monthly",
            includeSharedExpenses: true)
        let luz = ScheduledPayment(
            name: "Luz", amount: 90, currencyCode: "PEN", account: cuenta, nextDueDate: dia(2026, 12, 20), dayOfMonth: 20)
        luz.createdAt = dia(2026, 1, 1)
        return InsightsCalculator.Entrada(
            transactions: movimientos, accounts: [cuenta], budgets: [presupuesto], scheduledPayments: [luz],
            period: periodo, criteria: FilterCriteria(), currencyCode: "PEN", customRange: nil,
            converter: MockCurrencyConverter(fixedRate: 4), now: ahora)
    }

    private func campos(_ d: InsightData) -> [String: String] {
        ["periodSummary": texto(d.periodSummary), "quickStats": texto(d.quickStats), "commitments": texto(d.commitments),
         "weekdaySpending": texto(d.weekdaySpending), "needDistribution": texto(d.needDistribution),
         "yearOverYear": texto(d.yearOverYear as Any), "ruleBasedInsights": texto(d.ruleBasedInsights),
         "groupInsightsContext": texto(d.groupInsightsContext as Any)]
    }

    /// Descripción estable: un objeto del almacén por su identificador, diccionarios y conjuntos ordenados, sin UUID.
    private func texto(_ valor: Any) -> String {
        if let id = valor as? PersistentIdentifier { return String(describing: id) }
        if let modelo = valor as? any PersistentModel { return String(describing: modelo.persistentModelID) }
        if valor is UUID { return "<uuid>" }
        let espejo = Mirror(reflecting: valor)
        guard !espejo.children.isEmpty, !(valor is AttributedString), !(valor is Date) else {
            return String(describing: valor)
        }
        let hijos = espejo.children.map { ($0.label ?? "") + ":" + texto($0.value) }
        let ordenados = espejo.displayStyle == .dictionary || espejo.displayStyle == .set ? hijos.sorted() : hijos
        return "(" + ordenados.joined(separator: ",") + ")"
    }
}
