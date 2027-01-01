//
//  BudgetsViewModel.swift
//  Yala
//
//  ViewModel for managing budgets, calculations, and UI state
//  Fase D: Arquitectura - @Query → ViewModels
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class BudgetsViewModel {

    // MARK: - Static Formatters

    private static let weekDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("dMMM")
        return f
    }()


    private static let monthLabelFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM"
        return f
    }()

    // MARK: - Dependencies

    private var modelContext: ModelContext?

    // MARK: - Debounce state

    private var recalculateTask: Task<Void, Never>?
    private var pendingReload = false
    private(set) var isInBackground = false

    // MARK: - Data

    private(set) var allBudgets: [Budget] = []
    private(set) var allTransactions: [TransactionItem] = []
    private(set) var accounts: [Account] = []

    /// Desde qué fecha están cargados `allTransactions` (`loadData`). Todo período que se enseñe tiene que empezar
    /// después: antes solo se cargaba el último año y un período más viejo salía con el gasto a 0 o a medias.
    private(set) var transactionsLoadedFrom: Date = .distantFuture

    /// Lo más atrás que una pantalla pidió ver además del período elegido (las gráficas, con su historial y su
    /// navegación propia). Solo ensancha la ventana.
    private var requestedTransactionsFloor: Date?

    /// Fecha del movimiento más antiguo guardado: hasta ahí llegan los selectores de período.
    private(set) var oldestTransactionDate: Date?

    /// Períodos del historial de las gráficas (`BudgetChartsView`).
    static let historyPeriodCount = 6

    // MARK: - Filter State

    /// Selected period type for filtering budgets
    var selectedPeriodType: BudgetPeriodType = .monthly

    /// Selected week start date (for weekly budgets)
    var selectedWeek: Date = Date.now

    /// Selected month start date (for monthly budgets)
    var selectedMonth: Date = Date.now

    /// Los mensuales van por «Mi mes», del día en que te pagan al anterior del mes siguiente, y `selectedMonth` es el
    /// inicio de un ciclo. Se cambia con `showMonthly(byPayCycle:)`.
    private(set) var monthlyUsesPayCycle = false
    /// El mes que pidió otra pantalla al abrir Presupuestos (`visit`); `nil`, lo elegido en el menú.
    @ObservationIgnored private var visitUsesPayCycle: Bool?
    /// Lo último que se puso con `applyPayCycleChoice`.
    @ObservationIgnored private var appliedPayCycle: PayCycleChoice?

    private struct PayCycleChoice: Equatable {
        let usesPayCycle: Bool
        let day: Int?
    }

    /// Selected year (for yearly budgets)
    var selectedYear: Int = Calendar.current.component(.year, from: Date.now)

    // MARK: - UI State

    /// Whether to show the period selector sheet
    var showPeriodSelector: Bool = false

    /// Whether to show the budget editor sheet
    var showBudgetEditor: Bool = false

    /// The budget being edited (nil for new budget)
    var editingBudget: Budget?

    // MARK: - Computed Data

    /// Budgets grouped by status
    var groupedBudgets: [(status: BudgetStatus, budgets: [BudgetSummary])] = []

    /// Si las cifras de `groupedBudgets` van por «Mi mes». Llega con ellas, 150 ms después de elegirlo.
    private(set) var groupedByPayCycle = false

    /// Cuánto de lo gastado de cada presupuesto de `groupedBudgets` salió de una tasa aproximada (suma de magnitudes). La
    /// fila decide con `ApproximateMarkThreshold` el «≈» de cada cifra que enseña (lo gastado y lo que queda o lo que te
    /// pasaste), contra esa cifra. Aparte de `BudgetSummary` para no cambiar el modelo que comparten más pantallas.
    private(set) var spentApproximateMagnitudes: [PersistentIdentifier: Double] = [:]

    /// Qué cifras de la fila de un presupuesto llevan «≈»: lo gastado, contra lo gastado, y lo que queda (o lo que te
    /// pasaste), contra su valor absoluto, que es lo que se enseña en grande (`ApproximateMarkThreshold`). La misma regla
    /// que «Para decidir hoy» del Resumen (`BudgetAtRisk.marksApproximate(shown:)`).
    /// Con un límite por regla convertido con una tasa aproximada (`LimiteDelPresupuesto.Resultado.magnitudAproximada`),
    /// lo que queda suma también esa parte: es una resta de dos cifras dudosas.
    static func rowApproximateMarks(
        limit: Double, spent: Double, approximateMagnitude: Double, limitApproximateMagnitude: Double = 0
    ) -> (spent: Bool, remaining: Bool) {
        let remaining = BudgetRemainingLogic.remaining(limit: limit, spent: spent)
        return (
            ApproximateMarkThreshold.marks(approximate: approximateMagnitude, total: spent),
            ApproximateMarkThreshold.marks(approximate: approximateMagnitude + limitApproximateMagnitude, total: remaining)
        )
    }
    /// `true` tras la primera carga de la lista (card 1jvv): antes, una lista vacía es «aún no ha cargado», no «sin
    /// presupuestos», y el relevo con el vacío no se anima.
    private(set) var hasLoadedOnce = false

    /// Count of active budgets (for Pro tier limit checking)
    /// Sin los ya borrados: la lista lo lee en su `body` y, tras borrar un presupuesto, se repinta antes de recargar
    /// `allBudgets`. En iOS 27.x leer uno borrado aborta.
    var activeBudgetsCount: Int {
        allBudgets.count(where: { !$0.isDeleted && $0.modelContext != nil && $0.isActive })
    }

    // MARK: - Initialization

    init() {
        // Initialize with current period
        let calendar = userConfiguredCalendar()
        self.selectedWeek = calendar.startOfWeek(for: Date.now)
        self.selectedMonth = calendar.startOfMonth(for: Date.now)
        self.selectedYear = calendar.component(.year, from: Date.now)
    }

    // MARK: - «Mi mes»

    /// Pone lo elegido en el menú, o el mes de la visita, si cambió desde la última vez; también rehace el ciclo cuando
    /// cambia el día en que te pagan. Solo lo llama la lista de Presupuestos: el ViewModel de «Presupuestos en el widget»
    /// sigue por mes de calendario. Devuelve si algo cambió y hay que recalcular.
    @discardableResult
    func applyPayCycleChoice(from store: CicloDeCobroStore? = nil, now: Date = .now) -> Bool {
        let store = store ?? .shared
        let choice = PayCycleChoice(
            usesPayCycle: store.day != nil && (visitUsesPayCycle ?? store.budgetsUsePayCycle), day: store.day)
        guard choice != appliedPayCycle else { return false }
        appliedPayCycle = choice
        guard choice.usesPayCycle || monthlyUsesPayCycle else { return false }
        showMonthly(byPayCycle: choice.usesPayCycle, now: now)
        return true
    }

    /// Otra pantalla abre Presupuestos en el mes de su cifra, sin cambiar lo que la persona eligió aquí. Dura hasta salir
    /// de Presupuestos (`endPayCycleVisit`) o elegir en el menú.
    @discardableResult
    func visit(byPayCycle: Bool, store: CicloDeCobroStore? = nil, now: Date = .now) -> Bool {
        visitUsesPayCycle = byPayCycle
        if applyPayCycleChoice(from: store, now: now) { return true }
        guard monthlyUsesPayCycle else { return false }
        // Ya iba por «Mi mes», quizá en un ciclo de antes: la cifra que lo trae es la del ciclo de ahora.
        showMonthly(byPayCycle: true, now: now)
        return true
    }

    @discardableResult
    func endPayCycleVisit(store: CicloDeCobroStore? = nil, now: Date = .now) -> Bool {
        guard visitUsesPayCycle != nil else { return false }
        visitUsesPayCycle = nil
        return applyPayCycleChoice(from: store, now: now)
    }

    /// La persona elige «Mensual» o «Mi mes» en el menú: se recuerda.
    func chooseMonthly(byPayCycle: Bool, store: CicloDeCobroStore? = nil, now: Date = .now) {
        (store ?? .shared).setBudgetsUsePayCycle(byPayCycle)
        visitUsesPayCycle = nil
        applyPayCycleChoice(from: store, now: now)
    }

    /// Enseña los mensuales por mes de calendario o por «Mi mes», en el período de ahora.
    func showMonthly(byPayCycle: Bool, now: Date = .now) {
        monthlyUsesPayCycle = byPayCycle
        selectedMonth = BudgetPeriodInterval.monthly(
            containing: now, payCycle: byPayCycle, calendar: userConfiguredCalendar()).start
    }

    /// El período mensual `offset` más allá del elegido.
    private func monthlyInterval(offset: Int = 0) -> DateInterval {
        BudgetPeriodInterval.monthly(
            containing: selectedMonth, offset: offset, payCycle: monthlyUsesPayCycle, calendar: userConfiguredCalendar())
    }

    // MARK: - Period Navigation

    /// Smart label for the current period (e.g. "Este mes", "Febrero 2026")
    var periodLabel: String {
        let calendar = userConfiguredCalendar()

        switch selectedPeriodType {
        case .weekly:
            let currentWeek = calendar.startOfWeek(for: Date.now)

            if calendar.isDate(selectedWeek, equalTo: currentWeek, toGranularity: .weekOfYear) {
                return L10n.Period.thisWeek
            } else if let previousWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeek),
                      calendar.isDate(selectedWeek, equalTo: previousWeek, toGranularity: .weekOfYear) {
                return L10n.Period.lastWeek
            } else if let nextWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: currentWeek),
                      calendar.isDate(selectedWeek, equalTo: nextWeek, toGranularity: .weekOfYear) {
                return L10n.Period.nextWeek
            } else {
                let start = Self.weekDateFormatter.string(from: selectedWeek)
                let end = calendar.date(byAdding: .day, value: 6, to: selectedWeek) ?? selectedWeek
                let endString = Self.weekDateFormatter.string(from: end)
                return "\(start) - \(endString)"
            }

        case .monthly:
            if monthlyUsesPayCycle {
                return BudgetPeriodTitleLogic.payCycleTitle(
                    containing: selectedMonth, calendar: calendar, locale: AppLocale.current)
            }
            let currentMonth = calendar.startOfMonth(for: Date.now)

            if calendar.isDate(selectedMonth, equalTo: currentMonth, toGranularity: .month) {
                return L10n.Period.thisMonth
            } else if let previousMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth),
                      calendar.isDate(selectedMonth, equalTo: previousMonth, toGranularity: .month) {
                return L10n.Period.lastMonth
            } else if let nextMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth),
                      calendar.isDate(selectedMonth, equalTo: nextMonth, toGranularity: .month) {
                return L10n.Period.nextMonth
            } else {
                return BudgetPeriodTitleLogic.monthYear(selectedMonth, calendar: userConfiguredCalendar(), locale: AppLocale.current)
            }

        case .yearly:
            let currentYear = calendar.component(.year, from: Date.now)

            if selectedYear == currentYear {
                return L10n.Period.thisYear
            } else if selectedYear == currentYear - 1 {
                return L10n.Period.lastYear
            } else if selectedYear == currentYear + 1 {
                return L10n.Period.nextYear
            } else {
                return "\(selectedYear)"
            }

        case .unique:
            return ""
        }
    }

    /// Navigate to the previous period
    func previousPeriod() {
        let calendar = userConfiguredCalendar()
        switch selectedPeriodType {
        case .weekly:
            if let prev = calendar.date(byAdding: .weekOfYear, value: -1, to: selectedWeek) {
                selectedWeek = prev
            }
        case .monthly:
            selectedMonth = monthlyInterval(offset: -1).start
        case .yearly:
            selectedYear -= 1
        case .unique:
            break
        }
    }

    /// Navigate to the next period
    func nextPeriod() {
        let calendar = userConfiguredCalendar()
        switch selectedPeriodType {
        case .weekly:
            if let next = calendar.date(byAdding: .weekOfYear, value: 1, to: selectedWeek) {
                selectedWeek = next
            }
        case .monthly:
            selectedMonth = monthlyInterval(offset: 1).start
        case .yearly:
            selectedYear += 1
        case .unique:
            break
        }
    }

    // MARK: - Context Injection

    func setContext(_ context: ModelContext) {
        let isNewContext = self.modelContext !== context
        self.modelContext = context
        if isNewContext { loadData() }
    }

    // MARK: - Data Loading

    func loadData() {
        guard let context = modelContext else { return }

        // Load budgets
        let budgetDescriptor = FetchDescriptor<Budget>(sortBy: [SortDescriptor(\Budget.createdAt, order: .reverse)])
        do {
            let fetched = try context.fetch(budgetDescriptor)
            if fetched != allBudgets { allBudgets = fetched }
        } catch {
            #if DEBUG
            print("BudgetsViewModel: Error loading budgets: \(error)")
            #endif
            allBudgets = []
        }

        // Load transactions: no todo el historial, sino desde lo que hace falta para lo que se enseña (el período
        // elegido de cada tipo, los únicos y lo que pidieron las gráficas), con el último año como mínimo.
        let earliestDate = requiredTransactionsStart()
        let capturedDate = earliestDate
        let transactionDescriptor = FetchDescriptor<TransactionItem>(
            predicate: #Predicate { $0.date >= capturedDate },
            sortBy: [SortDescriptor(\TransactionItem.date, order: .reverse), SortDescriptor(\TransactionItem.createdAt, order: .reverse)]
        )
        do {
            // Lo que espera su borrado con «Deshacer» no cuenta en lo gastado (`RecordPendingDeletion`).
            let fetched = RecordPendingDeletion.shared.visible(try context.fetch(transactionDescriptor))
            if fetched != allTransactions { allTransactions = fetched }
            transactionsLoadedFrom = earliestDate
        } catch {
            #if DEBUG
            print("BudgetsViewModel: Error loading transactions: \(error)")
            #endif
            allTransactions = []
            // Sin cargar nada: la próxima petición vuelve a intentarlo.
            transactionsLoadedFrom = .distantFuture
        }

        // El más antiguo, para los selectores de período (un solo registro).
        var oldestDescriptor = FetchDescriptor<TransactionItem>(sortBy: [SortDescriptor(\TransactionItem.date)])
        oldestDescriptor.fetchLimit = 1
        do {
            // Con tope de 20 años: un registro con el año mal (un CSV) no puede hacer que la rueda semanal fabrique miles
            // de semanas en el hilo principal.
            let floor = Calendar.current.date(byAdding: .year, value: -20, to: Date.now) ?? .distantPast
            oldestTransactionDate = try context.fetch(oldestDescriptor).first.map { max($0.date, floor) }
        } catch {
            #if DEBUG
            print("BudgetsViewModel: Error loading oldest transaction date: \(error)")
            #endif
            oldestTransactionDate = nil
        }

        // Load accounts
        let accountDescriptor = FetchDescriptor<Account>(sortBy: [SortDescriptor(\Account.name)])
        do {
            let fetched = try context.fetch(accountDescriptor)
            if fetched != accounts { accounts = fetched }
        } catch {
            #if DEBUG
            print("BudgetsViewModel: Error loading accounts: \(error)")
            #endif
            accounts = []
        }
    }

    /// Desde dónde hay que tener cargados los movimientos con el estado de ahora.
    func requiredTransactionsStart(now: Date = Date.now) -> Date {
        let calendar = userConfiguredCalendar()
        var recurringTypes = Set<BudgetPeriodType>()
        var uniqueStarts: [Date] = []
        for budget in allBudgets {
            guard let type = BudgetPeriodType(rawValue: budget.periodType) else { continue }
            if type == .unique {
                if let start = budget.startDate { uniqueStarts.append(start) }
            } else {
                recurringTypes.insert(type)
            }
        }
        return Self.transactionWindowStart(
            recurringTypes: recurringTypes,
            uniqueStarts: uniqueStarts,
            selectedWeek: selectedWeek,
            selectedMonth: selectedMonth,
            selectedYear: selectedYear,
            requestedFloor: requestedTransactionsFloor,
            payCycle: monthlyUsesPayCycle,
            now: now,
            calendar: calendar
        )
    }

    /// Inicio de la ventana de movimientos que necesita la lista: el último año como mínimo, el período elegido de
    /// cada tipo recurrente que exista, el inicio de cada único (desde el inicio del DÍA: cuenta días enteros y su
    /// fecha guardada puede llevar hora) y lo que haya pedido otra pantalla.
    static func transactionWindowStart(
        recurringTypes: Set<BudgetPeriodType>,
        uniqueStarts: [Date],
        selectedWeek: Date,
        selectedMonth: Date,
        selectedYear: Int,
        requestedFloor: Date?,
        payCycle: Bool = false,
        now: Date,
        calendar: Calendar
    ) -> Date {
        var candidates: [Date] = [calendar.date(byAdding: .year, value: -1, to: now) ?? now]
        candidates += uniqueStarts.map { calendar.startOfDay(for: $0) }
        for type in recurringTypes {
            if let interval = historyInterval(
                periodType: type,
                offset: 0,
                selectedWeek: selectedWeek,
                selectedMonth: selectedMonth,
                selectedYear: selectedYear,
                payCycle: payCycle,
                calendar: calendar
            ) {
                candidates.append(interval.start)
            }
        }
        if let requestedFloor { candidates.append(requestedFloor) }
        return candidates.min() ?? now
    }

    /// Asegura que estén cargados los movimientos desde `date` (las gráficas, que navegan por su cuenta y enseñan
    /// el historial). Recarga en el acto solo si la ventana no llega.
    func ensureTransactionsLoaded(from date: Date) {
        requestedTransactionsFloor = min(requestedTransactionsFloor ?? date, date)
        guard requiredTransactionsStart() < transactionsLoadedFrom else { return }
        loadData()
    }

    /// Suelta lo que pidieron las gráficas al cerrarse. No recarga: la próxima recarga ya carga lo justo.
    func releaseRequestedTransactions() {
        requestedTransactionsFloor = nil
    }

    /// Inicio del historial de las gráficas de un presupuesto recurrente, contado desde el período elegido.
    func historyStart(for budget: Budget) -> Date? {
        guard let type = BudgetPeriodType(rawValue: budget.periodType), type != .unique else { return nil }
        return Self.historyInterval(
            periodType: type,
            offset: 1 - Self.historyPeriodCount,
            selectedWeek: selectedWeek,
            selectedMonth: selectedMonth,
            selectedYear: selectedYear,
            payCycle: monthlyUsesPayCycle,
            calendar: userConfiguredCalendar()
        )?.start
    }

    /// Check if there are inactive budgets for current period type
    func hasInactiveBudgets(forPeriodTypeIndex segment: Int) -> Bool {
        let budgets = allBudgets.filter { budget in
            if segment == 3 {
                return budget.periodType == BudgetPeriodType.unique.rawValue
            } else {
                return budget.periodType == selectedPeriodType.rawValue
            }
        }
        return budgets.contains { !$0.isActive }
    }

    /// Refresh budget data with current filters
    func refreshBudgetData(hideInactive: Bool, defaultCurrencyCode: String) {
        var filteredBudgets = allBudgets.filter {
            $0.periodType == selectedPeriodType.rawValue
        }

        if hideInactive {
            filteredBudgets = filteredBudgets.filter { $0.isActive }
        }

        calculateBudgetData(
            budgets: filteredBudgets,
            transactions: allTransactions,
            accounts: accounts,
            defaultCurrencyCode: defaultCurrencyCode
        )
    }

    // MARK: - Budget Calculation

    /// Calculate budget data for display
    func calculateBudgetData(
        budgets: [Budget],
        transactions: [TransactionItem],
        accounts: [Account],
        defaultCurrencyCode: String,
        converter: CurrencyConverting? = nil
    ) {
        // Use budgets as-is (already filtered by BudgetsListView)
        // Neteo del bridge de grupos construido UNA vez del set amplio recibido.
        let adjustment = modelContext.map {
            GroupBridgeStatsAdjustment.build(from: transactions, context: $0)
        } ?? .none
        // Calculate summary for each budget
        var approximateMagnitudes: [PersistentIdentifier: Double] = [:]
        let summaries = budgets.compactMap { budget -> BudgetSummary? in
            // La misma suma que `getBudgetSpending`, con la calidad de cada conversión para el «≈» de lo gastado.
            let checked = Self.calculateSpendingChecked(
                budget: budget,
                transactions: transactions,
                interval: getBudgetDateInterval(budget: budget),
                adjustment: adjustment,
                converter: converter
            )
            let spent = checked.spent
            if checked.approximateMagnitude > 0 {
                approximateMagnitudes[budget.persistentModelID] = checked.approximateMagnitude
            }
            // El límite del período con la regla del presupuesto: la misma función que el Panel, Salud financiera y el
            // widget (`LimiteDelPresupuesto`).
            let limite = LimiteDelPresupuesto.delPeriodo(budget, intervalo: getBudgetDateInterval(budget: budget))
            let percentage = limite.limite > 0 ? (spent / limite.limite) * 100.0 : 0.0
            let daysRemaining = getDaysRemaining(budget: budget)
            let spentToday = Self.calculateSpentToday(
                budget: budget, transactions: transactions, period: getBudgetDateInterval(budget: budget),
                adjustment: adjustment, calendar: userConfiguredCalendar()
            )
            let status = calculateBudgetStatus(isActive: budget.isActive, spending: spent, limit: limite.limite)
            let (icon, color): (String, String) = {
                if let ctx = modelContext {
                    return Budget.computeDisplayProperties(for: budget, in: ctx)
                }
                return budget.displayProperties
            }()

            return BudgetSummary(
                budget: budget,
                spent: spent,
                percentage: percentage,
                daysRemaining: daysRemaining,
                status: status,
                icon: icon,
                color: color,
                spentToday: spentToday,
                limitResult: limite
            )
        }

        if approximateMagnitudes != spentApproximateMagnitudes { spentApproximateMagnitudes = approximateMagnitudes }

        // Group by status
        let grouped = Dictionary(grouping: summaries) { $0.status }

        // Sort by status order and create final array
        defer { if !hasLoadedOnce { hasLoadedOnce = true } }
        groupedByPayCycle = monthlyUsesPayCycle
        groupedBudgets = BudgetStatus.allCases
            .compactMap { status -> (status: BudgetStatus, budgets: [BudgetSummary])? in
                guard let budgets = grouped[status], !budgets.isEmpty else { return nil }
                // Sort budgets within each status by name
                let sortedBudgets = budgets.sorted { $0.budget.name < $1.budget.name }
                return (status: status, budgets: sortedBudgets)
            }
            .sorted { $0.status.sortOrder < $1.status.sortOrder }
        LoadTimeMarks.ready(.planning)
    }

    // MARK: - Summary Builder

    /// Build a fresh BudgetSummary for a single budget (used by BudgetDetailView).
    func buildSummary(for budget: Budget, defaultCurrencyCode: String) -> BudgetSummary {
        let adjustment = modelContext.map {
            GroupBridgeStatsAdjustment.build(from: allTransactions, context: $0)
        } ?? .none
        let spent = getBudgetSpending(
            budget: budget,
            transactions: allTransactions,
            defaultCurrencyCode: defaultCurrencyCode,
            adjustment: adjustment
        )
        let limite = LimiteDelPresupuesto.delPeriodo(budget, intervalo: getBudgetDateInterval(budget: budget))
        let percentage = limite.limite > 0 ? (spent / limite.limite) * 100.0 : 0.0
        let daysRemaining = getDaysRemaining(budget: budget)
        let spentToday = Self.calculateSpentToday(
            budget: budget, transactions: allTransactions, period: getBudgetDateInterval(budget: budget),
            adjustment: adjustment, calendar: userConfiguredCalendar()
        )
        let status = calculateBudgetStatus(isActive: budget.isActive, spending: spent, limit: limite.limite)
        let (icon, color): (String, String) = {
            if let ctx = modelContext {
                return Budget.computeDisplayProperties(for: budget, in: ctx)
            }
            return budget.displayProperties
        }()

        return BudgetSummary(
            budget: budget,
            spent: spent,
            percentage: percentage,
            daysRemaining: daysRemaining,
            status: status,
            icon: icon,
            color: color,
            spentToday: spentToday,
            limitResult: limite
        )
    }

    // MARK: - Historical Spending

    /// Returns spending vs limit for N previous periods (for charts).
    /// Returns empty array for `.unique` budgets (no recurring periods).
    /// Una barra del historial: lo gastado del período y SU límite (con una regla, el de ese período), con su «≈».
    struct HistoryBar: Equatable {
        let label: String
        let spent: Double
        let limit: Double
        let limitIsApproximate: Bool
    }

    /// Con todos los límites iguales (un monto fijo) la gráfica dibuja una sola línea, como siempre; si cambian de un
    /// período a otro (una regla), cada barra lleva la marca de su límite.
    static func historyLimitIsUniform(_ bars: [HistoryBar]) -> Bool {
        guard let first = bars.first else { return true }
        return bars.allSatisfy { $0.limit == first.limit && $0.limitIsApproximate == first.limitIsApproximate }
    }

    func getHistoricalSpending(budget: Budget, periods: Int, defaultCurrencyCode: String) -> [HistoryBar] {
        guard let periodType = BudgetPeriodType(rawValue: budget.periodType),
              periodType != .unique else {
            return []
        }

        let calendar = userConfiguredCalendar()
        var results: [HistoryBar] = []
        let adjustment = modelContext.map {
            GroupBridgeStatsAdjustment.build(from: allTransactions, context: $0)
        } ?? .none

        for offset in (1 - periods)...0 {
            let interval: DateInterval
            let label: String

            guard let historyInterval = Self.historyInterval(
                periodType: periodType,
                offset: offset,
                selectedWeek: selectedWeek,
                selectedMonth: selectedMonth,
                selectedYear: selectedYear,
                payCycle: monthlyUsesPayCycle,
                calendar: calendar
            ) else { continue }
            interval = historyInterval

            switch periodType {
            case .weekly:
                label = Self.weekDateFormatter.string(from: interval.start)
            case .monthly:
                // Un ciclo toca dos meses: su barra dice el día en que empieza, como las semanas.
                label = (monthlyUsesPayCycle ? Self.weekDateFormatter : Self.monthLabelFormatter).string(from: interval.start)
            case .yearly:
                label = "\(selectedYear + offset)"
            case .unique:
                continue
            }

            let spent = Self.calculateSpending(budget: budget, transactions: allTransactions, interval: interval, adjustment: adjustment)
            // Cada período con su límite: con una regla, el de ese mes (se deriva, no se guardó), con la misma función
            // que la fila y el Panel, y su «≈» si sale de una tasa aproximada.
            let limite = LimiteDelPresupuesto.delPeriodo(budget, intervalo: interval)
            results.append(HistoryBar(label: label, spent: spent, limit: limite.limite,
                                      limitIsApproximate: limite.esAproximado))
        }

        return results
    }

    /// Periodo `offset` (0 = el elegido, −1 = el anterior…) del historial de un presupuesto recurrente.
    /// Cierra en el último segundo del periodo: un gasto del día 1 a las 00:00 cuenta solo en su barra.
    static func historyInterval(
        periodType: BudgetPeriodType,
        offset: Int,
        selectedWeek: Date,
        selectedMonth: Date,
        selectedYear: Int,
        payCycle: Bool = false,
        calendar: Calendar
    ) -> DateInterval? {
        switch periodType {
        case .weekly:
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: offset, to: selectedWeek) else { return nil }
            return BudgetPeriodInterval.week(startingAt: weekStart, calendar: calendar)
        case .monthly:
            return BudgetPeriodInterval.monthly(
                containing: selectedMonth, offset: offset, payCycle: payCycle, calendar: calendar)
        case .yearly:
            let year = selectedYear + offset
            guard let yearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
                  let nextYearStart = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return nil }
            return BudgetPeriodInterval.closing(start: yearStart, nextStart: nextYearStart, calendar: calendar)
        case .unique:
            return nil
        }
    }

    /// Returns daily cumulative spending for the current budget period (for area chart).
    func getDailyCumulativeSpending(budget: Budget) -> [(date: Date, cumulative: Double)] {
        getDailyCumulativeSpending(budget: budget, in: getBudgetDateInterval(budget: budget))
    }

    /// Returns daily cumulative spending for an explicit date interval.
    func getDailyCumulativeSpending(budget: Budget, in interval: DateInterval) -> [(date: Date, cumulative: Double)] {
        let calendar = userConfiguredCalendar()
        let today = Date.now
        let endDate = min(today, interval.end)

        guard interval.start <= endDate else { return [] }

        let adjustment = modelContext.map {
            GroupBridgeStatsAdjustment.build(from: allTransactions, context: $0)
        } ?? .none
        let filtered = Self.filterTransactions(allTransactions, forBudget: budget, in: interval, adjustment: adjustment)
        guard !filtered.isEmpty else { return [] }

        // Group by day
        var dailyAmounts: [Date: Double] = [:]
        for tx in filtered {
            let day = calendar.startOfDay(for: tx.date)
            let amount = Self.budgetAmount(of: tx, in: budget.currencyCode, adjustment: adjustment)
            dailyAmounts[day, default: 0] += Self.spentContribution(amount)
        }

        // Build cumulative series
        var cumulative = 0.0
        var results: [(date: Date, cumulative: Double)] = []
        var current = calendar.startOfDay(for: interval.start)
        let end = calendar.startOfDay(for: endDate)

        while current <= end {
            cumulative += dailyAmounts[current] ?? 0
            results.append((date: current, cumulative: cumulative))
            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else { break }
            current = next
        }

        return results
    }

    /// Returns spending breakdown by both subcategory and parent category in a single filtering pass.
    func getCombinedBreakdown(budget: Budget) -> (
        subcategories: [(name: String, icon: String, color: String, amount: Double, parentCategoryName: String)],
        parentCategories: [(name: String, icon: String, color: String, amount: Double)]
    ) {
        getCombinedBreakdown(budget: budget, in: getBudgetDateInterval(budget: budget))
    }

    /// Returns spending breakdown for an explicit date interval.
    func getCombinedBreakdown(budget: Budget, in interval: DateInterval) -> (
        subcategories: [(name: String, icon: String, color: String, amount: Double, parentCategoryName: String)],
        parentCategories: [(name: String, icon: String, color: String, amount: Double)]
    ) {
        let adjustment = modelContext.map {
            GroupBridgeStatsAdjustment.build(from: allTransactions, context: $0)
        } ?? .none
        return Self.combinedBreakdown(budget: budget, transactions: allTransactions, interval: interval, adjustment: adjustment)
    }

    /// Los registros que forman lo gastado de un presupuesto en ese período (PRE-20, YAL-889): los de su desglose.
    func registrosQueCuentan(budget: Budget, in interval: DateInterval) -> [RegistroQueCuenta] {
        let adjustment = modelContext.map {
            GroupBridgeStatsAdjustment.build(from: allTransactions, context: $0)
        } ?? .none
        return RegistrosQueCuentan.calcular(
            budget: budget, transactions: allTransactions, interval: interval, adjustment: adjustment)
    }

    /// «Por categoría» de las gráficas de un presupuesto: los MISMOS movimientos que `calculateSpending`, así que cada
    /// lista suma lo gastado. Lo que no tiene categoría va a «Sin categoría» (gris) y lo que tiene categoría sin
    /// subcategoría, a «Sin subcategoría» bajo su categoría (`ingreso-gasto.md`, molde de `TopSubcategoriesCalculator`).
    /// Hasta el 2026-11-10 se saltaba todo movimiento sin subcategoría: un presupuesto que filtra por cuenta o etiqueta
    /// los cuenta en lo gastado y el desglose no sumaba (lote 02 de mejoras necesarias de 2.3).
    static func combinedBreakdown(
        budget: Budget,
        transactions: [TransactionItem],
        interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting? = nil
    ) -> (
        subcategories: [(name: String, icon: String, color: String, amount: Double, parentCategoryName: String)],
        parentCategories: [(name: String, icon: String, color: String, amount: Double)]
    ) {
        let filtered = filterTransactions(transactions, forBudget: budget, in: interval, adjustment: adjustment)
        guard !filtered.isEmpty else { return ([], []) }

        struct SubKey: Hashable {
            let subcategoryID: PersistentIdentifier?
            let categoryID: PersistentIdentifier?
        }
        var subBreakdown: [SubKey: (name: String, icon: String, color: String, amount: Double, parentCategoryName: String)] = [:]
        // Clave `nil` = «Sin categoría».
        var parentBreakdown: [PersistentIdentifier?: (name: String, icon: String, color: String, amount: Double)] = [:]

        for tx in filtered {
            let contribution = spentContribution(
                budgetAmount(of: tx, in: budget.currencyCode, adjustment: adjustment, converter: converter))
            // La categoría manda; sin ella, una sola fila aunque el movimiento traiga una subcategoría colgando.
            guard let cat = tx.category else {
                let name = L10n.Report.uncategorized
                let icon = AppConstants.uncategorizedIconName
                let color = AppConstants.uncategorizedColorHex
                parentBreakdown[nil, default: (name, icon, color, 0)].amount += contribution
                subBreakdown[SubKey(subcategoryID: nil, categoryID: nil), default: (name, icon, color, 0, name)].amount += contribution
                continue
            }

            let subKey = SubKey(subcategoryID: tx.subcategory?.persistentModelID, categoryID: cat.persistentModelID)
            if subBreakdown[subKey] == nil {
                if let sub = tx.subcategory {
                    let color = sub.colorHex ?? cat.colorHex
                    let icon = sub.iconName ?? cat.iconName ?? "tag.fill"
                    subBreakdown[subKey] = (name: sub.name, icon: icon, color: color, amount: 0, parentCategoryName: cat.name)
                } else {
                    subBreakdown[subKey] = (
                        name: L10n.Subcategory.noSubcategory, icon: cat.iconName ?? "tag.fill", color: cat.colorHex,
                        amount: 0, parentCategoryName: cat.name
                    )
                }
            }
            subBreakdown[subKey]?.amount += contribution

            let catKey: PersistentIdentifier? = cat.persistentModelID
            if parentBreakdown[catKey] == nil {
                parentBreakdown[catKey] = (name: cat.name, icon: cat.iconName ?? "tag.fill", color: cat.colorHex, amount: 0)
            }
            parentBreakdown[catKey]?.amount += contribution
        }

        return (
            subcategories: subBreakdown.values.sorted { $0.amount > $1.amount },
            parentCategories: parentBreakdown.values.sorted { $0.amount > $1.amount }
        )
    }

    // MARK: - Budget Spending Calculation

    /// Calculate total spending for a budget
    func getBudgetSpending(
        budget: Budget,
        transactions: [TransactionItem],
        defaultCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none
    ) -> Double {
        let interval = getBudgetDateInterval(budget: budget)
        return Self.calculateSpending(budget: budget, transactions: transactions, interval: interval, adjustment: adjustment)
    }

    /// Filters transactions by budget criteria (accounts, subcategories, tags, natures, expenses only).
    /// Shared by calculateSpending, getDailyCumulativeSpending, and getCategoryBreakdown.
    ///
    /// Reads filters from the CSV mirror (SSOT, eager from CloudKit record) with
    /// M2M lazy fallback + auto-heal. Lazy `nil` NO se interpreta como "sin filtros".
    static func filterTransactions(
        _ transactions: [TransactionItem],
        forBudget budget: Budget,
        in interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none
    ) -> [TransactionItem] {
        var filtered = transactions.filter { interval.contains($0.date) }

        // Excluir patas de préstamo derivadas del bridge de grupos (ingreso fantasma):
        // el neto de mi parte lo porta la pata REAL vía `budgetAmount` + adjustment.
        filtered = filtered.filter { !adjustment.isSuppressed($0) }

        // Metas 2.4: un gasto que salió de una meta («Usar») ya estaba apartado y no cuenta en el presupuesto.
        filtered = filtered.filter { !MetaRef.esUso($0.metaRef) }

        // Telemetry: si el budget "luce sin filtros" pero NO es default (tiene name + limitAmount),
        // dispara una vez por sesión para detectar budgets con filtros aparentemente vacíos.
        let hasAnyResolvedFilter =
            (budget.resolvedSubcategoryIDs() != nil)
            || (budget.resolvedAccountIDs() != nil)
            || (budget.resolvedTagIDs() != nil)
            || (budget.natures?.isEmpty == false)
        if !hasAnyResolvedFilter, !budget.name.isEmpty, budget.limitAmount > 0 {
            let hadM2MNotEmpty =
                !(budget.subcategories ?? []).isEmpty
                || !(budget.accounts ?? []).isEmpty
                || !(budget.tags ?? []).isEmpty
            MetricsService.canaryOnce(
                .budgetFiltersAppearEmpty,
                key: budget.id.uuidString,
                detail: "\(budget.periodType)|hadM2M=\(hadM2MNotEmpty)"
            )
        }

        // `spendingAccountIDs`: una tarjeta cuenta también los gastos de sus líneas (entrega 3).
        if let accountUUIDs = budget.spendingAccountIDs(scheduleBackfill: true), !accountUUIDs.isEmpty {
            filtered = filtered.filter { tx in
                tx.account.map { accountUUIDs.contains($0.shortcutID) } ?? false
            }
        }

        if let subcategoryUUIDs = budget.resolvedSubcategoryIDs(scheduleBackfill: true), !subcategoryUUIDs.isEmpty {
            filtered = filtered.filter { tx in
                tx.subcategory.map { subcategoryUUIDs.contains($0.shortcutID) } ?? false
            }
        }

        // Tag filter — ambos lados (budget + tx) usan CSV mirror SSOT.
        if let budgetTagUUIDs = budget.resolvedTagIDs(scheduleBackfill: true), !budgetTagUUIDs.isEmpty {
            filtered = filtered.filter { tx in
                let txTagUUIDs = tx.resolvedTagIDs(scheduleBackfill: true) ?? []
                return !txTagUUIDs.isDisjoint(with: budgetTagUUIDs)
            }
        }

        if let naturesString = budget.natures, !naturesString.isEmpty {
            let natures = naturesString.split(separator: ",")
                .compactMap { SubcategoryNeed(rawValue: String($0).trimmingCharacters(in: .whitespaces)) }
            filtered = filtered.filter { natures.contains($0.effectiveNeed) }
        }

        // Shared expense inclusion
        if !budget.includeSharedExpenses {
            filtered = filtered.filter { $0.splitExpenseID == nil }
        }

        // Excluir saldo inicial / ajustes / transferencias (consistente con
        // FinancialReportViewModel y CashFlowPlanViewModel). La subcategoría
        // "Ajuste de saldo" vive bajo "Otros" con isIncome=false, así que sin
        // este filtro pasaría el corte y se sumaría como gasto.
        filtered = filtered.filter { $0.balanceAdjustmentType == nil }

        // Solo gastos, con la regla de toda la app (`TransactionClassificationLogic`): un gasto sin categoría cuenta en un
        // presupuesto sin filtro de subcategorías. Hasta el 2026-10-23 se quedaba fuera (decisión de Jürgen del 2026-09-06).
        return filtered.filter { !TransactionClassificationLogic.isIncome($0) }
    }

    /// Lo que un movimiento de `filterTransactions` suma en lo gastado, a partir de su importe en la divisa del presupuesto:
    /// con signo, como todo total de gastos (`ingreso-gasto.md`). Un gasto suma y una devolución (importe positivo en una
    /// categoría de gasto) resta; si devolvieron más de lo gastado, lo gastado sale negativo. Es la única conversión: el
    /// desglose, los registros, la gráfica y las propuestas pasan por aquí.
    nonisolated static func spentContribution(_ budgetAmount: Double) -> Double { 0 - budgetAmount }

    /// Shared spending calculation used by both BudgetsViewModel and BudgetAlertService.
    /// Filters transactions by budget criteria and sums expense amounts, con signo (`spentContribution`), en la
    /// moneda del budget (multi-divisa: convierte con TC actual).
    /// `converter` opcional → inyectable en tests.
    static func calculateSpending(
        budget: Budget,
        transactions: [TransactionItem],
        interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting? = nil
    ) -> Double {
        calculateSpendingChecked(
            budget: budget, transactions: transactions, interval: interval, adjustment: adjustment, converter: converter
        ).spent
    }

    /// `calculateSpending` y la parte de lo gastado que salió de una tasa aproximada (suma de magnitudes, el numerador
    /// de `ApproximateMarkThreshold`: una devolución dudosa no compensa la duda de un gasto). La misma suma: lo que cambia
    /// es que cada conversión dice su calidad.
    static func calculateSpendingChecked(
        budget: Budget,
        transactions: [TransactionItem],
        interval: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting? = nil
    ) -> (spent: Double, approximateMagnitude: Double) {
        let filtered = filterTransactions(transactions, forBudget: budget, in: interval, adjustment: adjustment)

        var spent = 0.0
        var approximate = 0.0
        for tx in filtered {
            let checked = budgetAmountChecked(of: tx, in: budget.currencyCode, adjustment: adjustment, converter: converter)
            spent += spentContribution(checked.value)
            approximate += checked.approximateMagnitude
        }
        return (spent, approximate)
    }

    /// Lo gastado HOY en el presupuesto, con la misma regla que `calculateSpending` y recortado a su período. 0 si hoy no
    /// cae en el período. Es la entrada del cupo del día («Hoy puedes gastar», `DailyAllowanceLogic`), y la comparten el
    /// Panel y Planificación para que las dos digan la misma cifra.
    static func calculateSpentToday(
        budget: Budget,
        transactions: [TransactionItem],
        period: DateInterval,
        adjustment: GroupBridgeStatsAdjustment = .none,
        now: Date = .now,
        calendar: Calendar
    ) -> Double {
        guard let today = DailyAllowanceLogic.todayInterval(in: period, now: now, calendar: calendar) else { return 0 }
        return calculateSpending(budget: budget, transactions: transactions, interval: today, adjustment: adjustment)
    }

    /// Devuelve el monto de la transacción expresado en la moneda del budget.
    /// Si las monedas coinciden, usa `tx.amount` directo. En multi-divisa,
    /// convierte con TC actual (`convertWithLatestRate`) — coherente con la
    /// semántica "presupuesto consumido HOY". El comportamiento previo
    /// (heurística useBudgetCurrency basada en número de cuentas + fallback
    /// a `amountInPreferredCurrency`) era incorrecto cuando la moneda
    /// preferida del usuario != moneda del budget.
    @MainActor
    static func budgetAmount(
        of tx: TransactionItem,
        in budgetCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting? = nil
    ) -> Double {
        budgetAmountChecked(of: tx, in: budgetCurrencyCode, adjustment: adjustment, converter: converter).value
    }

    /// `budgetAmount` y cuánto de él salió de una tasa aproximada: en la misma divisa, nada; convertido, todo si la tasa
    /// actual no es exacta (`convertCheckedWithLatestRate`).
    @MainActor
    static func budgetAmountChecked(
        of tx: TransactionItem,
        in budgetCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        converter: CurrencyConverting? = nil
    ) -> (value: Double, approximateMagnitude: Double) {
        // Monto nativo YA neteado a `-myShare` para la pata real Caso A (identidad en el resto).
        let native = adjustment.amount(tx)
        if tx.currencyCode == budgetCurrencyCode {
            // Exacto, salvo lo que restó una devolución que llegó en otra moneda con una tasa aproximada.
            return (native, adjustment.approximateNativeMagnitude(tx))
        }
        let resolvedConverter = converter ?? CurrencyConverter.shared
        let outcome = resolvedConverter.convertCheckedWithLatestRate(
            Decimal(native),
            from: tx.currencyCode,
            to: budgetCurrencyCode
        )
        let value = NSDecimalNumber(decimal: outcome.amount).doubleValue
        let ownDoubt = outcome.quality.isExact ? 0 : abs(value)
        let nativeDoubt = adjustment.approximateNativeMagnitude(tx)
        guard nativeDoubt > 0 else { return (value, ownDoubt) }
        let doubt = resolvedConverter.convertCheckedWithLatestRate(
            Decimal(nativeDoubt), from: tx.currencyCode, to: budgetCurrencyCode).amount
        return (value, ownDoubt + NSDecimalNumber(decimal: doubt).doubleValue)
    }

    // MARK: - Budget Status Determination

    /// Determine budget status based on isActive property and spending
    func getBudgetStatus(budget: Budget, spending: Double) -> BudgetStatus {
        calculateBudgetStatus(
            isActive: budget.isActive, spending: spending,
            limit: LimiteDelPresupuesto.delPeriodo(budget, intervalo: getBudgetDateInterval(budget: budget)).limite
        )
    }

    /// Pure logic for budget status calculation (testable without SwiftData)
    func calculateBudgetStatus(isActive: Bool, spending: Double, limit: Double) -> BudgetStatus {
        // If budget is manually set to inactive, it goes to inactive section regardless of spending
        guard isActive else {
            return .inactive
        }

        // «Excedidos» solo si te pasaste: gastar justo el límite es «Llegaste al límite» y se queda en Activos
        // (decisión 23 de 2.3). La misma regla que «Te pasaste por» (`BudgetRemainingLogic.isOver`).
        let isExceeded = BudgetRemainingLogic.isOver(limit: limit, spent: spending)

        if isExceeded {
            return .exceeded
        } else {
            return .active
        }
    }

    // MARK: - Days Remaining Calculation

    /// Calculate days remaining in budget period
    func getDaysRemaining(budget: Budget) -> Int {
        let interval = getBudgetDateInterval(budget: budget)
        let calendar = userConfiguredCalendar()
        let today = Date.now

        // -1 = periodo terminado («Finalizado»), 0 = aún no empieza; en curso, hoy cuenta.
        return BudgetPeriodInterval.summaryDaysRemaining(now: today, in: interval, calendar: calendar)
    }

    // MARK: - Period Date Interval

    /// Get date interval for a budget period
    func getBudgetDateInterval(budget: Budget) -> DateInterval {
        let calendar = userConfiguredCalendar()

        // Todos cierran en el último segundo del periodo (`BudgetPeriodInterval`): con el `end` en la
        // medianoche siguiente, un gasto de ese instante contaba también en este periodo.
        guard let periodType = BudgetPeriodType(rawValue: budget.periodType) else {
            // Fallback to selected month if invalid
            return monthlyInterval()
        }

        switch periodType {
        case .weekly:
            // Use selected week for this budget's period
            return BudgetPeriodInterval.week(startingAt: selectedWeek, calendar: calendar)

        case .monthly:
            // Use selected month for this budget's period
            return monthlyInterval()

        case .yearly:
            // Use selected year for this budget's period
            return BudgetPeriodInterval.year(selectedYear, calendar: calendar, fallbackStart: Date.now)

        case .unique:
            guard let start = budget.startDate, let end = budget.endDate else {
                // Fallback to selected month if dates are missing
                return monthlyInterval()
            }
            return BudgetPeriodInterval.unique(start: start, end: end, calendar: calendar)
        }
    }

    // MARK: - Icon and Color Logic

    /// Pure logic for display properties calculation (testable without SwiftData)
    func calculateDisplayProperties(
        subcategoryCount: Int,
        firstSubcategoryIcon: String?,
        firstCategoryColor: String?,
        uniqueCategoryCount: Int,
        firstCategoryIcon: String? = nil
    ) -> (icon: String, color: String) {
        // No subcategories: use neutral app icon/color
        guard subcategoryCount > 0 else {
            return ("chart.pie.fill", AppConstants.defaultColorHex) // Electric indigo
        }

        // Single subcategory: use subcategory icon/color
        if subcategoryCount == 1 {
            let icon = firstSubcategoryIcon ?? "tag.fill"
            let color = firstCategoryColor ?? AppConstants.defaultColorHex
            return (icon, color)
        }

        // Multiple subcategories: check if they're from the same category
        if uniqueCategoryCount == 1 {
            // All from same category: use category icon/color
            let icon = firstCategoryIcon ?? "tag.fill"
            let color = firstCategoryColor ?? AppConstants.defaultColorHex
            return (icon, color)
        } else {
            // Multiple categories: use app icon + electric indigo
            return ("chart.pie.fill", AppConstants.defaultColorHex)
        }
    }

    // MARK: - Debounced Recalculation

    /// Suppresses recalculation when the app leaves active state — prevents 0x8BADF00D.
    func setBackground(_ value: Bool) {
        isInBackground = value
        if value {
            recalculateTask?.cancel()
            recalculateTask = nil
            pendingReload = false
        }
    }

    /// Cancel any pending recalculation (call from `.onDisappear`).
    func cancelRecalculation() {
        recalculateTask?.cancel()
    }

    /// Compute-only debounced (150ms). Use when a filter/UI input changed
    /// but the underlying DB hasn't mutated.
    func recalculateData(hideInactive: Bool, defaultCurrencyCode: String) {
        // Un período más viejo que lo cargado necesita recargar: si no, su gasto sale a 0 o a medias.
        let needsWiderWindow = requiredTransactionsStart() < transactionsLoadedFrom
        scheduleRecalculation(reload: needsWiderWindow, hideInactive: hideInactive, currency: defaultCurrencyCode)
    }

    /// Reload + compute debounced (150ms). Use when DB mutations could have
    /// occurred (e.g. after editor dismiss or `dataVersion` bump).
    func reloadAndRecalculate(hideInactive: Bool, defaultCurrencyCode: String) {
        scheduleRecalculation(reload: true, hideInactive: hideInactive, currency: defaultCurrencyCode)
    }

    /// Shared debounce (150ms). `pendingReload` ensures a reload request isn't lost
    /// if a subsequent compute-only call arrives within the debounce window.
    private func scheduleRecalculation(reload: Bool, hideInactive: Bool, currency: String) {
        guard !isInBackground else { return }
        guard UIApplication.shared.applicationState == .active else { return }
        if reload { pendingReload = true }
        recalculateTask?.cancel()
        recalculateTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            guard !Task.isCancelled else { return }
            let shouldReload = pendingReload
            pendingReload = false
            if shouldReload { loadData() }
            refreshBudgetData(hideInactive: hideInactive, defaultCurrencyCode: currency)
        }
    }
}

// MARK: - BudgetStatus Extension

extension BudgetStatus: CaseIterable {
    static var allCases: [BudgetStatus] {
        [.exceeded, .active, .inactive]
    }
}

// MARK: - Calendar Extension

