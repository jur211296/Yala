//
//  EstadisticasPorTramosTests.swift
//  YalaTests / LoteAjustes231
//
//  Lote de ajustes 2.3.1 (7-dic-2026), card «Con mucho historial, abrir Estadísticas puede trabar la app». Entrar en
//  Estadísticas lee los movimientos por tramos (tirones 2.3.1 · 8) y su primera pasada calcula Tendencias y Resumen en
//  tramos que ceden el hilo principal (este lote). Se fija:
//
//  1. que la entrada NO lee el historial de una vez en el hilo principal: con más de un tramo de movimientos, la carga
//     usa varios tramos y entre ellos corre otro trabajo de la cola principal; y la vista solo carga por ahí;
//  2. que la pasada por tramos da EXACTAMENTE las mismas cifras y gráficas que la de una vez, sobre el historial de la
//     semilla de volumen (3.100 registros, varias monedas, transferencias, presupuestos, pagos y plan);
//  3. que Tendencias cede entre sus cuatro tramos.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote ajustes 2.3.1 · Estadísticas por tramos", .serialized)
@MainActor
struct EstadisticasPorTramosTests {

    /// Un almacén en disco, como el de la app: la carga por tramos lee de SQLite. La carpeta se retira al salir el
    /// proceso (`TestSimulatorJanitor.retireAtExit`): el container sigue vivo hasta entonces.
    private func almacen() throws -> ModelContainer {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("EstadTramos-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        TestSimulatorJanitor.retireAtExit(dir)
        return try EstadisticasAlmacenDePrueba.contenedor(en: dir)
    }

    // MARK: - 1 · La entrada no lee el historial de una vez

    @Test("La carga de la entrada va en varios tramos y la cola principal corre entre ellos")
    func entrada_leePorTramosYCedeElHilo() async throws {
        let container = try almacen()
        let siembra = ModelContext(container)
        let cuenta = Account(name: "A", currencyCode: "PEN", colorHex: "#000000", iconName: "x", type: "cash")
        siembra.insert(cuenta)
        let base = Date(timeIntervalSince1970: 1_780_000_000)
        let total = DetailContainerViewModel.transactionSliceSize * 3 + 17
        for i in 0..<total {
            siembra.insert(TransactionItem(date: base.addingTimeInterval(-Double(i) * 3_600), amount: -Double(i + 1),
                                           currencyCode: "PEN", account: cuenta))
        }
        try siembra.save()

        let datos = DetailContainerViewModel()
        datos.bindContext(ModelContext(container))
        let latido = LatidoHiloPrincipal()
        latido.empezar()
        let cargada = await datos.loadDataInSlices(dataVersion: 1)
        latido.parar()

        #expect(cargada)
        #expect(datos.allTransactions.count == total, "la carga por tramos perdió o repitió movimientos")
        #expect(datos.lastLoadSlices >= 4, "leyó \(datos.lastLoadSlices) tramos: volvió la lectura de una vez")
        #expect(latido.latidos >= datos.lastLoadSlices,
                "la cola principal latió \(latido.latidos) veces en \(datos.lastLoadSlices) tramos: no cedió entre ellos")
    }

    @Test("Estadísticas solo carga por tramos: ninguna vista suya lee el contenedor de una vez")
    func vistas_soloCarganPorTramos() throws {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let carpeta = raiz.appendingPathComponent("Yala/App/Views/Statistics")
        let ficheros = try #require(FileManager.default.enumerator(at: carpeta, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(ficheros.count > 10)
        var cargasPorTramos = 0
        for fichero in ficheros {
            let codigo = try String(contentsOf: fichero, encoding: .utf8)
                .split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            let nombre = fichero.lastPathComponent
            #expect(!codigo.contains("dataViewModel.setContext("), "\(nombre): setContext lee todo de una vez")
            #expect(!codigo.contains("dataViewModel.loadData("), "\(nombre): loadData lee todo de una vez")
            #expect(!codigo.contains("FetchDescriptor<TransactionItem>"), "\(nombre): lee movimientos por su cuenta")
            cargasPorTramos += codigo.components(separatedBy: "dataViewModel.loadDataInSlices(").count - 1
        }
        #expect(cargasPorTramos == 1, "la entrada tiene que cargar por tramos en un solo sitio")
    }

    // MARK: - 2 · Mismas cifras por tramos que de una vez

