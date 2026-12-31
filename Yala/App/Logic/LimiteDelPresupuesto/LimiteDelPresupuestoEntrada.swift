//
//  LimiteDelPresupuestoEntrada.swift
//  Yala
//
//  Lo que la regla del límite lee de los movimientos (`LimiteDelPresupuesto`): los ingresos del mes con sus fijos, para
//  «según lo que ganas», y lo gastado en los meses anteriores con su propio filtro, para «según lo que gastas». Con las
//  mismas piezas que el Flujo de caja (`FlujoMotorMesEntrada.movimientos`, `FlujoProyeccionInteligente.detectar`) y que
//  Planificación (`BudgetsViewModel.filterTransactions`/`calculateSpending`), para que la cifra no tenga regla propia.
//

import Foundation
import SwiftData

enum LimiteDelPresupuestoEntrada {

    // MARK: - Según lo que ganas

    /// Los ingresos del mes `mes` (el intervalo que cierra en 23:59:59) en `divisa`, vistos en `ahora`. `historia` son los
    /// movimientos de la ventana (el mes y los 6 anteriores); `primerMes`, el del primer movimiento de toda la historia:
    /// un mes antes de empezar a usar Yala no es un mes sin ingresos.
    static func ingresosDelMes(
        historia: [TransactionItem],
        mes: DateInterval,
        ahora: Date,
        divisa: String,
        primerMes: Date?,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        excluidos: Set<String>,
        calendar: Calendar
    ) -> LimiteDelPresupuesto.IngresosDelMes {
        let inicioDeManana = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: ahora)) ?? ahora
        let movimientos = FlujoMotorMesEntrada.movimientos(
            historia, currencyCode: divisa, adjustment: adjustment, converter: converter,
            startOfTomorrow: inicioDeManana, calendar: calendar
        ).movimientos
        let inicioDelMes = mes.start
        let momento: LimiteDelPresupuesto.Momento
        if ahora < mes.start {
            momento = .futuro
        } else if ahora > mes.end {
            momento = .cerrado
        } else {
            momento = .enCurso(dia: calendar.component(.day, from: ahora))
        }
        // Lo cobrado: los ingresos reales del mes (lo fechado de mañana en adelante aún no llegó).
        let delMes = movimientos.filter { $0.esIngreso && $0.mes == inicioDelMes && !$0.esFechado }
        let cobrado = delMes.reduce(0.0) { $0 + $1.importe }
        // Lo de lo cobrado que salió de una tasa aproximada, con las mismas filas y la misma conversión (para su «≈»).
        var cobradoAproximado = 0.0
        for tx in historia where tx.date >= mes.start && tx.date <= mes.end && tx.date < inicioDeManana
            && tx.balanceAdjustmentType == nil && !adjustment.isSuppressed(tx)
            && TransactionClassificationLogic.isIncome(tx) {
            cobradoAproximado += CashFlowCalculator.resolvedAmount(
                tx, currencyCode: divisa, adjustment: adjustment, converter: converter
            ).approximateMagnitude
        }

        let lado = FlujoProyeccionInteligente.detectar(
            esIngreso: true, historia: movimientos,
            primerMes: primerMes.flatMap { calendar.dateInterval(of: .month, for: $0)?.start },
            mesEnCurso: inicioDelMes, calendar: calendar
        )
        let mesAnterior = calendar.date(byAdding: .month, value: -1, to: inicioDelMes)
        let delMesAnterior = movimientos.filter { $0.esIngreso && $0.mes == mesAnterior }
        let diasDelMes = calendar.range(of: .day, in: .month, for: inicioDelMes)?.count ?? 31
        let fijos: [LimiteDelPresupuesto.FijoDelMes] = lado.fijos.compactMap { fijo in
            // Un fijo que la persona apagó en «Considerar a futuro» del Flujo de caja tampoco cuenta aquí.
            guard !FlujoFijosAFuturo.estaApagado(fijo, en: excluidos) else { return nil }
            let recibido = delMes.filter { lado.fijoQueReconoce($0)?.clave == fijo.clave }
                .reduce(0.0) { $0 + $1.importe }
                + FlujoProyeccionInteligente.adelantado(fijo, enElMesAnterior: delMesAnterior, lado: lado)
            return LimiteDelPresupuesto.FijoDelMes(
                nombre: fijo.comercioVisible ?? fijo.subcategoriaNombre ?? fijo.categoria?.name,
                monto: fijo.monto,
                dia: min(max(fijo.dia, 1), diasDelMes),
                unaVezAlMes: fijo.unaVezAlMes,
                recibido: recibido
            )
        }
        return LimiteDelPresupuesto.IngresosDelMes(
            cobrado: LimiteDelPresupuesto.centimos(cobrado), fijos: fijos, momento: momento,
            cobradoAproximado: cobradoAproximado
        )
    }

    // MARK: - Según lo que gastas

    /// Los meses completos anteriores a `mes` (como mucho 3, y ninguno antes de `primerMes`), cada uno con lo gastado en
    /// el presupuesto y sus gastos uno a uno.
    static func mesesDeGasto(
        budget: Budget,
        historia: [TransactionItem],
        mes: DateInterval,
        primerMes: Date?,
        adjustment: GroupBridgeStatsAdjustment,
        converter: (any CurrencyConverting)?,
        calendar: Calendar
    ) -> [LimiteDelPresupuesto.MesDeGasto] {
        guard let primerMes, let primerInicio = calendar.dateInterval(of: .month, for: primerMes)?.start else {
            return []
        }
        var meses: [LimiteDelPresupuesto.MesDeGasto] = []
        for atras in 1...LimiteDelPresupuesto.mesesDeGastoTipico {
            guard let inicio = calendar.date(byAdding: .month, value: -atras, to: mes.start),
                  inicio >= primerInicio else { break }
            let intervalo = BudgetPeriodInterval.month(startingAt: inicio, calendar: calendar)
            let filtrados = BudgetsViewModel.filterTransactions(
                historia, forBudget: budget, in: intervalo, adjustment: adjustment
            )
            var total = 0.0
            var gastos: [LimiteDelPresupuesto.GastoAnterior] = []
            for tx in filtrados {
                let checked = BudgetsViewModel.budgetAmountChecked(
                    of: tx, in: budget.currencyCode, adjustment: adjustment, converter: converter
                )
                let importe = BudgetsViewModel.spentContribution(checked.value)
                total += importe
                gastos.append(.init(importe: importe, grupo: grupo(de: tx), aproximado: checked.approximateMagnitude))
            }
            meses.append(.init(mes: inicio, total: total, gastos: gastos))
        }
        return meses
    }

    /// El grupo de un gasto para saber si se repite: su subcategoría, su categoría o «sin categoría».
    static func grupo(de tx: TransactionItem) -> String {
        if let sub = tx.subcategory { return "s:\(sub.shortcutID.uuidString)" }
        if let cat = tx.category { return "c:\(cat.name)" }
        return "n"
    }
}
