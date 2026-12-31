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
import Observation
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
    /// (`BudgetsViewModel.filterTransactions` + `budgetAmount`, con el signo de `spentContribution`, como `calculateSpending`).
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
            let importe = BudgetsViewModel.spentContribution(BudgetsViewModel.budgetAmount(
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

    /// `movimientos` cediendo el hilo entre trozo y trozo: el mismo filtro, con lo que otra tarea borró fuera.
    @MainActor
    static func movimientosPorTramos(
        de budget: Budget,
        en transactions: [TransactionItem],
        intervalo: DateInterval,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting? = nil,
        calendar: Calendar,
        cesion: CesionDelHilo
    ) async throws -> [FlujoMotorMes.Movimiento] {
        try await cesion.porTrozos(transactions, tamano: CesionDelHilo.cadaCuantos) { trozo in
            guard budget.modelContext != nil, !budget.isDeleted else { return [] }
            return movimientos(
                de: budget, en: trozo.filter(\.sigueEnElAlmacen), intervalo: intervalo, adjustment: adjustment,
                converter: converter, calendar: calendar)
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

extension TransactionItem {
    /// `false` si otra tarea lo borró mientras un cálculo por tramos cedía el hilo: leerlo entonces aborta la app.
    var sigueEnElAlmacen: Bool { !isDeleted && modelContext != nil }
}

/// Los movimientos que miran la predicción y «Presupuestos para ti» (YAL-912): una sola lectura por versión de datos, del
/// primer día de hace 12 meses en adelante, por tramos. Antes cada una leía la tabla por su cuenta, de una vez.
@MainActor
final class MovimientosDePresupuestos {
    static let shared = MovimientosDePresupuestos()

    struct Lectura {
        /// Desde el inicio de la ventana de la predicción, sin tope: quien solo quiera lo pasado corta por fecha.
        let transacciones: [TransactionItem]
        let ajuste: GroupBridgeStatsAdjustment
    }

    private struct Clave: Equatable {
        let dataVersion: Int
        let mes: Date
        let almacen: ObjectIdentifier
    }

    /// Cuántos meses trae cada tramo de lectura.
    private static let mesesPorTramo = 3

    private var enCurso: (clave: Clave, tarea: Task<Lectura, Error>)?
    /// Cuántas veces fue a la base: la predicción y la propuesta juntas suman una.
    private(set) var lecturas = 0

    /// Quien llega con una lectura en marcha espera la misma. Lanza `CancellationError` si los datos cambian a mitad.
    func leer(dataVersion: Int, context: ModelContext, now: Date = .now,
              calendar: Calendar = .current) async throws -> Lectura {
        guard let ventana = PrediccionGastoEntrada.ventanaDePresupuesto(now: now, calendar: calendar) else {
            return Lectura(transacciones: [], ajuste: .none)
        }
        let clave = Clave(dataVersion: dataVersion, mes: ventana.end, almacen: ObjectIdentifier(context.container))
        if let enCurso, enCurso.clave == clave { return try await enCurso.tarea.value }
        enCurso?.tarea.cancel()
        lecturas += 1
        var atado = BoundStoreContext()
        atado.bind(context)
        let tarea = Task { @MainActor [atado] in
            try await Self.cargar(desde: ventana.start, dataVersion: dataVersion, atado: atado, calendar: calendar)
        }
        enCurso = (clave, tarea)
        do {
            let lectura = try await tarea.value
            soltarPronto(clave)
            return lectura
        } catch {
            // Lo que no terminó no se guarda: la siguiente petición vuelve a leer.
            if enCurso?.clave == clave { enCurso = nil }
            throw error
        }
    }

    /// La lectura vive lo justo para que la predicción y la propuesta la compartan: guardarla retendría los movimientos de
    /// un almacén que el cierre de sesión necesita soltar.
    private func soltarPronto(_ clave: Clave) {
        Task { @MainActor [weak self] in
            do { try await Task.sleep(for: Self.vidaTrasLeer) } catch { return }
            if self?.enCurso?.clave == clave { self?.enCurso = nil }
        }
    }

    private static let vidaTrasLeer: Duration = .seconds(2)

    private static func cargar(desde: Date, dataVersion: Int, atado: BoundStoreContext,
                               calendar: Calendar) async throws -> Lectura {
        let cesion = CesionDelHilo { !atado.isDetached && SessionState.shared.dataVersion == dataVersion }
        var transacciones: [TransactionItem] = []
        var inicio = desde
        let meses = PrediccionGasto.Umbrales.mesesMaximos
        for tramo in stride(from: mesesPorTramo, through: meses, by: mesesPorTramo) {
            guard let context = atado.liveContext,
                  let fin = calendar.date(byAdding: .month, value: tramo, to: desde) else { throw CancellationError() }
            let a = inicio
            transacciones += try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.date >= a && $0.date < fin }))
            inicio = fin
            try await cesion.cederSiToca()
        }
        guard let context = atado.liveContext else { throw CancellationError() }
        let ultimo = inicio
        transacciones += try context.fetch(FetchDescriptor<TransactionItem>(predicate: #Predicate { $0.date >= ultimo }))
        try await cesion.ceder()
        transacciones = transacciones.filter(\.sigueEnElAlmacen)
        guard let vivo = atado.liveContext else { throw CancellationError() }
        return Lectura(transacciones: transacciones,
                       ajuste: GroupBridgeStatsAdjustment.build(from: transacciones, context: vivo))
    }
}

/// Lo que comparten las filas de presupuestos para predecir (YAL-912): la fila lee aquí lo ya calculado y, si falta, lo
/// pide; el cálculo corre un cuadro después de pintar, por tramos, y sale para todas las filas a la vez.
@MainActor
@Observable
final class PrediccionPresupuestoMemoria {
    static let shared = PrediccionPresupuestoMemoria()

    /// Lo que la fila pinta ahora: `lista` si es la cifra de estos datos; si no, solo reserva su sitio.
    struct Estado {
        let resultado: PrediccionGasto.Resultado
        let lista: Bool
        /// Lo que hay que calcular para que quede al día; `nil` si ya lo está.
        let falta: Pedido?
    }

    struct Pedido: Hashable {
        let llave: String
        let dataVersion: Int
        let almacen: ObjectIdentifier
    }

    private struct Hecho {
        let pedido: Pedido
        let resultado: PrediccionGasto.Resultado
    }

    private struct Pendiente {
        let budget: Budget
        let gastado: Double
        let pedido: Pedido
        let atado: BoundStoreContext
    }

    /// Por presupuesto y cifras. Con otra versión de datos y las mismas cifras, se enseña mientras llega la nueva.
    private var hechos: [String: Hecho] = [:]
    @ObservationIgnored private var pendientes: [String: Pendiente] = [:]
    @ObservationIgnored private var trabajo: Task<Void, Never>?
    @ObservationIgnored private var primerMes: (dataVersion: Int, almacen: ObjectIdentifier, mes: Date?)?

    /// `nil` si ese presupuesto no se predice (no es mensual, no está en curso).
    func estado(
        budget: Budget,
        gastado: Double,
        daysRemaining: Int,
        dataVersion: Int,
        context: ModelContext,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Estado? {
        guard !budget.isDeleted, budget.modelContext != nil,
              PrediccionGastoEntrada.prediceElPresupuesto(periodType: budget.periodType, daysRemaining: daysRemaining)
        else { return nil }
        let almacen = ObjectIdentifier(context.container)
        let dia = calendar.startOfDay(for: now)
        let llave = "\(budget.id)|\(gastado)|\(daysRemaining)|\(budget.limitAmount)|\(dia.timeIntervalSince1970)"
        let pedido = Pedido(llave: llave, dataVersion: dataVersion, almacen: almacen)
        if let hecho = hechos[llave], hecho.pedido.almacen == almacen {
            return Estado(resultado: hecho.resultado, lista: true, falta: hecho.pedido == pedido ? nil : pedido)
        }
        // Sin movimientos sale la misma frase con otra cifra: dice cuántas líneas hay que guardar, o que no hay historia.
        let molde = PrediccionGasto.predecir(
            gastado: gastado, historia: [],
            primerMes: primerMes(dataVersion: dataVersion, almacen: almacen, context: context, calendar: calendar),
            hoy: now, calendar: calendar)
        if case .sinHistoria = molde { return Estado(resultado: molde, lista: true, falta: nil) }
        return Estado(resultado: molde, lista: false, falta: pedido)
    }

    /// Pide la cifra de una fila. Las de la misma lista llegan juntas y salen de una sola pasada.
    func pedir(_ pedido: Pedido, budget: Budget, gastado: Double, context: ModelContext) {
        guard hechos[pedido.llave]?.pedido != pedido else { return }
        var atado = BoundStoreContext()
        atado.bind(context)
        pendientes[pedido.llave] = Pendiente(budget: budget, gastado: gastado, pedido: pedido, atado: atado)
        guard trabajo == nil else { return }
        trabajo = Task { @MainActor [weak self] in
            await self?.vaciarPendientes()
            self?.trabajo = nil
        }
    }

    private func vaciarPendientes() async {
        do {
            try await Task.sleep(for: RefrescoTrasPintar.espera)
        } catch {
            return
        }
        while true {
            // Lo pedido con datos que ya cambiaron no se calcula: su fila lo pide otra vez con la versión nueva.
            let dataVersion = SessionState.shared.dataVersion
            pendientes = pendientes.filter { $0.value.pedido.dataVersion == dataVersion && !$0.value.atado.isDetached }
            guard let primero = pendientes.values.first, let context = primero.atado.liveContext else { return }
            let lote = pendientes.values.filter { $0.pedido.almacen == primero.pedido.almacen }
            do {
                try await calcular(lote, dataVersion: dataVersion, context: context, atado: primero.atado)
            } catch is CancellationError {
                // Cortado porque cambiaron los datos o el almacén: la vuelta siguiente descarta lo viejo. Sin ese cambio
                // no hay a qué volver.
                if SessionState.shared.dataVersion == dataVersion, !primero.atado.isDetached { pendientes = [:] }
            } catch {
                #if DEBUG
                print("PrediccionPresupuestoMemoria: Error: \(error)")
                #endif
                pendientes = [:]
            }
        }
    }

    /// Las predicciones del lote, cediendo el hilo, y publicadas de una vez: si la cesión lo corta, no sale ninguna.
    private func calcular(_ lote: [Pendiente], dataVersion: Int, context: ModelContext,
                          atado: BoundStoreContext) async throws {
        let calendar = Calendar.current
        let hoy = Date.now
        guard let ventana = PrediccionGastoEntrada.ventanaDePresupuesto(now: hoy, calendar: calendar),
              let almacen = lote.first?.pedido.almacen else { throw CancellationError() }
        let mesPrimero = primerMes(dataVersion: dataVersion, almacen: almacen, context: context, calendar: calendar)
        let lectura = try await MovimientosDePresupuestos.shared.leer(
            dataVersion: dataVersion, context: context, now: hoy, calendar: calendar)
        let cesion = CesionDelHilo { !atado.isDetached && SessionState.shared.dataVersion == dataVersion }
        try await cesion.ceder()
        var nuevos: [Hecho] = []
        for pendiente in lote where pendiente.budget.modelContext != nil && !pendiente.budget.isDeleted {
            let historia = try await PrediccionGastoEntrada.movimientosPorTramos(
                de: pendiente.budget, en: lectura.transacciones, intervalo: ventana, adjustment: lectura.ajuste,
                calendar: calendar, cesion: cesion)
            nuevos.append(Hecho(pedido: pendiente.pedido, resultado: PrediccionGasto.predecir(
                gastado: pendiente.gastado, historia: historia, primerMes: mesPrimero, hoy: hoy, calendar: calendar)))
            try await cesion.cederSiToca()
        }
        for pendiente in lote where pendientes[pendiente.pedido.llave]?.pedido == pendiente.pedido {
            pendientes[pendiente.pedido.llave] = nil
        }
        var vigentes = hechos.filter { $0.value.pedido.dataVersion == dataVersion && $0.value.pedido.almacen == almacen }
        for hecho in nuevos { vigentes[hecho.pedido.llave] = hecho }
        hechos = vigentes
    }

    /// El mes del primer movimiento de la persona, leído una vez por versión de datos (una sola fila).
    private func primerMes(dataVersion: Int, almacen: ObjectIdentifier, context: ModelContext,
                           calendar: Calendar) -> Date? {
        if let primerMes, primerMes.dataVersion == dataVersion, primerMes.almacen == almacen { return primerMes.mes }
        var primero = FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\.date)])
        primero.fetchLimit = 1
        var mes: Date?
        do {
            mes = try context.fetch(primero).first.flatMap { calendar.dateInterval(of: .month, for: $0.date)?.start }
        } catch {
            #if DEBUG
            print("PrediccionPresupuestoMemoria: Error: \(error)")
            #endif
        }
        primerMes = (dataVersion, almacen, mes)
        return mes
    }
}
