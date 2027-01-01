//
//  InsightsCalculator.swift
//  Yala
//
//  Calculator for Smart Insights data. Accepts ModelContext for currency conversion.
//  Computes: period summary, quick stats, need distribution, weekday spending,
//  year-over-year, budgets at risk.
//

import Foundation
import SwiftData

// MARK: - Data Models

struct GroupInsightsContext {
    let totalSharedExpense: Double
    let totalPersonalExpense: Double
    let sharedExpenseCount: Int
    let groupExpensesByGroup: [(groupName: String, total: Double)]
    let sharedCategoryBreakdown: [(category: String, amount: Double)]
    let previousPeriodSharedExpense: Double?
    let pendingDebtTotal: Double
    let groupCount: Int
    let currencyCode: String
}

struct InsightData {
    let periodSummary: PeriodSummary
    let quickStats: QuickStats
    let commitments: Commitments
    let weekdaySpending: [WeekdaySpending]
    let needDistribution: NeedDistribution
    let yearOverYear: YearComparison?
    let ruleBasedInsights: [InsightResult]
    var groupInsightsContext: GroupInsightsContext?
}

struct PeriodSummary {
    let totalExpense: Double
    let totalIncome: Double
    let netBalance: Double
    let transactionCount: Int
    let expenseVariation: Double?
    let incomeVariation: Double?
    let balanceVariation: Double?
    let dailyAverageCount: Double
    let dailyAverageExpense: Double
    let dailyAverageVariation: Double?
    let previousPeriodLabel: String
    /// Días sobre los que se reparte el gasto del período (el denominador de `dailyAverageExpense`). En «Todo el
    /// tiempo» cuentan desde el primer registro, no desde hace diez años.
    var dayCount: Int = 1

    /// Si algún importe agregado aquí salió de una tasa que no era la de su día — **por lado**,
    /// porque el hero de Tendencias pinta uno de los tres números según la métrica elegida y una
    /// señal única le ponía «≈» al total de ingresos por culpa de un gasto. Vienen del
    /// `CashFlowSummary` que calcula los totales.
    let incomeAmountsAreApproximate: Bool
    let expenseAmountsAreApproximate: Bool

    /// Para `netBalance`, que **resta** un lado del otro.
    ///
    /// Se recibe del `CashFlowSummary`, que lo calcula contra el número que se muestra. **No es el
    /// OR de los dos de arriba** desde el 2026-09-08: con umbrales por lado, ese OR se apaga justo
    /// cuando el balance es pequeño y la incertidumbre de los dos lados grande.
    let amountsAreApproximate: Bool
}

struct QuickStats {
    let dailyAverage: Double
    let topCategories: [CategorySpendingSummary]
    let topSubcategories: [SubcategorySpendingSummary]
    let highestExpense: HighestExpenseInfo?
    let highestAvgWeekday: HighestAvgWeekdayInfo?
    let subscriptionsTotal: Double
    /// Gastos hormiga del período (`AntExpensesCalculator`); `nil` si no hay ninguno que enseñar.
    var antExpenses: AntExpensesSummary? = nil

    /// La mayor categoría REAL: el trozo «Sin categoría» suma en el ranking, pero no es una categoría que nombrar.
    var topCategory: CategorySpendingSummary? { topCategories.first { !$0.isUncategorized && $0.amount > 0 } }
    /// Ídem: la fila «Sin categoría» del ranking de subcategorías es la única sin categoría padre.
    var topSubcategory: SubcategorySpendingSummary? { topSubcategories.first { !$0.isUncategorized && $0.amount > 0 } }
}

struct HighestExpenseInfo {
    let amount: Double
    /// Lo que se enseña en pantalla: la nota del gasto, o su subcategoría/categoría si no tiene.
    let note: String
    /// Lo que viaja a la IA: subcategoría, categoría o «sin categoría». **En privado, nunca la nota**, que es texto libre
    /// de la persona (card `ve42`, ticket `insights-cards-send-the-note-of-the-largest-expense`). Con la cuenta en la
    /// nube viaja también la nota (`InsightsViewModel.buildAggregatedData`, regla de `.claude/rules/ai-gateway.md`).
    let categoryLabel: String
}

struct HighestAvgWeekdayInfo {
    let weekdayName: String
    let average: Double
    /// Cuántas veces salió ese día en el período: con menos de cuatro, Resumen lo dice («un solo día», «promedio de 3
    /// días»; decisión 27 de 2.3, F2). Cuatro por defecto: lo que se construya sin él se lee como hasta ahora.
    var dayOccurrences: Int = WeekdayDataSufficiency.requiredDays / 7
    /// Lo gastado ese día del período en total (con una sola aparición es la cifra que se enseña).
    var total: Double = 0
}

struct Commitments {
    let pendingPaymentsCount: Int
    let pendingPaymentsAmount: Double
    let activeSubscriptionsCount: Int       // PaymentCategory.subscription only
    let activeSubscriptionsMonthly: Double
    let activeRecurringCount: Int            // PaymentCategory.recurring only
    let activeRecurringMonthly: Double
    let budgetsAtRisk: [BudgetAtRisk]

    // «Lo que te falta pagar» (UX 2.2 · L11-5, decisión B): los pagos pendientes del período partidos en suscripciones y
    // el resto. Suman `pendingPaymentsCount`/`pendingPaymentsAmount`; la suscripción pendiente se cuenta una sola vez.
    var pendingSubscriptionsCount: Int = 0
    var pendingSubscriptionsAmount: Double = 0
    var pendingOtherPaymentsCount: Int = 0
    var pendingOtherPaymentsAmount: Double = 0
    /// La parte de cada importe pendiente que salió de una tasa aproximada (suma de magnitudes). Quien pinta «Lo que te
    /// falta pagar» suma las que enseña y decide el «≈» contra la cifra que enseña (`ApproximateMarkThreshold`).
    var pendingSubscriptionsApproximate: Double = 0
    var pendingOtherPaymentsApproximate: Double = 0

    /// «Tus presupuestos»: TODOS los activos, de más a menos usado. `budgetsAtRisk` sigue siendo los de ≥ 50 % (lo leen
    /// Yala IA y las observaciones).
    var budgets: [BudgetAtRisk] = []
    /// Hasta cuándo se cuentan los pendientes (el final del período): «Pendientes: 5 · hasta el 30 nov.» de «Para decidir
    /// hoy» (Resumen, opción B).
    var pendingUntil: Date? = nil
}

extension Commitments {
    /// Las acciones de «Para decidir hoy» con su «≈»: lo que falta pagar y las cifras que salen de lo gastado de un
    /// presupuesto (lo que queda, lo que te pasaste, por día). La marca se decide contra la cifra que se enseña
    /// (`ApproximateMarkThreshold`); el promedio diario trae la suya de antes.
    func markingApproximate(_ actions: [ResumenAccion], showsPayments: Bool, showsSubscriptions: Bool) -> [ResumenAccion] {
        let toPayApproximate = (showsPayments ? pendingOtherPaymentsApproximate : 0)
            + (showsSubscriptions ? pendingSubscriptionsApproximate : 0)
        return actions.map { action in
            var marked = action
            switch action.kind {
            case .toPay:
                marked.isApproximate = ApproximateMarkThreshold.marks(approximate: toPayApproximate, total: action.amount)
            case .budgetOver(let name), .budgetAtRisk(let name):
                // El presupuesto de la acción, entero (nombre, gastado, límite, días, divisa): dos con el mismo nombre
                // y límite no se confunden.
                let source = budgets.first { ResumenPresupuesto($0) == action.budget && $0.name == name }
                marked.isApproximate = source?.marksApproximate(shown: action.amount) ?? false
            case .spendingUp:
                break
            }
            return marked
        }
    }
}

