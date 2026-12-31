//
//  HistoriaDelPresupuesto.swift
//  Yala
//
//  Presupuestos y avisos con IA 2.4, lote 3. Los meses completos anteriores de un presupuesto mensual, con lo gastado
//  día a día, sumado con la MISMA regla que Planificación, el Panel y las alertas (`BudgetsViewModel.filterTransactions`
//  y `budgetAmountChecked`, `.claude/rules/ingreso-gasto.md`). Cada mes cierra en su 23:59:59 (`BudgetPeriodInterval`).
//

import Foundation

enum HistoriaDelPresupuesto {

    /// Cuántos meses completos se miran como mucho.
    static let mesesMaximos = 6

    /// Los meses completos anteriores al de `now`, del más viejo al más reciente. Solo los que caen enteros después de la
    /// creación del presupuesto o de su primer movimiento: un mes sin nada antes de empezar a registrar no es historia.
    static func meses(
        de budget: Budget,
        transacciones: [TransactionItem],
        ajuste: GroupBridgeStatsAdjustment = .none,
        now: Date = .now,
        calendar calendarioPedido: Calendar? = nil,
        limites limitesPedidos: LimitesAnterioresDelPresupuesto? = nil
    ) -> [MesDelPresupuesto] {
        meses(
            de: budget, primerMovimiento: transacciones.map(\.date).min(), ajuste: ajuste, now: now,
            calendar: calendarioPedido, limites: limitesPedidos, movimientosEn: { _ in transacciones })
    }

    /// Lo mismo con los movimientos pedidos mes a mes (YAL-912): quien mira varios presupuestos busca el primer movimiento
    /// una vez y saca cada mes de un índice, en vez de recorrer toda la lista seis veces por presupuesto.
    /// `movimientosEn` puede devolver de más: el filtro del presupuesto vuelve a mirar la fecha.
    static func meses(
        de budget: Budget,
        primerMovimiento: Date?,
        ajuste: GroupBridgeStatsAdjustment,
        now: Date,
        calendar calendarioPedido: Calendar?,
        limites limitesPedidos: LimitesAnterioresDelPresupuesto? = nil,
        movimientosEn: (DateInterval) -> [TransactionItem]
    ) -> [MesDelPresupuesto] {
        let limites = limitesPedidos ?? LimitesAnterioresDelPresupuesto()
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard BudgetPeriodType(rawValue: budget.periodType) == .monthly,
              let inicioDeEsteMes = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        // Desde cuándo hay registros: el primer movimiento de la persona (cualquiera), no el del presupuesto.
        guard let primerMovimiento else { return [] }
        let primerMesCompleto: Date = {
            let inicio = calendar.dateInterval(of: .month, for: primerMovimiento)?.start ?? primerMovimiento
            // El mes del primer movimiento solo cuenta si empezó a registrar el día 1.
            if calendar.startOfDay(for: primerMovimiento) == inicio { return inicio }
            return calendar.date(byAdding: .month, value: 1, to: inicio) ?? inicio
        }()

        var resultado: [MesDelPresupuesto] = []
        for atras in (1...mesesMaximos).reversed() {
            guard let inicio = calendar.date(byAdding: .month, value: -atras, to: inicioDeEsteMes),
                  inicio >= primerMesCompleto else { continue }
            let intervalo = BudgetPeriodInterval.month(startingAt: inicio, calendar: calendar)
            let dias = calendar.range(of: .day, in: .month, for: inicio)?.count ?? 30
            var porDia = Array(repeating: 0.0, count: dias)
            var dudoso = 0.0
            let filtradas = BudgetsViewModel.filterTransactions(
                movimientosEn(intervalo), forBudget: budget, in: intervalo, adjustment: ajuste)
            for tx in filtradas {
                let dia = calendar.component(.day, from: tx.date)
                guard dia >= 1, dia <= dias else { continue }
                let valor = BudgetsViewModel.budgetAmountChecked(of: tx, in: budget.currencyCode, adjustment: ajuste)
                porDia[dia - 1] += BudgetsViewModel.spentContribution(valor.value)
                dudoso += valor.approximateMagnitude
            }
            var acumulado = 0.0
            let acumuladoPorDia = porDia.map { acumulado += $0; return acumulado }
            resultado.append(MesDelPresupuesto(
                inicio: inicio, total: acumulado, acumuladoPorDia: acumuladoPorDia,
                limite: limites.limite(de: budget.id, enElMes: inicio, calendar: calendar) ?? budget.limitAmount,
                dudoso: dudoso))
        }
        return resultado
    }
}

/// El límite que tenía un presupuesto en los meses anteriores a «Usar S/ X». Al usar una sugerencia el límite cambia
/// desde el mes en curso, y los meses pasados se siguen juzgando con el suyo (la buena racha, la historia de las
/// sugerencias). Vive en el App Group de este teléfono, no en el modelo: `Budget` no se toca en este lote.
struct LimitesAnterioresDelPresupuesto {
    static let prefijo = "presupuestosIA.limiteAnterior."

    var defaults: UserDefaults = Ajustes24Almacen.defaults

    private struct Tramo: Codable, Equatable {
        /// Último mes (su día 1) en que valía `limite`.
        var hasta: Date
        var limite: Double
    }

    private func tramos(_ id: UUID) -> [Tramo] {
        guard let data = defaults.data(forKey: Self.prefijo + id.uuidString) else { return [] }
        do {
            return try JSONDecoder().decode([Tramo].self, from: data)
        } catch {
            #if DEBUG
            print("LimitesAnterioresDelPresupuesto: Error: \(error)")
            #endif
            return []
        }
    }

    /// Apunta que hasta el mes anterior a `desde` el límite era `anterior`.
    func apuntar(_ id: UUID, anterior: Double, cambiaDesde desde: Date, calendar calendarioPedido: Calendar? = nil) {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard let inicio = calendar.dateInterval(of: .month, for: desde)?.start,
              let hasta = calendar.date(byAdding: .month, value: -1, to: inicio) else { return }
        var lista = tramos(id).filter { $0.hasta < hasta }
        lista.append(Tramo(hasta: hasta, limite: anterior))
        do {
            defaults.set(try JSONEncoder().encode(lista), forKey: Self.prefijo + id.uuidString)
        } catch {
            #if DEBUG
            print("LimitesAnterioresDelPresupuesto: Error: \(error)")
            #endif
        }
    }

    /// El límite de ese mes si se cambió después; `nil` si sigue siendo el de hoy.
    func limite(de id: UUID, enElMes mes: Date, calendar calendarioPedido: Calendar? = nil) -> Double? {
        let calendar = calendarioPedido ?? userConfiguredCalendar()
        guard let inicio = calendar.dateInterval(of: .month, for: mes)?.start else { return nil }
        return tramos(id).sorted { $0.hasta < $1.hasta }.first { inicio <= $0.hasta }?.limite
    }
}
