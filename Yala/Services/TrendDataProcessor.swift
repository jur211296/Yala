//
//  TrendDataProcessor.swift
//  Yala
//
//  Unified service for trend chart data processing.
//  Single source of truth for TrendCardView and DetailContainerView.
//

import Foundation

/// Unified trend data processor ensuring identical chart behavior
/// across TrendCardView (Panel) and DetailContainerView (Statistics).
struct TrendDataProcessor {

    // MARK: - Constants (Single Source of Truth)

    /// Window size for moving average calculation
    static let smoothingWindowSize = 14

    /// Minimum data points before applying smoothing
    static let smoothingThreshold = 30

    /// Periods that require smoothing
    static let smoothingPeriods: [DetailPeriod] = [.thisYear, .lastYear, .allTime]

    // MARK: - Result Type

    struct TrendProcessingResult {
        /// Points for chart visualization (smoothed when applicable)
        let points: [PanelViewModel.BarPoint]
        /// Original unsmoothed points for hover display and data queries
        let rawPoints: [PanelViewModel.BarPoint]
        let yDomain: ClosedRange<Double>
        let totalIncome: Double
        let totalExpense: Double
        /// The actual final balance before any smoothing is applied.
        /// Use this for KPI display instead of the last smoothed point.
        let finalBalance: Double
        /// Dot suelto "hoy" con saldo vivo. No-nil solo cuando metric==.balance
        /// y el período cubre hoy. La curva conserva sus puntos históricos
        /// intactos; este anchor se renderiza separado en `TrendChartView`.
        let liveAnchor: PanelViewModel.BarPoint?
        /// Desglose por moneda nativa del saldo vivo (`liveAnchor`). Habilita
        /// UX educativa multi-currency. Nil cuando `liveAnchor` es nil.
        let liveAnchorNativeBalances: [String: Decimal]?
        /// `true` si el saldo vivo se armó con alguna tasa que no era la de hoy. Viaja pegado al
        /// desglose porque lo pinta la misma pantalla: la hoja «¿Cuánto tienes hoy?». `false`
        /// cuando no hay anchor — sin número que marcar no hay marca.
        let liveAnchorIsApproximate: Bool
        /// `true` si `finalBalance` —el número que se pinta como saldo del período— salió con una tasa que no era la
        /// del día y esa parte pesa (`ApproximateMarkThreshold`). Con anchor vale lo mismo que `liveAnchorIsApproximate`;
        /// en un período cerrado mide la calidad de las tasas del CIERRE (`BalanceValuation`), que es de donde sale el
        /// último punto (ticket `fx-historical-balance-curve-unmarked`). Hasta el 2026-11-23 el período cerrado no se
        /// medía y la marca desaparecía al pasar de «Este mes» a «Mes pasado». `false` fuera de `.balance`.
        let finalBalanceIsApproximate: Bool
        /// «≈» de `totalIncome` / `totalExpense`, por lado (`SideApproximateMark`): el KPI de ingresos o de gastos de
        /// Tendencias (lote B de hallazgos 2.3.1). `false` sin movimientos.
        var totalIncomeIsApproximate: Bool = false
        var totalExpenseIsApproximate: Bool = false
        /// Cuánto del saldo de cada punto (por su fecha) salió de una tasa que no era la de su día; solo los que tienen
        /// algo. Se mide contra el saldo de ese punto (`ApproximateMarkThreshold`). Vacío fuera de `.balance`.
        var balanceApproximateMagnitudes: [Date: Double] = [:]
    }

    // MARK: - Main Processing Entry Point

