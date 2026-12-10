//
//  LimiteDelPresupuestoResolver.swift
//  Yala
//
//  La entrada de todas las pantallas al límite del mes de un presupuesto: Planificación (fila, detalle, gráficas, cupo
//  del día), Panel (tarjeta y fila), Salud financiera, Insights, el widget (por `WidgetDataCache`), el contexto de Yala IA
//  y los avisos de presupuesto. Ninguna lee `limitAmount` a pelo: así una cifra por regla cuadra en todas.
//
//  Para cuadrar no basta con la misma función: hace falta la misma ENTRADA. Cada pantalla tiene su propia ventana de
//  movimientos (el widget, 90 días; el Panel, el período), así que la regla no usa la del que llama: lee la suya del
//  almacén del presupuesto (el mes y los 6 anteriores, lo que mira la detección de fijos del Flujo de caja). Se apunta
//  por guardado (`StoreSaveCounter`) y por día: el recálculo de una pantalla no vuelve a leer el almacén.
//
//  Un presupuesto con monto fijo (todos los de antes) ni lee ni apunta nada: devuelve `limitAmount` tal cual.
//

import Foundation
import SwiftData

extension LimiteDelPresupuesto {

    /// El límite de `budget` en el período `intervalo` (el mes que cierra en 23:59:59 para un mensual), visto en `ahora`.
    /// `contexto` solo hace falta para un presupuesto que aún no está en el almacén (la vista previa del editor); si no,
    /// se usa el del propio presupuesto. `converter` es inyectable en tests.
    static func delPeriodo(
        _ budget: Budget,
        intervalo: DateInterval,
        ahora: Date = .now,
        contexto: ModelContext? = nil,
        converter: (any CurrencyConverting)? = nil,
        calendar: Calendar = userConfiguredCalendar()
    ) -> Resultado {
        let regla = Regla(guardada: budget.limitRule)
        guard regla != .fijo, admiteRegla(periodType: budget.periodType) else {
            return .fijo(budget.limitAmount, elegida: regla)
        }
        guard let context = contexto ?? budget.modelContext else {
            return .fijo(budget.limitAmount, elegida: regla)
        }
        let mes = BudgetPeriodInterval.month(
            startingAt: calendar.dateInterval(of: .month, for: intervalo.start)?.start ?? intervalo.start,
            calendar: calendar
        )
        let clave = Memo.Clave(
            presupuesto: budget.id, regla: regla, porcentaje: budget.limitRulePercent, fijo: budget.limitAmount,
            divisa: budget.currencyCode, filtros: Memo.firmaDeFiltros(budget), mes: mes.start,
            dia: calendar.startOfDay(for: ahora),
            // «Considerar a futuro» del Flujo de caja es una preferencia, no un guardado: va en la clave.
            fijosApagados: regla == .segunIngresos ? FlujoFijosAFuturo.excluidos().sorted().joined(separator: ",") : ""
        )
        // Lo que aún no se guardó no está en la clave: con cambios pendientes se calcula sin apuntar.
        let apunta = contexto == nil && converter == nil && !context.hasChanges
        if apunta, let apuntado = Memo.leer(clave) { return apuntado }

        let resultado = calcular(budget, regla: regla, mes: mes, ahora: ahora, context: context,
                                 converter: converter ?? CurrencyConverter.shared, calendar: calendar)
        if apunta { Memo.guardar(resultado, en: clave) }
        return resultado
    }

    /// El límite del período EN CURSO del presupuesto (`BudgetPeriodInterval.current`), el que usan el Panel, Insights,
    /// los avisos y el widget.
    static func enCurso(_ budget: Budget, ahora: Date = .now, calendar: Calendar = userConfiguredCalendar()) -> Resultado {
        delPeriodo(budget, intervalo: BudgetPeriodInterval.current(for: budget, now: ahora, calendar: calendar),
                   ahora: ahora, calendar: calendar)
    }

