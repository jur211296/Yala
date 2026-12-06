//
//  EstadisticasYPestanasTests.swift
//  YalaTests / Tirones231Lote8
//
//  Tirones 2.3.1 · 8: la primera pasada de Estadísticas calcula la proyección de la tarjeta de tendencia en su propio
//  tramo (cediendo por dentro) y carga los registros una sola vez y por tramos; al cambiar de pestaña, el Panel y
//  Estadísticas ya no se repintan enteros ocultos; y la primera entrada en Presupuestos lee y calcula un cuadro después.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Tirones 2.3.1 · 8 · Proyección de Estadísticas aparte", .serialized)
@MainActor
struct EstadisticasProyeccionAparteTests {

    private static let ahora = aMomentAgoToday()

    @Test("La proyección calculada en su tramo es la misma que dentro de la pasada", arguments: [false, true])
    func proyeccionAparte_esLaMisma(conPlan: Bool) async throws {
        let session = SessionState.shared
        let periodoAntes = session.selectedPeriod
        session.selectedPeriod = .thisMonth
        defer { session.selectedPeriod = periodoAntes }
        let mes = try #require(Calendar.current.dateInterval(of: .month, for: Self.ahora))
        // El último día del mes no hay días por delante y no hay proyección que comparar.
        guard !ProjectedFlowCalculator.futureDays(
            in: DateInterval(start: mes.start, end: mes.end.addingTimeInterval(-1)), today: Self.ahora,
            calendar: Calendar.current).isEmpty else { return }

        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context, name: "Soles", currencyCode: "PEN")
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let sueldo = makeTestCategory(context: context, name: "Sueldo", isIncome: true)
        var transactions: [TransactionItem] = []
        for i in 0..<120 {
            let fecha = Calendar.current.date(byAdding: .day, value: -i * 2, to: Self.ahora) ?? Self.ahora
            let ingreso = i % 15 == 0
            let tx = TransactionItem(
                date: fecha, amount: ingreso ? 2_500 : -(20 + Double(i % 9) * 7), currencyCode: "PEN", note: "",
                category: ingreso ? sueldo : comida, account: cuenta, tags: [])
            context.insert(tx)
            transactions.append(tx)
        }
        if conPlan {
            let plan = CashFlowPlan(name: "", startingBalance: 0)
            context.insert(plan)
            let linea = CashFlowLine(name: "Comida", sortOrder: 0, estimationMethod: .manual, manualAmount: 900,
                                     category: comida)
            context.insert(linea)
            linea.plan = plan
        }
        try context.save()

        func pasada(_ aparte: Bool) async throws -> StatisticsViewModel {
            let stats = StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth))
            stats.calculateTrendData(
                accounts: [cuenta], transactions: transactions, allTags: [], defaultCurrencyCode: "PEN",
                context: context, now: Self.ahora, proyeccionAparte: aparte)
            if aparte {
                #expect(stats.projection == nil, "aparte, la pasada no la calcula")
                try await stats.calcularProyeccionPendiente(cesion: CesionDelHilo(limite: .zero, sigue: { true }))
            }
            return stats
        }
        let dentro = try await pasada(false)
        let aparte = try await pasada(true)
        let referencia = try #require(dentro.projection, "el escenario proyecta algo")
        #expect(aparte.projection == referencia)
        if conPlan { #expect(referencia.source == .plan) }
    }

    @Test("Una pasada nueva olvida la proyección pendiente de la anterior")
    func pasadaNueva_olvidaLaPendiente() async throws {
        let stats = StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth))
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        stats.calculateTrendData(
            accounts: [cuenta], transactions: [], allTags: [], defaultCurrencyCode: "PEN", context: context,
            now: Self.ahora, proyeccionAparte: true)
        stats.calculateTrendData(
            accounts: [cuenta], transactions: [], allTags: [], defaultCurrencyCode: "PEN", context: context,
            now: Self.ahora)
        // Sin pendiente, calcularla no hace nada (ni lanza).
        try await stats.calcularProyeccionPendiente(cesion: CesionDelHilo(sigue: { false }))
    }
}