    /// Process transactions into chart-ready data points.
    /// Both PanelViewModel and TrendsDetailViewModel should use this method.
    ///
    /// - Parameter liveBalanceOverride: Si se pasa y `metric == .balance`,
    ///   construye un `liveAnchor` separado (dot suelto en `Date.now`) con
    ///   el valor. La curva mantiene sus puntos históricos intactos — el
    ///   dot lo renderiza `TrendChartView` aparte. `finalBalance` deriva de
    ///   este valor cuando aplica para que el KPI siga reflejando el saldo
    ///   al TC actual. El breakdown por moneda nativa se propaga vía
    ///   `liveAnchorNativeBalances` para UX educativa multi-currency.
    static func processTrendData(
        transactions: [TransactionItem],
        accounts: [Account],
        metric: TrendType,
        period: DetailPeriod,
        grouping: TrendGrouping,
        interval: DateInterval,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        liveBalanceOverride: LiveBalanceCalculator.LiveAnchorInfo? = nil,
        asOf now: Date = .now,
        converter: CurrencyConverting = CurrencyConverter.shared
    ) -> TrendProcessingResult {
        let calendar = Calendar.current

        // 1. Filter transactions to interval first, then calculate totals and date range
        // This ensures min/max dates don't include transactions outside the interval
        let intervalTransactions = transactions.filter { interval.contains($0.date) }

        var totalIncome: Double = 0
        var totalExpense: Double = 0
        var totalsMark = SideApproximateMark()
        var minDate: Date?
        var maxDate: Date?

        for transaction in intervalTransactions {
            // Excluir patas de préstamo derivadas del bridge de los totales income/expense
            // (la pata real, misma fecha, conserva el rango de la curva).
            guard !adjustment.isSuppressed(transaction) else { continue }

            // Exclude balance adjustments from income/expense totals
            // (they should only affect balance, not income/expense stats)
            let isBalanceAdjustment = transaction.balanceAdjustmentType != nil

            if !isBalanceAdjustment {
                // `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto), y
                // `resolvedAmount` lo lleva a `currencyCode` aunque la fila se guardara en otra
                // divisa principal: es la regla del hero del Panel, que comparte pantalla con este
                // total (`stats-aggregators-sum-stored-amounts-from-other-preferred-currencies`).
                let resolved = CashFlowCalculator.resolvedAmount(
                    transaction, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                )
                let amount = resolved.value
                // La categoría decide el bucket; acumulación signed (paridad con
                // CashFlowCalculator): un monto de signo contrario a su categoría
                // reduce el bucket (reembolso), no suma magnitud.
                let isIncome = TransactionClassificationLogic.isIncome(transaction)
                if isIncome {
                    totalIncome += amount
                } else {
                    totalExpense -= amount
                }
                totalsMark.add(isIncome: isIncome, value: amount, approximateMagnitude: resolved.approximateMagnitude)
            }

            let date = transaction.date
            if let currentMin = minDate { if date < currentMin { minDate = date } } else { minDate = date }
            if let currentMax = maxDate { if date > currentMax { maxDate = date } } else { maxDate = date }
        }

        // 2. Determine actual data range from transactions (avoid empty leading periods)
        guard let firstTransactionDate = minDate,
            let lastTransactionDate = maxDate
        else {
            // No transactions - return empty result
            return TrendProcessingResult(
                points: [],
                rawPoints: [],
                yDomain: 0...100,
                totalIncome: 0,
                totalExpense: 0,
                finalBalance: 0,
                liveAnchor: nil,
                liveAnchorNativeBalances: nil,
                liveAnchorIsApproximate: false,
                finalBalanceIsApproximate: false
            )
        }

        // Use actual data range, capped to the interval end
        let effectiveStart = max(firstTransactionDate, interval.start)
        // Add 1 second to include transactions at exactly lastTransactionDate
        // (DateInterval.contains uses date < end, so we need end > lastTransactionDate)
        let dataEnd = min(lastTransactionDate.addingTimeInterval(1), interval.end)
        // El saldo llega hasta HOY (`LiveBalanceCalculator.TodayCutoff`): con un rango propio que acaba después, la curva
        // seguía hasta el último movimiento futuro y acababa lejos de la cifra y de la curva por cuenta (review del
        // 2026-10-18). Ingresos y gastos no cambian.
        let effectiveEnd = metric == .balance
            ? min(dataEnd, LiveBalanceCalculator.TodayCutoff(asOf: now, calendar: calendar).startOfTomorrow)
            : dataEnd

        // Create effective interval for filtering (must match bucket range)
        let bucketStartDate = grouping.dateKey(for: effectiveStart, calendar: calendar)

        // Safety check: DateInterval crashes if start > end
        guard bucketStartDate <= effectiveEnd else {
            return TrendProcessingResult(
                points: [],
                rawPoints: [],
                yDomain: 0...100,
                totalIncome: totalIncome,
                totalExpense: totalExpense,
                finalBalance: 0,
                liveAnchor: nil,
                liveAnchorNativeBalances: nil,
                liveAnchorIsApproximate: false,
                finalBalanceIsApproximate: false,
                totalIncomeIsApproximate: totalsMark.incomeIsApproximate,
                totalExpenseIsApproximate: totalsMark.expenseIsApproximate
            )
        }

        let effectiveInterval = DateInterval(start: bucketStartDate, end: effectiveEnd)

        // 3. Build date buckets only for actual data range
        // Use < instead of <= because interval.end is exclusive
        var buckets: [Date: Double] = [:]
        var current = bucketStartDate
        let endDate = effectiveEnd

        while current < endDate {
            buckets[current] = 0
            if let next = calendar.date(byAdding: grouping.calendarComponent, value: 1, to: current)
            {
                current = next
            } else {
                break
            }
        }

        // 3. Fill buckets based on metric
        // Magnitud dudosa de cada bucket de saldo; la del último es la de `finalBalance` sin anchor.
        var balanceApproximateMagnitudes: [Date: Double] = [:]
        switch metric {
        case .balance:
            balanceApproximateMagnitudes = fillBalanceBuckets(
                &buckets,
                transactions: transactions,
                interval: effectiveInterval,  // Use the matched interval
                grouping: grouping,
                calendar: calendar,
                currencyCode: currencyCode,
                // El último punto vale el saldo al CIERRE del periodo mostrado (o de hoy), no al de su
                // último movimiento: un mes cerrado vale lo que tenías el último día, a la tasa de ese día.
                valuationCap: min(interval.end, Date.now),
                converter: converter
            )

        case .income:
            // Clasificación por categoría (paridad con el total y CashFlow); la
            // curva acumula signed → un ingreso de monto negativo la baja.
            fillCumulativeBuckets(
                &buckets,
                transactions: transactions.filter {
                    TransactionClassificationLogic.isIncome($0) && $0.balanceAdjustmentType == nil
                        && !adjustment.isSuppressed($0)
                },
                grouping: grouping,
                calendar: calendar,
                valueTransform: {
                    CashFlowCalculator.resolvedAmount(
                        $0, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                    ).value
                }
            )

        case .expense:
            // Signed: un gasto (monto negativo) sube la curva; un reembolso
            // (monto positivo en categoría de gasto) la baja.
            fillCumulativeBuckets(
                &buckets,
                transactions: transactions.filter {
                    !TransactionClassificationLogic.isIncome($0) && $0.balanceAdjustmentType == nil
                        && !adjustment.isSuppressed($0)
                },
                grouping: grouping,
                calendar: calendar,
                valueTransform: {
                    -CashFlowCalculator.resolvedAmount(
                        $0, currencyCode: currencyCode, adjustment: adjustment, converter: converter
                    ).value
                }
            )
        }

        // 4. Convert to BarPoints
        // For cumulative charts (all metrics now), keep all points after first non-zero value
        var rawPoints = buckets.map { date, value in
            PanelViewModel.BarPoint(date: date, value: value)
        }.sorted { $0.date < $1.date }

        // Remove leading zeros (before first transaction)
        if let firstNonZeroIndex = rawPoints.firstIndex(where: { $0.value != 0 }) {
            rawPoints = Array(rawPoints[firstNonZeroIndex...])
        }

        // 5. Apply smoothing only for balance on long periods (visual only)
        // Solo con puntos diarios: la media de 14 puntos sobre puntos por mes (Estadísticas con datos largos, G2 de la
        // decisión 28) promediaría más de un año y aplanaría la curva.
        let shouldSmooth =
            grouping == .day
            && smoothingPeriods.contains(period)
            && metric == .balance
            && rawPoints.count > smoothingThreshold

        // Smoothed points are for chart visualization only
        let chartPoints: [PanelViewModel.BarPoint]
        if shouldSmooth {
            chartPoints = TrendProcessingHelper.movingAverage(
                for: rawPoints,
                window: smoothingWindowSize
            )
        } else {
            chartPoints = rawPoints
        }

        // 5.5. Construye el liveAnchor (dot suelto "hoy") cuando aplica.
        //      `startOfDay` estabiliza el `BarPoint` para que `PanelTrendData`
        //      Equatable mantenga su cache (sin esto, cada render cambia la
        //      fecha por microsegundos e invalida toda la struct observable).
        let liveAnchor: PanelViewModel.BarPoint?
        let liveAnchorNativeBalances: [String: Decimal]?
        let liveAnchorIsApproximate: Bool
        if let info = liveBalanceOverride, metric == .balance, !rawPoints.isEmpty {
            let anchorDate = calendar.startOfDay(for: Date.now)
            liveAnchor = PanelViewModel.BarPoint(date: anchorDate, value: info.value)
            liveAnchorNativeBalances = info.nativeBalances
            liveAnchorIsApproximate = info.amountsAreApproximate
        } else {
            liveAnchor = nil
            liveAnchorNativeBalances = nil
            // Sin anchor no hay número vivo que marcar. Los tres van juntos en el mismo `if` para
            // que no pueda quedar una marca huérfana de su valor.
            liveAnchorIsApproximate = false
        }

        let finalBalance = liveAnchor?.value ?? rawPoints.last?.value ?? 0
        // La marca es del número que se pinta: con anchor, la del saldo vivo; sin él, la del cierre del último bucket,
        // contra el saldo mostrado (es una resta: el denominador honesto es lo que se ve, no la suma que lo formó).
        let finalBalanceIsApproximate: Bool
        if liveAnchor != nil {
            finalBalanceIsApproximate = liveAnchorIsApproximate
        } else if metric == .balance, !rawPoints.isEmpty {
            finalBalanceIsApproximate = ApproximateMarkThreshold.marks(
                approximate: rawPoints.last.flatMap { balanceApproximateMagnitudes[$0.date] } ?? 0, total: finalBalance
            )
        } else {
            finalBalanceIsApproximate = false
        }

        // 6. yDomain: cuenta también el liveAnchor, que puede caer fuera del rango histórico. Entra en el cálculo y no
        //    se suma después: así el margen de los extremos también lo deja respirar, y el saldo de hoy no queda pegado
        //    al borde de la gráfica (decisión 11 de la revisión 2.3; el eje sigue sin arrancar en cero).
        let yDomain = TrendProcessingHelper.calculateYDomain(
            for: liveAnchor.map { rawPoints + [$0] } ?? rawPoints,
            isExpense: metric == .expense
        )

        return TrendProcessingResult(
            points: chartPoints,
            rawPoints: rawPoints,
            yDomain: yDomain,
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            finalBalance: finalBalance,
            liveAnchor: liveAnchor,
            liveAnchorNativeBalances: liveAnchorNativeBalances,
            liveAnchorIsApproximate: liveAnchorIsApproximate,
            finalBalanceIsApproximate: finalBalanceIsApproximate,
            totalIncomeIsApproximate: totalsMark.incomeIsApproximate,
            totalExpenseIsApproximate: totalsMark.expenseIsApproximate,
            balanceApproximateMagnitudes: balanceApproximateMagnitudes
        )
    }

