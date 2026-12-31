//
//  PrediccionGastoEntrada.swift
//  Yala
//
//  De dónde sale lo que mira `PrediccionGasto`: los movimientos de una línea del Flujo de caja (con el reparto de
//  dueños del motor del mes, `FlujoMotorMes.Dueños`, y el alcance del saldo que usa su cifra) y los de un presupuesto
//  (con el filtro y la conversión de `BudgetsViewModel.calculateSpending`). Lo gastado del mes no se recalcula aquí: es
//  la cifra que la pantalla ya enseña, para que la predicción y lo que se ve salgan de la misma función.
//

import Foundation
import SwiftData

enum PrediccionGastoEntrada {

    // MARK: - Flujo de caja

    /// Los movimientos de cada línea del plan y el mes del primer movimiento de toda la historia.
    struct Flujo {
        let porLinea: [UUID: [FlujoMotorMes.Movimiento]]
        let primerMes: Date?
    }

    /// Una pasada por la historia: los movimientos que el reparto de dueños da a cada línea. `transactions` es el alcance
    /// del saldo (el de la cifra del mes); `historia`, todo, para saber desde cuándo hay registros.
    @MainActor
    static func flujo(
        lineasPlan: [CashFlowLine],
        transactions: [TransactionItem],
        historia: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        now: Date,
        calendar: Calendar
    ) -> Flujo {
        let lineas = FlujoDetalleLineaLogica.ordenDelPlan(lineasPlan).map { FlujoMotorMesEntrada.linea($0) }
        let startOfTomorrow = LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar).startOfTomorrow
        let movimientos = FlujoMotorMesEntrada.movimientos(
            transactions, currencyCode: currencyCode, adjustment: adjustment, converter: converter,
            startOfTomorrow: startOfTomorrow, calendar: calendar
        ).movimientos
        return Flujo(
            porLinea: repartir(movimientos, lineas: lineas),
            primerMes: primerMes(historia, calendar: calendar)
        )
    }

    /// `flujo` cediendo el hilo principal (YAL-913): el detalle del mes lo pedía de una vez, 60-80 ms en un iPhone 14,
    /// justo mientras la pantalla entraba. Mismo resultado y mismo orden que `flujo` con el alcance del saldo ya filtrado:
    /// cada trozo pasa por las mismas funciones y se juntan en su orden. Lanza `CancellationError` si `cesion` no sigue.
    ///
    /// - Parameter ajuste: el de los gastos de grupo, sobre toda la historia (mira un gasto entero, no se puede partir).
    @MainActor
    static func flujoPorTramos(
        lineasPlan: [CashFlowLine],
        accounts: [Account],
        historia: [TransactionItem],
        includeGroups: Bool,
        currencyCode: String,
        converter: any CurrencyConverting,
        now: Date,
        calendar: Calendar,
        cesion: CesionDelHilo,
        ajuste: @MainActor ([TransactionItem]) -> GroupBridgeStatsAdjustment
    ) async throws -> Flujo {
        // Quien lo pide espera a pintar: lo borrado mientras tanto no se lee.
        let historia = historia.filter { !$0.isDeleted && $0.modelContext != nil }
        // Lo que lee modelos que no son movimientos va antes de la primera cesión.
        let lineas = FlujoDetalleLineaLogica.ordenDelPlan(lineasPlan).map { FlujoMotorMesEntrada.linea($0) }
        let startOfTomorrow = LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar).startOfTomorrow
        let adjustment = ajuste(historia)
        try await cesion.cederSiToca()
        let movimientos = try await cesion.porTrozos(historia, tamano: CesionDelHilo.cadaCuantos) { trozo in
            // Entre dos trozos la persona puede borrar un registro: leer uno borrado aborta en iOS 27.x.
            let vivos = trozo.filter { !$0.isDeleted && $0.modelContext != nil }
            let alcance = FlujoMotorMesEntrada.alcanceDelSaldo(
                accounts: accounts.filter { !$0.isDeleted && $0.modelContext != nil },
                transactions: vivos, includeGroups: includeGroups
            )?.transactions ?? vivos
            return FlujoMotorMesEntrada.movimientos(
                alcance, currencyCode: currencyCode, adjustment: adjustment, converter: converter,
                startOfTomorrow: startOfTomorrow, calendar: calendar
            ).movimientos
        }
        try await cesion.cederSiToca()
        let meses = try await cesion.porTrozos(historia, tamano: CesionDelHilo.cadaCuantos) { trozo in
            primerMes(trozo.filter { $0.modelContext != nil }, calendar: calendar).map { [$0] } ?? []
        }
        return Flujo(porLinea: repartir(movimientos, lineas: lineas), primerMes: meses.min())
    }

    /// Los movimientos que el reparto de dueños da a cada línea (el mismo que `FlujoMotorMes.importesPorLinea`).
    static func repartir(
        _ movimientos: [FlujoMotorMes.Movimiento], lineas: [FlujoMotorMes.Linea]
    ) -> [UUID: [FlujoMotorMes.Movimiento]] {
        let dueños = FlujoMotorMes.Dueños(lineas: lineas)
        var result: [UUID: [FlujoMotorMes.Movimiento]] = [:]
        for mov in movimientos {
            guard case .linea(let id) = dueños.dueño(
                esIngreso: mov.esIngreso, categoriaID: mov.categoriaID, subcategoriaID: mov.subcategoriaID,
                pagoID: mov.pagoID
            ) else { continue }
            result[id, default: []].append(mov)
        }
        return result
    }

    /// La predicción de una línea del mes en curso: nada en un ingreso o en otro mes; en una línea de pagos
    /// planificados, lo que suman (`expectedAmount`, la cifra del motor del mes); si no, la curva.
    static func resultado(
        linea: CashFlowLineResult,
        esMesEnCurso: Bool,
        flujo: Flujo,
        now: Date,
        calendar: Calendar
    ) -> PrediccionGasto.Resultado? {
        guard esMesEnCurso, !linea.isIncome else { return nil }
        if linea.estimationMethod == .scheduled { return .pagosPlanificados(cierre: linea.expectedAmount) }
        return PrediccionGasto.predecir(
            gastado: linea.realAmount ?? 0, historia: flujo.porLinea[linea.lineID] ?? [],
            primerMes: flujo.primerMes, hoy: now, calendar: calendar
        )
    }

    /// El mes del primer movimiento de la persona (cualquier tipo: un ajuste de saldo también dice que ya usaba Yala).
    static func primerMes(_ historia: [TransactionItem], calendar: Calendar) -> Date? {
        var primero: Date?
        for tx in historia where !tx.isDeleted {
            let date = tx.date
            if primero.map({ date < $0 }) ?? true { primero = date }
        }
        return primero.flatMap { calendar.dateInterval(of: .month, for: $0)?.start }
    }

    // MARK: - Presupuestos

    /// El límite con que se compara la predicción de un presupuesto: el del mes (`BudgetSummary.limit`), que sigue la regla
    /// del lote 2 de «Presupuestos y avisos con IA» («según lo que ganas / gastas») y cae en `limitAmount` si es fijo.
    /// Con `limitAmount` a secas, la fila decía lo que queda de un límite y la predicción comparaba contra otro.
    static func limiteParaPrediccion(_ summary: BudgetSummary) -> Double {
        summary.limit
    }

    /// Solo los presupuestos mensuales en su mes en curso: la curva es por día del mes.
    static func prediceElPresupuesto(periodType: String, daysRemaining: Int) -> Bool {
        periodType == BudgetPeriodType.monthly.rawValue && daysRemaining > 0
    }

    /// Los movimientos de un presupuesto en los meses de la ventana, con el filtro y la conversión de lo gastado
    /// (`BudgetsViewModel.filterTransactions` + `budgetAmount`, sumado en magnitud como `calculateSpending`).
    @MainActor
    static func movimientos(
        de budget: Budget,
        en transactions: [TransactionItem],
        intervalo: DateInterval,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting? = nil,
        calendar: Calendar
    ) -> [FlujoMotorMes.Movimiento] {
        var buckets = MonthBucketer(calendar: calendar)
        return BudgetsViewModel.filterTransactions(
            transactions, forBudget: budget, in: intervalo, adjustment: adjustment
        ).compactMap { tx in
            let date = tx.date
            guard let mes = buckets.monthStart(of: date) else { return nil }
            let importe = abs(BudgetsViewModel.budgetAmount(
                of: tx, in: budget.currencyCode, adjustment: adjustment, converter: converter
            ))
            var mov = FlujoMotorMes.Movimiento(
                mes: mes, importe: importe, esIngreso: false,
                categoriaID: tx.category?.persistentModelID, subcategoriaID: tx.subcategory?.persistentModelID,
                categoria: tx.category, pagoID: nil, esFechado: false
            )
            mov.dia = calendar.component(.day, from: date)
            mov.nota = tx.note
            return mov
        }
    }

    /// Los meses de historia de un presupuesto: del primer día de hace 12 meses al último segundo del mes pasado
    /// (`-1s`: el día 1 del mes en curso a medianoche no es del mes pasado).
    static func ventanaDePresupuesto(now: Date, calendar: Calendar) -> DateInterval? {
        guard let mesEnCurso = calendar.dateInterval(of: .month, for: now)?.start,
              let desde = calendar.date(byAdding: .month, value: -PrediccionGasto.Umbrales.mesesMaximos, to: mesEnCurso),
              let hasta = calendar.date(byAdding: .second, value: -1, to: mesEnCurso) else { return nil }
        return DateInterval(start: desde, end: hasta)
    }
}

