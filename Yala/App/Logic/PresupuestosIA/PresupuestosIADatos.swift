//
//  PresupuestosIADatos.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3: lo que leen la tarjeta del detalle y «Presupuestos para ti». Una lectura
//  (presupuestos activos y movimientos de los últimos meses, con el neteo de grupos) y, de ella, las candidatas.
//

import Foundation
import SwiftData

@MainActor
enum PresupuestosIADatos {

    struct Lectura {
        var budgets: [Budget]
        var transacciones: [TransactionItem]
        var ajuste: GroupBridgeStatsAdjustment
    }

    /// Presupuestos activos y movimientos desde el inicio del mes de hace `HistoriaDelPresupuesto.mesesMaximos`.
    static func leer(context: ModelContext, now: Date = .now, calendar calendarioPedido: Calendar? = nil) -> Lectura? {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard let inicio = calendar.dateInterval(of: .month, for: now)?.start,
              let desde = calendar.date(byAdding: .month, value: -HistoriaDelPresupuesto.mesesMaximos, to: inicio)
        else { return nil }
        do {
            let budgets = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.isActive }))
            // Lo que espera su borrado con «Deshacer» no cuenta, como en Planificación (`RecordPendingDeletion`).
            let transacciones = RecordPendingDeletion.shared.visible(try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate<TransactionItem> { $0.date >= desde })))
            let ajuste = GroupBridgeStatsAdjustment.build(from: transacciones, context: context)
            return Lectura(budgets: budgets.filter { !$0.isDeleted }, transacciones: transacciones, ajuste: ajuste)
        } catch {
            #if DEBUG
            print("PresupuestosIADatos: Error: \(error)")
            #endif
            return nil
        }
    }

    /// El ajuste de un presupuesto, si toca y no se pospuso.
    static func ajuste(de budget: Budget, en lectura: Lectura, now: Date = .now,
                       calendar calendarioPedido: Calendar? = nil,
                       pospuestas pospuestasPedidas: SugerenciasPospuestas? = nil) -> CandidataPresupuesto? {
        let pospuestas = pospuestasPedidas ?? SugerenciasPospuestas()
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        let meses = HistoriaDelPresupuesto.meses(
            de: budget, transacciones: lectura.transacciones, ajuste: lectura.ajuste, now: now, calendar: calendar)
        return ajuste(de: budget, meses: meses, now: now, pospuestas: pospuestas)
    }

    private static func ajuste(de budget: Budget, meses: [MesDelPresupuesto], now: Date,
                               pospuestas: SugerenciasPospuestas) -> CandidataPresupuesto? {
        guard let c = PresupuestosIACandidatas.ajuste(
            nombre: budget.name, budgetID: budget.id, limite: budget.limitAmount, currencyCode: budget.currencyCode,
            meses: meses), !pospuestas.estaPospuesta(c.id, now: now) else { return nil }
        return c
    }

    /// Lo que enseña «Presupuestos para ti»: ajustes de los presupuestos mensuales y presupuestos nuevos para lo que no
    /// tiene presupuesto. `enLaNube` añade los comercios que más pesan (punto 7 y regla «Modo nube»).
    static func paraTi(_ lectura: Lectura, moneda: String, enLaNube: Bool, incluirGrupos: Bool = true,
                       converter: CurrencyConverting = CurrencyConverter.shared, now: Date = .now,
                       calendar calendarioPedido: Calendar? = nil,
                       pospuestas pospuestasPedidas: SugerenciasPospuestas? = nil)
        -> (mesesCompletos: Int, lista: Result<[CandidataPresupuesto], PresupuestosParaTiVacio>)
    {
        let pospuestas = pospuestasPedidas ?? SugerenciasPospuestas()
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        let meses = PresupuestosIACandidatas.mesesCompletos(transacciones: lectura.transacciones, now: now, calendar: calendar)
        let ajustes = lectura.budgets
            .filter { BudgetPeriodType(rawValue: $0.periodType) == .monthly }
            .compactMap { ajuste(de: $0, en: lectura, now: now, calendar: calendar, pospuestas: pospuestas) }

        var gasto = GastoPorSubcategoria(
            meses: meses, budgets: lectura.budgets, ajuste: lectura.ajuste, moneda: moneda, enLaNube: enLaNube,
            incluirGrupos: incluirGrupos, converter: converter, calendar: calendar)
        gasto.sumar(lectura.transacciones)
        return resultado(gasto, ajustes: ajustes, moneda: moneda, now: now, pospuestas: pospuestas)
    }

    private static func resultado(_ gasto: GastoPorSubcategoria, ajustes: [CandidataPresupuesto], moneda: String,
                                  now: Date, pospuestas: SugerenciasPospuestas)
        -> (mesesCompletos: Int, lista: Result<[CandidataPresupuesto], PresupuestosParaTiVacio>)
    {
        let nuevos = PresupuestosIACandidatas.nuevos(
            gasto.sinPresupuesto, gastoTipicoDelMes: gasto.gastoTipico, currencyCode: moneda)
            .filter { !pospuestas.estaPospuesta($0.id, now: now) }
        let meses = gasto.meses.count
        return (meses, PresupuestosIACandidatas.lista(mesesCompletos: meses, ajustes: ajustes, nuevos: nuevos))
    }

    // MARK: - Por tramos (YAL-912)

    /// La lectura de `leer` sin volver a la base: los movimientos salen de los que ya leyó la predicción
    /// (`MovimientosDePresupuestos`), con su misma ventana y sin lo que espera su borrado.
    static func leerPorTramos(context: ModelContext, dataVersion: Int, cesion: CesionDelHilo, now: Date = .now,
                              calendar calendarioPedido: Calendar? = nil) async throws -> Lectura? {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard let inicio = calendar.dateInterval(of: .month, for: now)?.start,
              let desde = calendar.date(byAdding: .month, value: -HistoriaDelPresupuesto.mesesMaximos, to: inicio)
        else { return nil }
        let compartidos = try await MovimientosDePresupuestos.shared.leer(
            dataVersion: dataVersion, context: context, now: now)
        try await cesion.ceder()
        let recientes = try await cesion.porTrozos(compartidos.transacciones, tamano: CesionDelHilo.cadaCuantos) {
            $0.filter { $0.sigueEnElAlmacen && $0.date >= desde }
        }
        let budgets = try context.fetch(FetchDescriptor<Budget>(predicate: #Predicate<Budget> { $0.isActive }))
        return Lectura(budgets: budgets.filter { !$0.isDeleted },
                       transacciones: RecordPendingDeletion.shared.visible(recientes.filter(\.sigueEnElAlmacen)),
                       ajuste: compartidos.ajuste)
    }

    /// `paraTi` cediendo el hilo. Mismo resultado: las dos suman con `GastoPorSubcategoria` y `HistoriaDelPresupuesto`.
    static func paraTiPorTramos(_ lectura: Lectura, moneda: String, enLaNube: Bool, incluirGrupos: Bool = true,
                                converter: CurrencyConverting = CurrencyConverter.shared, now: Date = .now,
                                calendar calendarioPedido: Calendar? = nil,
                                pospuestas pospuestasPedidas: SugerenciasPospuestas? = nil,
                                cesion: CesionDelHilo) async throws
        -> (mesesCompletos: Int, lista: Result<[CandidataPresupuesto], PresupuestosParaTiVacio>)
    {
        let pospuestas = pospuestasPedidas ?? SugerenciasPospuestas()
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        // Una fila borrada mientras se cede el hilo no se lee: queda fuera de todo mes.
        let indice = try await IndiceFechasMovimientos.armar(
            lectura.transacciones, fecha: { $0.sigueEnElAlmacen ? $0.date : .distantFuture }, cesion: cesion)
        let vivas = lectura.transacciones.filter(\.sigueEnElAlmacen)
        let meses = PresupuestosIACandidatas.mesesCompletos(transacciones: vivas, now: now, calendar: calendar)
        let primero = vivas.map(\.date).min()
        var ajustes: [CandidataPresupuesto] = []
        for budget in lectura.budgets where budget.modelContext != nil && !budget.isDeleted {
            guard BudgetPeriodType(rawValue: budget.periodType) == .monthly else { continue }
            let historia = HistoriaDelPresupuesto.meses(
                de: budget, primerMovimiento: primero, ajuste: lectura.ajuste, now: now, calendar: calendar,
                movimientosEn: { indice.elementos(en: $0).filter(\.sigueEnElAlmacen) })
            if let c = ajuste(de: budget, meses: historia, now: now, pospuestas: pospuestas) { ajustes.append(c) }
            try await cesion.cederSiToca()
        }
        var gasto = GastoPorSubcategoria(
            meses: meses, budgets: lectura.budgets.filter { $0.modelContext != nil }, ajuste: lectura.ajuste,
            moneda: moneda, enLaNube: enLaNube, incluirGrupos: incluirGrupos, converter: converter, calendar: calendar)
        for desde in stride(from: 0, to: lectura.transacciones.count, by: CesionDelHilo.cadaCuantos) {
            let hasta = min(desde + CesionDelHilo.cadaCuantos, lectura.transacciones.count)
            gasto.sumar(lectura.transacciones[desde..<hasta].filter(\.sigueEnElAlmacen))
            try await cesion.cederSiToca()
        }
        return resultado(gasto, ajustes: ajustes, moneda: moneda, now: now, pospuestas: pospuestas)
    }

    // MARK: - La suma

    /// Lo gastado por mes en cada subcategoría sin presupuesto. Una sola suma para la hoja y para la burbuja.
    private struct GastoPorSubcategoria {
        let meses: [Date]
        let ajuste: GroupBridgeStatsAdjustment
        let moneda: String
        let enLaNube: Bool
        let incluirGrupos: Bool
        let converter: CurrencyConverting
        let calendar: Calendar
        private let cubiertas: Set<UUID>
        private var porSub: [UUID: (nombre: String, totales: [Double], comercios: [String: Double], dudoso: Double)] = [:]
        private var totalDelMes: [Double]

        @MainActor
        init(meses: [Date], budgets: [Budget], ajuste: GroupBridgeStatsAdjustment, moneda: String, enLaNube: Bool,
             incluirGrupos: Bool, converter: CurrencyConverting, calendar: Calendar) {
            self.meses = meses
            self.ajuste = ajuste
            self.moneda = moneda
            self.enLaNube = enLaNube
            self.incluirGrupos = incluirGrupos
            self.converter = converter
            self.calendar = calendar
            // Lo que ya tiene presupuesto no se propone otra vez.
            var cubiertas = Set<UUID>()
            for b in budgets { cubiertas.formUnion(b.resolvedSubcategoryIDs() ?? []) }
            self.cubiertas = cubiertas
            totalDelMes = Array(repeating: 0.0, count: meses.count)
        }

        @MainActor
        mutating func sumar(_ transacciones: [TransactionItem]) {
            for tx in transacciones {
                // Una liquidación de grupo no es gasto de una categoría; un gasto de grupo cuenta solo «mi parte» (`ajuste`)
                // y solo si la persona cuenta los grupos en sus cifras (`BridgedTransactionFilter`).
                guard tx.splitSettlementID == nil,
                      BridgedTransactionFilter.shouldInclude(splitExpenseID: tx.splitExpenseID, splitSettlementID: nil,
                                                             includeGroupsToggle: incluirGrupos),
                      tx.balanceAdjustmentType == nil, !TransactionClassificationLogic.isIncome(tx),
                      !ajuste.isSuppressed(tx),
                      let i = meses.lastIndex(where: { tx.date >= $0 }),
                      BudgetPeriodInterval.month(startingAt: meses[i], calendar: calendar).contains(tx.date)
                else { continue }
                // La regla de toda suma de gastos (`currency-fx.md`): el guardado si se puede creer, si no reconvertido; la
                // pata real de un gasto de grupo cuenta solo «mi parte» (`ajuste`).
                let resuelto = CashFlowCalculator.resolvedAmount(
                    tx, currencyCode: moneda, adjustment: ajuste, converter: converter)
                let monto = BudgetsViewModel.spentContribution(resuelto.value)
                totalDelMes[i] += monto
                guard let sub = tx.subcategory, !cubiertas.contains(sub.shortcutID) else { continue }
                var entrada = porSub[sub.shortcutID] ?? (sub.name, Array(repeating: 0, count: meses.count), [:], 0)
                entrada.totales[i] += monto
                entrada.dudoso += resuelto.approximateMagnitude
                if enLaNube, let nota = tx.note?.trimmingCharacters(in: .whitespacesAndNewlines), !nota.isEmpty {
                    entrada.comercios[nota, default: 0] += monto
                }
                porSub[sub.shortcutID] = entrada
            }
        }

        var gastoTipico: Double {
            meses.isEmpty ? 0 : totalDelMes.reduce(0, +) / Double(meses.count)
        }

        var sinPresupuesto: [PresupuestosIACandidatas.GastoSinPresupuesto] {
            porSub.map { id, v in
                PresupuestosIACandidatas.GastoSinPresupuesto(
                    subcategoryID: id, nombre: v.nombre, totalesPorMes: v.totales,
                    comercios: v.comercios.filter { $0.value > 0 }.sorted { $0.value > $1.value }.prefix(3).map(\.key),
                    dudoso: v.dudoso)
            }
        }
    }
}