    // MARK: - Private Helpers

    /// Fill balance buckets with running balance calculation.
    ///
    /// Cada punto es el saldo NATIVO acumulado hasta el cierre de su bucket, valorado con el tipo de cambio de ese
    /// cierre; el de hoy, con la regla del saldo vivo (`BalanceValuation`). Así el último punto de una curva que llega
    /// a hoy ES la cifra del saldo, y el de un periodo cerrado, lo que valía el saldo ese día. Hasta el 2026-10-16
    /// sumaba cada fila al tipo de su fecha, y con una cuenta en dólares la curva acababa lejos de la cifra
    /// (ticket `panel-balance-chart-contradicts-its-own-figure`).
    ///
    /// Devuelve la magnitud que salió de una tasa dudosa en cada bucket (`BalanceValuation.value`), solo los que tienen
    /// algo: la del último es la duda del saldo de cierre de un período pasado (ticket
    /// `fx-historical-balance-curve-unmarked`); las demás, la de cada punto al recorrer la curva (YAL-787).
    private static func fillBalanceBuckets(
        _ buckets: inout [Date: Double],
        transactions: [TransactionItem],
        interval: DateInterval,
        grouping: TrendGrouping,
        calendar: Calendar,
        currencyCode: String,
        valuationCap: Date,
        converter: CurrencyConverting
    ) -> [Date: Double] {
        // Cada movimiento se lee UNA vez de SwiftData (lote 9 de eficiencia, 28-nov-2026). Con 16.004 movimientos en el
        // iPhone 14 esta función era un tramo de ~178 ms sin ceder, y un tercio era leer las propiedades del `@Model`
        // (cada lectura arma su keypath): la fecha se leía tres veces, la divisa dos, y la cuenta archivada se preguntaba
        // por movimiento. Las filas leídas (`FilaSaldo`) suman exactamente lo mismo y en el mismo orden.
        //
        // Quien llama pasa las filas de las cuentas cuyo historial se ve (ya sin las excluidas), y una cuenta archivada
        // está ahí pero no suma en un saldo (`Account.sumsInBalance`, decisión 6 de 2.3). Sin este filtro la curva acababa
        // lejos de la cifra, que ya la deja fuera. Solo quita las archivadas: el resto del filtrado es de quien llama.
        let filas = FilaSaldo.leer(transactions)

        // Start with 0 - initial balance is now a transaction
        var native: [String: Decimal] = [:]

        // Add transactions before interval
        for fila in filas where fila.fecha < interval.start {
            LiveBalanceCalculator.addNative(moneda: fila.moneda, monto: fila.monto, to: &native)
        }

        // Group transactions by bucket date
        var claves = ClaveDeBucket(grouping: grouping, calendar: calendar)
        let transactionsByBucket = Dictionary(
            grouping: filas.filter { interval.contains($0.fecha) }
        ) { fila in
            claves.clave(para: fila.fecha)
        }

        let sortedDates = buckets.keys.sorted()
        var closings = sortedDates.map {
            BalanceValuation.closingInstant(bucketStart: $0, grouping: grouping, cap: valuationCap, calendar: calendar)
        }
        // El último bucket acaba en el último movimiento, pero el saldo no cambia hasta el cierre: se valora al cierre.
        if let last = closings.indices.last { closings[last] = max(closings[last], valuationCap) }
        let valuation = BalanceValuation(
            currencies: Set(filas.map(\.moneda)),
            to: currencyCode,
            closingDates: closings,
            converter: converter,
            calendar: calendar
        )

        // Fill buckets with cumulative balance
        var approximateMagnitudes: [Date: Double] = [:]
        for (index, date) in sortedDates.enumerated() {
            if let filasDelBucket = transactionsByBucket[date] {
                for fila in filasDelBucket {
                    LiveBalanceCalculator.addNative(moneda: fila.moneda, monto: fila.monto, to: &native)
                }
            }
            // El mismo valor que `doubleValue`, con su parte dudosa.
            let valued = valuation.value(native, at: closings[index])
            buckets[date] = NSDecimalNumber(decimal: valued.total).doubleValue
            if valued.approximateMagnitude != 0 {
                approximateMagnitudes[date] = NSDecimalNumber(decimal: valued.approximateMagnitude).doubleValue
            }
        }
        return approximateMagnitudes
    }