@Suite("Tirones 2.3.1 · 8 · Cableado: pestañas, Estadísticas y Presupuestos")
struct Tirones231Lote8CableadoTests {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func fuente(_ ruta: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(ruta), encoding: .utf8)
    }

    /// Sin comentarios de línea: documentar lo que el test busca no puede ponerlo verde ni rojo.
    private static func codigo(_ ruta: String) throws -> String {
        try fuente(ruta).split(separator: "\n", omittingEmptySubsequences: false)
            .map { linea in
                guard let i = linea.range(of: "//") else { return String(linea) }
                return String(linea[..<i.lowerBound])
            }
            .joined(separator: "\n")
    }

    @Test("El Panel y Estadísticas no leen la pestaña elegida en su body: pasan por el modificador")
    func paginas_noLeenLaPestanaEnSuBody() throws {
        for ruta in ["Yala/App/Views/Panel/PanelShell.swift", "Yala/App/Views/Statistics/DetailContainerView.swift"] {
            let code = try Self.codigo(ruta)
            #expect(!code.contains(".onChange(of: navigation.selectedMainTab)"), "\(ruta) vuelve a leer la pestaña")
            #expect(code.contains(".alCambiarLaPestanaPrincipal {"), "\(ruta) ya no reacciona al cambio de pestaña")
        }
        let modificador = try Self.codigo("Yala/App/Logic/Rendimiento231/AlCambiarLaPestanaPrincipal.swift")
        #expect(modificador.contains("content.onChange(of: navigation.selectedMainTab) { anterior, nueva in accion(anterior, nueva) }"))
    }

    @Test("El Panel no declara «página a la vista» ni la fase de la escena: las lee su modificador")
    func panel_noDeclaraLoQueLoRepinta() throws {
        let code = try Self.codigo("Yala/App/Views/Panel/PanelView.swift")
        let inicio = try #require(code.range(of: "struct PanelView: View {"))
        let fin = try #require(code.range(of: "var body: some View {", range: inicio.upperBound..<code.endIndex))
        let propiedades = code[inicio.upperBound..<fin.lowerBound]
        #expect(!propiedades.contains("@Environment(\\.isRootPageShown)"))
        #expect(!propiedades.contains("@Environment(\\.scenePhase)"))
        let modificador = try #require(code.range(of: "private struct PanelSegunLaPaginaVisible: ViewModifier {"))
        let cuerpo = code[modificador.upperBound...]
        #expect(cuerpo.contains("@Environment(\\.isRootPageShown) private var isRootPageShown"))
        #expect(cuerpo.contains(".placeGuidePanelHost(isPageShown: isRootPageShown)"))
        #expect(cuerpo.contains("PrimerosPasosGroupsGuideObserver(sheets: $sheets, isPageShown: isRootPageShown)"))
        #expect(cuerpo.contains(".onChange(of: scenePhase) { _, fase in handleScenePhase(fase, isRootPageShown) }"))
        #expect(code.contains(".modifier(PanelSegunLaPaginaVisible(sheets: $sheets, handleScenePhase: handleScenePhase))"))
    }

    @Test("Estadísticas carga una vez y por tramos, y la primera pasada calcula la proyección aparte")
    func estadisticas_cargaPorTramosYProyeccionAparte() throws {
        let vista = try Self.codigo("Yala/App/Views/Statistics/DetailContainerView.swift")
        #expect(vista.contains("if dataViewModel.bindContext(modelContext) { pendingReload = true }"))
        #expect(vista.contains("guard await dataViewModel.loadDataInSlices() else { return }"))
        #expect(!vista.contains("dataViewModel.setContext(modelContext)"), "setContext lee todo de una vez")
        #expect(!vista.contains("dataViewModel.loadData()"))
        let pasada = try Self.codigo("Yala/App/ViewModels/StatisticsRecalculation.swift")
        let porEtapas = try #require(pasada.range(of: "func runInSteps("))
        let tramo = pasada[porEtapas.upperBound...]
        #expect(tramo.contains("proyeccionAparte: true"))
        #expect(tramo.contains("try await trends.calcularProyeccionPendiente(cesion:"))
    }

    @Test("Flujo de caja suma los saldos por tramos y «Al 30» reusa lo convertido")
    func flujo_saldosYAlTreintaPorTramos() throws {
        let vm = try Self.codigo("Yala/App/ViewModels/CashFlowPlanViewModel.swift")
        let inicio = try #require(vm.range(of: "func recalcularPorTramos("))
        let cuerpo = vm[inicio.upperBound...]
        #expect(cuerpo.contains("try await balance?.precalcular("))
        #expect(cuerpo.contains("saldosCalculados: saldos,"))
        #expect(cuerpo.contains("let finDeMes = try await MonthEndBalanceLogic.compute("))
        #expect(cuerpo.contains("hoy: saldos?.hoy,"))
        let builder = try Self.codigo("Yala/App/Logic/Calculators/ProjectedFlowBuilder.swift")
        #expect(builder.contains("necesario = !inputs.days.isEmpty\n"), "con plan también se precalcula")
        #expect(builder.contains("movimientosCalculados: motor?.contados,"))
    }

    @Test("La primera entrada en Presupuestos lee y calcula un cuadro después, sin enseñar el vacío mientras")
    func presupuestos_primeraCargaTrasPintar() throws {
        let code = try Self.codigo("Yala/App/Views/Planning/BudgetsListView.swift")
        let aparece = try #require(code.range(of: ".onAppear {\n            "))
        let resto = code[aparece.upperBound...]
        let guarda = try #require(resto.range(of: "guard viewModel.hasLoadedOnce else {"))
        let setContext = try #require(resto.range(of: "viewModel.setContext(modelContext)"))
        #expect(guarda.lowerBound < setContext.lowerBound, "la primera vez no lee en el onAppear")
        #expect(code.contains("try await Task.sleep(for: .milliseconds(1))"))
        #expect(code.contains("if viewModel.hasLoadedOnce {\n                    emptyState"))
    }
}