struct BudgetAtRisk: Identifiable {
    let id: PersistentIdentifier
    let name: String
    let icon: String
    let usagePercent: Double
    let spent: Double
    let limit: Double
    let colorHex: String?
    /// Moneda de `spent` y `limit`: la del presupuesto.
    var currencyCode: String = ""
    /// Días que le quedan a su período, como `BudgetSummary.daysRemaining` (-1 cerrado, 0 sin empezar, > 0 en curso con
    /// hoy incluido): lo que queda por día de «Para decidir hoy» (Resumen, opción B).
    var daysRemaining: Int = 0
    /// El último instante de su período en curso.
    var periodEnd: Date? = nil
    /// La parte de `spent` que salió de una tasa aproximada (suma de magnitudes): el numerador del «≈» de cualquier
    /// cifra que salga de lo gastado (lo que queda, lo que te pasaste, por día).
    var spentApproximateMagnitude: Double = 0

    /// ¿Lleva «≈» una cifra que sale de lo gastado? El denominador es la cifra que se enseña (`ApproximateMarkThreshold`:
    /// cuando el número es una resta, su valor absoluto).
    func marksApproximate(shown: Double) -> Bool {
        ApproximateMarkThreshold.marks(approximate: spentApproximateMagnitude, total: shown)
    }
}

struct NeedDistribution {
    let essential: Double
    let priority: Double
    let optional: Double
    let total: Double

    var essentialPercent: Double { total > 0 ? (essential / total) * 100 : 0 }
    var priorityPercent: Double { total > 0 ? (priority / total) * 100 : 0 }
    var optionalPercent: Double { total > 0 ? (self.optional / total) * 100 : 0 }
}

struct YearComparison {
    let currentAmount: Double
    let previousYearAmount: Double
    let variation: Double?
}

struct InsightResult: Identifiable {
    let id: String
    let icon: String
    let text: AttributedString
    let sentiment: Sentiment
    let isProOnly: Bool
    let tip: AttributedString?

    init(id: String, icon: String, text: AttributedString, sentiment: Sentiment, isProOnly: Bool, tip: AttributedString? = nil) {
        self.id = id
        self.icon = icon
        self.text = text
        self.sentiment = sentiment
        self.isProOnly = isProOnly
        self.tip = tip
    }
}

enum Sentiment {
    case positive
    case neutral
    case attention
}

enum InsightTone: String, CaseIterable, Identifiable {
    case normal, considerate, sarcastic

    var id: String { rawValue }
    static let storageKey = "insightsTone"

    var displayName: String { L10n.Insights.toneName(self) }
    var previewText: String { L10n.Insights.tonePreview(self) }

    static var current: InsightTone {
        InsightTone(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .normal
    }
}

enum InsightFocus: String, CaseIterable, Identifiable {
    case balanced, saver, cautious

    var id: String { rawValue }
    static let storageKey = "insightsFocus"

    var displayName: String { L10n.Insights.focusName(self) }
    var descriptionText: String { L10n.Insights.focusDescription(self) }

    static var current: InsightFocus {
        InsightFocus(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .balanced
    }
}

// MARK: - Calculator

struct InsightsCalculator {

    /// Icono y color de cada presupuesto, resueltos en el hilo principal (`Budget.computeDisplayProperties`, que lee el
    /// espejo CSV y necesita un `ModelContext`). El calculador es puro y no puede resolverlos él.
    typealias BudgetDisplayLookup = [PersistentIdentifier: (icon: String, color: String)]

    /// Computes all insight data for the current period and filters.
    /// - Parameters:
    ///   - transactions: All transactions (unfiltered)
    ///   - accounts: All accounts
    ///   - categories: All categories
    ///   - budgets: All budgets
    ///   - scheduledPayments: All scheduled payments
    ///   - period: Current detail period
    ///   - criteria: Active filter criteria
    ///   - currencyCode: Preferred currency code
    ///   - customRange: Custom date range (for .custom period)
    ///   - context: ModelContext for currency conversion
    /// - Returns: Computed InsightData
    static func calculate(
        transactions: [TransactionItem],
        accounts: [Account],
        categories: [Category],
        budgets: [Budget],
        scheduledPayments: [ScheduledPayment],
        period: DetailPeriod,
        criteria: FilterCriteria,
        currencyCode: String,
        customRange: DateInterval?,
        comparisonMode: ComparisonMode = .month,
        tone: InsightTone = .normal,
        focus: InsightFocus = .balanced,
        converter: CurrencyConverting = CurrencyConverter.shared,
        splitGroups: [SplitGroup] = [],
        currentUserMemberIDs: Set<String> = [],
        includeBridgedGroupTx: Bool = true,
        adjustment: GroupBridgeStatsAdjustment = .none,
        paidAmounts: [String: [PaidOccurrenceInfo]] = [:],
        budgetDisplay: BudgetDisplayLookup = [:],
        now: Date = .now
    ) -> InsightData {
        calculate(Entrada(
            transactions: transactions, accounts: accounts, budgets: budgets, scheduledPayments: scheduledPayments,
            period: period, criteria: criteria, currencyCode: currencyCode, customRange: customRange,
            comparisonMode: comparisonMode, tone: tone, focus: focus, converter: converter, splitGroups: splitGroups,
            includeBridgedGroupTx: includeBridgedGroupTx, adjustment: adjustment, paidAmounts: paidAmounts,
            budgetDisplay: budgetDisplay, now: now))
    }

    /// El cálculo de una vez, con sus entradas ya juntas.
    static func calculate(_ entrada: Entrada) -> InsightData {
        let datos = tramoPeriodo(entrada)
        let resumen = tramoResumen(entrada, datos)
        let semana = tramoDiaDeLaSemana(entrada, datos)
        let ranking = tramoRanking(entrada, datos)
        let quickStats = tramoHormiga(entrada, datos, resumen, semana, ranking)
        let commitments = tramoCompromisos(entrada, datos)
        let reparto = tramoNecesidadYAnual(entrada, datos, resumen)
        return tramoObservaciones(
            entrada, datos, resumen, semana, ranking, quickStats: quickStats, commitments: commitments, reparto)
    }

    /// Lo mismo que `calculate`, cediendo el hilo principal entre sus calculadoras (card YAL-122): en la primera pasada de
    /// Estadísticas era el bloque más largo que quedaba de una pieza. Las mismas funciones y en el mismo orden, así que las
    /// cifras son las mismas; si tocas una lista de tramos, toca la otra
    /// (`YalaTests/EstadisticasTramosYDedupGrupo20261221/ResumenPorTramosTests`).
    /// Lanza `CancellationError` si, al volver de una cesión, el cálculo ya no sigue: no devuelve nada a medias.
    static func calculateInSteps(_ entrada: Entrada, cesion: CesionDelHilo) async throws -> InsightData {
        let datos = tramoPeriodo(entrada)
        try await cesion.ceder()
        let resumen = tramoResumen(entrada, datos)
        try await cesion.ceder()
        let semana = tramoDiaDeLaSemana(entrada, datos)
        try await cesion.ceder()
        let ranking = tramoRanking(entrada, datos)
        try await cesion.ceder()
        let quickStats = tramoHormiga(entrada, datos, resumen, semana, ranking)
        try await cesion.ceder()
        let commitments = tramoCompromisos(entrada, datos)
        try await cesion.ceder()
        let reparto = tramoNecesidadYAnual(entrada, datos, resumen)
        try await cesion.ceder()
        let data = tramoObservaciones(
            entrada, datos, resumen, semana, ranking, quickStats: quickStats, commitments: commitments, reparto)
        cesion.cerrar()
        return data
    }

    // MARK: - Tramos

    /// Lo que recibe `calculate`, junto, para pasarlo entre sus tramos.
    struct Entrada {
        var transactions: [TransactionItem]
        var accounts: [Account]
        var budgets: [Budget]
        var scheduledPayments: [ScheduledPayment]
        var period: DetailPeriod
        var criteria: FilterCriteria
        var currencyCode: String
        var customRange: DateInterval?
        var comparisonMode: ComparisonMode = .month
        var tone: InsightTone = .normal
        var focus: InsightFocus = .balanced
        var converter: CurrencyConverting = CurrencyConverter.shared
        var splitGroups: [SplitGroup] = []
        var includeBridgedGroupTx: Bool = true
        var adjustment: GroupBridgeStatsAdjustment = .none
        var paidAmounts: [String: [PaidOccurrenceInfo]] = [:]
        var budgetDisplay: BudgetDisplayLookup = [:]
        var now: Date = .now
    }