    /// Solo la cifra del período en curso.
    static func limiteEnCurso(_ budget: Budget, ahora: Date = .now) -> Double {
        enCurso(budget, ahora: ahora).limite
    }

    // MARK: - Cálculo

    private static func calcular(
        _ budget: Budget,
        regla: Regla,
        mes: DateInterval,
        ahora: Date,
        context: ModelContext,
        converter: any CurrencyConverting,
        calendar: Calendar
    ) -> Resultado {
        guard let desde = calendar.date(byAdding: .month, value: -FlujoProyeccionInteligente.Umbrales.mesesVentana,
                                        to: mes.start) else {
            return .fijo(budget.limitAmount, elegida: regla)
        }
        let historia: [TransactionItem]
        let primerMovimiento: Date?
        do {
            let hasta = mes.end
            historia = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.date >= desde && $0.date <= hasta }
            ))
            var primero = FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date)])
            primero.fetchLimit = 1
            primerMovimiento = try context.fetch(primero).first?.date
        } catch {
            #if DEBUG
            print("LimiteDelPresupuesto: Error: no se pudieron leer los movimientos: \(error)")
            #endif
            return .fijo(budget.limitAmount, elegida: regla)
        }
        let adjustment = GroupBridgeStatsAdjustment.build(from: historia, context: context, converter: converter)
        switch regla {
        case .fijo:
            return .fijo(budget.limitAmount)
        case .segunIngresos:
            let ingresos = LimiteDelPresupuestoEntrada.ingresosDelMes(
                historia: historia, mes: mes, ahora: ahora, divisa: budget.currencyCode, primerMes: primerMovimiento,
                adjustment: adjustment, converter: converter, excluidos: FlujoFijosAFuturo.excluidos(),
                calendar: calendar
            )
            return segunIngresos(ingresos, porcentaje: budget.limitRulePercent, limiteFijo: budget.limitAmount)
        case .segunGasto:
            let meses = LimiteDelPresupuestoEntrada.mesesDeGasto(
                budget: budget, historia: historia, mes: mes, primerMes: primerMovimiento,
                adjustment: adjustment, converter: converter, calendar: calendar
            )
            return segunGasto(gastoTipico(meses), limiteFijo: budget.limitAmount)
        }
    }

    // MARK: - Memo

    /// Lo calculado, por guardado y por día. Un guardado de cualquier contexto (`StoreSaveCounter`) o un día nuevo lo
    /// vacía entero: lo que la regla lee pudo cambiar.
    enum Memo {
        struct Clave: Hashable {
            let presupuesto: UUID
            let regla: Regla
            let porcentaje: Double
            let fijo: Double
            let divisa: String
            let filtros: String
            let mes: Date
            let dia: Date
            let fijosApagados: String
        }

        private static var guardados: [Clave: Resultado] = [:]
        private static var guardadoVisto = -1

        static func leer(_ clave: Clave) -> Resultado? {
            vaciarSiCambio()
            return guardados[clave]
        }

        static func guardar(_ resultado: Resultado, en clave: Clave) {
            vaciarSiCambio()
            guardados[clave] = resultado
        }

        /// Para los tests: empezar de cero.
        static func vaciar() {
            guardados = [:]
            guardadoVisto = -1
        }

        private static func vaciarSiCambio() {
            let ahora = StoreSaveCounter.shared.count
            if ahora != guardadoVisto {
                guardados = [:]
                guardadoVisto = ahora
            }
        }

        /// Lo que decide qué gastos cuenta el presupuesto. Cambiarlo sin guardar no pasa por aquí (no se apunta).
        static func firmaDeFiltros(_ budget: Budget) -> String {
            [budget.subcategoryIDs ?? "-", budget.accountIDs ?? "-", budget.tagIDs ?? "-", budget.natures ?? "-",
             budget.includeSharedExpenses ? "1" : "0"].joined(separator: "|")
        }
    }
}