    @Test("La primera pasada por tramos da las mismas cifras y gráficas que la de una vez",
          arguments: [DetailPeriod.thisMonth, .lastMonth, .thisYear, .allTime])
    func pasadaPorTramos_esLaMismaQueDeUnaVez(periodo: DetailPeriod) async throws {
        let container = try almacen()
        await EstadisticasAlmacenDePrueba.sembrarVolumen(en: container, ahora: aMomentAgoToday())

        let session = SessionState.shared
        let periodoAntes = session.selectedPeriod
        session.selectedPeriod = periodo
        defer { session.selectedPeriod = periodoAntes }

        let context = ModelContext(container)
        context.autosaveEnabled = false
        let datos = DetailContainerViewModel()
        datos.bindContext(context)
        #expect(await datos.loadDataInSlices())
        let inputs = EstadisticasAlmacenDePrueba.inputs(datos, session: session)
        #expect(inputs.transactions.count == DevSeedVolumenRegistros.objetivo)

        // La pasada por tramos va ENTRE dos pasadas de una vez, y cada cifra tiene que coincidir con alguna de las dos.
        // Dos pasadas de una vez idénticas y seguidas no siempre dan lo mismo (medido el 7-dic: la proyección y el orden
        // de algunas listas de Resumen), sin tramos de por medio; comparar contra una sola la tomaba por un fallo de los
        // tramos. Un tramo que se salta o cambia algo no coincide con ninguna de las dos.
        let antes = Pasada(periodo: periodo)
        StatisticsRecalculation().run(inputs, records: antes.records, trends: antes.trends, insights: antes.insights,
                                      context: context)
        let porTramos = Pasada(periodo: periodo)
        let terminada = await StatisticsRecalculation().runInSteps(
            inputs, records: porTramos.records, trends: porTramos.trends, insights: porTramos.insights,
            context: context)
        #expect(terminada)
        let despues = Pasada(periodo: periodo)
        StatisticsRecalculation().run(inputs, records: despues.records, trends: despues.trends,
                                      insights: despues.insights, context: context)

        let a = Self.cifras(antes), b = Self.cifras(porTramos), c = Self.cifras(despues)
        #expect(a.count == b.count && b.count == c.count)
        for (campo, valor) in b.sorted(by: { $0.key < $1.key }) {
            #expect(valor == a[campo] || valor == c[campo],
                    "\(periodo) · \(campo): por tramos no coincide con ninguna pasada de una vez")
        }
        func igualAAlguna<T: Equatable>(_ campo: String, _ valor: (Pasada) -> T) {
            #expect(valor(porTramos) == valor(antes) || valor(porTramos) == valor(despues),
                    "\(periodo) · \(campo): por tramos no coincide con ninguna pasada de una vez")
        }
        // La proyección de la tarjeta de tendencia NO se compara: cambia entre dos pasadas de una vez idénticas y
        // seguidas (medido el 7-dic: 3 de 16, y 2 de 16 aun contra las dos de alrededor), su cálculo es el del lote 8
        // (`calcularProyeccionPendiente`, sin tocar aquí) y lo fija `EstadisticasProyeccionAparteTests` con un «ahora»
        // fijo. Ticket `trends-projection-differs-between-two-identical-passes`.
        igualAAlguna("trendLiveAnchorBreakdown") { $0.trends.trendLiveAnchorBreakdown }
        igualAAlguna("financialScore") { $0.insights.financialScore }
        #expect(antes.insights.insightData != nil)
        #expect(antes.trends.totalIncome != 0 || antes.trends.totalExpense != 0,
                "el escenario no tiene movimientos en \(periodo)")
    }

    // MARK: - 3 · Tendencias cede entre sus tramos

    @Test("Tendencias por tramos cede tres veces y da lo mismo que de una vez")
    func tendencias_cedenEntreSusCuatroTramos() async throws {
        let container = try almacen()
        await EstadisticasAlmacenDePrueba.sembrarVolumen(en: container, ahora: aMomentAgoToday())
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let datos = DetailContainerViewModel()
        datos.bindContext(context)
        #expect(await datos.loadDataInSlices())

        let cesion = CesionDelHilo(sigue: { true })
        let porTramos = StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth))
        try await porTramos.calculateTrendDataInSteps(
            accounts: datos.accounts, transactions: datos.allTransactions, allTags: datos.tags,
            defaultCurrencyCode: "PEN", scheduledPayments: datos.scheduledPayments, context: context, cesion: cesion)
        #expect(cesion.cesiones == 3)

        let deUnaVez = StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth))
        deUnaVez.calculateTrendData(
            accounts: datos.accounts, transactions: datos.allTransactions, allTags: datos.tags,
            defaultCurrencyCode: "PEN", scheduledPayments: datos.scheduledPayments, context: context)
        #expect(deUnaVez.trendPoints == porTramos.trendPoints)
        #expect(deUnaVez.historicalTotals == porTramos.historicalTotals)
        #expect(deUnaVez.totalIncome == porTramos.totalIncome)
        #expect(deUnaVez.totalExpense == porTramos.totalExpense)
    }

    @Test("Cortada a medias, la pasada de Tendencias lanza y no sigue")
    func tendencias_cortadas_lanzan() async throws {
        let context = try makeTestContext()
        let cuenta = makeTestAccount(context: context)
        let stats = StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth))
        await #expect(throws: CancellationError.self) {
            try await stats.calculateTrendDataInSteps(
                accounts: [cuenta], transactions: [], allTags: [], defaultCurrencyCode: "PEN", context: context,
                cesion: CesionDelHilo(sigue: { false }))
        }
    }

    // MARK: - Ayudantes

    @MainActor
    private struct Pasada {
        let records: RecordsViewModel
        let trends: StatisticsViewModel
        let insights: InsightsViewModel

        init(periodo: DetailPeriod) {
            records = DetailContainerView.makeRecordsViewModel()
            trends = StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: periodo))
            insights = InsightsViewModel()
        }
    }

    /// Lo que pinta Estadísticas tras una pasada, campo a campo. Cada valor pasa por `canonico`: los diccionarios y los
    /// conjuntos se describen ordenados (su orden de recorrido cambia entre pasadas) y sin los UUID de cada pasada.
    private static func cifras(_ p: Pasada) -> [String: String] {
        let t = p.trends
        let campos: [String: Any] = [
            "trendPoints": t.trendPoints.map { ($0.date, $0.value) },
            "rawTrendPoints": t.rawTrendPoints.map { ($0.date, $0.value) },
            "yDomain": t.yDomain, "trendGrouping": t.trendGrouping, "currentInterval": t.currentInterval,
            "totalIncome": t.totalIncome, "totalExpense": t.totalExpense,
            "totalIncomeIsApproximate": t.totalIncomeIsApproximate,
            "totalExpenseIsApproximate": t.totalExpenseIsApproximate, "currentBalance": t.currentBalance,
            "trendLiveAnchor": t.trendLiveAnchor.map { ($0.date, $0.value) } as Any,
            "trendLiveAnchorIsApproximate": t.trendLiveAnchorIsApproximate,
            "trendFinalBalanceIsApproximate": t.trendFinalBalanceIsApproximate,
            "accountSeries": t.accountSeries,
            "recentRecords": t.recentRecords.map(\.persistentModelID),
            "periodTransactionCount": t.periodTransactionCount, "historicalTotals": t.historicalTotals,
            "dataMetric": t.dataMetric,
            // De Resumen, sus cifras. `ruleBasedInsights` y otras listas salen de recorrer diccionarios y cambian de
            // orden entre dos pasadas idénticas (medido el 7-dic); no son lo que este lote toca.
            "resumen.periodo": p.insights.insightData?.periodSummary as Any,
            "resumen.diaDeLaSemana": p.insights.insightData?.weekdaySpending as Any,
            "resumen.anual": p.insights.insightData?.yearOverYear as Any,
            "registros": p.records.groupedRecords.map { ($0.date, $0.records.map(\.persistentModelID)) },
        ]
        // Solo lo que lleva diccionarios o conjuntos dentro pasa por `canonico`; recorrerlo todo con `Mirror` tardaba minutos.
        let conOrdenVariable: Set<String> = ["resumen.periodo", "resumen.diaDeLaSemana", "resumen.anual"]
        return campos.reduce(into: [:]) { fotos, campo in
            let texto = conOrdenVariable.contains(campo.key) ? canonico(campo.value) : String(describing: campo.value)
            fotos[campo.key] = foto(texto)
        }
    }

    /// Descripción estable de un valor: recorre sus campos y ordena los de un diccionario o un conjunto.
    /// Un objeto del almacén se describe por su identificador: dentro hay un grafo entero.
    private static func canonico(_ valor: Any, profundidad: Int = 0) -> String {
        if let modelo = valor as? any PersistentModel { return String(describing: modelo.persistentModelID) }
        let espejo = Mirror(reflecting: valor)
        if espejo.children.isEmpty || profundidad > 12 { return String(describing: valor) }
        let hijos = espejo.children.map { ($0.label ?? "") + ":" + canonico($0.value, profundidad: profundidad + 1) }
        switch espejo.displayStyle {
        case .dictionary, .set: return "{" + hijos.sorted().joined(separator: ",") + "}"
        case .optional: return hijos.first.map { String($0.dropFirst("some:".count)) } ?? "nil"
        default: return "\(espejo.subjectType)(" + hijos.joined(separator: ",") + ")"
        }
    }

    /// Una descripción sin los UUID que cada pasada genera.
    private static func foto(_ texto: String) -> String {
        texto.replacingOccurrences(
            of: "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}", with: "<uuid>",
            options: .regularExpression)
    }
}