    /// Los movimientos del período y los del anterior con el que se compara.
    private struct DatosDelPeriodo {
        let filtered: [TransactionItem]
        let interval: DateInterval
        let periodTxns: [TransactionItem]
        let prevInterval: DateInterval
        let alignedPrevInterval: DateInterval
        let prevTxns: [TransactionItem]
    }

    private struct ResumenDelPeriodo {
        let cashFlow: CashFlowSummary
        let prevCashFlow: CashFlowSummary
        let hasPreviousPeriod: Bool
        let daysInPeriod: Int
        let dailyAverageExpense: Double
        let periodSummary: PeriodSummary
    }

    private struct DiaDeLaSemana {
        let weekdaySpending: [WeekdaySpending]
        let highestAvgWeekday: HighestAvgWeekdayInfo?
    }

    private struct Ranking {
        let topCategories: [CategorySpendingSummary]
        let topSubcategories: [SubcategorySpendingSummary]
        let highestExpense: HighestExpenseInfo?
        let subscriptionsTotal: Double
    }

    private struct NecesidadYAnual {
        let needDistribution: NeedDistribution
        let yearOverYear: YearComparison?
    }

    /// Tramo 1: el filtro del historial y los dos períodos.
    private static func tramoPeriodo(_ entrada: Entrada) -> DatosDelPeriodo {
        let transactions = entrada.transactions
        let accounts = entrada.accounts
        let criteria = entrada.criteria
        let period = entrada.period
        let customRange = entrada.customRange
        let comparisonMode = entrada.comparisonMode
        let includeBridgedGroupTx = entrada.includeBridgedGroupTx
        let now = entrada.now

        // Filter transactions using FilterService
        let filtered = FilterService.filterForTrends(
            transactions: transactions,
            accounts: accounts,
            criteria: criteria,
            includeBridgedGroupTx: includeBridgedGroupTx
        )

        // `now` inyectado también aquí para que el intervalo ACTUAL y el `asOf` de
        // la alineación (abajo) compartan el mismo "hoy" (determinismo + evita que
        // diverjan si el reloj cruza medianoche entre ambas lecturas).
        let interval = period.dateInterval(customRange: customRange, now: now)

        // Transactions in current period
        let periodTxns = filtered.filter { interval.contains($0.date) }

        // Previous period for variations. El previo se trunca al punto equivalente
        // del actual para los períodos EN CURSO cuyo previo llega completo —
        // .thisMonth (día equivalente) y .thisWeek (weekday equivalente); .thisYear
        // cruza el gate pero su previo ya es del mismo span—, así las 4 variaciones
        // (balance/ingreso/gasto/prom. diario) comparan a-la-fecha en vez de parcial
        // contra completo. Quién entra lo decide
        // `DateAlignmentHelper.aggregatePreviousNeedsAlignment`, no esta lista.
        // `prevInterval` COMPLETO se conserva SOLO para el label.
        // Con el `now` inyectado, como el intervalo actual: sin él, un test con otra fecha comparaba con el mes anterior
        // al de HOY y no al de su `now`.
        let prevInterval = PreviousPeriodHelper.previousInterval(
            for: period, mode: comparisonMode, customRange: customRange, now: now)
        let alignedPrevInterval = DateAlignmentHelper.alignedPreviousInterval(
            currentInterval: interval,
            previousInterval: prevInterval,
            asOf: now,
            period: period,
            comparisonMode: comparisonMode
        )
        let prevTxns = filtered.filter { alignedPrevInterval.contains($0.date) }
        return DatosDelPeriodo(
            filtered: filtered, interval: interval, periodTxns: periodTxns, prevInterval: prevInterval,
            alignedPrevInterval: alignedPrevInterval, prevTxns: prevTxns)
    }

    /// Tramo 2: ingresos, gastos y sus variaciones.
    private static func tramoResumen(_ entrada: Entrada, _ datos: DatosDelPeriodo) -> ResumenDelPeriodo {
        let transactions = entrada.transactions
        let period = entrada.period
        let comparisonMode = entrada.comparisonMode
        let currencyCode = entrada.currencyCode
        let adjustment = entrada.adjustment
        let converter = entrada.converter
        let interval = datos.interval
        let periodTxns = datos.periodTxns
        let prevInterval = datos.prevInterval
        let alignedPrevInterval = datos.alignedPrevInterval
        let prevTxns = datos.prevTxns

        // Period Summary
        let cashFlow = CashFlowCalculator.calculateCashFlow(
            transactions: periodTxns,
            interval: interval,
            grouping: .day,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )
        let prevCashFlow = CashFlowCalculator.calculateCashFlow(
            transactions: prevTxns,
            interval: alignedPrevInterval,
            grouping: .day,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )

        // «Todo el tiempo» no tiene período anterior: `previousInterval` le devuelve su propio intervalo, y las cuatro
        // variaciones salían 0 % — «= +0 %» en el hero y en el promedio diario, y «Tu balance se mantiene estable» en
        // Tendencias (auditoría UX 2.2 · lote 11 · B1). Sin anterior, no hay variación.
        let hasPreviousPeriod = period != .allTime
        let expenseVariation = hasPreviousPeriod ? PreviousPeriodHelper.calculateVariation(
            currentAmount: cashFlow.totalExpense,
            previousAmount: prevCashFlow.totalExpense
        ) : nil
        let incomeVariation = hasPreviousPeriod ? PreviousPeriodHelper.calculateVariation(
            currentAmount: cashFlow.totalIncome,
            previousAmount: prevCashFlow.totalIncome
        ) : nil
        let balanceVariation = hasPreviousPeriod ? PreviousPeriodHelper.calculateVariation(
            currentAmount: cashFlow.netFlow,
            previousAmount: prevCashFlow.netFlow
        ) : nil

        let calendar = Calendar.current
        // Los días sobre los que se reparte el gasto. «Todo el tiempo» es un intervalo de diez años hacia atrás; dividir
        // por él daba un «Promedio diario» de S/ 55 a quien gasta S/ 277 al día desde hace dos años, y lo mismo el día
        // de más gasto y el gasto diario por necesidad (auditoría UX 2.2 · lote 11 · B3). Empieza en el primer registro,
        // como el gasto por día de la semana de Tendencias.
        let countingInterval = Self.countingInterval(for: period, interval: interval, transactions: transactions, calendar: calendar)
        // El gemelo de `prevDaysInPeriod` (unas líneas abajo), que ya se corrigió el 2026-09-02
        // mientras éste se quedó crudo: los dos dividen sobre el mismo tipo de intervalo. Con el período
        // ACTUAL cerrado —`.lastMonth`, `.lastYear`, un rango personalizado— el denominador salía un día
        // corto e inflaba «Promedio diario» ~3,3 % en un mes de 31. Y como el lado «anterior» ya estaba
        // bien, los dos lados de la comparación usaban reglas distintas.
        let daysInPeriod = max(1, DateIntervalDayCount.days(in: countingInterval, calendar: calendar))
        let dailyAverageCount = Double(periodTxns.count) / Double(daysInPeriod)
        let dailyAverageExpense = cashFlow.totalExpense / Double(daysInPeriod)

        // Previous daily average for variation. Usa el intervalo ALINEADO (no el
        // completo): el numerador (`prevCashFlow.totalExpense`) ya es del tramo
        // truncado; el denominador debe escalar igual o `prevDailyAvg` colapsa y
        // `dailyAverageVariation` se dispara (D2 p20-15).
        // El conteo va por `DateIntervalDayCount`, igual que su gemelo `daysInPeriod` de arriba.
        // Esta normalización se escribió aquí a mano el 2026-09-02 y el gemelo se quedó sin ella
        // durante un día: con dos formas de contar lo mismo, una corrección arregla una sola. Ahora
        // hay una.
        let prevDaysInPeriod = max(1, DateIntervalDayCount.days(
            in: alignedPrevInterval, calendar: calendar))
        let prevDailyAvg = prevCashFlow.totalExpense / Double(prevDaysInPeriod)
        let dailyAverageVariation = hasPreviousPeriod ? PreviousPeriodHelper.calculateVariation(
            currentAmount: dailyAverageExpense,
            previousAmount: prevDailyAvg
        ) : nil

        // Label for previous period (e.g. "vs Feb 25")
        let previousPeriodLabel = PreviousPeriodHelper.formatComparisonText(
            previousInterval: prevInterval,
            period: period,
            mode: comparisonMode
        )

        let periodSummary = PeriodSummary(
            totalExpense: cashFlow.totalExpense,
            totalIncome: cashFlow.totalIncome,
            netBalance: cashFlow.netFlow,
            transactionCount: periodTxns.count,
            expenseVariation: expenseVariation,
            incomeVariation: incomeVariation,
            balanceVariation: balanceVariation,
            dailyAverageCount: dailyAverageCount,
            dailyAverageExpense: dailyAverageExpense,
            dailyAverageVariation: dailyAverageVariation,
            previousPeriodLabel: previousPeriodLabel,
            dayCount: daysInPeriod,
            incomeAmountsAreApproximate: cashFlow.incomeAmountsAreApproximate,
            expenseAmountsAreApproximate: cashFlow.expenseAmountsAreApproximate,
            amountsAreApproximate: cashFlow.amountsAreApproximate
        )
        return ResumenDelPeriodo(
            cashFlow: cashFlow, prevCashFlow: prevCashFlow, hasPreviousPeriod: hasPreviousPeriod,
            daysInPeriod: daysInPeriod, dailyAverageExpense: dailyAverageExpense, periodSummary: periodSummary)
    }

