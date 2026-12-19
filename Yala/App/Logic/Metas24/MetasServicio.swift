//
//  MetasServicio.swift
//  Yala — Metas 2.4 (lote P06)
//
//  Junta metas, cuentas y registros y devuelve lo que pintan las pantallas de Metas, el chip de Planificación y la
//  línea «Para metas» del Flujo de caja. Todo sale de `MetasCalculo`, que es puro; aquí solo se leen los modelos, una
//  vez, en el hilo principal.
//
//  El saldo de cada cuenta es el de su ficha (`AccountBalanceCalculator.currentBalance`, hasta hoy). Lo que entra y los
//  «Usar» salen de los registros (`MetasEntradas`): la meta sube sola cuando sube el saldo (criterio 7) y baja con un
//  gasto «Usar» (criterio 9). El interés proyectado no toca nada (criterio 10): solo «Registrar interés» crea un
//  registro.
//

import Foundation
import SwiftData

@MainActor
enum MetasServicio {

    /// Una meta lista para pintar. Importes en la divisa de la meta.
    struct Fila: Identifiable, Equatable {
        let id: UUID
        let nombre: String
        let divisa: String
        let icono: String
        let colorHex: String
        let actual: Double
        let objetivo: Double
        let montoMensual: Double
        let fechaObjetivo: Date?
        /// Mes en que llega al ritmo de lo que le entra (con el interés de sus cuentas). `nil` si no llega en 20 años.
        let llegas: MetasCalculo.Mes?
        /// Con fecha objetivo: cuánto haría falta al mes para llegar a tiempo.
        let necesitasAlMes: Double?
        /// Lo apartado en cada cuenta, en la divisa de la cuenta.
        let porCuenta: [(cuenta: UUID, monto: Double)]
        let cumplida: Bool
        /// Lo que le entra al mes a su ritmo de ahora (promedio de 3 meses), en la divisa de la meta.
        let ritmo: Double
        /// La proyección del detalle: 3 meses de historia y 5 a tu ritmo.
        let barras: [MetasCalculo.Barra]

        var progreso: Double { objetivo > 0 ? min(1, max(0, actual / objetivo)) : 0 }

        static func == (a: Fila, b: Fila) -> Bool {
            a.id == b.id && a.actual == b.actual && a.objetivo == b.objetivo && a.nombre == b.nombre
                && a.llegas == b.llegas && a.necesitasAlMes == b.necesitasAlMes && a.montoMensual == b.montoMensual
                && a.porCuenta.map(\.cuenta) == b.porCuenta.map(\.cuenta)
                && a.porCuenta.map(\.monto) == b.porCuenta.map(\.monto) && a.barras == b.barras
        }
    }

    /// Todo lo que se calcula de una vez.
    struct Foto {
        let filas: [Fila]
        let estado: MetasCalculo.Estado
        let metas: [MetasCalculo.Meta]
        /// Saldo de hoy de cada cuenta de metas, en céntimos de la cuenta.
        let saldos: [UUID: Int64]
        /// Lo que hay en cada cuenta de metas sin meta, en céntimos de la cuenta.
        let sinAsignar: [UUID: Int64]
        /// La primera cuenta que bajó por debajo de lo apartado (`saldo_baja: A`): la app pregunta de qué meta sale.
        let baja: MetasCalculo.Baja?
        /// Qué parte de lo que entró este mes fue a las metas.
        let tasaDeAhorro: Double?
    }

    // MARK: - Lectura

