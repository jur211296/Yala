//
//  PresupuestosPorTramosTests.swift
//  YalaTests / RendimientoArreglosAlta
//
//  YAL-912, lote 1. Presupuestos se pinta sin esperar la predicción ni «Presupuestos para ti»: las dos calculan por tramos
//  y comparten la lectura. Aquí se fija que las cifras son las de antes, que se lee una vez y que la fila reserva su sitio.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@Suite("YAL-912 · Presupuestos por tramos", .serialized)
@MainActor
struct PresupuestosPorTramosTests {

    private func almacenSembrado() async throws -> ModelContext {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("RendAlta-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        TestSimulatorJanitor.retireAtExit(dir)
        let container = try EstadisticasAlmacenDePrueba.contenedor(en: dir)
        await EstadisticasAlmacenDePrueba.sembrarVolumen(en: container)
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func mensuales(_ context: ModelContext) throws -> [Budget] {
        let todos = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.isActive }))
        return todos.filter { $0.periodType == BudgetPeriodType.monthly.rawValue }
    }

    private func cesion(_ limite: Duration = .zero) -> CesionDelHilo { CesionDelHilo(limite: limite, sigue: { true }) }

    /// Las dos lecturas llegan sin orden fijo, y sumar los mismos `Double` en otro orden cambia el último decimal: los
    /// importes se comparan a medio céntimo (0,005) y todo lo demás, con igualdad.
    private func mismaPrediccion(_ a: PrediccionGasto.Resultado, _ b: PrediccionGasto.Resultado) -> Bool {
        func mismo(_ x: Double, _ y: Double) -> Bool { x == y || abs(x - y) < 0.005 }
        switch (a, b) {
        case (.pagosPlanificados(let x), .pagosPlanificados(let y)):
            return mismo(x, y)
        case (.prediccion(let x), .prediccion(let y)):
            return mismo(x.gastado, y.gastado) && mismo(x.cierre, y.cierre)
                && mismo(x.minimo, y.minimo) && mismo(x.maximo, y.maximo) && mismo(x.lineaRecta, y.lineaRecta)
                && x.meses == y.meses && x.certeza == y.certeza
                && x.diaDesde == y.diaDesde && x.diaHasta == y.diaHasta && x.diasPesados == y.diasPesados
                && x.aislados.count == y.aislados.count
                && zip(x.aislados, y.aislados).allSatisfy { $0.mes == $1.mes && $0.dia == $1.dia && mismo($0.importe, $1.importe) }
        default:
            return a == b
        }
    }

    @Test("Los montos previstos son los mismos que calculados de una vez")
    func prediccion_igualQueDeUnaVez() async throws {
        let context = try await almacenSembrado()
        let budgets = try mensuales(context)
        try #require(!budgets.isEmpty)
        let calendar = Calendar.current
        let ahora = Date.now
        let ventana = try #require(PrediccionGastoEntrada.ventanaDePresupuesto(now: ahora, calendar: calendar))

        // Como se leía antes: la tabla entera del intervalo, de una vez y con su propio ajuste.
        let desde = ventana.start, hasta = ventana.end
        let deAntes = try context.fetch(FetchDescriptor<TransactionItem>(
            predicate: #Predicate<TransactionItem> { $0.date >= desde && $0.date <= hasta }))
        let ajusteDeAntes = GroupBridgeStatsAdjustment.build(from: deAntes, context: context)
        let lectura = try await MovimientosDePresupuestos().leer(
            dataVersion: SessionState.shared.dataVersion, context: context, now: ahora, calendar: calendar)
        let primerMes = calendar.date(byAdding: .month, value: -11, to: ventana.start)

        var conHistoria = 0
        for budget in budgets {
            let antes = PrediccionGastoEntrada.movimientos(
                de: budget, en: deAntes, intervalo: ventana, adjustment: ajusteDeAntes, calendar: calendar)
            let tramos = cesion()
            let porTramos = try await PrediccionGastoEntrada.movimientosPorTramos(
                de: budget, en: lectura.transacciones, intervalo: ventana, adjustment: lectura.ajuste,
                calendar: calendar, cesion: tramos)
            #expect(antes.count == porTramos.count)
            #expect(tramos.cesiones > 0, "no cedió el hilo")
            if !antes.isEmpty { conHistoria += 1 }
            let a = PrediccionGasto.predecir(gastado: 321, historia: antes, primerMes: primerMes, hoy: ahora, calendar: calendar)
            let b = PrediccionGasto.predecir(gastado: 321, historia: porTramos, primerMes: primerMes, hoy: ahora, calendar: calendar)
            #expect(mismaPrediccion(a, b), "\(budget.name): \(a) frente a \(b)")
        }
        #expect(conHistoria > 0, "ningún presupuesto de la semilla tiene historia: el test no prueba nada")
    }

    @Test("La propuesta es la misma que de una vez")
    func propuesta_igualQueDeUnaVez() async throws {
        let context = try await almacenSembrado()
        let defaults = makeIsolatedDefaults(prefix: "RendAlta")
        let pospuestas = SugerenciasPospuestas(defaults: defaults)
        let deAntes = try #require(PresupuestosIADatos.leer(context: context))
        let antes = PresupuestosIADatos.paraTi(deAntes, moneda: "PEN", enLaNube: true, pospuestas: pospuestas)
        let lectura = try #require(try await PresupuestosIADatos.leerPorTramos(
            context: context, dataVersion: SessionState.shared.dataVersion, cesion: cesion()))
        #expect(Set(lectura.transacciones.map(\.persistentModelID)) == Set(deAntes.transacciones.map(\.persistentModelID)))
        let ahora = try await PresupuestosIADatos.paraTiPorTramos(
            lectura, moneda: "PEN", enLaNube: true, pospuestas: pospuestas, cesion: cesion())
        #expect(antes.mesesCompletos == ahora.mesesCompletos)
        #expect(antes.lista == ahora.lista)
    }

    @Test("Quien llega con una lectura en marcha comparte la misma")
    func lectura_unaSola() async throws {
        let context = try await almacenSembrado()
        let compartida = MovimientosDePresupuestos()
        let version = SessionState.shared.dataVersion
        async let a = compartida.leer(dataVersion: version, context: context)
        async let b = compartida.leer(dataVersion: version, context: context)
        let (una, otra) = try await (a, b)
        #expect(una.transacciones.count == otra.transacciones.count)
        #expect(!una.transacciones.isEmpty)
        #expect(compartida.lecturas == 1)
    }

    @Test("La fila reserva su línea y la cifra sale después, sin pedirse otra vez")
    func fila_reservaYLuegoEnsena() async throws {
        let context = try await almacenSembrado()
        let budget = try #require(try mensuales(context).first)
        let memoria = PrediccionPresupuestoMemoria()
        let version = SessionState.shared.dataVersion
        func estado() -> PrediccionPresupuestoMemoria.Estado? {
            memoria.estado(budget: budget, gastado: 250, daysRemaining: 10, dataVersion: version, context: context)
        }
        let primero = try #require(estado())
        try #require(!primero.lista, "la semilla tiene historia de sobra: la fila tendría que esperar")
        let pedido = try #require(primero.falta)
        memoria.pedir(pedido, budget: budget, gastado: 250, context: context)
        let limite = ContinuousClock.now + .seconds(10)
        while estado()?.falta != nil, ContinuousClock.now < limite { try await Task.sleep(for: .milliseconds(20)) }
        let final = try #require(estado())
        #expect(final.lista)
        #expect(final.falta == nil)
        #expect(memoria.estado(budget: budget, gastado: 250, daysRemaining: 0, dataVersion: version, context: context) == nil)
    }
}