    /// Tramo 3: el gasto por día de la semana.
    private static func tramoDiaDeLaSemana(_ entrada: Entrada, _ datos: DatosDelPeriodo) -> DiaDeLaSemana {
        let transactions = entrada.transactions
        let accounts = entrada.accounts
        let criteria = entrada.criteria
        let period = entrada.period
        let currencyCode = entrada.currencyCode
        let includeBridgedGroupTx = entrada.includeBridgedGroupTx
        let adjustment = entrada.adjustment
        let converter = entrada.converter
        let interval = datos.interval
        let calendar = Calendar.current

        // Weekday Spending (computed before Quick Stats for highestAvgWeekday). La misma entrada que «Gasto por día de la
        // semana» de Tendencias: si no, «Día de más gasto» y «tu día más caro» podían nombrar días distintos.
        let weekdaySpending = WeekdaySpendingCalculator.forStatistics(
            transactions: transactions,
            accounts: accounts,
            criteria: criteria,
            period: period,
            interval: interval,
            currencyCode: currencyCode,
            includeBridgedGroupTx: includeBridgedGroupTx,
            adjustment: adjustment,
            converter: converter,
            calendar: calendar
        )

        // Highest average weekday
        let highestAvgWeekday: HighestAvgWeekdayInfo? = {
            guard let best = weekdaySpending.max(by: { $0.average < $1.average }), best.average > 0 else { return nil }
            let symbols = Calendar.current.weekdaySymbols
            guard best.weekday >= 1, best.weekday <= 7 else { return nil }
            return HighestAvgWeekdayInfo(
                weekdayName: symbols[best.weekday - 1], average: best.average,
                dayOccurrences: best.dayOccurrences, total: best.total)
        }()
        return DiaDeLaSemana(weekdaySpending: weekdaySpending, highestAvgWeekday: highestAvgWeekday)
    }

    /// Tramo 4: las mayores categorías y subcategorías, el gasto más alto y las suscripciones.
    private static func tramoRanking(_ entrada: Entrada, _ datos: DatosDelPeriodo) -> Ranking {
        let scheduledPayments = entrada.scheduledPayments
        let currencyCode = entrada.currencyCode
        let adjustment = entrada.adjustment
        let converter = entrada.converter
        let interval = datos.interval
        let periodTxns = datos.periodTxns

        // Quick Stats
        let topCategories = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: periodTxns,
            interval: interval,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )
        let topSubcategories = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: periodTxns,
            interval: interval,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )

        let highestExpense = findHighestExpense(periodTxns, currencyCode: currencyCode, adjustment: adjustment, converter: converter)
        let subscriptionsTotal = calculateSubscriptionsTotal(scheduledPayments, currencyCode: currencyCode, converter: converter)
        return Ranking(
            topCategories: topCategories, topSubcategories: topSubcategories, highestExpense: highestExpense,
            subscriptionsTotal: subscriptionsTotal)
    }

    /// Tramo 5: los gastos hormiga, y con ellos las cifras rápidas.
    private static func tramoHormiga(
        _ entrada: Entrada, _ datos: DatosDelPeriodo, _ resumen: ResumenDelPeriodo, _ semana: DiaDeLaSemana,
        _ ranking: Ranking
    ) -> QuickStats {
        let period = entrada.period
        let currencyCode = entrada.currencyCode
        let adjustment = entrada.adjustment
        let converter = entrada.converter
        let periodTxns = datos.periodTxns
        let prevTxns = datos.prevTxns
        let hasPreviousPeriod = resumen.hasPreviousPeriod
        let daysInPeriod = resumen.daysInPeriod

        // Un gasto devuelto entero o de más no es una compra.
        let isNotAPurchase: (TransactionItem) -> Bool = {
            adjustment.isSuppressed($0) || (adjustment.isRefundedExpense($0) && txAmount(
                $0, currencyCode: currencyCode, adjustment: adjustment, converter: converter) <= 0)
        }
        var antExpenses = AntExpensesCalculator.calculate(
            transactions: periodTxns,
            amountOf: { txAmount($0, currencyCode: currencyCode, adjustment: adjustment, converter: converter) },
            isSuppressed: isNotAPurchase,
            approximateOf: {
                txAmountChecked($0, currencyCode: currencyCode, adjustment: adjustment, converter: converter).approximate
            },
            dayCount: daysInPeriod
        )
        // Para el consejo de la versión Pro con IA: las mismas compras pequeñas en el período anterior ALINEADO (el que
        // comparan las variaciones), con el tope de este período.
        if hasPreviousPeriod, let threshold = antExpenses?.threshold {
            antExpenses?.previousCandidates = AntExpensesCalculator.smallGroups(
                transactions: prevTxns,
                amountOf: { txAmount($0, currencyCode: currencyCode, adjustment: adjustment, converter: converter) },
                isSuppressed: isNotAPurchase,
                threshold: threshold
            )
        }

        // El ritmo del mes (Resumen, opción B): también en «Este mes» en curso y en los períodos cortos, no solo en los de
        // más de 31 días como `monthlyEstimate`.
        if let total = antExpenses?.total {
            antExpenses?.pace = AntExpensesPaceLogic.pace(
                total: total, period: period, countedDays: daysInPeriod, calendar: userConfiguredCalendar())
        }

        return QuickStats(
            dailyAverage: resumen.dailyAverageExpense,
            topCategories: Array(ranking.topCategories.prefix(5)),
            topSubcategories: Array(ranking.topSubcategories.prefix(5)),
            highestExpense: ranking.highestExpense,
            highestAvgWeekday: semana.highestAvgWeekday,
            subscriptionsTotal: ranking.subscriptionsTotal,
            antExpenses: antExpenses
        )
    }

    /// Tramo 6: lo que falta pagar y los presupuestos.
    private static func tramoCompromisos(_ entrada: Entrada, _ datos: DatosDelPeriodo) -> Commitments {
        let transactions = entrada.transactions
        let budgets = entrada.budgets
        let budgetDisplay = entrada.budgetDisplay
        let scheduledPayments = entrada.scheduledPayments
        let paidAmounts = entrada.paidAmounts
        let period = entrada.period
        let currencyCode = entrada.currencyCode
        let adjustment = entrada.adjustment
        let converter = entrada.converter
        let now = entrada.now
        let interval = datos.interval
        let periodTxns = datos.periodTxns

        // Commitments. «Lo que te falta pagar» de un período EN CURSO cuenta hasta su final, no hasta hoy (decisión A de
        // Jürgen, 2026-10-27; ticket `insights-to-pay-this-month-leaves-out-the-rest-of-the-month`): el alquiler del 28,
        // visto el 27, no salía. Solo los pendientes; el resto de la pantalla sigue cerrando hoy.
        let pendingCalendar = userConfiguredCalendar()
        let pendingPaymentsInterval = FinancialScoreCalculator.commitmentsInterval(
            period: period, fallback: interval, now: now, calendar: pendingCalendar)
        return calculateCommitments(
            budgets: budgets,
            budgetDisplay: budgetDisplay,
            scheduledPayments: scheduledPayments,
            paidAmounts: paidAmounts,
            periodTxns: periodTxns,
            allTransactions: transactions,
            pendingPaymentsInterval: pendingPaymentsInterval,
            budgetsByPayCycle: period.followsPayCycle(customRange: entrada.customRange, calendar: pendingCalendar),
            calendar: pendingCalendar,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )
    }

