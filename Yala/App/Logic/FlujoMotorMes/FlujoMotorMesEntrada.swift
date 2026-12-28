//
//  FlujoMotorMesEntrada.swift
//  Yala
//
//  Lo que alimenta al motor del mes (`FlujoMotorMes`) desde los modelos: los movimientos resueltos a la divisa del
//  plan con las mismas reglas que el flujo proyectado del Panel (sin ajustes de saldo ni transferencias, sin las patas
//  de préstamo de un gasto de grupo, con «mi parte»), los pagos programados pendientes por el mismo camino que «Ver
//  proyectado» (`ProjectedFlowBuilder.scheduledOccurrences`) y el saldo real de las cuentas en una fecha.
//

import Foundation
import SwiftData

enum FlujoMotorMesEntrada {

    /// Los movimientos que entran al motor y si alguno salió de una tasa aproximada.
    static func movimientos(
        _ transactions: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        startOfTomorrow: Date,
        calendar: Calendar
    ) -> (movimientos: [FlujoMotorMes.Movimiento], aproximado: Bool) {
        var result: [FlujoMotorMes.Movimiento] = []
        result.reserveCapacity(transactions.count)
        var aproximado = false
        // YALA-IOS-12 / -Q (build 2.3 (4)): este bucle corre en el hilo principal sobre toda la historia, varias veces
        // por cálculo. Cada propiedad de un `@Model` cuesta lo suyo al leerla, así que cada una se lee una vez, y el mes
        // sale de la caché de intervalos (`MonthBucketer`), no de una pregunta al calendario por movimiento.
        var buckets = MonthBucketer(calendar: calendar)
        for tx in transactions {
            // Los ajustes de saldo y las transferencias no son ingreso ni gasto; la pata de préstamo de un gasto de
            // grupo, tampoco (el mismo filtro que el ritmo y lo fechado de `ProjectedFlowBuilder`).
            guard tx.balanceAdjustmentType == nil, !adjustment.isSuppressed(tx) else { continue }
            let date = tx.date
            guard let mes = buckets.monthStart(of: date) else { continue }
            let resolved = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            )
            if resolved.approximateMagnitude > 0 { aproximado = true }
            let esIngreso = TransactionClassificationLogic.isIncome(tx)
            let categoria = tx.category
            let subcategoria = tx.subcategory
            var movimiento = FlujoMotorMes.Movimiento(
                mes: mes,
                importe: esIngreso ? resolved.value : -resolved.value,
                esIngreso: esIngreso,
                categoriaID: categoria?.persistentModelID,
                subcategoriaID: subcategoria?.persistentModelID,
                categoria: categoria,
                pagoID: tx.scheduledPaymentID.flatMap(UUID.init(uuidString:)),
                esFechado: date >= startOfTomorrow
            )
            movimiento.dia = calendar.component(.day, from: date)
            // El comercio sale de la nota, como en la memoria de comercios (se canoniza solo donde se mira: la ventana).
            movimiento.nota = tx.note
            movimiento.subcategoriaNombre = subcategoria?.name
            movimiento.subcategoria = subcategoria
            result.append(movimiento)
        }
        return (result, aproximado)
    }

    /// Las ocurrencias pendientes de los pagos programados desde hoy hasta el fin de `lastMonth`, con las reglas de «Ver
    /// proyectado»: las vencidas de este mes sin registrar, mañana; lo ya pagado o saltado, fuera.
    static func ocurrencias(
        allTransactions: [TransactionItem],
        scheduledPayments: [ScheduledPayment],
        paymentFilter: ProjectedFlowBuilder.PaymentFilter,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: any CurrencyConverting,
        lastMonth: Date,
        now: Date,
        calendar: Calendar
    ) -> [ProjectedFlowBuilder.Occurrence] {
        guard !scheduledPayments.isEmpty,
              let current = calendar.dateInterval(of: .month, for: now),
              let last = calendar.dateInterval(of: .month, for: lastMonth),
              last.end > current.start else { return [] }
        let horizon = DateInterval(start: current.start, end: last.end.addingTimeInterval(-1))
        let days = ProjectedFlowCalculator.futureDays(in: horizon, today: now, calendar: calendar)
        return ProjectedFlowBuilder.scheduledOccurrences(ProjectedFlowBuilder.Inputs(
            today: now,
            calendar: calendar,
            overdueWindowStart: ProjectedFlowBuilder.overdueWindowStart(today: now, calendar: calendar),
            days: days,
            allTransactions: allTransactions,
            countedTransactions: allTransactions,
            hasSessionFilters: false,
            scheduledPayments: scheduledPayments,
            paymentFilter: paymentFilter,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        ))
    }

    /// Cada ocurrencia en el mes del día en que se proyecta (una vencida el último día del mes cae en el siguiente).
    static func pendientes(
        _ occurrences: [ProjectedFlowBuilder.Occurrence], calendar: Calendar
    ) -> [FlujoMotorMes.Pendiente] {
        occurrences.compactMap { occurrence in
            guard let mes = calendar.dateInterval(of: .month, for: occurrence.day)?.start else { return nil }
            let esIngreso = occurrence.flow.income > 0
            return FlujoMotorMes.Pendiente(
                mes: mes,
                pagoID: occurrence.paymentID,
                categoriaID: occurrence.categoryID,
                subcategoriaID: occurrence.subcategoryID,
                esIngreso: esIngreso,
                importe: esIngreso ? occurrence.flow.income : occurrence.flow.expense
            )
        }
    }

    static func linea(_ line: CashFlowLine) -> FlujoMotorMes.Linea {
        FlujoMotorMes.Linea(
            id: line.id,
            esIngreso: line.isIncome,
            categoriaID: (line.category ?? line.subcategory?.category)?.persistentModelID,
            subcategoriaID: line.subcategory?.persistentModelID,
            pagoIDs: line.method == .scheduled ? line.scheduledPaymentIDs : []
        )
    }

    /// El saldo real de las cuentas que suman, en el sentido del saldo del Panel.
    struct FuenteSaldo {
        let accounts: [Account]
        let transactions: [TransactionItem]
        let currencyCode: String
        let converter: any CurrencyConverting

        /// El saldo vivo de hoy, con la regla del saldo vivo (`LiveBalanceCalculator`): la misma cifra que «Tienes hoy».
        func saldoDeHoy(_ now: Date) -> Double {
            let breakdown = LiveBalanceCalculator.liveBalanceBreakdown(
                accounts: accounts, transactions: transactions, preferredCurrencyCode: currencyCode,
                asOf: now, converter: converter
            )
            return (breakdown.convertedTotal as NSDecimalNumber).doubleValue
        }

        /// Lo que había antes de cada instante (excluido) en instantes ya pasados: el cierre del mes que acaba ahí. Cada
        /// divisa por la tasa de ese cierre (`BalanceValuation`, la regla de un saldo pasado de `currency-fx.md`), como
        /// la curva de saldo del Panel; una pasada por el libro para todos los instantes.
        func saldos(antesDe instantes: [Date], now: Date, calendar: Calendar) -> [Date: Double] {
            saldosValorados(antesDe: instantes, now: now, calendar: calendar).mapValues(\.total)
        }

        /// Los mismos saldos, con la parte que salió de una tasa que no era la de su cierre: la mide el «≈» del Panel.
        func saldosValorados(antesDe instantes: [Date], now: Date, calendar: Calendar) -> [Date: SaldoValorado] {
            guard !instantes.isEmpty else { return [:] }
            var acumulador = AcumuladorDeSaldos(fuente: self, instantes: instantes, now: now)
            for tx in transactions { acumulador.sumar(tx) }
            return acumulador.valorados(calendar: calendar)
        }

        /// Los saldos pasados y el de hoy en UNA pasada por el libro, por tramos que ceden el hilo (tirones 2.3.1 · 8,
        /// 6-dic-2026). Medido en el iPhone 14 con 3.078 registros: `saldos(antesDe:)` y `saldoDeHoy` eran ~50-60 ms de
        /// una vez dentro del calculador del plan al entrar en Flujo de caja. Pasan por el mismo `AcumuladorDeSaldos` que
        /// `saldos(antesDe:)` y por la misma suma del saldo vivo que `saldoDeHoy`: las cifras son las mismas.
        @MainActor
        func precalcular(
            instantes: [Date], now: Date, calendar: Calendar, cesion: CesionDelHilo
        ) async throws -> SaldosCalculados {
            var acumulador = AcumuladorDeSaldos(fuente: self, instantes: instantes, now: now)
            var vivo = LiveBalanceCalculator.SumaSaldoVivo(accounts: accounts, asOf: now)
            var desdeElReloj = 0
            for tx in transactions {
                acumulador.sumar(tx)
                vivo.sumar(tx)
                desdeElReloj += 1
                if desdeElReloj >= CesionDelHilo.cadaCuantos {
                    desdeElReloj = 0
                    try await cesion.cederSiToca()
                }
            }
            return SaldosCalculados(
                pasados: instantes.isEmpty ? [:] : acumulador.pasados(calendar: calendar),
                hoy: vivo.desglose(preferredCurrencyCode: currencyCode, converter: converter)
            )
        }
    }

    /// Un saldo pasado y cuánto de él salió de una tasa aproximada.
    struct SaldoValorado: Equatable {
        let total: Double
        let approximateMagnitude: Double
    }

    /// Lo que `FuenteSaldo.precalcular` deja hecho: los cierres pasados (`saldos(antesDe:)`) y el saldo vivo de hoy, con su
    /// desglose (de ahí salen «Tienes hoy» y su «≈»).
    struct SaldosCalculados {
        let pasados: [Date: Double]
        let hoy: LiveBalanceCalculator.Breakdown

        /// `FuenteSaldo.saldoDeHoy`.
        var saldoDeHoy: Double { (hoy.convertedTotal as NSDecimalNumber).doubleValue }
    }

    /// La suma de `FuenteSaldo.saldos(antesDe:)`, movimiento a movimiento. Cada movimiento cae en el primer instante que
    /// lo deja antes (los instantes, ordenados) y lo de cada instante es lo suyo más lo de los anteriores: lo mismo que
    /// sumarlo en cada instante posterior, porque la suma de `Decimal` es exacta. Antes cada movimiento se sumaba una vez
    /// por instante (seis o siete con el horizonte de siempre).
    struct AcumuladorDeSaldos {
        private let elegibles: Set<PersistentIdentifier>
        private let ordenados: [Date]
        private let currencyCode: String
        private let converter: any CurrencyConverting
        private let now: Date
        private var porTramo: [[String: Decimal]]
        private var currencies: Set<String> = []

        init(fuente: FuenteSaldo, instantes: [Date], now: Date) {
            elegibles = Set(fuente.accounts.filter(\.sumsInBalance).map(\.persistentModelID))
            ordenados = Array(Set(instantes)).sorted()
            currencyCode = fuente.currencyCode
            converter = fuente.converter
            self.now = now
            porTramo = Array(repeating: [:], count: ordenados.count)
        }

        mutating func sumar(_ tx: TransactionItem) {
            guard !ordenados.isEmpty, LiveBalanceCalculator.entersBalance(tx), let account = tx.account,
                  elegibles.contains(account.persistentModelID) else { return }
            currencies.insert(tx.currencyCode)
            // El primer instante con `tx.date < instante`: desde ahí, todos los posteriores lo cuentan.
            let fecha = tx.date
            var bajo = 0
            var alto = ordenados.count
            while bajo < alto {
                let medio = (bajo + alto) / 2
                if fecha < ordenados[medio] { alto = medio } else { bajo = medio + 1 }
            }
            guard bajo < ordenados.count else { return }
            LiveBalanceCalculator.addNative(tx, to: &porTramo[bajo])
        }

        func pasados(calendar: Calendar) -> [Date: Double] {
            valorados(calendar: calendar).mapValues(\.total)
        }

        func valorados(calendar: Calendar) -> [Date: SaldoValorado] {
            var natives: [Date: [String: Decimal]] = [:]
            var acumulado: [String: Decimal] = [:]
            for (indice, instante) in ordenados.enumerated() {
                for (moneda, monto) in porTramo[indice] { acumulado[moneda, default: 0] += monto }
                natives[instante] = acumulado
            }
            let cierres = ordenados.map { $0.addingTimeInterval(-1) }
            let valuation = BalanceValuation(
                currencies: currencies, to: currencyCode, closingDates: cierres, converter: converter,
                now: now, calendar: calendar
            )
            var result: [Date: SaldoValorado] = [:]
            for instante in ordenados {
                let saldo = valuation.value(natives[instante] ?? [:], at: instante.addingTimeInterval(-1))
                result[instante] = SaldoValorado(
                    total: NSDecimalNumber(decimal: saldo.total).doubleValue,
                    approximateMagnitude: NSDecimalNumber(decimal: saldo.approximateMagnitude).doubleValue)
            }
            return result
        }
    }

    /// Las cuentas y los movimientos del saldo del Panel sin filtro de cuentas, como «Al 30 tendrías»
    /// (`MonthEndBalanceLogic`). `nil` sin cuentas que sumen.
    static func alcanceDelSaldo(
        accounts: [Account], transactions: [TransactionItem], includeGroups: Bool
    ) -> (accounts: [Account], transactions: [TransactionItem])? {
        let balanceAccounts = PanelBalanceScopeLogic.accounts(
            eligible: accounts.filter(\.sumsInBalance), includeGroups: includeGroups, selectedAccountIDs: []
        )
        guard !balanceAccounts.isEmpty else { return nil }
        let scoped = PanelBalanceScopeLogic.transactions(
            transactions, accountIDs: Set(balanceAccounts.map(\.persistentModelID))
        )
        return (balanceAccounts, scoped)
    }
}
