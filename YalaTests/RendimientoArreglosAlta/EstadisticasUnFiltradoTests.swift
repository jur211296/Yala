//
//  EstadisticasUnFiltradoTests.swift
//  YalaTests / RendimientoArreglosAlta
//
//  YAL-912, lote 2. Tendencias y Distribución comparten un filtrado por juego de filtros, preparado cediendo el hilo, y «Tu
//  dinero hoy» se suma en un solo recorrido por tramos. Aquí se fija que las cifras son las mismas y que se recorre menos.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("YAL-912 · Estadísticas con un solo filtrado", .serialized)
@MainActor
struct EstadisticasUnFiltradoTests {

    private func datosSembrados() async throws -> (DetailContainerViewModel, ModelContext) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("RendAltaE-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        TestSimulatorJanitor.retireAtExit(dir)
        let container = try EstadisticasAlmacenDePrueba.contenedor(en: dir)
        await EstadisticasAlmacenDePrueba.sembrarVolumen(en: container)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let datos = DetailContainerViewModel()
        datos.bindContext(context)
        #expect(await datos.loadDataInSlices())
        #expect(!datos.allTransactions.isEmpty)
        return (datos, context)
    }

    private func fuente(_ datos: DetailContainerViewModel, generacion: Int = 1) -> FiltradoDeEstadisticas.Fuente {
        FiltradoDeEstadisticas.Fuente(
            transacciones: datos.allTransactions, cuentas: datos.accounts, generacion: generacion)
    }

    private func criterios(_ datos: DetailContainerViewModel) -> [FilterCriteria] {
        let mes = DetailPeriod.thisMonth.dateInterval()
        let anterior = DetailPeriod.lastMonth.dateInterval()
        var gastos = FilterCriteria(dateInterval: mes)
        gastos.selectedTransactionNatures = [.expense]
        var sinUna = FilterCriteria(dateInterval: anterior)
        if let categoria = datos.categories.first { sinUna.excludedCategories = [categoria.persistentModelID] }
        return [FilterCriteria(dateInterval: mes), FilterCriteria(dateInterval: anterior), gastos, sinUna,
                FilterCriteria(dateInterval: nil)]
    }

    @Test("Filtrado por tramos y compartido: los mismos movimientos, en el mismo orden, que FilterService")
    func filtrado_igualQueElServicio() async throws {
        let (datos, context) = try await datosSembrados()
        let filtrado = FiltradoDeEstadisticas()
        let juegos = criterios(datos)
        let cesion = CesionDelHilo(limite: .zero, sigue: { true })
        try await filtrado.preparar(juegos, fuente(datos), context: context, cesion: cesion)
        #expect(cesion.cesiones > juegos.count)
        #expect(filtrado.tieneListos(juegos, fuente(datos)))
        let hechos = filtrado.recorridos
        var conAlgo = 0
        for criteria in juegos {
            let esperado = FilterService.filterForTrends(
                transactions: datos.allTransactions, accounts: datos.accounts, criteria: criteria)
            let obtenido = filtrado.filtrar(fuente(datos), criteria: criteria)
            #expect(obtenido.map(\.persistentModelID) == esperado.map(\.persistentModelID))
            if !esperado.isEmpty { conAlgo += 1 }
        }
        #expect(conAlgo == juegos.count, "un juego de filtros vacío no prueba nada")
        #expect(filtrado.recorridos == hechos, "volvió a recorrer lo ya preparado")
        #expect(hechos == Set(juegos).count)
    }

    @Test("Con datos nuevos no enseña lo filtrado antes")
    func filtrado_seRehaceConDatosNuevos() async throws {
        let (datos, context) = try await datosSembrados()
        let filtrado = FiltradoDeEstadisticas()
        let criteria = FilterCriteria(dateInterval: DetailPeriod.thisMonth.dateInterval())
        _ = filtrado.ajuste(fuente(datos), context: context)
        _ = filtrado.filtrar(fuente(datos), criteria: criteria)
        #expect(filtrado.tieneListos([criteria], fuente(datos)))
        #expect(!filtrado.tieneListos([criteria], fuente(datos, generacion: 2)))
    }

