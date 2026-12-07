//
//  EstadisticasEntradaMedidaTests.swift
//  YalaTests / LoteAjustes231
//
//  Medida, no pin: cuánto bloquea el hilo principal entrar en Estadísticas con el historial de la semilla de volumen
//  (3.100 registros, `DevSeedVolumenRegistros`). Corre solo con `YALA_MEDIR_ESTADISTICAS=1` en el entorno del runner
//  (`TEST_RUNNER_YALA_MEDIR_ESTADISTICAS=1` en `xcodebuild`): sembrar tarda y la cifra depende de la máquina.
//
//  Hace lo mismo que la entrada (`DetailContainerView.scheduleRecalculation`): carga por tramos y la primera pasada
//  (`StatisticsRecalculation.runInSteps`). Un latido en la cola principal cada 2 ms apunta cada hueco: cada uno es un
//  bloque del hilo principal sin ceder, en orden.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("Lote ajustes 2.3.1 · medida de la entrada a Estadísticas", .serialized)
@MainActor
struct EstadisticasEntradaMedidaTests {

    nonisolated static var activa: Bool { ProcessInfo.processInfo.environment["YALA_MEDIR_ESTADISTICAS"] == "1" }

    @Test("Entrar con 3.100 registros: bloques del hilo principal", .enabled(if: EstadisticasEntradaMedidaTests.activa))
    func medirEntrada() async throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("EstadMedida-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { discardTestStoreDirectory(dir) }
        let container = try EstadisticasAlmacenDePrueba.contenedor(en: dir)
        await EstadisticasAlmacenDePrueba.sembrarVolumen(en: container)

        let session = SessionState.shared
        let periodoAntes = session.selectedPeriod
        session.selectedPeriod = .thisMonth
        defer { session.selectedPeriod = periodoAntes }

        for vuelta in 1...3 {
            let context = ModelContext(container)
            let latido = LatidoHiloPrincipal()
            latido.empezar()
            let inicio = ContinuousClock.now
            let datos = DetailContainerViewModel()
            datos.bindContext(context)
            let cargada = await datos.loadDataInSlices()
            latido.marcar("fin de la carga")
            let inputs = EstadisticasAlmacenDePrueba.inputs(datos, session: session)
            let terminada = await StatisticsRecalculation().runInSteps(
                inputs, records: DetailContainerView.makeRecordsViewModel(),
                trends: StatisticsViewModel(context: StatisticsContext(initialMetric: .balance, period: .thisMonth)),
                insights: InsightsViewModel(), context: context)
            latido.parar()
            #expect(cargada && terminada)

            let total = (ContinuousClock.now - inicio).milisegundos
            print("ESTADISTICAS-MEDIDA vuelta \(vuelta) · \(inputs.transactions.count) registros · " +
                  "\(datos.lastLoadSlices) tramos de carga · total \(String(format: "%.0f", total)) ms")
            for evento in latido.eventos where evento.ms >= 16 || evento.marca != nil {
                print(String(format: "ESTADISTICAS-MEDIDA   +%7.1f ms  %@", evento.desde,
                             evento.marca ?? String(format: "bloque de %.1f ms", evento.ms)))
            }
            print(String(format: "ESTADISTICAS-MEDIDA   bloqueo más largo: %.1f ms", latido.peorHueco))
        }
    }
}

/// Un latido en la cola principal: cada hueco entre dos latidos es un bloque del hilo principal.
@MainActor
final class LatidoHiloPrincipal {
    struct Evento {
        let desde: Double
        let ms: Double
        let marca: String?
    }

    private var timer: DispatchSourceTimer?
    private var inicio = ContinuousClock.now
    private var ultimo: ContinuousClock.Instant?
    private(set) var peorHueco: Double = 0
    private(set) var eventos: [Evento] = []
    /// Cuántas veces latió la cola principal (sin contar `marcar` ni `parar`).
    private(set) var latidos = 0

    func empezar() {
        inicio = .now
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(2), leeway: .microseconds(200))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.latidos += 1
                self?.latir()
            }
        }
        self.timer = timer
        timer.resume()
    }

    func marcar(_ texto: String) {
        latir()
        eventos.append(Evento(desde: (ContinuousClock.now - inicio).milisegundos, ms: 0, marca: texto))
    }

    func parar() {
        latir()
        timer?.cancel()
        timer = nil
    }

    private func latir() {
        let ahora = ContinuousClock.now
        if let ultimo {
            let hueco = (ahora - ultimo).milisegundos
            peorHueco = max(peorHueco, hueco)
            if hueco >= 4 {
                eventos.append(Evento(desde: (ultimo - inicio).milisegundos, ms: hueco, marca: nil))
            }
        }
        ultimo = ahora
    }
}

extension Duration {
    var milisegundos: Double {
        Double(components.seconds) * 1_000 + Double(components.attoseconds) / 1e15
    }
}

@MainActor
enum EstadisticasAlmacenDePrueba {
    static func contenedor(en dir: URL) throws -> ModelContainer {
        let personal = ModelConfiguration("EM-Personal", schema: SwiftDataConfiguration.personalSchema,
                                          url: dir.appendingPathComponent("p.sqlite"), cloudKitDatabase: .none)
        let groups = ModelConfiguration("EM-Groups", schema: SwiftDataConfiguration.groupsSchema,
                                        url: dir.appendingPathComponent("g.sqlite"), cloudKitDatabase: .none)
        let meta = ModelConfiguration("EM-Meta", schema: SwiftDataConfiguration.syncMetaSchema,
                                      url: dir.appendingPathComponent("m.sqlite"), cloudKitDatabase: .none)
        return try ModelContainer(for: SwiftDataConfiguration.schema, configurations: personal, groups, meta)
    }

    /// La semilla de volumen, siempre con el mismo corpus (3.100 registros con categorías, en soles). Dos estados del
    /// proceso la cambiaban sin avisar (medido el 7-dic): la moneda principal de `UserDefaults.standard`, que otra suite
    /// puede dejar en otra (solo rellena sobre cuentas en soles), y el centinela de categorías, que la PRIMERA siembra del
    /// simulador deja puesto: con él, las siguientes no crean categorías y salían 2.313 registros sin ninguna. Se fijan
    /// los dos y se devuelven como estaban.
    static func sembrarVolumen(en container: ModelContainer, ahora: Date = .now) async {
        let defaults = UserDefaults.standard
        let claves = [CurrencyDefaults.preferredCurrencyKey, CategorySeedSentinel.currentKey]
        let antes = claves.map { defaults.object(forKey: $0) }
        defaults.set("PEN", forKey: CurrencyDefaults.preferredCurrencyKey)
        defaults.removeObject(forKey: CategorySeedSentinel.currentKey)
        defer { for (clave, valor) in zip(claves, antes) { defaults.set(valor, forKey: clave) } }
        await DevSeedVolumenRegistros.sembrar(in: ModelContext(container), ahora: ahora)
    }

    /// Lo mismo que arma `DetailContainerView.calculationInputs()`.
    static func inputs(_ datos: DetailContainerViewModel, session: SessionState) -> StatisticsRecalculation.Inputs {
        StatisticsRecalculation.Inputs(
            transactions: datos.allTransactions, accounts: datos.accounts, categories: datos.categories,
            tags: datos.tags, budgets: datos.budgets, scheduledPayments: datos.scheduledPayments,
            period: session.selectedPeriod, customRange: session.customDateRange,
            comparisonMode: session.comparisonMode, currencyCode: "PEN", dataVersion: session.dataVersion,
            includeGroupTransactionsInStats: true)
    }
}