    static func foto(
        metas goals: [SavingsGoal],
        cuentas: [Account],
        transacciones: [TransactionItem],
        patasDeOrigen: [TransactionItem] = [],
        hoy: Date = .now,
        calendar: Calendar = .current,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> Foto {
        let activas = goals.filter { !$0.isArchived }.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        let cuentasPorID = Dictionary(cuentas.map { ($0.shortcutID, $0) }, uniquingKeysWith: { a, _ in a })
        let cuentasDeMetas = Set(activas.flatMap(\.accountIDs)).filter { cuentasPorID[$0] != nil }
        let finDeHoy = LiveBalanceCalculator.TodayCutoff(asOf: hoy, calendar: calendar).startOfTomorrow.addingTimeInterval(-1)

        // Una sola pasada por los registros. Las entradas, solo de las cuentas de metas; el saldo, de toda cuenta que
        // traiga registros (el formulario dice cuánto se puede apartar de una cuenta que aún no tiene meta).
        var porCuenta: [UUID: [TransactionItem]] = [:]
        var filas: [MetasEntradas.Fila] = []
        for tx in transacciones {
            guard let id = tx.account?.shortcutID else { continue }
            if cuentasDeMetas.contains(id) {
                filas.append(MetasEntradas.Fila(tx, converter: converter))
            } else if esPataDeTransferencia(tx) {
                // La pata que SALE de una cuenta sin metas (YAL-557): `MetasEntradas` la necesita para saber de dónde
                // viene la que entra. No es una entrada: solo dice el origen.
                filas.append(MetasEntradas.Fila(tx, converter: converter))
            }
            if cuentasPorID[id] != nil { porCuenta[id, default: []].append(tx) }
        }
        // Las patas de origen que `leer` buscó aparte: solo dicen el origen, no tocan el saldo de su cuenta.
        for tx in patasDeOrigen where esPataDeTransferencia(tx) {
            guard let id = tx.account?.shortcutID, !cuentasDeMetas.contains(id) else { continue }
            filas.append(MetasEntradas.Fila(tx, converter: converter))
        }
        var saldos: [UUID: Int64] = [:]
        for id in cuentasDeMetas.union(porCuenta.keys) {
            let saldo = AccountBalanceCalculator.currentBalance(
                transactions: porCuenta[id] ?? [], asOf: hoy, converter: converter
            )
            saldos[id] = MetasCalculo.cents(NSDecimalNumber(decimal: saldo).doubleValue)
        }

        let base = activas.map { goal -> MetasCalculo.Meta in
            goal.calculo(factor: factores(goal, cuentas: cuentasPorID, converter: converter))
        }
        let usos = MetasEntradas.usos(filas, metas: base, hasta: finDeHoy)
        let metas = base.map { meta -> MetasCalculo.Meta in
            guard let extra = usos[meta.id], !extra.isEmpty else { return meta }
            return MetasCalculo.Meta(
                id: meta.id, objetivo: meta.objetivo, montoMensual: meta.montoMensual, cuentas: meta.cuentas,
                creada: meta.creada, inicial: meta.inicial, ajustes: meta.ajustes + extra, factor: meta.factor
            )
        }
        let entradas = MetasEntradas.entradas(filas, cuentasDeMetas: cuentasDeMetas, hasta: finDeHoy)
        let estado = MetasCalculo.estado(metas: metas, entradas: entradas, calendar: calendar)

        var sinAsignar: [UUID: Int64] = [:]
        var baja: MetasCalculo.Baja?
        for id in cuentasDeMetas.sorted(by: { $0.uuidString < $1.uuidString }) {
            let saldo = saldos[id] ?? 0
            sinAsignar[id] = MetasCalculo.sinAsignar(saldo: saldo, cuenta: id, estado: estado)
            if baja == nil { baja = MetasCalculo.baja(saldo: saldo, cuenta: id, metas: metas, estado: estado) }
        }

        let filasPintadas = zip(activas, metas).map { goal, meta in
            fila(goal: goal, meta: meta, estado: estado, cuentas: cuentasPorID, hoy: hoy, calendar: calendar)
        }

        let mes = MetasCalculo.Mes.de(hoy, calendar: calendar)
        let ingresosDelMes = entradas
            .filter { MetasCalculo.Mes.de($0.fecha, calendar: calendar) == mes }
            .reduce(Int64(0)) { $0 + $1.monto }
        let tasa = MetasCalculo.tasaDeAhorro(mes: mes, metas: metas, estado: estado, ingresos: ingresosDelMes)

        return Foto(
            filas: filasPintadas, estado: estado, metas: metas, saldos: saldos, sinAsignar: sinAsignar, baja: baja,
            tasaDeAhorro: tasa
        )
    }

    /// Lo que leen las pantallas: las metas sin archivar, las cuentas sin archivar y la foto. Los registros salen de la
    /// relación de cada cuenta de metas, no de la tabla entera: el chip no recorre el historial de las demás cuentas. De
    /// ellas solo llega la pata que sale de cada transferencia hacia una cuenta de metas (`patasDeOrigen`).
    struct Lectura {
        let metas: [SavingsGoal]
        let cuentas: [Account]
        let foto: Foto
        /// Leer las metas o las cuentas falló (YAL-130): la foto va vacía, pero NO es «no hay metas». La lista enseña el
        /// error con «Reintentar» en vez de su estado vacío.
        var leyoMal = false

        func meta(_ id: UUID) -> SavingsGoal? { metas.first { $0.id == id } }
        func cuenta(_ id: UUID) -> Account? { cuentas.first { $0.shortcutID == id } }
    }

    /// `todasLasCuentas`: lee también los registros de las cuentas sin meta, para su saldo (el formulario). La lista y el
    /// Flujo de caja no lo necesitan y se ahorran la pasada.
    static func leer(context: ModelContext, hoy: Date = .now, todasLasCuentas: Bool = false) -> Lectura {
        leer(context: context, hoy: hoy, todasLasCuentas: todasLasCuentas, tablas: tablasDelAlmacen)
    }

    /// Las metas y las cuentas sin archivar, tal como las lee `leer`.
    static func tablasDelAlmacen(_ context: ModelContext) throws -> (metas: [SavingsGoal], cuentas: [Account]) {
        #if DEBUG
        if UITestHooks.metasLoadFails { throw UITestHooks.SimulatedLoadFailure() }
        #endif
        let metas = try context.fetch(FetchDescriptor<SavingsGoal>(predicate: #Predicate<SavingsGoal> { !$0.isArchived }))
        let cuentas = try context.fetch(FetchDescriptor<Account>(predicate: #Predicate<Account> { !$0.isArchived }))
            .filter { !$0.isSystemAccount }
        return (metas, cuentas)
    }

    /// `tablas` es el seam de las pruebas: una lectura que lanza da una `Lectura` con `leyoMal`.
    static func leer(
        context: ModelContext, hoy: Date = .now, todasLasCuentas: Bool = false,
        tablas: (ModelContext) throws -> (metas: [SavingsGoal], cuentas: [Account])
    ) -> Lectura {
        let metas: [SavingsGoal]
        let cuentas: [Account]
        do {
            (metas, cuentas) = try tablas(context)
        } catch {
            #if DEBUG
            print("MetasServicio: Error: \(error)")
            #endif
            let vacia = Foto(filas: [], estado: MetasCalculo.Estado(), metas: [], saldos: [:], sinAsignar: [:], baja: nil,
                             tasaDeAhorro: nil)
            return Lectura(metas: [], cuentas: [], foto: vacia, leyoMal: true)
        }
        let usadas = Set(metas.flatMap(\.accountIDs))
        let transacciones = cuentas.filter { todasLasCuentas || usadas.contains($0.shortcutID) }
            .flatMap { $0.transactions ?? [] }
        let origenes = patasDeOrigen(de: transacciones, context: context)
        let foto = foto(metas: metas, cuentas: cuentas, transacciones: transacciones, patasDeOrigen: origenes, hoy: hoy)
        return Lectura(metas: metas, cuentas: cuentas, foto: foto)
    }

    private static func esPataDeTransferencia(_ tx: TransactionItem) -> Bool {
        tx.balanceAdjustmentType == TransactionItem.adjustmentTypeTransfer && tx.transferPairID != nil
    }

    /// La otra pata de cada transferencia leída que no está ya entre `transacciones` (YAL-557). Pasar dinero de tu
    /// cuenta de sueldo a la de ahorros guarda dos registros; sin la pata que sale, `MetasEntradas` no sabe de dónde
    /// vino lo que entra y no lo reparte. Incluye las patas de cuentas archivadas. Si la lectura falla, se sigue sin
    /// ellas: lo que entra por transferencia queda sin asignar, como antes.
    static func patasDeOrigen(de transacciones: [TransactionItem], context: ModelContext) -> [TransactionItem] {
        let pares = Set(transacciones.lazy.filter(esPataDeTransferencia).compactMap(\.transferPairID))
        guard !pares.isEmpty else { return [] }
        let leidas = Set(transacciones.map(\.persistentModelID))
        let tipo = TransactionItem.adjustmentTypeTransfer
        do {
            let patas = try context.fetch(FetchDescriptor<TransactionItem>(
                predicate: #Predicate { $0.transferPairID != nil && $0.balanceAdjustmentType == tipo }
            ))
            return patas.filter { tx in
                guard let par = tx.transferPairID else { return false }
                return pares.contains(par) && !leidas.contains(tx.persistentModelID)
            }
        } catch {
            #if DEBUG
            print("MetasServicio: Error: \(error)")
            #endif
            return []
        }
    }

    /// Cuenta → divisa de la meta, con la tasa de hoy. Solo las cuentas en otra divisa.
    static func factores(
        _ goal: SavingsGoal, cuentas: [UUID: Account], converter: CurrencyConverting
    ) -> [UUID: Double] {
        var factor: [UUID: Double] = [:]
        for id in goal.accountIDs {
            guard let cuenta = cuentas[id], cuenta.currencyCode != goal.currencyCode else { continue }
            let uno = converter.convertCheckedWithLatestRate(1, from: cuenta.currencyCode, to: goal.currencyCode).amount
            let valor = NSDecimalNumber(decimal: uno).doubleValue
            if valor.isFinite, valor > 0 { factor[id] = valor }
        }
        return factor
    }

    private static func fila(
        goal: SavingsGoal,
        meta: MetasCalculo.Meta,
        estado: MetasCalculo.Estado,
        cuentas: [UUID: Account],
        hoy: Date,
        calendar: Calendar
    ) -> Fila {
        let actual = estado.total(meta: meta.id, factor: meta.factor)
        let ritmo = MetasCalculo.ritmo(meta: meta, estado: estado, hoy: hoy, calendar: calendar)
        let tasa = tasaMensual(meta: meta, cuentas: cuentas)
        let llegas = MetasCalculo.llegas(
            actual: actual, objetivo: meta.objetivo, ritmo: ritmo, tasaMensual: tasa, hoy: hoy, calendar: calendar
        )
        let necesitas = goal.targetDate.map {
            MetasCalculo.importe(MetasCalculo.necesitasAlMes(
                actual: actual, objetivo: meta.objetivo, fecha: $0, hoy: hoy, calendar: calendar
            ))
        }
        let porCuenta = meta.cuentas.map { (cuenta: $0, monto: MetasCalculo.importe(estado.apartado(meta: meta.id, cuenta: $0))) }
        return Fila(
            id: goal.id, nombre: goal.name, divisa: goal.currencyCode, icono: goal.iconName, colorHex: goal.colorHex,
            actual: MetasCalculo.importe(actual), objetivo: MetasCalculo.importe(meta.objetivo),
            montoMensual: goal.monthlyAmount, fechaObjetivo: goal.targetDate, llegas: llegas,
            necesitasAlMes: necesitas, porCuenta: porCuenta, cumplida: meta.objetivo > 0 && actual >= meta.objetivo,
            ritmo: MetasCalculo.importe(ritmo),
            barras: MetasCalculo.barras(meta: meta, estado: estado, tasaMensual: tasa, hoy: hoy, calendar: calendar)
        )
    }

    /// La TEM de las cuentas de la meta, ponderada por lo apartado no se sabe antes de calcular: se usa la mayor TREA
    /// de sus cuentas que la tengan. Sin TREA, 0.
    static func tasaMensual(meta: MetasCalculo.Meta, cuentas: [UUID: Account]) -> Double {
        let trea = meta.cuentas.compactMap { cuentas[$0]?.annualYieldRate }.filter { $0.isFinite && $0 > 0 }.max() ?? 0
        return MetasCalculo.tasaMensual(trea: trea)
    }

    // MARK: - Escritura

    /// Crea una meta. Su divisa es la de la primera cuenta elegida; `inicial` es lo que aparta de lo que ya hay en cada
    /// cuenta (`metas_base: A`), en la divisa de esa cuenta.
    @discardableResult
    static func crear(
        nombre: String, objetivo: Double, fecha: Date?, mensual: Double, cuentas: [Account], inicial: [UUID: Double],
        hoy: Date = .now, context: ModelContext
    ) -> SavingsGoal? {
        let limpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty, objetivo > 0, let primera = cuentas.first else { return nil }
        let orden: Int
        do {
            orden = try context.fetchCount(FetchDescriptor<SavingsGoal>())
        } catch {
            #if DEBUG
            print("MetasServicio: Error: \(error)")
            #endif
            orden = 0
        }
        let goal = SavingsGoal(
            name: limpio, targetAmount: objetivo, targetDate: fecha, monthlyAmount: max(0, mensual),
            currencyCode: primera.currencyCode, accountIDs: cuentas.map(\.shortcutID), sortOrder: orden, createdAt: hoy
        )
        goal.initialAllocations = inicial.compactMapValues { valor in
            let centimos = MetasCalculo.cents(valor)
            return centimos > 0 ? centimos : nil
        }
        context.insert(goal)
        return guardarConRollback(context) ? goal : nil
    }

    /// Cambia lo que decide la persona. Quitar una cuenta deja lo apartado ahí sin asignar.
    @discardableResult
    static func actualizar(
        _ goal: SavingsGoal, nombre: String, objetivo: Double, fecha: Date?, mensual: Double, cuentas: [UUID],
        context: ModelContext
    ) -> Bool {
        let limpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty, objetivo > 0, !cuentas.isEmpty else { return false }
        goal.name = limpio
        goal.targetAmount = objetivo
        goal.targetDate = fecha
        goal.monthlyAmount = max(0, mensual)
        goal.accountIDs = cuentas
        return guardarConRollback(context)
    }

    /// Borra la meta. El dinero sigue en las cuentas y vuelve a «sin asignar»; los gastos «Usar» se quedan como gastos.
    @discardableResult
    static func eliminar(_ goal: SavingsGoal, context: ModelContext) -> Bool {
        context.delete(goal)
        return guardarConRollback(context)
    }

    /// Agregar (positivo) o Retirar (negativo) dinero de una meta en una cuenta. No crea registros: el dinero ya está en
    /// la cuenta, solo cambia de «sin asignar» a la meta o al revés.
    @discardableResult
    static func mover(
        _ goal: SavingsGoal, tipo: MetasCalculo.Ajuste.Tipo, cuenta: UUID, monto: Double, fecha: Date = .now,
        context: ModelContext
    ) -> Bool {
        let centimos = MetasCalculo.cents(monto)
        guard centimos != 0 else { return false }
        goal.movements.append(MetasCalculo.Ajuste(tipo: tipo, cuenta: cuenta, monto: centimos, fecha: fecha))
        return guardarConRollback(context)
    }

    /// «¿De qué meta salen?»: descuenta de la meta elegida lo que bajó la cuenta.
    @discardableResult
    static func responderBaja(
        _ goal: SavingsGoal, baja: MetasCalculo.Baja, estado: MetasCalculo.Estado, fecha: Date = .now,
        context: ModelContext
    ) -> Bool {
        let descuento = MetasCalculo.descuento(de: goal.id, baja: baja, estado: estado)
        guard descuento > 0 else { return false }
        goal.movements.append(MetasCalculo.Ajuste(tipo: .baja, cuenta: baja.cuenta, monto: -descuento, fecha: fecha))
        return guardarConRollback(context)
    }

    /// «Registrar interés»: un ingreso en la cuenta marcado como interés y su reparto entre las metas de la cuenta, en
    /// proporción a lo que cada una tiene ahí. Lo de lo sin asignar se queda sin asignar.
    @discardableResult
    static func registrarInteres(
        monto: Double, cuenta: Account, metas goals: [SavingsGoal], foto: Foto, fecha: Date = .now,
        subcategoria: Subcategory?, nota: String, context: ModelContext
    ) -> TransactionItem? {
        let centimos = MetasCalculo.cents(abs(monto))
        guard centimos > 0 else { return nil }
        let tx = registro(
            monto: MetasCalculo.importe(centimos), cuenta: cuenta, subcategoria: subcategoria, nota: nota, fecha: fecha,
            context: context
        )
        tx.metaRef = MetaRef.interes
        let deLaCuenta = goals.filter { $0.accountIDs.contains(cuenta.shortcutID) }
        let reparto = MetasCalculo.repartoDeInteres(
            monto: centimos, saldo: foto.saldos[cuenta.shortcutID] ?? 0, cuenta: cuenta.shortcutID,
            metas: deLaCuenta.map(\.id), estado: foto.estado
        )
        for goal in deLaCuenta {
            guard let parte = reparto[goal.id], parte > 0 else { continue }
            goal.movements.append(MetasCalculo.Ajuste(tipo: .interes, cuenta: cuenta.shortcutID, monto: parte, fecha: fecha))
        }
        return guardarRegistro(context) ? tx : nil
    }

    /// «Usar»: un gasto pagado desde la meta. Baja la meta (`MetasEntradas.usos`) y no cuenta en el presupuesto
    /// (`BudgetsViewModel.filterTransactions`, por `MetaRef.uso`).
    @discardableResult
    static func usar(
        _ goal: SavingsGoal, monto: Double, cuenta: Account, subcategoria: Subcategory?, nota: String,
        fecha: Date = .now, context: ModelContext
    ) -> TransactionItem? {
        let centimos = MetasCalculo.cents(abs(monto))
        guard centimos > 0 else { return nil }
        let tx = registro(
            monto: -MetasCalculo.importe(centimos), cuenta: cuenta, subcategoria: subcategoria, nota: nota, fecha: fecha,
            context: context
        )
        tx.metaRef = MetaRef.uso(goal.id)
        return guardarRegistro(context) ? tx : nil
    }

    /// Un registro con la conversión a la divisa preferida ya escrita, como lo crea el formulario (molde
    /// `CompraEnCuotasService.crear`).
    private static func registro(
        monto: Double, cuenta: Account, subcategoria: Subcategory?, nota: String, fecha: Date, context: ModelContext
    ) -> TransactionItem {
        let preferred = CurrencyDefaults.currentPreferred
        let outcome = CurrencyConverter.shared.convertChecked(
            Decimal(monto), from: cuenta.currencyCode, to: preferred, on: fecha, context: context)
        let inPreferred = (outcome.amount as NSDecimalNumber).doubleValue
        let item = TransactionItem(date: fecha, amount: monto, currencyCode: cuenta.currencyCode)
        let trimmed = nota.trimmingCharacters(in: .whitespacesAndNewlines)
        item.note = trimmed.isEmpty ? nil : trimmed
        item.account = cuenta
        item.subcategory = subcategoria
        item.category = subcategoria?.safeCategory
        item.exchangeRate = abs(monto) > 0.0001 ? abs(inPreferred / monto) : 1.0
        item.amountInPreferredCurrency = inPreferred
        item.preferredCurrencyCode = preferred
        item.isExchangeRateProvisional = !outcome.quality.isExact
        context.insert(item)
        return item
    }

    private static func guardarRegistro(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            WidgetDataCache.updateCache(context: context)
            SessionState.shared.incrementDataVersion()
            return true
        } catch {
            #if DEBUG
            print("MetasServicio: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }

    private static func guardarConRollback(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            SessionState.shared.incrementDataVersion()
            return true
        } catch {
            #if DEBUG
            print("MetasServicio: Error: \(error)")
            #endif
            context.rollback()
            return false
        }
    }

}
