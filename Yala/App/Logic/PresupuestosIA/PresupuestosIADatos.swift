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

        // Lo que ya tiene presupuesto no se propone otra vez.
        var cubiertas = Set<UUID>()
        for b in lectura.budgets { cubiertas.formUnion(b.resolvedSubcategoryIDs() ?? []) }

        var porSub: [UUID: (nombre: String, totales: [Double], comercios: [String: Double], dudoso: Double)] = [:]
        var totalDelMes = Array(repeating: 0.0, count: meses.count)
        for tx in lectura.transacciones {
            // Una liquidación de grupo no es gasto de una categoría; un gasto de grupo cuenta solo «mi parte» (`ajuste`)
            // y solo si la persona cuenta los grupos en sus cifras (`BridgedTransactionFilter`).
            guard tx.splitSettlementID == nil,
                  BridgedTransactionFilter.shouldInclude(splitExpenseID: tx.splitExpenseID, splitSettlementID: nil,
                                                         includeGroupsToggle: incluirGrupos),
                  tx.balanceAdjustmentType == nil, !TransactionClassificationLogic.isIncome(tx),
                  !lectura.ajuste.isSuppressed(tx),
                  let i = meses.lastIndex(where: { tx.date >= $0 }),
                  BudgetPeriodInterval.month(startingAt: meses[i], calendar: calendar).contains(tx.date)
            else { continue }
            // La regla de toda suma de gastos (`currency-fx.md`): el guardado si se puede creer, si no reconvertido; la
            // pata real de un gasto de grupo cuenta solo «mi parte» (`ajuste`).
            let resuelto = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: moneda, adjustment: lectura.ajuste, converter: converter)
            let monto = abs(resuelto.value)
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
        let gastoTipico = meses.isEmpty ? 0 : totalDelMes.reduce(0, +) / Double(meses.count)
        let gastos = porSub.map { id, v in
            PresupuestosIACandidatas.GastoSinPresupuesto(
                subcategoryID: id, nombre: v.nombre, totalesPorMes: v.totales,
                comercios: v.comercios.sorted { $0.value > $1.value }.prefix(3).map(\.key), dudoso: v.dudoso)
        }
        let nuevos = PresupuestosIACandidatas.nuevos(gastos, gastoTipicoDelMes: gastoTipico, currencyCode: moneda)
            .filter { !pospuestas.estaPospuesta($0.id, now: now) }
        return (meses.count, PresupuestosIACandidatas.lista(mesesCompletos: meses.count, ajustes: ajustes, nuevos: nuevos))
    }
}