    /// Lo que la curva de saldo lee de un movimiento, leído una vez (lote 9 de eficiencia): su fecha, y lo que suma
    /// `LiveBalanceCalculator.addNative(_:to:)` (divisa nativa e importe).
    private struct FilaSaldo {
        let fecha: Date
        let moneda: String
        let monto: Decimal

        /// Los movimientos en su orden, sin los de una cuenta archivada por la persona (`isArchivedByThePerson`, que se
        /// pregunta una vez por cuenta). Los que no tienen cuenta se quedan, como antes.
        static func leer(_ transactions: [TransactionItem]) -> [FilaSaldo] {
            var filas: [FilaSaldo] = []
            filas.reserveCapacity(transactions.count)
            var archivada: [ObjectIdentifier: Bool] = [:]
            for transaction in transactions {
                if let cuenta = transaction.account {
                    let id = ObjectIdentifier(cuenta)
                    let fuera: Bool
                    if let yaLeida = archivada[id] {
                        fuera = yaLeida
                    } else {
                        fuera = cuenta.isArchivedByThePerson
                        archivada[id] = fuera
                    }
                    if fuera { continue }
                }
                filas.append(FilaSaldo(
                    fecha: transaction.date, moneda: transaction.currencyCode, monto: transaction.summableAmount
                ))
            }
            return filas
        }
    }