    /// Tramo 7: el reparto por necesidad y la comparación con el año anterior.
    private static func tramoNecesidadYAnual(
        _ entrada: Entrada, _ datos: DatosDelPeriodo, _ resumen: ResumenDelPeriodo
    ) -> NecesidadYAnual {
        let period = entrada.period
        let currencyCode = entrada.currencyCode
        let customRange = entrada.customRange
        let adjustment = entrada.adjustment
        let converter = entrada.converter

        // Need Distribution
        let needDistribution = calculateNeedDistribution(datos.periodTxns, currencyCode: currencyCode, adjustment: adjustment, converter: converter)

        // Year-over-Year
        let yearOverYear = calculateYearOverYear(
            filtered: datos.filtered,
            currentExpense: resumen.cashFlow.totalExpense,
            period: period,
            currencyCode: currencyCode,
            customRange: customRange,
            adjustment: adjustment,
            converter: converter
        )
        return NecesidadYAnual(needDistribution: needDistribution, yearOverYear: yearOverYear)
    }

    /// Tramo 8: las observaciones por reglas y el contexto de grupos.
    private static func tramoObservaciones(
        _ entrada: Entrada, _ datos: DatosDelPeriodo, _ resumen: ResumenDelPeriodo, _ semana: DiaDeLaSemana,
        _ ranking: Ranking, quickStats: QuickStats, commitments: Commitments, _ reparto: NecesidadYAnual
    ) -> InsightData {
        let currencyCode = entrada.currencyCode
        let adjustment = entrada.adjustment
        let converter = entrada.converter
        let tone = entrada.tone
        let focus = entrada.focus
        let splitGroups = entrada.splitGroups
        let periodTxns = datos.periodTxns
        let prevTxns = datos.prevTxns
        let cashFlow = resumen.cashFlow
        let prevCashFlow = resumen.prevCashFlow
        let dailyAverageExpense = resumen.dailyAverageExpense
        let periodSummary = resumen.periodSummary
        let topCategories = ranking.topCategories
        let needDistribution = reparto.needDistribution
        let yearOverYear = reparto.yearOverYear

        // Rule-based insights
        var ruleBasedInsights = generateRuleBasedInsights(
            periodSummary: periodSummary,
            quickStats: quickStats,
            commitments: commitments,
            needDistribution: needDistribution,
            yearOverYear: yearOverYear,
            topCategories: topCategories,
            prevCashFlow: prevCashFlow,
            currencyCode: currencyCode,
            tone: tone,
            focus: focus
        )

        // Build group insights context if user has group transactions
        var groupContext: GroupInsightsContext?
        // Excluir las patas de préstamo derivadas (préstamo a grupos) — sin esto `totalShared`
        // doble-contaba AMBAS hermanas del Caso A (real -total + lent +lent) y `totalPersonal`
        // colapsaba a 0. Con el filtro + monto ajustado, `totalShared` = Σ mi parte.
        // Grupos B: una recarga de tu parte es una transferencia con `splitExpenseID` (su salida en «Grupos»): no es gasto
        // compartido, como no lo es para `cashFlow.totalExpense`, que la resta después. Lo COBRADO de una venta (card 10)
        // tampoco: es un ingreso con el puntero de la venta, y sumado aquí con `abs` restaba del gasto personal.
        let isSharedExpense: (TransactionItem) -> Bool = {
            $0.splitExpenseID != nil && $0.balanceAdjustmentType == nil && !adjustment.isSuppressed($0)
                && !GroupCollectedLegLogic.isCollected($0.splitLinesRaw)
        }
        let sharedTxns = periodTxns.filter(isSharedExpense)
        if !sharedTxns.isEmpty {
            // Precompute converted amounts once per transaction (avoid repeated currency conversion)
            let sharedAmounts = sharedTxns.map { txAmount($0, currencyCode: currencyCode, adjustment: adjustment, converter: converter) }
            let totalShared = sharedAmounts.reduce(0.0, +)
            let totalPersonal = cashFlow.totalExpense - totalShared

            let prevSharedTxns = prevTxns.filter(isSharedExpense)
            let prevShared: Double? = prevSharedTxns.isEmpty ? nil : prevSharedTxns.reduce(0.0) { $0 + txAmount($1, currencyCode: currencyCode, adjustment: adjustment, converter: converter) }

            let groupNameLookup = Dictionary(splitGroups.map { ($0.cloudKitZoneID, $0.name) }, uniquingKeysWith: { a, _ in a })
            let indexed = zip(sharedTxns, sharedAmounts)
            let byGroup = Dictionary(grouping: indexed, by: { $0.0.splitGroupZoneID ?? "" })
            let groupTotals = byGroup.map { zoneID, pairs in
                (groupName: groupNameLookup[zoneID] ?? zoneID, total: pairs.reduce(0.0) { $0 + $1.1 })
            }.sorted { $0.total > $1.total }

            let byCat = Dictionary(grouping: indexed, by: { $0.0.subcategory?.name ?? $0.0.category?.name ?? "" })
            let catTotals = byCat.map { name, pairs in
                (category: name, amount: pairs.reduce(0.0) { $0 + $1.1 })
            }.sorted { $0.amount > $1.amount }

            groupContext = GroupInsightsContext(
                totalSharedExpense: totalShared,
                totalPersonalExpense: max(totalPersonal, 0),
                sharedExpenseCount: sharedTxns.count,
                groupExpensesByGroup: groupTotals,
                sharedCategoryBreakdown: catTotals,
                previousPeriodSharedExpense: prevShared,
                pendingDebtTotal: 0, // Filled by caller if available
                groupCount: Set(sharedTxns.compactMap(\.splitGroupZoneID)).count,
                currencyCode: currencyCode
            )

            // Append group rule-based insights
            if let ctx = groupContext {
                let groupRules = generateGroupInsights(
                    groupContext: ctx,
                    dailyAverage: dailyAverageExpense,
                    currencyCode: currencyCode,
                    tone: tone,
                    focus: focus
                )
                ruleBasedInsights.append(contentsOf: groupRules)
            }
        }

        return InsightData(
            periodSummary: periodSummary,
            quickStats: quickStats,
            commitments: commitments,
            weekdaySpending: semana.weekdaySpending,
            needDistribution: needDistribution,
            yearOverYear: yearOverYear,
            ruleBasedInsights: ruleBasedInsights,
            groupInsightsContext: groupContext
        )
    }

    // MARK: - Currency Conversion

    private static func convertedAmount(
        _ amount: Double,
        from fromCode: String,
        to toCode: String,
        preferredCode: String? = nil,
        preferredAmount: Double? = nil,
        on date: Date,
        converter: CurrencyConverting
    ) -> Double {
        if fromCode == toCode {
            return abs(amount)
        }
        if let prefCode = preferredCode, prefCode == toCode, let prefAmt = preferredAmount {
            return abs(prefAmt)
        }
        let converted = converter.convert(
            Decimal(abs(amount)),
            from: fromCode,
            to: toCode,
            on: date
        )
        return NSDecimalNumber(decimal: converted).doubleValue
    }