    @Test("Una preparación cortada no deja nada a medias")
    func preparacion_cortada() async throws {
        let (datos, context) = try await datosSembrados()
        let filtrado = FiltradoDeEstadisticas()
        let criteria = FilterCriteria(dateInterval: nil)
        await #expect(throws: CancellationError.self) {
            try await filtrado.preparar(
                [criteria], fuente(datos), context: context, cesion: CesionDelHilo(limite: .zero, sigue: { false }))
        }
        #expect(!filtrado.tieneListos([criteria], fuente(datos)))
    }

    @Test("Un movimiento borrado mientras se preparaba no se lee ni se cuenta")
    func filtrado_sinLoBorradoEnMedio() async throws {
        let (datos, context) = try await datosSembrados()
        let filtrado = FiltradoDeEstadisticas()
        let criteria = FilterCriteria(dateInterval: nil)
        let antes = filtrado.filtrar(fuente(datos), criteria: criteria)
        let borrado = try #require(antes.first)
        let id = borrado.persistentModelID
        context.delete(borrado)
        // El contenedor aún no recargó: su arreglo sigue trayendo la fila.
        #expect(datos.allTransactions.contains { $0.persistentModelID == id })
        #expect(!fuente(datos).vivas.contains { $0.persistentModelID == id })
        let despues = filtrado.filtrar(fuente(datos, generacion: 2), criteria: criteria)
        #expect(despues.count == antes.count - 1)
        #expect(!despues.contains { $0.persistentModelID == id })
        context.rollback()
    }

    @Test("«Tu dinero hoy» por tramos es la cifra de siempre", arguments: [true, false])
    func dinero_igualQueDeUnaVez(incluyeGrupos: Bool) async throws {
        let (datos, _) = try await datosSembrados()
        let money = StatsHeroMoneySource(accounts: datos.accounts, transactions: datos.allTransactions, dataGeneration: 1)
        let primera = try #require(datos.accounts.first).persistentModelID
        for (elegidas, ocultas) in [(Set<PersistentIdentifier>(), Set<PersistentIdentifier>()), ([primera], []), ([], [primera])] {
            for cierre in [Date.now, DetailPeriod.lastMonth.dateInterval().end] {
                let inputs = StatsHeroMoneyInputs(
                    needed: true, generation: 1, transactionCount: money.transactions.count, accountScopes: [],
                    currencyCode: "PEN", includeGroups: incluyeGrupos, overrides: "", selectedAccountIDs: elegidas,
                    excludedAccountIDs: ocultas, closedAt: cierre)
                let antes = StatsMoneyTodayLogic.figure(
                    accounts: money.accounts, transactions: money.transactions, currencyCode: "PEN",
                    includeGroups: incluyeGrupos, selectedAccountIDs: elegidas, excludedAccountIDs: ocultas,
                    overrides: "", asOf: cierre)
                let ahora = try await DineroPorTramos.figura(
                    money, inputs: inputs, cesion: CesionDelHilo(limite: .zero, sigue: { true }))
                #expect(antes == ahora)
            }
        }
    }

    // MARK: - Cableado

    private static func codigo(_ ruta: String) throws -> String {
        let raiz = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
            .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.hasPrefix("//") }.joined(separator: "\n")
    }

    @Test("Las tarjetas piden el filtrado compartido: ninguna recorre la historia por su cuenta")
    func tarjetas_usanElFiltradoCompartido() throws {
        for ruta in ["Yala/App/Views/Statistics/TrendsTabView.swift", "Yala/App/Views/Statistics/CategoriesTabView.swift"] {
            let vista = try Self.codigo(ruta)
            #expect(!vista.contains("FilterService.filterForTrends("), "\(ruta)")
            #expect(!vista.contains("GroupBridgeStatsAdjustment.build("), "\(ruta)")
            #expect(vista.contains("try await filtrado.preparar("), "\(ruta)")
        }
    }

    /// Con un gasto guardado al entrar, la primera pasada (con los datos de antes) pisaba a la nueva.
    @Test("En Distribución, una petición nueva corta también la primera pasada y quita el esqueleto")
    func distribucion_loNuevoSustituyeALaPrimeraPasada() throws {
        let vista = try Self.codigo("Yala/App/Views/Statistics/CategoriesTabView.swift")
        let peticion = try #require(vista.range(of: "private func filtradosAlDia() -> Bool {"))
        let cuerpo = vista[peticion.upperBound...]
        let lista = try #require(cuerpo.range(of: "if preparacion.lista {"))
        let corta = try #require(cuerpo.range(of: "firstCalculationTask?.cancel()"))
        let prepara = try #require(cuerpo.range(of: "preparacion.tarea = Task"))
        // Después de `lista`: la primera pasada llama a `calculateData` y no puede cortarse a sí misma.
        #expect(lista.lowerBound < corta.lowerBound && corta.lowerBound < prepara.lowerBound)
        #expect(vista.contains("terminarPrimeraPasadaCortada()\n}\nlet interval"))
    }

    @Test("El esqueleto de Estadísticas se va sin fundido: lleva el título en su scroll")
    func esqueleto_noFundeElTitulo() throws {
        let vista = try Self.codigo("Yala/App/Views/Statistics/DetailContainerView.swift")
        #expect(vista.contains("StatisticsLoadingSkeleton()\n.transition(.identity)"))
    }
}