/// Lo que comparten las filas de presupuestos para predecir: los movimientos de la ventana y el primer mes, leídos una
/// vez por versión de datos (cada fila no vuelve a leer la tabla).
@MainActor
final class PrediccionPresupuestoMemoria {
    static let shared = PrediccionPresupuestoMemoria()

    private struct Clave: Equatable {
        let dataVersion: Int
        let mes: Date
        let almacen: ObjectIdentifier
    }

    private var clave: Clave?
    private var transacciones: [TransactionItem] = []
    private var adjustment: GroupBridgeStatsAdjustment = .none
    private var primerMes: Date?
    /// Lo ya calculado con la carga de ahora, por presupuesto y cifras: repintar la fila no vuelve a recorrer nada.
    private var calculados: [String: PrediccionGasto.Resultado?] = [:]

    /// La predicción de un presupuesto, o `nil` si no se predice (no es mensual, no está en curso).
    func resultado(
        budget: Budget,
        gastado: Double,
        daysRemaining: Int,
        dataVersion: Int,
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> PrediccionGasto.Resultado? {
        guard !budget.isDeleted, budget.modelContext != nil,
              PrediccionGastoEntrada.prediceElPresupuesto(periodType: budget.periodType, daysRemaining: daysRemaining),
              let ventana = PrediccionGastoEntrada.ventanaDePresupuesto(now: now, calendar: calendar) else { return nil }
        cargar(ventana: ventana, dataVersion: dataVersion, context: context, calendar: calendar)
        let dia = calendar.startOfDay(for: now)
        let llave = "\(budget.id)|\(gastado)|\(daysRemaining)|\(budget.limitAmount)|\(dia.timeIntervalSince1970)"
        if let hecho = calculados[llave] { return hecho }
        let movimientos = PrediccionGastoEntrada.movimientos(
            de: budget, en: transacciones, intervalo: ventana, adjustment: adjustment, calendar: calendar
        )
        let resultado = PrediccionGasto.predecir(
            gastado: gastado, historia: movimientos, primerMes: primerMes, hoy: now, calendar: calendar
        )
        calculados[llave] = resultado
        return resultado
    }

    private func cargar(ventana: DateInterval, dataVersion: Int, context: ModelContext, calendar: Calendar) {
        let nueva = Clave(
            dataVersion: dataVersion,
            mes: ventana.end,
            almacen: ObjectIdentifier(context.container)
        )
        guard nueva != clave else { return }
        clave = nueva
        calculados = [:]
        let desde = ventana.start
        let hasta = ventana.end
        do {
            transacciones = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.date >= desde && $0.date <= hasta }
            ))
            var primero = FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date)])
            primero.fetchLimit = 1
            primerMes = try context.fetch(primero).first.flatMap {
                calendar.dateInterval(of: .month, for: $0.date)?.start
            }
        } catch {
            #if DEBUG
            print("PrediccionPresupuestoMemoria: Error: \(error)")
            #endif
            transacciones = []
            primerMes = nil
        }
        adjustment = GroupBridgeStatsAdjustment.build(from: transacciones, context: context)
    }
}