    /// `TrendGrouping.dateKey(for:calendar:)` sin preguntar al calendario por cada movimiento (lote 9 de eficiencia):
    /// guarda la clave del último y el intervalo de su día (semana, mes, año) según el calendario, y la reutiliza
    /// mientras la fecha caiga dentro. Todo instante de ese intervalo tiene la misma clave, porque la clave ES su inicio.
    private struct ClaveDeBucket {
        let grouping: TrendGrouping
        let calendar: Calendar
        private var ultima: (clave: Date, desde: Date, hasta: Date)?

        init(grouping: TrendGrouping, calendar: Calendar) {
            self.grouping = grouping
            self.calendar = calendar
        }

        mutating func clave(para fecha: Date) -> Date {
            if let ultima, fecha >= ultima.desde, fecha < ultima.hasta { return ultima.clave }
            let clave = grouping.dateKey(for: fecha, calendar: calendar)
            // Solo se guarda si el intervalo del calendario empieza en la clave: así ningún instante de dentro puede
            // tener otra (el respaldo de `dateKey` sin intervalo no se reutiliza).
            if let unidad = calendar.dateInterval(of: grouping.calendarComponent, for: fecha), unidad.start == clave {
                ultima = (clave, unidad.start, unidad.end)
            } else {
                ultima = nil
            }
            return clave
        }
    }

    /// Fill buckets with cumulative (running total) values for income/expense
    private static func fillCumulativeBuckets(
        _ buckets: inout [Date: Double],
        transactions: [TransactionItem],
        grouping: TrendGrouping,
        calendar: Calendar,
        valueTransform: (TransactionItem) -> Double
    ) {
        // Group transactions by bucket date
        let transactionsByBucket = Dictionary(
            grouping: transactions
        ) { transaction in
            grouping.dateKey(for: transaction.date, calendar: calendar)
        }

        // Fill buckets with cumulative sum
        var runningTotal: Double = 0
        let sortedDates = buckets.keys.sorted()

        for date in sortedDates {
            if let txns = transactionsByBucket[date] {
                for txn in txns {
                    runningTotal += valueTransform(txn)
                }
            }
            buckets[date] = runningTotal
        }
    }
}