    /// Convenience for TransactionItem → target currency
    /// `adjustment` proyecta un gasto de grupo Caso A a "mi parte" (neto) antes de convertir.
    /// El guardado solo se ofrece si `resolvedAmount` también lo leería (`readsStoredAmount`): un
    /// convertido sin escribir (0) no es un importe y se reconvierte desde el nativo.
    /// Positivo siempre, salvo un gasto en el que devolvieron de más: tu parte quedó a favor y resta de lo gastado.
    private static func txAmount(_ tx: TransactionItem, currencyCode: String, adjustment: GroupBridgeStatsAdjustment, converter: CurrencyConverting) -> Double {
        if adjustment.isRefundedExpense(tx) {
            let resolved = CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter)
            return adjustment.magnitude(resolved.value, of: tx)
        }
        let readsStored = CashFlowCalculator.readsStoredAmount(
            tx, currencyCode: currencyCode, adjustment: adjustment
        )
        return convertedAmount(
            adjustment.amount(tx),
            from: tx.currencyCode,
            to: currencyCode,
            preferredCode: tx.preferredCurrencyCode,
            preferredAmount: readsStored ? adjustment.amountInPreferredCurrency(tx) : nil,
            on: tx.date,
            converter: converter
        )
    }

    /// `txAmount` y cuánto de él salió de una tasa aproximada, con las ramas de `txAmount` y la regla de la duda de
    /// `CashFlowCalculator.resolvedAmount`: en la misma divisa solo duda lo que restó una devolución en
    /// otra moneda; leído del guardado, la duda es la del `adjustment` (`Σ|patas provisionales|` en un gasto de grupo);
    /// reconvertido, la de ESA conversión.
    /// `internal` para los tests (`ResumenAproximadosYEstabilidad`).
    static func txAmountChecked(
        _ tx: TransactionItem, currencyCode: String, adjustment: GroupBridgeStatsAdjustment, converter: CurrencyConverting
    ) -> (amount: Double, approximate: Double) {
        let native = adjustment.amount(tx)
        let nativeDoubt = adjustment.approximateNativeMagnitude(tx)
        if tx.currencyCode == currencyCode { return (abs(native), nativeDoubt) }
        if CashFlowCalculator.readsStoredAmount(tx, currencyCode: currencyCode, adjustment: adjustment) {
            let magnitude = abs(adjustment.amountInPreferredCurrency(tx))
            return (magnitude, adjustment.approximateMagnitude(tx, magnitude: magnitude))
        }
        let outcome = converter.convertChecked(Decimal(abs(native)), from: tx.currencyCode, to: currencyCode, on: tx.date)
        let magnitude = NSDecimalNumber(decimal: outcome.amount).doubleValue
        var doubt = outcome.quality.isExact ? 0 : magnitude
        if nativeDoubt > 0 {
            let converted = converter.convert(Decimal(nativeDoubt), from: tx.currencyCode, to: currencyCode, on: tx.date)
            doubt += NSDecimalNumber(decimal: converted).doubleValue
        }
        return (magnitude, doubt)
    }

    /// El importe de un pago planificado en la divisa de la pantalla (con la tasa de `date`, como `convertedAmount`) y
    /// cuánto de él salió de una tasa aproximada.
    private static func paymentAmountChecked(
        _ payment: ScheduledPayment, currencyCode: String, on date: Date, converter: CurrencyConverting
    ) -> (amount: Double, approximate: Double) {
        if payment.currencyCode == currencyCode { return (abs(payment.amount), 0) }
        let outcome = converter.convertChecked(
            Decimal(abs(payment.amount)), from: payment.currencyCode, to: currencyCode, on: date)
        let magnitude = NSDecimalNumber(decimal: outcome.amount).doubleValue
        return (magnitude, outcome.quality.isExact ? 0 : magnitude)
    }

    // MARK: - Helpers

    private static func findHighestExpense(
        _ transactions: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> HighestExpenseInfo? {
        var highest: (amount: Double, note: String, categoryLabel: String)? = nil

        for tx in transactions {
            guard !adjustment.isSuppressed(tx) else { continue }
            // La regla de toda la app: un gasto sin categoría también puede ser el mayor.
            guard !TransactionClassificationLogic.isIncome(tx) else { continue }
            guard tx.balanceAdjustmentType == nil else { continue }

            let amount = txAmount(tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter)
            // Un gasto devuelto entero no es el mayor de nada.
            guard amount > 0 || !adjustment.isRefundedExpense(tx) else { continue }

            if highest.map({ amount > $0.amount }) ?? true {
                let categoryLabel = tx.subcategory?.name ?? tx.category?.name ?? L10n.Report.uncategorized
                let note = tx.note ?? categoryLabel
                highest = (amount, note, categoryLabel)
            }
        }

        guard let h = highest else { return nil }
        return HighestExpenseInfo(amount: h.amount, note: h.note, categoryLabel: h.categoryLabel)
    }

    /// El tramo sobre el que se cuentan los días de un promedio. Es el intervalo del período, salvo en «Todo el tiempo»,
    /// que es de diez años hacia atrás: ahí empieza el día del primer registro (y nunca antes del intervalo).
    static func countingInterval(
        for period: DetailPeriod,
        interval: DateInterval,
        transactions: [TransactionItem],
        calendar: Calendar = .current
    ) -> DateInterval {
        guard period == .allTime,
              let first = transactions.lazy.map(\.date).min() else { return interval }
        let start = max(interval.start, calendar.startOfDay(for: first))
        guard start < interval.end else { return interval }
        return DateInterval(start: start, end: interval.end)
    }

    private static func calculateSubscriptionsTotal(
        _ payments: [ScheduledPayment],
        currencyCode: String,
        converter: CurrencyConverting
    ) -> Double {
        var total: Double = 0
        let now = Date.now

        for payment in payments {
            guard payment.isActive else { continue }
            guard payment.isRecurring else { continue }
            // Solo las suscripciones, con la misma regla que «Suscripciones activas» de Compromisos. Sumaba todos los
            // pagos planificados que se repiten —el alquiler incluido—, y la tarjeta «Suscripciones» decía S/ 2,753 al
            // mes a dos pantallazos de «Suscripciones activas: 4 · S/ 223» (auditoría UX 2.2 · lote 11 · B2).
            guard payment.paymentCategory == PaymentCategory.subscription.rawValue else { continue }
            // Solo gastos, y cada una por lo que cuesta al mes: un seguro de S/ 360 al año son S/ 30 (EST-02, 29-dic-2026).
            guard payment.transactionType != TransactionType.income.rawValue else { continue }

            let amount = convertedAmount(payment.amount, from: payment.currencyCode, to: currencyCode, on: now, converter: converter)
            total += amount * EquivalenteMensual.multiplicador(de: payment)
        }

        return total
    }

    /// Periodo EN CURSO del presupuesto (lo usa también el chat). Cierra en su último segundo
    /// (`BudgetPeriodInterval`): con el `end` en la medianoche siguiente, un gasto de ese instante
    /// contaba en los dos periodos.
    /// `payCycle`: con «Mi mes» puesto en Estadísticas, los mensuales van por ese ciclo (YAL-27). El chat no lo pasa.
    static func currentBudgetInterval(for budget: Budget, now: Date = .now, payCycle: Bool = false) -> DateInterval {
        BudgetPeriodInterval.current(for: budget, now: now, calendar: userConfiguredCalendar(), payCycle: payCycle)
    }

    private static func calculateCommitments(
        budgets: [Budget],
        budgetDisplay: BudgetDisplayLookup,
        scheduledPayments: [ScheduledPayment],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        periodTxns: [TransactionItem],
        allTransactions: [TransactionItem],
        pendingPaymentsInterval: DateInterval,
        budgetsByPayCycle: Bool,
        calendar: Calendar,
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> Commitments {
        let now = Date.now

        // Pending scheduled payments (due within period, not yet executed). En un período en curso, hasta su final.
        var pendingCount = 0
        var pendingAmount: Double = 0
        var subscriptionCount = 0
        var subscriptionMonthly: Double = 0
        var recurringCount = 0
        var recurringMonthly: Double = 0
        var pendingSubscriptionsCount = 0
        var pendingSubscriptionsAmount: Double = 0
        var pendingOtherCount = 0
        var pendingOtherAmount: Double = 0
        var pendingSubscriptionsApproximate: Double = 0
        var pendingOtherApproximate: Double = 0

        for payment in scheduledPayments {
            guard payment.isActive else { continue }

            // Lo que cuesta al mes, y solo gastos: la IA lee estas dos cifras como total mensual.
            let amount = convertedAmount(payment.amount, from: payment.currencyCode, to: currencyCode, on: now, converter: converter)
                * EquivalenteMensual.multiplicador(de: payment)

            if payment.isRecurring, payment.transactionType != TransactionType.income.rawValue {
                if payment.paymentCategory == PaymentCategory.subscription.rawValue {
                    subscriptionCount += 1
                    subscriptionMonthly += amount
                } else {
                    recurringCount += 1
                    recurringMonthly += amount
                }
            }

        }

        // Lo que falta pagar: la misma cuenta que la nota y la hoja de Salud financiera
        // (`FinancialScoreCalculator.pendingOccurrences`): solo gastos, cada ocurrencia del período, sin las saltadas ni
        // las ya pagadas con un movimiento enlazado. Hasta el 2026-11-22 sumaba una vez cada pago activo cuyo
        // `nextDueDate` caía dentro, también los de ingreso y los saltados (ticket
        // `lo-que-te-falta-pagar-cuenta-ingresos-y-saltados`).
        let expensePayments = scheduledPayments.filter {
            $0.isActive && $0.transactionType != TransactionType.income.rawValue
        }
        let pending = FinancialScoreCalculator.pendingOccurrences(
            active: expensePayments, paidAmounts: paidAmounts, interval: pendingPaymentsInterval, calendar: calendar
        )
        for occurrence in pending {
            let payment = occurrence.payment
            // `convertChecked` da el mismo importe que `convertedAmount` (misma tasa, misma fecha) y además su calidad.
            let (amount, approximate) = paymentAmountChecked(
                payment, currencyCode: currencyCode, on: now, converter: converter)
            pendingCount += 1
            pendingAmount += amount
            if payment.paymentCategory == PaymentCategory.subscription.rawValue {
                pendingSubscriptionsCount += 1
                pendingSubscriptionsAmount += amount
                pendingSubscriptionsApproximate += approximate
            } else {
                pendingOtherCount += 1
                pendingOtherAmount += amount
                pendingOtherApproximate += approximate
            }
        }

        // Budgets at risk. Lo gastado sale de la MISMA función que Planificación, el Panel y las alertas
        // (`BudgetsViewModel.calculateSpending`), sobre los movimientos SIN el filtro de sesión de Estadísticas y en el
        // periodo EN CURSO de cada presupuesto. Hasta el 2026-10-29 Observaciones filtraba por su cuenta: solo veía los
        // presupuestos con categoría legada (los de subcategorías, etiquetas o cuentas no salían), ignoraba «Contar mi
        // parte de los gastos de grupo» y dejaba fuera los gastos sin categoría (ticket
        // `insights-budgets-at-risk-compute-spent-on-their-own`).
        var budgetsAtRisk: [BudgetAtRisk] = []
        var allBudgets: [BudgetAtRisk] = []
        for budget in budgets {
            guard budget.isActive else { continue }

            let budgetInterval = currentBudgetInterval(for: budget, now: now, payCycle: budgetsByPayCycle)
            // El límite con la regla del presupuesto (`LimiteDelPresupuesto`), la misma cifra que Planificación.
            let limit = LimiteDelPresupuesto.delPeriodo(budget, intervalo: budgetInterval, ahora: now).limite
            guard limit > 0 else { continue }
            let checked = BudgetsViewModel.calculateSpendingChecked(
                budget: budget,
                transactions: allTransactions,
                interval: budgetInterval,
                adjustment: adjustment,
                converter: converter
            )
            let spent = checked.spent

            let usage = (spent / limit) * 100
            // El icono sale del espejo CSV, que viaja con el presupuesto (`Budget.computeDisplayProperties`, armado por
            // quien llama en el hilo principal). La relación M2M puede llegar vacía al abrir la app en frío y daba el
            // icono genérico; solo se lee si falta en el lookup (tests, previews).
            let display = budgetDisplay[budget.persistentModelID] ?? budget.displayProperties
            let row = BudgetAtRisk(
                id: budget.persistentModelID,
                name: budget.name,
                icon: display.icon,
                usagePercent: usage,
                spent: spent,
                limit: limit,
                colorHex: budget.category?.colorHex ?? display.color,
                currencyCode: budget.currencyCode,
                daysRemaining: BudgetPeriodInterval.summaryDaysRemaining(now: now, in: budgetInterval, calendar: calendar),
                periodEnd: budgetInterval.end,
                spentApproximateMagnitude: checked.approximateMagnitude
            )
            allBudgets.append(row)
            if usage >= 50 { budgetsAtRisk.append(row) }
        }
        budgetsAtRisk.sort { $0.usagePercent > $1.usagePercent }
        allBudgets.sort { $0.usagePercent > $1.usagePercent }

        return Commitments(
            pendingPaymentsCount: pendingCount,
            pendingPaymentsAmount: pendingAmount,
            activeSubscriptionsCount: subscriptionCount,
            activeSubscriptionsMonthly: subscriptionMonthly,
            activeRecurringCount: recurringCount,
            activeRecurringMonthly: recurringMonthly,
            budgetsAtRisk: budgetsAtRisk,
            pendingSubscriptionsCount: pendingSubscriptionsCount,
            pendingSubscriptionsAmount: pendingSubscriptionsAmount,
            pendingOtherPaymentsCount: pendingOtherCount,
            pendingOtherPaymentsAmount: pendingOtherAmount,
            pendingSubscriptionsApproximate: pendingSubscriptionsApproximate,
            pendingOtherPaymentsApproximate: pendingOtherApproximate,
            budgets: allBudgets,
            pendingUntil: pendingPaymentsInterval.end
        )
    }

    /// `internal` para los tests (`CategoryBreakdownUncategorizedTests`).
    static func calculateNeedDistribution(
        _ transactions: [TransactionItem],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> NeedDistribution {
        var essential: Double = 0
        var priority: Double = 0
        var optional: Double = 0

        for tx in transactions {
            guard !adjustment.isSuppressed(tx) else { continue }
            // Solo gastos, con la regla de toda la app. Un gasto sin categoría no tiene necesidad: va con lo sin
            // clasificar, que este reparto suma a Opcional (decisión A de Jürgen, 2026-10-23; antes quedaba fuera).
            guard !TransactionClassificationLogic.isIncome(tx) else { continue }
            guard tx.balanceAdjustmentType == nil else { continue }

            let amount = txAmount(tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter)

            // La puesta a mano manda (YAL-567, como la Comparativa); sin ella, la de la subcategoría.
            let need: SubcategoryNeed? = tx.needOverride == nil && tx.category == nil ? nil : tx.effectiveNeed
            switch need {
            case .essential:
                essential += amount
            case .priority:
                priority += amount
            case .optional:
                optional += amount
            case .unclassified, nil:
                // Unclassified — group with optional
                optional += amount
            }
        }

        return NeedDistribution(
            essential: essential,
            priority: priority,
            optional: optional,
            total: essential + priority + optional
        )
    }

    private static func calculateYearOverYear(
        filtered: [TransactionItem],
        currentExpense: Double,
        period: DetailPeriod,
        currencyCode: String,
        customRange: DateInterval?,
        adjustment: GroupBridgeStatsAdjustment,
        converter: CurrencyConverting
    ) -> YearComparison? {
        let prevYearInterval = PreviousPeriodHelper.previousInterval(for: period, mode: .year, customRange: customRange)
        let prevYearTxns = filtered.filter { prevYearInterval.contains($0.date) }

        guard !prevYearTxns.isEmpty else { return nil }

        let prevCashFlow = CashFlowCalculator.calculateCashFlow(
            transactions: prevYearTxns,
            interval: prevYearInterval,
            grouping: .day,
            currencyCode: currencyCode,
            adjustment: adjustment,
            converter: converter
        )

        let variation = PreviousPeriodHelper.calculateVariation(
            currentAmount: currentExpense,
            previousAmount: prevCashFlow.totalExpense
        )

        return YearComparison(
            currentAmount: currentExpense,
            previousYearAmount: prevCashFlow.totalExpense,
            variation: variation
        )
    }

    // MARK: - Rule-Based Insights

    static func generateRuleBasedInsights(
        periodSummary: PeriodSummary,
        quickStats: QuickStats,
        commitments: Commitments,
        needDistribution: NeedDistribution,
        yearOverYear: YearComparison?,
        topCategories: [CategorySpendingSummary],
        prevCashFlow: CashFlowSummary,
        currencyCode: String,
        tone: InsightTone = .normal,
        focus: InsightFocus = .balanced
    ) -> [InsightResult] {
        var insights: [InsightResult] = []

        // Focus-adjusted thresholds
        let topCategoryThreshold: Double = focus == .saver ? 30 : 40
        let expenseUpThreshold: Double = (focus == .saver || focus == .cautious) ? 10 : 15
        let budgetRiskThreshold: Double = focus == .cautious ? 75 : 90

        // Rule 1: Top category dominance
        // «Sin categoría» suma en el ranking pero no se nombra como categoría.
        if let top = topCategories.first(where: { !$0.isUncategorized && $0.amount > 0 }), top.percentage > topCategoryThreshold {
            let text = AttributedString(L10n.Insights.ruleTopCategory(top.name, Int(top.percentage), tone: tone))
            let tip = AttributedString(L10n.Insights.tipTopCategory(top.name))
            insights.append(InsightResult(
                id: "top_category_dominant",
                icon: "chart.pie",
                text: text,
                sentiment: .neutral,
                isProOnly: false,
                tip: tip
            ))
        }

        // Rule 2: Expense trend
        if let variation = periodSummary.expenseVariation {
            if variation > expenseUpThreshold {
                let formatted = PreviousPeriodHelper.formatVariationValue(variation)
                let text = AttributedString(L10n.Insights.ruleExpenseUp(formatted, tone: tone))
                let tip = AttributedString(L10n.Insights.tipExpenseUp)
                insights.append(InsightResult(
                    id: "expense_up",
                    icon: "arrow.up.right",
                    text: text,
                    sentiment: .attention,
                    isProOnly: false,
                    tip: tip
                ))
            } else if variation < -10 {
                let formatted = PreviousPeriodHelper.formatVariationValue(abs(variation))
                let text = AttributedString(L10n.Insights.ruleExpenseDown(formatted, tone: tone))
                insights.append(InsightResult(
                    id: "expense_down",
                    icon: "arrow.down.right",
                    text: text,
                    sentiment: .positive,
                    isProOnly: false
                ))
            }
        }

        // Rule 3: Budgets at risk
        let maxBudgetAlerts = focus == .cautious ? 2 : 1
        for budget in commitments.budgetsAtRisk.lazy.filter({ $0.usagePercent >= budgetRiskThreshold }).prefix(maxBudgetAlerts) {
            let text = AttributedString(L10n.Insights.ruleBudgetRisk(budget.name, Int(budget.usagePercent), tone: tone))
            let tip = AttributedString(L10n.Insights.tipBudgetRisk(budget.name))
            insights.append(InsightResult(
                id: "budget_risk_\(budget.name)",
                icon: "exclamationmark.triangle",
                text: text,
                sentiment: .attention,
                isProOnly: false,
                tip: tip
            ))
        }

        // Rule 4: Need distribution shift
        if needDistribution.optionalPercent > 40 {
            let text = AttributedString(L10n.Insights.ruleOptionalHigh(Int(needDistribution.optionalPercent), tone: tone))
            let tip = AttributedString(L10n.Insights.tipOptionalHigh)
            insights.append(InsightResult(
                id: "optional_high",
                icon: "sparkles",
                text: text,
                sentiment: .neutral,
                isProOnly: false,
                tip: tip
            ))
        }

        // Rule 5 (universal): Daily average snapshot — no depende de período comparativo,
        // dispara siempre que haya gasto. Garantiza al menos una observación en .allTime/.custom.
        if quickStats.dailyAverage > 0 {
            let amount = YalaFormatterStatic.currency(value: quickStats.dailyAverage, currencyCode: currencyCode)
            let text = AttributedString(L10n.Insights.ruleDailyAverage(amount))
            insights.append(InsightResult(
                id: "daily_average_snapshot",
                icon: "chart.bar.fill",
                text: text,
                sentiment: .neutral,
                isProOnly: false
            ))
        }

        // Rule 6 (universal): Savings ratio — requiere ingresos > 0.
        if periodSummary.totalIncome > 0 {
            let netBalance = periodSummary.netBalance
            if netBalance > 0 {
                let savingsPct = Int((netBalance / periodSummary.totalIncome) * 100)
                let text = AttributedString(L10n.Insights.ruleSavingsPositive(savingsPct))
                insights.append(InsightResult(
                    id: "savings_positive",
                    icon: "checkmark.seal.fill",
                    text: text,
                    sentiment: .positive,
                    isProOnly: false
                ))
            } else if netBalance < 0 {
                let text = AttributedString(L10n.Insights.ruleSavingsNegative)
                insights.append(InsightResult(
                    id: "savings_negative",
                    icon: "exclamationmark.triangle.fill",
                    text: text,
                    sentiment: .attention,
                    isProOnly: false
                ))
            }
        }

        return insights
    }

    // MARK: - Group Insights (6 rules)

    static func generateGroupInsights(
        groupContext ctx: GroupInsightsContext,
        dailyAverage: Double,
        currencyCode: String,
        tone: InsightTone = .normal,
        focus: InsightFocus = .balanced
    ) -> [InsightResult] {
        var insights: [InsightResult] = []
        let totalExpense = ctx.totalSharedExpense + ctx.totalPersonalExpense

        // R1: Shared vs personal ratio
        if totalExpense > 0 {
            let ratio = (ctx.totalSharedExpense / totalExpense) * 100
            let threshold: Double = focus == .saver ? 15 : 25
            if ratio > threshold {
                let text = AttributedString(L10n.Insights.ruleSharedRatio(Int(ratio), tone: tone))
                insights.append(InsightResult(
                    id: "shared_ratio",
                    icon: "person.2.fill",
                    text: text,
                    sentiment: .neutral,
                    isProOnly: false
                ))
            }
        }

        // R2: Most expensive group
        if ctx.groupExpensesByGroup.count >= 2, let top = ctx.groupExpensesByGroup.first {
            let groupTotal = ctx.groupExpensesByGroup.reduce(0) { $0 + $1.total }
            let pct = Int((top.total / max(groupTotal, 1)) * 100)
            if pct > 50 {
                let text = AttributedString(L10n.Insights.ruleMostExpensiveGroup(top.groupName, pct, tone: tone))
                insights.append(InsightResult(
                    id: "most_expensive_group",
                    icon: "star.fill",
                    text: text,
                    sentiment: .neutral,
                    isProOnly: false
                ))
            }
        }

        // R3: Shared expense frequency
        if ctx.sharedExpenseCount >= 10 {
            let text = AttributedString(L10n.Insights.ruleSharedFrequency(ctx.sharedExpenseCount, tone: tone))
            insights.append(InsightResult(
                id: "shared_frequency",
                icon: "arrow.triangle.2.circlepath",
                text: text,
                sentiment: .neutral,
                isProOnly: false
            ))
        }

        // R5: Dominant shared category
        if let topCat = ctx.sharedCategoryBreakdown.first, ctx.totalSharedExpense > 0 {
            let pct = Int((topCat.amount / ctx.totalSharedExpense) * 100)
            if pct > 50 && !topCat.category.isEmpty {
                let text = AttributedString(L10n.Insights.ruleDominantSharedCategory(topCat.category, pct, tone: tone))
                insights.append(InsightResult(
                    id: "dominant_shared_category",
                    icon: "tag.fill",
                    text: text,
                    sentiment: .neutral,
                    isProOnly: false
                ))
            }
        }

        // R6: Month-over-month variation
        if let prevShared = ctx.previousPeriodSharedExpense, prevShared > 0 {
            let variation = ((ctx.totalSharedExpense - prevShared) / prevShared) * 100
            if variation > 30 {
                let formatted = PreviousPeriodHelper.formatVariationValue(variation)
                let text = AttributedString(L10n.Insights.ruleSharedMoM(formatted, tone: tone))
                insights.append(InsightResult(
                    id: "shared_mom_variation",
                    icon: "arrow.up.right",
                    text: text,
                    sentiment: .attention,
                    isProOnly: false
                ))
            }
        }

        return insights
    }
}
