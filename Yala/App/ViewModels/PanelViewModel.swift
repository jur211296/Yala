import CoreData
import Foundation
import SwiftData
import SwiftUI

// MARK: - Widget Data Structs
// Equatable value types that collapse many @Observable tracking points into one per widget.
// SwiftUI observes the struct (1 observer) instead of N individual properties.

struct PanelTrendData: Equatable {
    var processedTrendPoints: [BarPoint] = []
    var rawTrendPoints: [BarPoint] = []
    var processedYDomain: ClosedRange<Double> = 0...100
    var currentInterval: DateInterval = DateInterval(start: .distantPast, end: .distantPast)
    var currentPeriod: DetailPeriod = .thisYear
    var trendTotalIncome: Double = 0
    var trendTotalExpense: Double = 0
    var trendFinalBalance: Double = 0
    var trendGrouping: TrendGrouping = .day
    var dataTrendType: TrendType = .balance
    var currentBalance: Double = 0
    /// Dot suelto "hoy" con saldo vivo. La View lo renderiza separado de la
    /// curva (PointMark con anillo) cuando la métrica es .balance y el
    /// período cubre hoy. Nil en otros casos.
    var trendLiveAnchor: BarPoint? = nil
    /// Desglose por moneda nativa del `trendLiveAnchor`. Habilita la UX
    /// educativa multi-currency en el sheet "Tu saldo hoy". Nil cuando no
    /// hay liveAnchor.
    var trendLiveAnchorBreakdown: [String: Decimal]? = nil
    /// `true` si el saldo vivo se armó con alguna tasa que no era la de hoy. Lo pinta la hoja
    /// «¿Cuánto tienes hoy?», que existe precisamente porque el saldo es multimoneda.
    var trendLiveAnchorIsApproximate: Bool = false
    /// La marca del saldo de FIN de la curva (`TrendDataProcessor.finalBalanceIsApproximate`): con el período en curso,
    /// la del saldo vivo; en uno cerrado, la del cierre. La pinta la fila «inicio → fin» bajo la gráfica de saldo.
    var trendFinalBalanceIsApproximate: Bool = false
    /// «Ver proyectado» (card «Flujo proyectado en Tendencias y Panel»): la continuación hasta el final del período.
    /// `nil` sin días por delante; la píldora del widget solo decide si se pinta.
    var trendProjection: ProjectedFlowCalculator.Projection? = nil
    /// El saldo al EMPEZAR el período (lo que había antes de su primer instante), con la misma cuenta que «Empezaste con»
    /// del flujo de caja (`FlujoMotorMesEntrada.FuenteSaldo.saldos(antesDe:)`). Lo pinta la fila «1 nov S/ … → hoy»: el
    /// primer punto de la curva es el cierre del día 1 y contaba lo movido ese día (19-nov-2026). `nil` fuera de Saldo.
    var trendPeriodStartBalance: Double? = nil
    /// «≈» de esa cifra: lo que había antes del período, valorado con una tasa aproximada que pesa (YAL-787).
    var trendPeriodStartIsApproximate: Bool = false
    /// «≈» de `trendTotalIncome` y `trendTotalExpense`, cada lado el suyo: el criterio de Estadísticas.
    var trendTotalIncomeIsApproximate: Bool = false
    var trendTotalExpenseIsApproximate: Bool = false
    /// Cuánto de cada punto de la curva de saldo salió de una tasa aproximada (`TrendProcessingResult`).
    var trendBalanceApproximateMagnitudes: [Date: Double] = [:]
}

struct PanelCategoriesData: Equatable {
    var topSpendingCategories: [CategorySpendingSummary] = []
    var previousTotalAmount: Double? = nil
    /// «≈» del total de la tarta (`PieTotalApproximateMark`, ticket `pie-header-total-unmarked`).
    var totalIsApproximate: Bool = false
}

struct PanelSubcategoriesData: Equatable {
    var topSubcategories: [SubcategorySpendingSummary] = []
    var previousTotalAmount: Double? = nil
    /// «≈» del total de la tarta (`PieTotalApproximateMark`, ticket `pie-header-total-unmarked`).
    var totalIsApproximate: Bool = false
}

struct PanelNeedData: Equatable {
    var needTrendPoints: [NeedTrendPoint] = []
    var previousTotalAmount: Double? = nil
    var previousAmounts: [SubcategoryNeed: Double] = [:]
    var needGrouping: TrendGrouping = .day
}

struct PanelCashFlowData: Equatable {
    var cashFlowSummary: CashFlowSummary? = nil
    var cashFlowGrouping: TrendGrouping = .day
    /// Net flow from the previous period — drives the variation chip in `.small`.
    /// `nil` when period == .allTime or when there's no data for the previous interval.
    var previousNetFlow: Double? = nil
    /// «≈» de `previousNetFlow`, con las señales del período anterior (lote L19, YAL-71).
    var previousNetFlowIsApproximate: Bool = false
}

struct PanelBudgetsData: Equatable {
    var topBudgetSummaries: [BudgetSummary] = []
    var hasBudgetsButNoFavorites: Bool = false
    /// Cuánto de lo gastado de cada presupuesto salió de una tasa aproximada, como `BudgetsViewModel
    /// .spentApproximateMagnitudes`: la fila del Panel decide su «≈» con la misma regla que la de Planificación
    /// (`BudgetsViewModel.rowApproximateMarks`).
    var spentApproximateMagnitudes: [PersistentIdentifier: Double] = [:]
}

struct PanelExchangeRateData: Equatable {
    var exchangeRateWidgetData: ExchangeRateWidgetData? = nil
    var exchangeRateGrouping: TrendGrouping = .day
}

struct ScheduledPaymentListItem: Equatable, Identifiable {
    let id: String
    let name: String
    let amount: Double
    let currencyCode: String
    let isIncome: Bool
    let isVariableAmount: Bool
    let icon: String
    let color: String
    let dueDate: Date
    let dueStatus: DueStatus
    let dueDateLabel: String
    let isPaid: Bool
    let isSkipped: Bool
}

struct ScheduledPaymentCalendarEntry: Equatable, Identifiable {
    let id: String
    let name: String
    let isPaid: Bool
    let isSkipped: Bool
}

struct PanelScheduledPaymentsData: Equatable {
    var monthlyTotal: Double = 0                // Filtered por scheduledPaymentsWidgetFilter
    var paidAmount: Double = 0                  // PP2-06b polish: monto ya pagado filtered (small ring)
    var activeCount: Int = 0                    // Filtered count
    var pendingCount: Int = 0                   // PP2-06b polish: definiciones con ≥1 ocurrencia no pagada/no skipped, filtered
    /// Lo que falta pagar suma algún monto variable, o lo convertido con una tasa aproximada pesa: la cifra lleva «≈»,
    /// como «Te falta pagar» en Planificación (YAL-773, YAL-787).
    var pendingIsEstimate: Bool = false
    /// Lo mismo para el total del mes (pagado y por pagar), que dice la ayuda del widget.
    var totalIsEstimate: Bool = false
    var displayMonth: Date = .now
    var periodLabel: String = ""
    var upcomingPayments: [ScheduledPaymentListItem] = []
    var paymentsByDay: [Int: [ScheduledPaymentCalendarEntry]] = [:]
}

/// Pre-computed payload for the Panel 2.0 "Salud Financiera" section.
/// `score` stays `nil` until the first successful calculation so the view knows to hide.
struct PanelHealthData: Equatable {
    var score: FinancialScore? = nil
}

struct PanelWeekdayData: Equatable {
    var weekdaySpending: [WeekdaySpending] = []
}

/// Pre-computed payload for the TagsPie widget in the Distribución section.
struct PanelTagsData: Equatable {
    var topTags: [TagSpendingSummary] = []
    var previousTotalAmount: Double? = nil
    /// «≈» del total de la tarta (`PieTotalApproximateMark`, ticket `pie-header-total-unmarked`).
    var totalIsApproximate: Bool = false
}

/// Pre-computed payload for the period comparison page of the Trends carousel.
/// Shape mirrors the inputs of `PeriodComparisonChartView`. When
/// `supportsComparison` is false (period is `.allTime`) the view renders a
/// custom empty state instead of the chart.
struct PanelPeriodComparisonData: Equatable {
    var currentPoints: [BarPoint] = []
    var previousPoints: [BarPoint] = []
    var yDomain: ClosedRange<Double> = 0...1
    var currentInterval: DateInterval = DateInterval(start: .now, end: .now)
    var previousInterval: DateInterval = DateInterval(start: .now, end: .now)
    var grouping: TrendGrouping = .day
    var comparisonMode: ComparisonMode = .month
    var trendType: TrendType = .balance
    var period: DetailPeriod = .thisMonth
    var currentTotal: Double = 0
    var previousTotal: Double? = nil
    /// La fecha real del período anterior contra la que se mide `deltaPercent`: el chip la dice («vs 20 oct»).
    var previousReferenceDate: Date? = nil
    var supportsComparison: Bool = true

    var deltaPercent: Double? {
        guard supportsComparison, let prev = previousTotal, prev != 0 else { return nil }
        return PreviousPeriodHelper.calculateVariation(currentAmount: currentTotal, previousAmount: prev)
    }
}

/// Pre-computed payload for the Panel 2.0 Hero del mes (P20-04).
/// `data` stays `nil` until the first `calculateHeroWidget()` pass so the
/// view knows to skip rendering during the initial skeleton frame.
struct PanelHeroData: Equatable {
    var data: HeroMonthData? = nil
}

/// Income/expense aggregates restringidos al `panelDateInterval` actual —
/// alimentan el card "Disponible · Período" del Hero. Independientes del
/// `HeroMonthData` (que siempre clasifica el mes calendario) porque el card
/// debe reflejar el filtro de período del usuario.
struct PanelHeroPeriodData: Equatable {
    var income: Double = 0
    var expense: Double = 0
    /// Gasto del período anterior COMPARABLE (MTD-alineado), mismo scope que
    /// `expense`. Alimenta el chip "vs período anterior" del hero en modo Solo
    /// Gastos. `nil` cuando no hay previo acotado (`.allTime`) — el chip se
    /// oculta. Modo normal no lo muestra (la rama de vista lo ignora).
    var periodPrevExpense: Double? = nil
    /// Variación % del gasto del período vs el período anterior comparable.
    /// `nil` si no hay previo (`periodPrevExpense` nil) o el previo es 0
    /// (`calculateVariation` devuelve nil) → el chip no se renderiza.
    var spentVariation: Double? {
        periodPrevExpense.flatMap {
            PreviousPeriodHelper.calculateVariation(currentAmount: expense, previousAmount: $0)
        }
    }
    /// Encienden la marca «≈» del número grande del Panel. Vienen del bucket de período de
    /// `HeroBucketsCalculator`, o sea del flag `isExchangeRateProvisional` de las transacciones
    /// sumadas: el importe se muestra igual, pero deja de presentarse como exacto.
    ///
    /// Separadas por lado porque el hero pinta `expense` en modo Solo Gastos y el balance —que sí
    /// agrega los dos— en el normal.
    var incomeApproximate: Bool = false
    var expenseApproximate: Bool = false
    /// Para el balance, que resta un lado del otro.
    ///
    /// **Ya no es `income || expense`** (2026-09-08): con umbrales por lado ese OR se apagaba
    /// justo en el caso peligroso — dos lados grandes, cada uno por debajo del 5 %, y un
    /// «Disponible» pequeño con una incertidumbre mayor que él mismo. Lo calcula
    /// `HeroBucketsCalculator` contra el número que se pinta.
    var amountsAreApproximate: Bool = false
    /// Si el período tuvo algún movimiento (`HeroBucketsCalculator.Buckets.periodHasAnyTx`). `nil` lo deduce de las
    /// cifras, para quien construye el dato a mano (previews).
    var periodHadMovements: Bool? = nil
    /// «Sin movimientos» del hero. Por actividad y no por cifras: con la suma con signo, un gasto y su devolución dejan
    /// las dos cifras en 0 con movimientos.
    var hasNoMovements: Bool { !(periodHadMovements ?? (income != 0 || expense != 0)) }
}

@MainActor
@Observable
final class PanelViewModel {

    // MARK: - Constants

    // MARK: - Static Formatters

    private static let dateKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()

    /// «Octubre de 2026»: el mes del widget de pagos, en el idioma de Yala y con mayúscula solo en la primera letra.
    /// Con un formato fijo de mes y año + `.capitalized` salía en el idioma del iPhone y, con la plantilla, «Octubre De
    /// 2026» (ticket `month-year-titles-capitalize-every-word`). Es el mismo texto que pinta la pantalla de Pagos.
    static func scheduledPaymentsPeriodLabel(for month: Date, locale: Locale) -> String {
        ScheduledPaymentDateText.monthYear(month, locale: locale)
    }

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("dMMM")
        return f
    }()

    // MARK: - Dependencies

    /// Card 7e60: el contexto va atado al almacén con el que se dio (`BoundStoreContext`). Tras cerrar sesión en la
    /// nube, el `onDismiss` de Ajustes del Panel viejo recargaba con el almacén soltado y cerraba Yala.
    private var boundStore = BoundStoreContext()
    private var modelContext: ModelContext? { boundStore.liveContext }
    /// `true` si el almacén montado ya no es el de estos movimientos.
    var isDetachedFromMountedStore: Bool { boundStore.isDetached }

    /// Exchange rate service - injected or falls back to shared singleton
    private var exchangeRateService: ExchangeRateService = .shared

    /// Currency converter - injected or falls back to shared singleton
    private var currencyConverter: CurrencyConverter = .shared

    /// Default currency code — synced from PanelView's @AppStorage
    private(set) var defaultCurrencyCode: String = CurrencyCode.pen.rawValue

    /// Session state — weak to avoid retain cycle
    private weak var sessionState: SessionState?

    /// AppPreferences SSOT for per-section widget order/hidden (P20-03).
    /// Injected by `PanelView` via `setAppPreferences(_:)` on `.task`, BEFORE
    /// `setContext(...)`. While nil (bootstrap), `isWidgetVisible(_:)` returns
    /// `true` fallback and `activeWidgets(in:)` falls back to legacy filtering.
    private var appPreferences: AppPreferences?

    // MARK: - Recalculation State

    /// Debounced recalculation task — coalesces rapid onChange cascades
    private var recalculateTask: Task<Void, Never>?

    /// Whether a pending debounced task needs to reload data from SwiftData
    private var pendingReload = false

    /// Whether the app is in background — suppresses recalculation to prevent 0x8BADF00D
    private(set) var isInBackground = false

    /// «¿Está la app en primer plano?» para el freno del recálculo. Costura de test: el `applicationState` del
    /// host de unit tests no es fiable (molde de `RecalculationDebouncer`). Producción no la toca.
    ///
    /// Primer plano, no «activa»: en el arranque en frío la escena sigue `.inactive` hasta la primera activación, y el
    /// primer cálculo del Panel se tiraba ahí y esperaba a que el arranque terminara (card
    /// `tablero-el-primer-contenido-del-panel-espera-a-q-h1hy`). El paso a segundo plano —el riesgo del watchdog del
    /// snapshot, `0x8BADF00D`— lo sigue frenando `setBackground(true)`, que `PanelView` llama ya en `.inactive`; y un
    /// arranque directo en segundo plano (push silencioso, tarea de fondo) da `.background` y aquí se para.
    @ObservationIgnored
    var isApplicationInForeground: @MainActor () -> Bool = { UIApplication.shared.applicationState != .background }

    /// Lo que tenía el mundo en la última carga: si no cambió, volver al Panel no recarga (`PanelReloadFreshness`).
    @ObservationIgnored
    private var lastLoadStamp: PanelDataStamp?

    /// La firma de la última carga y la de la carga en marcha, para reconocer el empujón del final del arranque
    /// (`EmpujonFinDeArranque`, lote 7 de eficiencia). `stampCargaEnCurso` es la firma que se guardará en `lastLoadStamp`
    /// cuando la carga por tramos termine; absorber el empujón la pone al día.
    @ObservationIgnored
    private var firmaUltimaCarga: EmpujonFinDeArranque.Firma?
    @ObservationIgnored
    private var firmaCargaEnCurso: EmpujonFinDeArranque.Firma?
    @ObservationIgnored
    private var stampCargaEnCurso: PanelDataStamp?

    /// Un recálculo pedido que se canceló sin correr (salir del Panel en su espera): la próxima vuelta lo hace.
    @ObservationIgnored
    private(set) var hasInterruptedWork = false
    /// El Panel es la página que la barra enseña (`PanelView`, `onAppear`/`onDisappear`). Oculto, sus observadores no
    /// calculan: apuntan y `reloadOnAppearIfStale` lo hace al volver (tirones 2.3.1, `PaginaOcultaEspera`).
    @ObservationIgnored private(set) var isPageShown = true

    /// Hay un cálculo por etapas en marcha (`finishRecalculation`). Lote 3 de eficiencia.
    @ObservationIgnored
    private var isCalculatingInStages = false
    /// Se pidió un recálculo con el cálculo por etapas a medias: corre detrás de él.
    @ObservationIgnored
    private var calculationRequestedMidway = false

    /// Se pidió un recálculo con la app todavía sin activar. En el arranque en frío del iPad el `onAppear` del Panel y
    /// su cambio de fase a `.active` llegan antes de que UIKit marque la app activa: el freno los descartaba y nada
    /// volvía a pedir la carga, así que el Panel se quedaba en el esqueleto hasta mandar Yala a segundo plano y volver
    /// (barrido final 2.2, 2026-11-05, medido en el iPad Pro 13). Lo repite `applicationDidBecomeActive()`.
    @ObservationIgnored
    private(set) var missedWhileInactive = false

    /// Las marcas del cálculo en curso (lote 4 de eficiencia): las etapas de dentro de la tendencia se apuntan aquí.
    /// Fuera del `#if DEBUG`: se usan también en Release (dentro del bloque, el archivo de la 2.3 (12) no compilaba).
    @ObservationIgnored
    private var marcasEnCurso: MarcasRecalculoPanel?

    #if DEBUG
    /// Cuántas veces ha corrido `performCalculation`. Solo para medir: los tests cuentan con él que un
    /// evento produce UN recálculo y no más, y la traza de DEBUG lo imprime con su motivo.
    @ObservationIgnored
    private(set) var debugCalculationRuns = 0

    /// Cuántos cálculos empezaron (lote 3 de eficiencia). `debugCalculationRuns` cuenta los que llegaron a su última
    /// etapa: uno cortado entre etapas cuenta aquí y no allí.
    @ObservationIgnored
    private(set) var debugCalculationsStarted = 0

    /// Cuántas esperas de 150 ms se han abierto. Una petición que llega con otra esperando se suma a ella y no abre
    /// otra: los tests lo cuentan sin depender del reloj (card h1hy).
    @ObservationIgnored
    private(set) var debugRecalculationWindowsOpened = 0
    #endif

    // MARK: - Loaded Data

    /// Sin las cuentas ya borradas: Editar cuenta elimina una línea y sigue abierto (S30), así que la lista de debajo puede
    /// repintarse con la línea borrada antes de recargar, y leer un modelo borrado aborta en el iPhone 27.x
    /// (`swiftui-ds.md`, filas con un `@Model` borrado).
    var accounts: [Account] { loadedAccounts.filter { !$0.isDeleted && $0.modelContext != nil } }
    private var loadedAccounts: [Account] = []
    private(set) var tags: [Tag] = []
    private(set) var categories: [Category] = []
    private(set) var allSubcategories: [Subcategory] = []
    private(set) var transactions: [TransactionItem] = []
    private(set) var budgets: [Budget] = []
    private(set) var scheduledPayments: [ScheduledPayment] = []
    private(set) var pendingDrafts: [InboxDraft] = []
    /// Cuántos movimientos se quedaron sin cuenta (`OrphanedRecordsService.orphanCount`). Lo pinta el aviso del Panel.
    private(set) var orphanedRecordCount = 0

    /// Proyección de "mi parte" (neto) de los gastos de grupo BRIDGEADOS para la capa de
    /// stats. Se reconstruye en `loadData()` desde `transactions` — el set MÁS AMPLIO (con
    /// AMBAS hermanas del bridge) y único punto donde `transactions` cambia — así queda en
    /// sync para TODOS los paths de cálculo (contexto de widgets y Hero, que leen ese mismo
    /// set). `.none` = identidad (comportamiento previo). Lo consumen las calculadoras de
    /// gasto/ingreso vía su parámetro `adjustment:`.
    private(set) var statsAdjustment: GroupBridgeStatsAdjustment = .none

    // MARK: - State

    /// True after first loadData() completes. PanelView shows skeleton placeholder while false.
    private(set) var isReady: Bool = false

    /// Panel sections the user has hidden. Synced from
    /// `AppPreferences.panelSectionsHidden` via `PanelView.onChange`. Hidden
    /// sections skip their calculation and keep their cached output until the
    /// section is re-shown.
    var hiddenSections: Set<PanelSectionKind> = []

    /// Whether a Panel section currently contributes to `performCalculation`.
    /// Sections with `canBeHidden == false` always compute.
    func isSectionVisible(_ kind: PanelSectionKind) -> Bool {
        guard kind.canBeHidden else { return true }
        return !hiddenSections.contains(kind)
    }

    /// Whether a section has at least one visible widget. Used by
    /// `PanelFilterAndWidgetsSection.visibleSections` to auto-hide multi-widget
    /// sections where the user has individually hidden every widget — the
    /// "restore" affordance in `PanelSectionsConfigView` is the recovery path.
    ///
    /// Single-widget sections (health, accounts, latestRecords, tools) always
    /// have content as long as `isSectionVisible` is true.
    func hasAnyVisibleWidget(in section: PanelSectionKind) -> Bool {
        switch section {
        case .health, .accounts, .latestRecords, .tools:
            return true
        case .tendencias, .distribucion, .planificacion:
            // Early-exit scan — avoids constructing the full WidgetConfig array
            // on every Panel render (this method runs inside `visibleSections`
            // filter, once per section per render).
            let hidden = draftHidden[section] ?? appPreferences?.hidden(for: section) ?? []
            let hiddenSet = Set(hidden)
            return buildOrderedRawWidgets(for: section).contains(where: { !hiddenSet.contains($0) })
        }
    }

    // MARK: - Filter Properties (SSOT: Read/Write from SessionState)

    /// Filtro de cuentas del Panel. Es un **conjunto** y hay que tratarlo como
    /// tal: `SessionState` es global y sus escritores admiten varias cuentas
    /// (Registros → Filtros, y `applyBudgetFilters`). Todo cálculo del Panel lee
    /// de aquí.
    var selectedAccountIDs: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedAccountIDs }
        set { SessionState.shared.selectedAccountIDs = newValue }
    }

    /// Conveniencia para las **escrituras** que son de una cuenta por diseño:
    /// el tap del carrusel en modo incluir (elegir ésta reemplaza el filtro) y
    /// limpiar el filtro entero con `= nil` —el setter hace `removeAll()`, así
    /// que la X del chip borra las N, no solo una—.
    ///
    /// **No la uses para leer ni para calcular.** `.first` de un `Set` no es
    /// estable, y con dos cuentas filtradas devuelve una arbitraria: ése era
    /// exactamente el bug por el que el Panel y Distribución mostraban saldos
    /// distintos. Para filtrar, `selectedAccountIDs`.
    ///
    /// El formulario de transacción ya no la lee: su cuenta precargada sale de
    /// `TransactionAccountPrefillLogic` con el conjunto y el modo (UX 2.2 · L2-1).
    var selectedAccountID: PersistentIdentifier? {
        // La tarjeta y sus líneas van juntas en el conjunto (entrega 3): el representante es la tarjeta, no una línea.
        get { SessionState.shared.representativeAccountID(in: SessionState.shared.selectedAccountIDs) }
        set {
            SessionState.shared.selectedAccountIDs.removeAll()
            if let id = newValue { SessionState.shared.selectedAccountIDs.insert(id) }
        }
    }

    var selectedPeriod: DetailPeriod {
        get { SessionState.shared.selectedPeriod }
        set { SessionState.shared.selectedPeriod = newValue }
    }

    var customDateRange: DateInterval? {
        get { SessionState.shared.customDateRange }
        set { SessionState.shared.customDateRange = newValue }
    }

    // Widget Configuration Manager (delegated)
    let widgetConfig = WidgetConfigManager()

    // Computed property exposing the legacy JSON's widget configs (for `size`
    // only — order and visibility are SSOT'd in AppPreferences).
    var widgetConfigs: [WidgetConfig] {
        get { widgetConfig.configs }
        set { widgetConfig.configs = newValue }
    }

    // MARK: - Constants

    /// Minimum data points before applying moving average smoothing (avoids over-smoothing sparse data)
    private let movingAverageSmoothingThreshold = 30
    /// Window size for moving average calculation (14-day rolling average for yearly view)
    private let movingAverageWindowSize = 14

    // Note: Widget config persistence now handled by WidgetConfigManager

    // MARK: - Context Setup

    /// Sets the model context and optionally injects services.
    func setContext(
        _ context: ModelContext,
        exchangeRateService: ExchangeRateService? = nil,
        currencyConverter: CurrencyConverter? = nil,
        defaultCurrencyCode: String,
        sessionState: SessionState
    ) {
        boundStore.bind(context)
        if let service = exchangeRateService {
            self.exchangeRateService = service
        }
        if let converter = currencyConverter {
            self.currencyConverter = converter
        }
        self.defaultCurrencyCode = defaultCurrencyCode
        self.sessionState = sessionState
        if observedSessionFilters == nil { observeSessionFilters() }
    }

    // MARK: - Filtros de sesión

    /// Lo último que vio la observación de los filtros. `nil` mientras no observa.
    @ObservationIgnored private var observedSessionFilters: PanelSessionFilterKey?

    /// Los filtros de sesión recalculan el Panel desde aquí, no desde `onChange` en la vista. Medido el 2026-11-05 (lote
    /// P3, ticket `panel-stayed-filtered-after-removing-the-account-chip`): tras volver a primer plano, SwiftUI dejaba de
    /// reevaluar el modificador que los observaba cuando cambiaba SOLO `selectedAccountIDs`. Quitar el chip escribía
    /// `1 → 0` sin que nada se enterara, el `onChange` se quedaba con el 1 y los `0 → 1` siguientes le parecían «sin
    /// cambio»: el Panel seguía con las cifras filtradas hasta relanzar. `withObservationTracking` no depende del
    /// repintado: se arma de nuevo en cada cambio.
    private func observeSessionFilters() {
        guard let sessionState else {
            observedSessionFilters = nil
            return
        }
        let current = withObservationTracking {
            PanelSessionFilterKey(sessionState)
        } onChange: { [weak self] in
            // `willSet`: el valor nuevo se lee en la vuelta siguiente del main actor.
            Task { @MainActor [weak self] in self?.sessionFiltersDidChange() }
        }
        observedSessionFilters = current
    }

    private func sessionFiltersDidChange() {
        let previous = observedSessionFilters
        observeSessionFilters()
        guard let previous, let current = observedSessionFilters, current != previous else { return }
        inferNatureFromSelection(previous: previous, current: current)
        recalculateData()
    }

    /// Elegir solo categorías, subcategorías o necesidades de gasto (o solo de ingreso) deja la naturaleza a juego. Lo
    /// hacían los `onChange` de `PanelSessionObservers` (retirado), y con ellos dormidos también se perdía.
    private func inferNatureFromSelection(previous: PanelSessionFilterKey, current: PanelSessionFilterKey) {
        guard let sessionState else { return }
        if current.categoryIDs != previous.categoryIDs, !current.categoryIDs.isEmpty {
            let selected = categories.filter { current.categoryIDs.contains($0.persistentModelID) }
            if !selected.isEmpty {
                if selected.allSatisfy({ !$0.isIncome }) {
                    sessionState.selectedTransactionNatures = [.expense]
                } else if selected.allSatisfy({ $0.isIncome }) {
                    sessionState.selectedTransactionNatures = [.income]
                }
            }
        }
        if current.needs != previous.needs, !current.needs.isEmpty {
            sessionState.selectedTransactionNatures = [.expense]
        }
        if current.subcategoryIDs != previous.subcategoryIDs, !current.subcategoryIDs.isEmpty {
            let selected = allSubcategories.filter { current.subcategoryIDs.contains($0.persistentModelID) }
            if !selected.isEmpty {
                if selected.allSatisfy({ !$0.safeCategory.isIncome }) {
                    sessionState.selectedTransactionNatures = [.expense]
                } else if selected.allSatisfy({ $0.safeCategory.isIncome }) {
                    sessionState.selectedTransactionNatures = [.income]
                }
            }
        }
    }

    func loadData() {
        loadData(stamp: currentDataStamp(), preloadedTransactions: nil)
    }

    /// `preloadedTransactions`: los movimientos ya leídos por tramos (`fetchTransactionsInSlices`, YALA-IOS-K); `nil`
    /// los lee aquí de una vez. `stamp` se toma ANTES de leer nada, también antes de los tramos: un guardado que llegue
    /// durante la lectura cuenta como cambio en la vuelta.
    private func loadData(stamp: PanelDataStamp, preloadedTransactions: [TransactionItem]?) {
        guard let context = modelContext else { return }
        cargarListas(stamp: stamp, preloadedTransactions: preloadedTransactions, context: context)
        aplicarGruposYHuerfanos(transactions.filter(CargaPanelPorTramos.importaAGruposOHuerfanos), context: context)
        cargarPlanificacion(context: context)
        // Pre-compute account balances (not period-dependent — only changes when transactions change)
        calculateAccountBalances()
        terminarCarga()
    }

    /// La misma carga que `loadData(stamp:preloadedTransactions:)`, con los movimientos ya leídos por tramos, cediendo el
    /// hilo principal entre paso y paso y dentro de los recorridos largos (lote 8 de eficiencia, 27-nov-2026). Con 16.004
    /// movimientos en el iPhone 14 la carga de una vez dejaba un bloque de ~0,55 s en el arranque: el ajuste de grupos y el
    /// recuento de huérfanos recorrían los 16 k, y los saldos de las cuentas y las líneas de Grupos otra vez. Ahora una
    /// pasada por tramos aparta las filas que miran los dos primeros (`CargaPanelPorTramos.importaAGruposOHuerfanos`) y
    /// otra suma saldos y líneas a la vez. Son los mismos pasos y el mismo orden que la carga de una vez, y las mismas
    /// funciones: `CargaPanelParidadTests` lo compara con el código previo.
    ///
    /// `false` si se cortó (se canceló, la app se fue, un guardado borró movimientos de la mano): quien llama no calcula.
    /// Cortada sin cancelar, se apunta el trabajo a medias o se pide la recarga, como hace `finishRecalculation`.
    private func cargarPorTramos(stamp: PanelDataStamp, cargados: [TransactionItem]) async -> Bool {
        guard let context = modelContext else { return true }
        let marcas = MarcasCargaPanel()
        savesAtCalculationCheck = StoreSaveCounter.shared.count
        calculationLostRowsToADeletion = false
        let cesion = CesionDelHilo { [weak self] in
            self?.calculationContinues(context: context) ?? false
        }
        var completada = false
        defer {
            cesion.cerrar()
            marcas.terminar(completada: completada, cesion: cesion)
        }
        do {
            cargarListas(stamp: stamp, preloadedTransactions: cargados, context: context)
            try await cesion.cederSiToca()
            var filasGrupo: [TransactionItem] = []
            try await CalculadorasPorTramos.recorrer(transactions, cesion: cesion) { tx in
                if CargaPanelPorTramos.importaAGruposOHuerfanos(tx) { filasGrupo.append(tx) }
            }
            aplicarGruposYHuerfanos(filasGrupo, context: context)
            try await cesion.cederSiToca()
            cargarPlanificacion(context: context)
            try await cesion.cederSiToca()
            try await calculateAccountBalances(cesion: cesion)
            terminarCarga()
            completada = true
            return true
        } catch {
            // Cancelado: quien canceló ya soltó la tarea y apuntó el trabajo a medias.
            guard !Task.isCancelled else { return false }
            recalculateTask = nil
            if calculationLostRowsToADeletion {
                calculationLostRowsToADeletion = false
                scheduleRecalculation(reload: true)
            } else {
                hasInterruptedWork = true
            }
            return false
        }
    }

    /// Paso 1 de la carga: la firma, las listas pequeñas y los movimientos.
    private func cargarListas(stamp: PanelDataStamp, preloadedTransactions: [TransactionItem]?, context: ModelContext) {
        lastLoadStamp = stamp
        firmaUltimaCarga = firmaCargaEnCurso ?? firma(de: stamp)
        firmaCargaEnCurso = nil
        stampCargaEnCurso = nil

        // Equality checks prevent unnecessary @Observable notifications, which break the
        // loadData → onChange(of: transactions) → recalculateData → loadData feedback loop.

        var accountsDesc = FetchDescriptor<Account>(sortBy: [SortDescriptor(\.name)])
        accountsDesc.fetchLimit = 100
        do {
            let fetched = try context.fetch(accountsDesc)
            if fetched != loadedAccounts { loadedAccounts = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading accounts: \(error)")
            #endif
        }

        var tagsDesc = FetchDescriptor<Tag>(sortBy: [SortDescriptor(\.name)])
        tagsDesc.fetchLimit = 200
        do {
            let fetched = try context.fetch(tagsDesc)
            if fetched != tags { tags = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading tags: \(error)")
            #endif
        }

        var categoriesDesc = FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortOrder)])
        categoriesDesc.fetchLimit = 100
        do {
            let fetched = try context.fetch(categoriesDesc)
            if fetched != categories { categories = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading categories: \(error)")
            #endif
        }

        var subcategoriesDesc = FetchDescriptor<Subcategory>(sortBy: [SortDescriptor(\.name)])
        subcategoriesDesc.fetchLimit = 500
        do {
            let fetched = try context.fetch(subcategoriesDesc)
            if fetched != allSubcategories { allSubcategories = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading subcategories: \(error)")
            #endif
        }

        // Fetch ALL transactions — no fetchLimit. The previous 2000-row cap dropped the
        // oldest records, which corrupted the running balance in the Trend widget
        // (visible as a constant vertical offset vs. Statistics → Tendencias).
        do {
            // Lo que espera su borrado con «Deshacer» no cuenta en ninguna cifra (`RecordPendingDeletion`).
            let all = try preloadedTransactions ?? context.fetch(Self.allTransactionsDescriptor)
            let fetched = RecordPendingDeletion.shared.visible(all)
            if fetched != transactions { transactions = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading transactions: \(error)")
            #endif
        }
    }

    /// Paso 2 de la carga: el ajuste de los gastos de grupo y el recuento de movimientos sin cuenta, sobre `filas`: las
    /// de `transactions` que esas dos funciones miran (`CargaPanelPorTramos.importaAGruposOHuerfanos`), en su orden.
    private func aplicarGruposYHuerfanos(_ filas: [TransactionItem], context: ModelContext) {
        // Reconstruir la proyección de netos de grupo desde el set MÁS AMPLIO (`transactions`,
        // con AMBAS hermanas del bridge). `transactions` solo cambia aquí → `statsAdjustment`
        // queda siempre fresco ANTES de cualquier cálculo de widget (contexto y Hero).
        // Desde el lote 8 de eficiencia recibe solo las filas que mira: las dos hermanas llevan puntero de grupo, así que
        // siguen dentro, y una fila con cuenta y sin puntero no cambia ni el ajuste ni el recuento.
        statsAdjustment = GroupBridgeStatsAdjustment.build(from: filas, context: context)

        // Movimientos sin cuenta (card `tablero-los-movimientos-que-quedaron-sin-cuenta-sovw`): se recuentan en CADA
        // recarga, no una vez, para que el aviso enseñe también los que llegan tarde por sync tras eliminar su cuenta
        // (card `tablero-eliminar-una-cuenta-todavia-puede-dejar-mjzx`). Se recuenta aunque `transactions` no cambie:
        // mover uno le cambia la cuenta en sitio, y el array sigue siendo el mismo.
        let orphans = OrphanedRecordsService.orphanCount(in: filas, context: context)
        if orphans != orphanedRecordCount { orphanedRecordCount = orphans }
    }

    /// Paso 3 de la carga: presupuestos, pagos planificados, borradores y el rango de fechas.
    private func cargarPlanificacion(context: ModelContext) {
        var budgetsDesc = FetchDescriptor<Budget>(
            predicate: #Predicate<Budget> { $0.isActive },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        budgetsDesc.fetchLimit = 50
        do {
            let fetched = try context.fetch(budgetsDesc)
            if fetched != budgets { budgets = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading budgets: \(error)")
            #endif
        }

        var paymentsDesc = FetchDescriptor<ScheduledPayment>(
            sortBy: [SortDescriptor(\.nextDueDate)]
        )
        paymentsDesc.fetchLimit = 200
        do {
            // Un pago que espera su borrado con «Deshacer» no cuenta en ninguna cifra (`ScheduledPaymentPendingDeletion`).
            let fetched = ScheduledPaymentPendingDeletion.shared.visible(try context.fetch(paymentsDesc))
            if fetched != scheduledPayments { scheduledPayments = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading scheduled payments: \(error)")
            #endif
        }

        var draftsDesc = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { $0.statusRaw == "pending" }
        )
        draftsDesc.fetchLimit = 100
        do {
            // Sin los gastos de grupo quitados de la Bandeja en este teléfono: el contador del Panel es el de la Bandeja.
            let fetched = InboxGroupDraftsHiddenHere.visible(try context.fetch(draftsDesc), context: context)
            if fetched != pendingDrafts { pendingDrafts = fetched }
        } catch {
            #if DEBUG
            print("PanelViewModel: Error loading pending drafts: \(error)")
            #endif
        }

        // Pre-compute transaction date range — O(1) since transactions are sorted by date desc
        let newStart = transactions.last?.date ?? .now
        let newEnd = transactions.first?.date ?? .now
        if newStart != transactionDateRange.start || newEnd != transactionDateRange.end {
            transactionDateRange = (start: newStart, end: newEnd)
        }
    }

    /// Último paso de la carga: la espera de la cuenta y `isReady`.
    private func terminarCarga() {
        // Card c8i9: mientras la cuenta llega de la nube, el esqueleto y no un Panel en S/ 0.
        updateAccountDataWait()
        let ready = !accountDataWait.isWaiting
        if isReady != ready { isReady = ready }
        // Qué esqueleto pinta el próximo arranque: la forma con filas si hoy hay datos (`PanelSkeletonMemory`).
        if ready { PanelSkeletonMemory.record(accountCount: accounts.count, transactionCount: transactions.count) }
    }

    // MARK: - Espera de la cuenta (card c8i9)

    /// En qué punto está la espera a los datos de la cuenta (`PanelAccountDataWait`). Mientras espera, `isReady` es
    /// `false` y el Panel enseña su esqueleto.
    @ObservationIgnored private(set) var accountDataWait: PanelAccountDataWait = .idle
    @ObservationIgnored private var accountDataWaitTask: Task<Void, Never>?
    /// Lo que la espera lee del motor. Sustituible en los tests.
    @ObservationIgnored var accountDataWaitInputs: @MainActor () -> (cloudEngineActive: Bool, firstPullCompleted: Bool,
                                                                     attestVerdictIsTerminal: Bool) = {
        (CloudSyncFlags.storageMode == .cloud,
         SyncQuiescenceCoordinator.shared.hasCompletedFirstPull,
         GroupsAttestStreakStore.isTerminal())
    }

    /// El motor está parado hasta que se vuelva a iniciar sesión: no bajará nada (bugs de cuenta nube, 2026-11-25). Aparte
    /// de `accountDataWaitInputs` para no cambiar su forma. Sustituible en los tests.
    @ObservationIgnored var accountDataWaitEngineWaitsForSignIn: @MainActor () -> Bool = {
        SyncSignInBannerLogic.engineWaitsForSignIn(
            state: CloudSyncRuntime.shared?.state, hasSession: CloudAuthService.shared.hasSession)
    }

    private func nextAccountDataWait(now: Date = .now) -> PanelAccountDataWait {
        let inputs = accountDataWaitInputs()
        let waitsForSignIn = accountDataWaitEngineWaitsForSignIn()
        let justEntered = AccountEntryPanelWait.isArmed(now: now)
        let next = accountDataWait.next(
            hasAccounts: !loadedAccounts.isEmpty,
            cloudEngineActive: inputs.cloudEngineActive,
            firstPullCompleted: inputs.firstPullCompleted,
            attestVerdictIsTerminal: inputs.attestVerdictIsTerminal,
            engineWaitsForSignIn: waitsForSignIn,
            justEnteredAccount: justEntered,
            now: now)
        // La entrada se consume al empezar a esperar (la espera ya se sostiene sola) o cuando el motor ya no trae nada.
        if justEntered, next.isWaiting || inputs.firstPullCompleted || inputs.attestVerdictIsTerminal || waitsForSignIn {
            AccountEntryPanelWait.disarm()
        }
        return next
    }

    private func updateAccountDataWait() {
        accountDataWait = nextAccountDataWait()
        if accountDataWait.isWaiting {
            watchAccountDataWait()
        } else {
            accountDataWaitTask?.cancel()
            accountDataWaitTask = nil
        }
    }

    /// El primer tirón del motor no avisa a nadie si no trae nada (una cuenta vacía), y el techo vence sin ningún aviso:
    /// se mira cada segundo y, al acabar la espera, se recarga.
    private func watchAccountDataWait() {
        guard accountDataWaitTask == nil else { return }
        accountDataWaitTask = Task { @MainActor [weak self] in
            while true {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard let self else { return }
                let next = self.nextAccountDataWait()
                self.accountDataWait = next
                guard next.isWaiting else {
                    self.accountDataWaitTask = nil
                    self.reloadAndRecalculate()
                    return
                }
            }
        }
    }

    // MARK: - Widget Data (struct-backed — reduces observation surface)

    /// Saldo total agregado del Panel ("Tienes X en N cuentas"), recalculado
    /// SIEMPRE — independiente de la visibilidad del widget de Tendencias (cuyo
    /// `trendChart.currentBalance` solo se actualiza si el widget está visible).
    var panelTotalBalance: Double = 0

    /// El saldo de `panelTotalBalance` ya salió de un cálculo. Con él basta para enseñar el saldo grande: no espera al pase
    /// por tramos del hero, que cada guardado corta y vuelve a empezar (barrido de la build 8, `PanelHeroFigureLogic.showsHero`).
    private(set) var hasCalculatedBalance = false

    /// Presupuestos y pagos planificados, que se calculan una etapa después del saldo, ya salieron una vez. Hasta entonces
    /// sus widgets no pueden decir «sin datos» (YAL-779). Sube también con esos widgets ocultos o sin nada que enseñar.
    private(set) var hasCalculatedPlanning = false

    /// Si el saldo total del panorama se compuso con alguna tasa que no era la de hoy. Este número
    /// es el caso más puro de conversión en vivo —agrupa saldos por divisa nativa y los pasa al TC
    /// ACTUAL, sin ningún monto guardado en el que apoyarse—, así que su señal viene entera del
    /// converter.
    var panelTotalBalanceIsApproximate: Bool = false

    /// Las cuentas que ha sumado `panelTotalBalance`. Salen del MISMO `Breakdown`, así que el «en N
    /// cuentas» del panorama cuenta lo que se suma: con el Panel filtrado a una cuenta decía «en 3
    /// cuentas» junto al saldo de una (auditoría UX 2.2, lote 3, B2).
    var panelTotalAccountIDs: Set<PersistentIdentifier> = []

    /// Ganancia/pérdida cambiaria del saldo que el Panel está enseñando, o `nil` si el usuario no
    /// tiene dinero en divisa extranjera. Sale del MISMO `Breakdown` que `panelTotalBalance`, así
    /// que la card explica exactamente el número de arriba y no otro parecido.
    var fxPnLSummary: FXPnLLogic.Summary?

    var trendChart = PanelTrendData()
    var categoriesWidget = PanelCategoriesData()
    var subcategoriesWidget = PanelSubcategoriesData()
    var needWidget = PanelNeedData()
    var cashFlowWidget = PanelCashFlowData()
    var budgetsWidget = PanelBudgetsData()
    var exchangeRateWidget = PanelExchangeRateData()
    var scheduledPaymentsWidget = PanelScheduledPaymentsData()
    var healthWidget = PanelHealthData()
    var heroWidget = PanelHeroData()
    var heroPeriodWidget = PanelHeroPeriodData()
    var weekdayWidget = PanelWeekdayData()
    var periodComparisonWidget = PanelPeriodComparisonData()
    var tagsWidget = PanelTagsData()

    // Pre-computed account data — eliminates passing [TransactionItem] to AccountsCarouselView
    private(set) var accountBalances: [PersistentIdentifier: Double] = [:]
    /// Card extra (2026-11-03): lo que cada grupo aporta a las cuentas de sistema activas, para las líneas de la tarjeta
    /// «Grupos». Se calcula con los saldos (`calculateAccountBalances`): mismos movimientos, mismo corte de hoy.
    private(set) var groupAccountLines: [GroupsAccountCardLogic.GroupLine] = []
    private(set) var accountPeriodExpenses: [PersistentIdentifier: Double] = [:]

    // Pre-computed transaction date range — eliminates iterating all transactions in body eval
    private(set) var transactionDateRange: (start: Date, end: Date) = (.now, .now)

    // Backward-compatible read-only accessors (do NOT create independent observers)
    var topSpendingCategories: [CategorySpendingSummary] { categoriesWidget.topSpendingCategories }
    var previousCategoriesTotalAmount: Double? { categoriesWidget.previousTotalAmount }
    var categoriesTotalIsApproximate: Bool { categoriesWidget.totalIsApproximate }
    var topSubcategories: [SubcategorySpendingSummary] { subcategoriesWidget.topSubcategories }
    var previousSubcategoriesTotalAmount: Double? { subcategoriesWidget.previousTotalAmount }
    var subcategoriesTotalIsApproximate: Bool { subcategoriesWidget.totalIsApproximate }
    var topTags: [TagSpendingSummary] { tagsWidget.topTags }
    var previousTagsTotalAmount: Double? { tagsWidget.previousTotalAmount }
    var tagsTotalIsApproximate: Bool { tagsWidget.totalIsApproximate }
    var needTrendPoints: [NeedTrendPoint] { needWidget.needTrendPoints }
    var previousNeedTotalAmount: Double? { needWidget.previousTotalAmount }
    var previousNeedAmounts: [SubcategoryNeed: Double] { needWidget.previousAmounts }
    var cashFlowSummary: CashFlowSummary? { cashFlowWidget.cashFlowSummary }
    var cashFlowPreviousNet: Double? { cashFlowWidget.previousNetFlow }
    var cashFlowPreviousNetIsApproximate: Bool { cashFlowWidget.previousNetFlowIsApproximate }
    var latestRecords: [TransactionItem] { _latestRecords }
    var topBudgetSummaries: [BudgetSummary] { budgetsWidget.topBudgetSummaries }
    var hasBudgetsButNoFavorites: Bool { budgetsWidget.hasBudgetsButNoFavorites }
    var budgetSpentApproximateMagnitudes: [PersistentIdentifier: Double] { budgetsWidget.spentApproximateMagnitudes }
    var exchangeRateWidgetData: ExchangeRateWidgetData? { exchangeRateWidget.exchangeRateWidgetData }
    var exchangeRateGrouping: TrendGrouping { exchangeRateWidget.exchangeRateGrouping }
    var processedTrendPoints: [BarPoint] { trendChart.processedTrendPoints }
    var rawTrendPoints: [BarPoint] { trendChart.rawTrendPoints }
    var processedYDomain: ClosedRange<Double> { trendChart.processedYDomain }
    var trendLiveAnchor: BarPoint? { trendChart.trendLiveAnchor }
    var trendLiveAnchorBreakdown: [String: Decimal]? { trendChart.trendLiveAnchorBreakdown }
    var trendLiveAnchorIsApproximate: Bool { trendChart.trendLiveAnchorIsApproximate }
    var trendFinalBalanceIsApproximate: Bool { trendChart.trendFinalBalanceIsApproximate }
    var trendProjection: ProjectedFlowCalculator.Projection? { trendChart.trendProjection }
    var trendPeriodStartBalance: Double? { trendChart.trendPeriodStartBalance }
    var trendPeriodStartIsApproximate: Bool { trendChart.trendPeriodStartIsApproximate }
    var trendTotalIncomeIsApproximate: Bool { trendChart.trendTotalIncomeIsApproximate }
    var trendTotalExpenseIsApproximate: Bool { trendChart.trendTotalExpenseIsApproximate }
    var trendBalanceApproximateMagnitudes: [Date: Double] { trendChart.trendBalanceApproximateMagnitudes }
    var currentInterval: DateInterval { trendChart.currentInterval }
    var currentPeriod: DetailPeriod { trendChart.currentPeriod }
    var trendTotalIncome: Double { trendChart.trendTotalIncome }
    var trendTotalExpense: Double { trendChart.trendTotalExpense }
    var trendFinalBalance: Double { trendChart.trendFinalBalance }
    var trendGrouping: TrendGrouping { trendChart.trendGrouping }
    var dataTrendType: TrendType { trendChart.dataTrendType }
    var currentBalance: Double { trendChart.currentBalance }
    var cashFlowGrouping: TrendGrouping { cashFlowWidget.cashFlowGrouping }
    var needGrouping: TrendGrouping { needWidget.needGrouping }

    var chartTransactions: [ChartTransaction] = []

    // Stored separately — SwiftData model identity comparison may miss in-place mutations
    private var _latestRecords: [TransactionItem] = []
    var subcategoriesWidgetFilter: PersistentIdentifier?

    var selectedSubcategoryIDs: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedSubcategoryIDs }
        set { SessionState.shared.selectedSubcategoryIDs = newValue }
    }

    var selectedBudgetID: PersistentIdentifier? {
        SessionState.shared.selectedBudgetID
    }

    /// Las necesidades del filtro. Un CONJUNTO: Registros › Filtros admite varias, y con `.first` el chip y el widget
    /// de necesidades enseñaban una sola (card 2y7e, `NeedSelectionLogic`).
    var selectedNeeds: Set<SubcategoryNeed> {
        get { SessionState.shared.selectedNeeds }
        set { SessionState.shared.selectedNeeds = newValue }
    }

    var selectedTags: Set<PersistentIdentifier> {
        get { SessionState.shared.selectedTags }
        set { SessionState.shared.selectedTags = newValue }
    }

    var selectedCurrencies: Set<CurrencyCode> {
        get { SessionState.shared.selectedCurrencies }
        set { SessionState.shared.selectedCurrencies = newValue }
    }

    var amountCondition: AmountFilterCondition {
        get { SessionState.shared.amountCondition }
        set { SessionState.shared.amountCondition = newValue }
    }

    var searchText: String {
        get { SessionState.shared.searchText }
        set { SessionState.shared.searchText = newValue }
    }

    var selectedTransactionNatures: Set<TransactionNature> {
        get { SessionState.shared.selectedTransactionNatures }
        set { SessionState.shared.selectedTransactionNatures = newValue }
    }

    /// Cómo está una cuenta en el filtro: incluida, oculta o ninguna. Para pintar la tarjeta y decidir su menú.
    func accountMembership(_ id: PersistentIdentifier) -> EntityFilterMembership {
        EntityFilter(included: selectedAccountIDs, excluded: excludedAccountIDs).membership(of: id)
    }

    /// Las cuentas OCULTAS («Sin X»). Conviven con `selectedAccountIDs`, que son las incluidas (opción B, 2026-10-25).
    var excludedAccountIDs: Set<PersistentIdentifier> {
        get { SessionState.shared.excludedAccountIDs }
        set { SessionState.shared.excludedAccountIDs = newValue }
    }

    // Need, CashFlow, LatestRecords, Budgets — now struct-backed (see computed accessors above)

    // Scheduled Payments Widget State
    var scheduledPaymentsWidgetFilter: ScheduledPaymentsWidgetFilter = .all {
        didSet {
            if oldValue != scheduledPaymentsWidgetFilter {
                scheduleRecalculation(reload: false)
            }
        }
    }

    // ExchangeRate, Trend chart, KPI values — now struct-backed (see computed accessors above)
    /// Tracks the last period for which exchange rate was calculated (to avoid redundant recalculations)
    private var lastExchangeRatePeriod: DetailPeriod?

    /// Selected currencies to compare against the preferred currency (max 2).
    var selectedComparisonCurrencies: [CurrencyCode] = []

    typealias BarPoint = Yala.BarPoint

    // Loading State - tracks when heavy calculations are in progress
    var isCalculating: Bool = false

    /// Derive trendType from chip (single source of truth)
    /// Note: Auto-expense logic for category/subcategory filters is handled in PanelView onChange handlers
    /// which properly check if categories are expense-only before setting the filter.
    private func enforceTrendLock(sessionState: SessionState) {
        let resolved: TrendType
        if sessionState.isExpensesOnlyMode {
            resolved = .expense
        } else if sessionState.selectedTransactionNatures.count == 1 {
            if sessionState.selectedTransactionNatures.contains(.income) {
                resolved = .income
            } else {
                resolved = .expense
            }
        } else if sessionState.selectedTransactionNatures.isEmpty {
            resolved = .balance
        } else {
            return // mixed selection — keep current
        }
        // Guard: @Observable fires notifications even when value is identical,
        // which triggers onChange(of: trendType) → recalculateData → infinite loop.
        if resolved != trendType { trendType = resolved }
    }

    // MARK: - SessionState Synchronization (SSOT: Filters are now computed properties)
    // These functions are kept for backward compatibility but do minimal work
    // since filter properties now read/write directly to SessionState

    /// Sync non-filter state FROM SessionState (call on appear/resume)
    func syncFromSessionState(_ sessionState: SessionState) {
        let metric = convertMetricToTrendType(sessionState.selectedTrendMetric)
        if metric != trendType { trendType = metric }
        enforceTrendLock(sessionState: sessionState)
    }

    /// Sync non-filter state TO SessionState (call after changes)
    func syncToSessionState(_ sessionState: SessionState) {
        let metric = convertTrendTypeToMetric(self.trendType)
        // Guard: prevents onChange(of: selectedTrendMetric) → recalculateData loop
        if metric != sessionState.selectedTrendMetric {
            sessionState.selectedTrendMetric = metric
        }
    }

    /// Convert TrendMetric to TrendType
    private func convertMetricToTrendType(_ metric: TrendMetric) -> TrendType {
        switch metric {
        case .balance: return .balance
        case .income: return .income
        case .expense: return .expense
        }
    }

    /// Convert TrendType to TrendMetric
    private func convertTrendTypeToMetric(_ type: TrendType) -> TrendMetric {
        switch type {
        case .balance: return .balance
        case .income: return .income
        case .expense: return .expense
        }
    }

    // MARK: - Dependencies / Configuration

    init() {
        // WidgetConfigManager loads its own configs in init
        loadExchangeRateCurrencySelection()
    }

    // MARK: - Widget Logic

    /// Visible widgets of a section, driven by `AppPreferences.panel<Section>Order/Hidden`
    /// (SSOT since P20-03). The function is self-healing:
    ///  - filters raw values that don't belong to this section (foreign / corrupt entries)
    ///  - dedupes duplicates
    ///  - appends known section defaults missing from stored order (widget types added in
    ///    future versions appear at the tail automatically)
    ///  - excludes entries listed in `panel<Section>Hidden`
    /// Then maps each `WidgetType` to its `WidgetConfig` in `widgetConfigs` (preserving
    /// legacy `size`) or synthesizes a default one if missing.
    ///
    /// Bootstrap fallback: when `appPreferences` is still nil (e.g. first frame before
    /// `setAppPreferences` is called), returns the legacy filter so render is never
    /// empty. The next frame, after injection, re-renders with the real state.
    func activeWidgets(in section: PanelSectionKind) -> [WidgetConfig] {
        guard appPreferences != nil else {
            // Bootstrap fallback — legacy filter.
            return widgetConfigs.filter { $0.type.panelSection == section && $0.isVisible }
        }
        let hidden = Set(draftHidden[section] ?? appPreferences?.hidden(for: section) ?? [])
        let visibleRaw = buildOrderedRawWidgets(for: section).filter { !hidden.contains($0) }

        return visibleRaw.compactMap { raw -> WidgetConfig? in
            guard let type = WidgetType(rawValue: raw) else { return nil }
            if let existing = widgetConfigs.first(where: { $0.type == type }) {
                // Legacy `isVisible` is overridden — per-section SSOT already filtered hidden.
                var config = existing
                config.isVisible = true
                return config
            }
            return WidgetConfig(id: UUID(), type: type, isVisible: true, size: PanelDefaults.size(for: type))
        }
    }

    /// Full ordered list of widget types in a section (visible + hidden), draft-or-persisted.
    /// Used by `PanelSectionPreferencesSheet` to render every row (including hidden ones
    /// with their toggle off).
    func orderedWidgetTypes(in section: PanelSectionKind) -> [WidgetType] {
        buildOrderedRawWidgets(for: section).compactMap { WidgetType(rawValue: $0) }
    }

    /// Orders Panel sections per user preference: anchored sections first
    /// (`accounts`, `health`), then reorderables in `panelSectionsOrder` order
    /// (fallback: default `reorderableSections` order). Sections visible but
    /// not present in the stored order are appended at the end (defensive:
    /// future `PanelSectionKind` cases added in app updates land at the bottom).
    func orderedPanelSections(_ visibleSections: [PanelSectionKind]) -> [PanelSectionKind] {
        let visibleSet = Set(visibleSections)
        guard let prefs = appPreferences else {
            return visibleSections
        }
        return prefs.orderedSectionKinds().filter { visibleSet.contains($0) }
    }

    /// Self-healing resolution of the per-section widget order:
    /// 1. Pull stored order (draft-or-persisted); empty on fresh install.
    /// 2. Drop raw values foreign to this section (corruption guard).
    /// 3. Deduplicate.
    /// 4. Append section defaults missing from stored order (widget types added in
    ///    future app versions appear at the tail automatically).
    private func buildOrderedRawWidgets(for section: PanelSectionKind) -> [String] {
        let sectionTypes = WidgetType.defaultWidgets(in: section)
        let sectionRawValues = Set(sectionTypes.map(\.rawValue))

        let stored = draftOrder[section] ?? appPreferences?.order(for: section) ?? []
        var seen: Set<String> = []
        var orderedRaw: [String] = []
        for raw in stored where sectionRawValues.contains(raw) && !seen.contains(raw) {
            seen.insert(raw)
            orderedRaw.append(raw)
        }
        for type in sectionTypes where !seen.contains(type.rawValue) {
            orderedRaw.append(type.rawValue)
        }
        return orderedRaw
    }

    /// True when a widget is currently marked visible (draft-or-persisted).
    func isWidgetHidden(_ type: WidgetType) -> Bool {
        let section = type.panelSection
        let hidden = draftHidden[section] ?? appPreferences?.hidden(for: section) ?? []
        return hidden.contains(type.rawValue)
    }

    /// True when a widget should render and compute. Checks both the section-level
    /// hidden flag (P20-02) and the per-widget hidden flag (P20-03). Consults draft
    /// so widgets stop computing immediately when toggled in the sheet, without
    /// waiting for the 200ms debounce.
    /// Permissive fallback during bootstrap: when `appPreferences` is nil, returns
    /// `true` to avoid incorrectly gating compute on the first frame.
    func isWidgetVisible(_ type: WidgetType) -> Bool {
        guard let prefs = appPreferences else { return true }
        let section = type.panelSection
        if prefs.resolvedSectionsHidden.contains(section.rawValue) { return false }
        let hidden = draftHidden[section] ?? prefs.hidden(for: section)
        return !hidden.contains(type.rawValue)
    }

    /// Inject AppPreferences. Called by `PanelView` in `.task` BEFORE `setContext(...)`
    /// so the first `performCalculation()` sees the real per-widget visibility state.
    func setAppPreferences(_ prefs: AppPreferences) {
        self.appPreferences = prefs
    }

    // MARK: - Widget Size (P20-11)

    /// Current `.medium` / `.large` size for a widget type.
    /// Cae al tamaño de `PanelDefaults` cuando el widget aún no está guardado
    /// (primer arranque antes de la inyección, o tipo añadido después del último
    /// guardado).
    ///
    /// Antes caía a `.medium` fijo, que para `trend` **no es un tamaño legal**
    /// (`supportedSizes == [.small, .large]`): el picker recibía un valor imposible
    /// y no seleccionaba ninguna opción. `PanelDefaults.size(for:)` sanea.
    func widgetSize(_ type: WidgetType) -> WidgetSize {
        widgetConfigs.first(where: { $0.type == type })?.size ?? PanelDefaults.size(for: type)
    }

    /// Updates the `.medium` / `.large` size for a widget type. Persists via
    /// `WidgetConfigManager.save()` (silent per-widget store — not the
    /// per-section SSOT). Triggers a recalculation so the widget renders at
    /// its new variant immediately.
    ///
    /// No-op when the widget type doesn't support size variants or when the
    /// value is already the requested one (the Equatable guard on
    /// `widgetConfigs = newValue` prevents spurious observer notifications).
    ///
    /// Widgets de Planificación (`budgets` + `scheduledPayments`) se
    /// sincronizan como par para garantizar un grid ordenado: si uno → `.small`,
    /// el otro también; si uno sube desde `.small` a M/L, el otro sale de small
    /// al tamaño más pequeño disponible que no sea small.
    func setWidgetSize(_ type: WidgetType, size: WidgetSize) {
        guard type.supportsSize else { return }
        // Fija los predeterminados antes de tocar el almacén de tamaños. Sin esto, un
        // cambio de tamaño durante la ventana pre-siembra crea el blob legacy
        // `panel_widget_configs_v1`, y su sola PRESENCIA desvía a
        // `PanelPreferencesMigration` por la rama de ACTUALIZACIÓN — que bucketiza ese
        // blob y no escribe `panelSectionsHidden` jamás. El usuario nuevo se quedaba
        // sin el curado de secciones por haber tocado un selector de tamaño.
        appPreferences?.materializePanelDefaultsIfNeeded()
        guard let idx = widgetConfigs.firstIndex(where: { $0.type == type }) else { return }
        guard widgetConfigs[idx].size != size else { return }
        var updated = widgetConfigs
        updated[idx].size = size
        widgetConfigs = updated
        widgetConfig.save()

        if type.panelSection == .planificacion, !isSyncingPair {
            syncPlanificacionPair(changedType: type, newSize: size)
        }
    }

    /// Flag privada — previene recursión infinita en el pair sync sin
    /// exponer un parámetro `skipPairSync` en la API pública de `setWidgetSize`.
    @ObservationIgnored private var isSyncingPair = false

    /// Restaura un widget al Panel eliminándolo del array `*Hidden` de su
    /// sección. No-op si ya está visible. Usa la SSOT de prefs (P20-03) — no
    /// muta `widgetConfigs.isVisible`, que es solo fallback de bootstrap.
    /// Inverso de la lógica que esconde widgets en `PanelSectionsConfigView`.
    func addWidgetToPanel(_ type: WidgetType) {
        guard let prefs = appPreferences else { return }
        let raw = type.rawValue
        let section = type.panelSection

        var hidden = prefs.hidden(for: section)
        guard let idx = hidden.firstIndex(of: raw) else { return }
        hidden.remove(at: idx)
        prefs.setHidden(hidden, for: section)
    }

    /// Sincroniza el tamaño del otro widget de Planificación con el que acaba
    /// de cambiar, manteniendo la invariante "ambos small" o "ambos no-small".
    private func syncPlanificacionPair(changedType: WidgetType, newSize: WidgetSize) {
        let otherType: WidgetType = (changedType == .budgets) ? .scheduledPayments : .budgets
        let otherCurrent = widgetSize(otherType)

        let targetSize: WidgetSize
        if newSize == .small {
            targetSize = .small
        } else {
            // Uno sube desde small → el otro sale de small al más pequeño
            // tamaño disponible que NO sea small. Si el otro ya está fuera
            // de small, no tocar (permite S↔M ↔ S↔L según preferencia).
            guard otherCurrent == .small else { return }
            targetSize = otherType.supportedSizes.first(where: { $0 != .small }) ?? .medium
        }

        guard otherCurrent != targetSize else { return }
        isSyncingPair = true
        setWidgetSize(otherType, size: targetSize)
        isSyncingPair = false
    }

    // MARK: - Section Preferences Mutators (P20-03)
    //
    // Draft state + 200ms debounce batches rapid reorder/toggle operations from
    // `PanelSectionPreferencesSheet`. Writes flush on sheet dismiss via
    // `flushPendingSectionWrites()`. Reset writes synchronously and clears drafts.

    private var draftOrder: [PanelSectionKind: [String]] = [:]
    private var draftHidden: [PanelSectionKind: [String]] = [:]
    private var pendingSectionWrites: [PanelSectionKind: Task<Void, Never>] = [:]

    private static let sectionWriteDebounce: Duration = .milliseconds(200)

    /// Reorder widgets within a section. Updates draft instantly (UI sees new order),
    /// debounces the AppPreferences write by 200ms to batch rapid drags. No-op drags
    /// (drop on same position) exit early — no draft mutation, no observer notification.
    func moveWidgetInSection(_ kind: PanelSectionKind, from source: IndexSet, to destination: Int) {
        let current = draftOrder[kind] ?? orderedWidgetTypes(in: kind).map(\.rawValue)
        var updated = current
        updated.move(fromOffsets: source, toOffset: destination)
        guard updated != current else { return }
        draftOrder[kind] = updated
        scheduleSectionWrite(for: kind)
    }

    /// Toggle per-widget visibility. Mutation is instant; persistence is debounced.
    /// Early-returns when the toggle is already in the requested state.
    func setWidgetHidden(_ type: WidgetType, hidden: Bool) {
        let kind = type.panelSection
        let current = draftHidden[kind] ?? appPreferences?.hidden(for: kind) ?? []
        let contains = current.contains(type.rawValue)
        guard contains != hidden else { return }
        var hiddenSet = Set(current)
        if hidden {
            hiddenSet.insert(type.rawValue)
        } else {
            hiddenSet.remove(type.rawValue)
        }
        draftHidden[kind] = Array(hiddenSet)
        scheduleSectionWrite(for: kind)
    }

    /// Restablece una sección a los predeterminados curados de `PanelDefaults`:
    /// orden, widgets ocultos y tamaños. Cancela el guardado pendiente, limpia el
    /// borrador y escribe de forma síncrona — el usuario espera que «Restablecer»
    /// surta efecto ya.
    ///
    /// Hasta ahora escribía `[]` en las dos listas, lo que hacía caer el render al
    /// auto-sanado de `buildOrderedRawWidgets` y **encendía todos** los widgets de la
    /// sección. Coincidía con los predeterminados solo mientras estos fueron «casi
    /// todo visible»; con el curado de cuatro widgets, ese botón los deshacía.
    ///
    /// Punto de entrada único: lo usan tanto el botón del sheet de preferencias de
    /// sección como el «Restablecer widgets de X» del sheet de configuración, que
    /// antes duplicaba el cuerpo sin cancelar el debounce ni limpiar el borrador.
    func resetSectionPreferences(_ kind: PanelSectionKind) {
        pendingSectionWrites[kind]?.cancel()
        pendingSectionWrites[kind] = nil
        draftOrder[kind] = nil
        draftHidden[kind] = nil
        appPreferences?.applyDefaults(for: kind)
        applyDefaultSizes(in: kind)
    }

    /// Devuelve los widgets de una sección a su tamaño de `PanelDefaults`.
    ///
    /// Un solo `save()` para toda la sección. Salta el pair-sync de Planificación a
    /// propósito: los tamaños curados ya cumplen su invariante («ambos pequeños o
    /// ninguno»), y dejarlo actuar dispararía escrituras cruzadas mientras el array
    /// se está reescribiendo entero.
    private func applyDefaultSizes(in kind: PanelSectionKind) {
        let types = Set(WidgetType.defaultWidgets(in: kind))
        guard !types.isEmpty else { return }

        var updated = widgetConfigs
        var changed = false
        for index in updated.indices where types.contains(updated[index].type) {
            let target = PanelDefaults.size(for: updated[index].type)
            guard updated[index].size != target else { continue }
            updated[index].size = target
            changed = true
        }

        guard changed else { return }
        widgetConfigs = updated
        widgetConfig.save()
    }

    /// Flushes all pending debounced writes synchronously. Called from sheet
    /// `.onDisappear` so drag-then-dismiss-quickly sequences never lose state.
    func flushPendingSectionWrites() {
        let pending = pendingSectionWrites
        pendingSectionWrites.removeAll()
        for (kind, task) in pending {
            task.cancel()
            commitDraft(for: kind)
        }
    }

    private func scheduleSectionWrite(for kind: PanelSectionKind) {
        pendingSectionWrites[kind]?.cancel()
        pendingSectionWrites[kind] = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.sectionWriteDebounce)
            guard !Task.isCancelled else { return }
            guard let self else { return }
            self.commitDraft(for: kind)
            self.pendingSectionWrites[kind] = nil
        }
    }

    private func commitDraft(for kind: PanelSectionKind) {
        guard let prefs = appPreferences else {
            draftOrder[kind] = nil
            draftHidden[kind] = nil
            return
        }
        if let order = draftOrder[kind] {
            prefs.setOrder(order, for: kind)
            draftOrder[kind] = nil
        }
        if let hidden = draftHidden[kind] {
            prefs.setHidden(hidden, for: kind)
            draftHidden[kind] = nil
        }
    }

    // We keep these as simple properties or computed ones based on what the View passes
    // or we can load them if we want to move AppStorage here (requires a wrapper or passing values).
    // For simplicity in MVVM with SwiftUI, we can keep AppStorage in View and sync,
    // OR use a PersistenceController.
    // However, to strictly follow the plan: "Move state variables... Move logic".

    // Let's handle the logic that doesn't depend on View-specific property wrappers like @Query directly,
    // or accept the data in methods.

    // MARK: - Computed Logic

    /// Returns active accounts sorted by the user's custom order.
    func orderedActiveAccounts(from accounts: [Account], sortOrderNames: [String]) -> [Account] {
        let activeAccounts = accounts.filter { !$0.isArchived }
        let indexByName = Dictionary(
            sortOrderNames.enumerated().map { ($1, $0) },
            uniquingKeysWith: { first, _ in first })

        return activeAccounts.sorted { a, b in
            let ia = indexByName[a.name]
            let ib = indexByName[b.name]

            switch (ia, ib) {
            case (let x?, let y?):
                return x < y
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                return a.name < b.name
            }
        }
    }

    /// Las cuentas activas agrupadas en tarjetas (tarjeta con varias divisas): una por principal o cuenta suelta, con
    /// sus líneas dentro. Los roles se resuelven sobre TODAS las cuentas, archivadas incluidas.
    func orderedActiveAccountCards(from accounts: [Account], sortOrderNames: [String]) -> [AccountCard<Account>] {
        let cards = orderedActiveAccounts(from: accounts, sortOrderNames: sortOrderNames)
            .accountCards(roles: accounts.lineRoles)
        // Card extra (2026-11-03): las cuentas de sistema de Grupos, en una sola tarjeta. Salvo con alguna de ellas en el
        // filtro de cuentas: la tarjeta junta varias cuentas que el filtro trata por separado, y marcada o atenuada por
        // una sola contradiría al saldo («La UI tiene que decir lo mismo que el número», `session-filters.md`). Con el
        // filtro puesto, cada una vuelve a su tarjeta.
        let filter = EntityFilter(included: selectedAccountIDs, excluded: excludedAccountIDs)
        let systemFiltered = accounts.contains {
            $0.isSystemAccount && filter.membership(of: $0.persistentModelID) != .none
        }
        return systemFiltered ? cards : GroupsAccountCardLogic.mergingSystemCards(cards, isSystem: \.isSystemAccount)
    }

    /// ¿La tarjeta es «Grupos»: TODAS las cuentas de sistema activas juntas (una sola, o las fusionadas)? Solo esa se
    /// llama «Grupos» y enseña las filas por grupo.
    func isGroupsCard(_ card: AccountCard<Account>) -> Bool {
        guard card.head.isSystemAccount else { return false }
        let active = Set(accounts.filter { $0.isSystemAccount && !$0.isArchived }.map(\.persistentModelID))
        return Set(card.members.map(\.persistentModelID)) == active
    }

    /// Lo de cada cuenta de la tarjeta en su divisa: saldo, o lo gastado en el período en modo «solo gastos».
    func lineAmounts(for card: AccountCard<Account>, isExpensesOnlyMode: Bool) -> [AccountCardLogic.LineAmount] {
        card.members.map { account in
            let id = account.persistentModelID
            let value = isExpensesOnlyMode ? accountPeriodExpenses[id] ?? 0 : accountBalances[id] ?? 0
            return AccountCardLogic.LineAmount(value: value, currencyCode: account.currencyCode)
        }
    }

    /// Calcula el balance mostrado: total de todas las cuentas o de **las
    /// cuentas filtradas** (vivo, TC actual sobre saldo nativo). En el total
    /// respeta `includeGroupsInPanelTotal`: con el toggle OFF excluye las cuentas
    /// sistema de grupos del agregado. Con un filtro de cuentas activo —una o
    /// varias— el toggle no aplica.
    /// Devuelve el desglose y no un `Double` a secas para que el llamador pueda además saber si
    /// alguna divisa se convirtió con una tasa que no era la de hoy — el número grande del
    /// panorama lleva «≈» cuando así es.
    func displayedBalanceInDefaultCurrency(
        accounts: [Account],
        transactions: [TransactionItem],
        defaultCurrencyCode: String
    ) -> LiveBalanceCalculator.Breakdown {
        LiveBalanceCalculator.liveBalanceBreakdown(
            accounts: accountsForDisplayedBalance(accounts),
            transactions: transactions,
            preferredCurrencyCode: defaultCurrencyCode,
            selectedAccountIDs: self.selectedAccountIDs,
            excludedAccountIDs: self.excludedAccountIDs
        )
    }

    /// Lo mismo, por tramos que ceden el hilo (el cálculo del Panel, lote 8 de eficiencia): misma suma
    /// (`SumaSaldoVivo`), mismas cuentas y mismos filtros.
    private func displayedBalanceInDefaultCurrency(
        accounts: [Account],
        transactions: [TransactionItem],
        defaultCurrencyCode: String,
        cesion: CesionDelHilo
    ) async throws -> LiveBalanceCalculator.Breakdown {
        try await CalculadorasPorTramos.saldoVivo(
            accounts: accountsForDisplayedBalance(accounts),
            transactions: transactions,
            preferredCurrencyCode: defaultCurrencyCode,
            selectedAccountIDs: self.selectedAccountIDs,
            excludedAccountIDs: self.excludedAccountIDs,
            cesion: cesion
        )
    }

    /// Las cuentas del saldo mostrado: con el interruptor de Grupos apagado y sin filtro de cuentas, sin las de Grupos.
    private func accountsForDisplayedBalance(_ accounts: [Account]) -> [Account] {
        PanelTotalAccountsLogic.accountsForTotal(
            accounts,
            includeGroups: appPreferences?.includeGroupsInPanelTotal ?? true,
            hasSelectedAccount: PanelTotalAccountsLogic.hasAccountFilter(selectedAccountIDs: self.selectedAccountIDs)
        )
    }

    /// Calculates the total expense for the currently displayed period (Year).
    func totalExpenseInDefaultCurrency(
        accounts: [Account],
        transactions: [TransactionItem],
        defaultCurrencyCode: String
    ) -> Double {

        // Use the calculated chartTransactions which are already filtered for Year & Eligible Accounts
        // But chartTransactions are 'ChartTransaction' type. We need the raw value.
        // Actually, 'chartTransactions' contains daily summaries.
        // We can just sum the 'expense' property of chartTransactions.

        return chartTransactions.reduce(0) { $0 + $1.expense }
    }

    /// Calculates total expenses for a specific account in the current period.
    /// Used in expenses-only mode to show "Spent" instead of balance.
    func expenseForPeriod(
        for account: Account,
        allTransactions: [TransactionItem]
    ) -> Double {
        let interval = panelDateInterval
        let total = allTransactions
            .filter { transaction in
                guard transaction.account?.persistentModelID == account.persistentModelID else { return false }
                guard interval.contains(transaction.date) else { return false }
                guard transaction.balanceAdjustmentType == nil else { return false }
                guard transaction.category?.isIncome == false else { return false }
                return true
            }
            .reduce(0.0) { $0 + abs($1.amount) }
        return total
    }

    /// Returns transactions filtered by the focused date, or all transactions if no focus.
    func transactions(filteredBy focusedDate: Date?, from allTransactions: [TransactionItem])
        -> [TransactionItem]
    {
        guard let focusedDate = focusedDate else {
            return allTransactions
        }
        let calendar = Calendar.current
        return allTransactions.filter {
            calendar.isDate($0.date, inSameDayAs: focusedDate)
        }
    }

    // MARK: - Navigation

    /// Navigates to a Statistics detail tab. Visibility (and the
    /// temporaryTab + delay dance for tabs hidden in "More") is handled by
    /// `SceneNavigation.selectMainTab(_:)`. Recibe la navegación de la ventana del Panel que lo pide.
    func navigateToStatistics(_ detailTab: DetailViewTab, in navigation: SceneNavigation) {
        navigation.selectedDetailTab = detailTab
        navigation.selectMainTab(.statistics)
    }

    /// Whether voice input can be used (requires active accounts and visible subcategories).
    var canUseVoiceInput: Bool {
        quickActionsState == .ready
    }

    /// Qué enseña la fila de acciones bajo el hero: la fila, «Crea tu primera cuenta» o «Crear categorías» (card omw5).
    var quickActionsState: PanelQuickActionsGateLogic.State {
        PanelQuickActionsGateLogic.state(
            hasActiveAccount: accounts.contains { !$0.isArchived },
            hasVisibleSubcategory: PanelQuickActionsGateLogic.hasPickableSubcategory(allSubcategories)
        )
    }

    /// «Crear categorías» del Panel: crea las de siempre si no hay ninguna propia, o pide abrir Ajustes › Categorías.
    func createCategoriesAction() -> PanelQuickActionsGateLogic.CreateCategoriesAction {
        let action = PanelQuickActionsGateLogic.createCategoriesAction(
            userCategoryCount: categories.filter { !$0.isSystem }.count)
        guard action == .seedDefaults, let context = modelContext else { return action }
        if seedDefaultCategoriesOnUserRequest(in: context) {
            SessionState.shared.incrementDataVersion()
        }
        return action
    }

    // MARK: - Layout Logic

    // Note: computeLayoutRows is now handled by WidgetConfigManager

    func ensureAccountsSortOrderConsistency(
        accounts: [Account],
        currentOrder: [String]
    ) -> [String] {
        let activeAccounts = accounts.filter { !$0.isArchived }
        let activeNames = activeAccounts.map { $0.name }

        if activeNames.isEmpty {
            return []
        }

        var newOrder = currentOrder.filter { activeNames.contains($0) }

        for name in activeNames where !newOrder.contains(name) {
            newOrder.append(name)
        }

        return newOrder
    }

    // MARK: - Trend Logic (Year Only - Tight Range)

    // MARK: - Trend Logic (Dynamic Period)

    /// Intervalo de fecha calculado basado en el periodo seleccionado:
    var panelDateInterval: DateInterval {
        // Use the centralized date interval logic from DetailPeriod models
        return selectedPeriod.dateInterval(customRange: customDateRange)
    }

    // MARK: - Trend & Balance Status Logic

    /// Las categorías y subcategorías OCULTAS: salen de las tartas y de los totales (las incluidas solo atenúan).
    var excludedCategoryIDs: Set<PersistentIdentifier> { SessionState.shared.excludedCategoryIDs }
    var excludedSubcategoryIDs: Set<PersistentIdentifier> { SessionState.shared.excludedSubcategoryIDs }

    /// Filtros por dimensión (incluidos + ocultos), para los recortes escritos a mano de las tartas del Panel.
    private var needFilter: EntityFilter<SubcategoryNeed> {
        EntityFilter(included: SessionState.shared.selectedNeeds, excluded: SessionState.shared.excludedNeeds)
    }
    private var currencyFilter: EntityFilter<CurrencyCode> {
        EntityFilter(included: selectedCurrencies, excluded: SessionState.shared.excludedCurrencies)
    }
    private var tagUUIDFilter: EntityFilter<UUID> {
        EntityFilter(
            included: Set(tags.filter { selectedTags.contains($0.persistentModelID) }.map(\.id)),
            excluded: Set(tags.filter { SessionState.shared.excludedTags.contains($0.persistentModelID) }.map(\.id))
        )
    }

    var selectedCategoryID: PersistentIdentifier? {
        get { SessionState.shared.selectedCategoryIDs.first }
        set {
            SessionState.shared.selectedCategoryIDs.removeAll()
            if let id = newValue { SessionState.shared.selectedCategoryIDs.insert(id) }
        }
    }

    // Trend State (standalone — not struct-backed because they're user-interactive)
    var balanceStatus: BalanceStatus = .unknown
    var historicalThreshold: Double = 0
    var trendType: TrendType = .balance
    var focusedDate: Date? = nil

    /// Calculates trend data and status based on the current period, selected account, and selected category.
    /// Refactored for smooth UX - all calculations done first, then state updated in one batch.
    /// Optimized with lazy evaluation - only calculates visible widgets.
    ///
    /// Por tramos (lote 4 de eficiencia, 26-nov-2026): los filtros del contexto recorren el historial en trozos y entre
    /// widget y widget se cede el hilo si el tramo pasó de 25 ms (`CesionDelHilo`). Lo calculado se publica al final, de
    /// una vez, como antes; si se corta, la etapa no publica y se conserva lo de antes hasta el próximo cálculo.
    func calculateTrendData(
        accounts: [Account],
        transactions: [TransactionItem],
        defaultCurrencyCode: String,
        context: ModelContext,
        sessionState: SessionState,
        cesion: CesionDelHilo
    ) async throws {
        // 1. Build shared calculation context
        marcasEnCurso?.etapa("tendencia.contexto")
        let calcContext = try await buildCalculationContext(
            accounts: accounts,
            transactions: transactions,
            defaultCurrencyCode: defaultCurrencyCode,
            cesion: cesion
        )
        try await cesion.cederSiToca()

        // Per-widget visibility (P20-03 promoted guards from section- to widget-level).
        let trendVisible = isWidgetVisible(.trend)
        let cashFlowVisible = isWidgetVisible(.cashFlow)
        let needVisible = isWidgetVisible(.expensesByNeed)
        let categoriesVisible = isWidgetVisible(.categoriesPie)
        let subcategoriesVisible = isWidgetVisible(.subcategoriesPie)
        let weekdayVisible = isWidgetVisible(.weekdayBar)
        let tagsVisible = isWidgetVisible(.tagsPie)

        // 2. Calculate widget data per visible widget

        // El saldo vivo del último punto de la curva (sin filtros de cuentas), por tramos y una sola vez: lo piden la
        // tendencia y la comparación con el período anterior, con las mismas cuentas y movimientos (lote 8 de eficiencia).
        var saldoVivoDeLaCurva: LiveBalanceCalculator.Breakdown?

        // Trend chart
        var newTrendPoints: (points: [BarPoint], rawPoints: [BarPoint], yDomain: ClosedRange<Double>)?
        var newTrendTotalIncome = trendTotalIncome
        var newTrendTotalExpense = trendTotalExpense
        var newTrendFinalBalance = trendFinalBalance
        var newTrendLiveAnchor: BarPoint? = nil
        var newTrendLiveAnchorBreakdown: [String: Decimal]? = nil
        var newTrendLiveAnchorIsApproximate = false
        var newTrendFinalBalanceIsApproximate = false
        var newTrendProjection: ProjectedFlowCalculator.Projection? = nil
        var newTrendPeriodStartBalance: Double? = nil
        var newTrendPeriodStartIsApproximate = false
        var newTrendTotalIncomeIsApproximate = false
        var newTrendTotalExpenseIsApproximate = false
        var newTrendBalanceApproximateMagnitudes: [Date: Double] = [:]
        marcasEnCurso?.etapa("tendencia.grafica")
        if trendVisible {
            // For balance, use all transactions (no date filter) to calculate running balance
            let transactionsForTrend = trendType == .balance
                ? calcContext.balanceTransactions
                : calcContext.filteredTransactions
            try await cesion.cederSiToca()
            let liveBalanceOverride = try await liveBalanceOverride(
                for: trendType, context: calcContext, cesion: cesion, memoria: &saldoVivoDeLaCurva)
            try await cesion.cederSiToca()
            marcasEnCurso?.etapa("tendencia.grafica.curva")
            let result = TrendDataProcessor.processTrendData(
                transactions: transactionsForTrend,
                accounts: calcContext.eligibleAccounts,
                metric: trendType,
                period: calcContext.period,
                grouping: calcContext.trendGrouping,
                interval: calcContext.effectiveInterval,
                currencyCode: calcContext.defaultCurrencyCode,
                adjustment: statsAdjustment,
                liveBalanceOverride: liveBalanceOverride,
                converter: calcContext.converter
            )
            newTrendPoints = (result.points, result.rawPoints, result.yDomain)
            newTrendTotalIncome = result.totalIncome
            newTrendTotalExpense = result.totalExpense
            newTrendFinalBalance = result.finalBalance
            newTrendLiveAnchor = result.liveAnchor
            newTrendLiveAnchorBreakdown = result.liveAnchorNativeBalances
            newTrendLiveAnchorIsApproximate = result.liveAnchorIsApproximate
            newTrendFinalBalanceIsApproximate = result.finalBalanceIsApproximate
            newTrendTotalIncomeIsApproximate = result.totalIncomeIsApproximate
            newTrendTotalExpenseIsApproximate = result.totalExpenseIsApproximate
            newTrendBalanceApproximateMagnitudes = result.balanceApproximateMagnitudes
            try await cesion.cederSiToca()
            marcasEnCurso?.etapa("tendencia.grafica.inicio")
            if trendType == .balance {
                // La misma fuente que «Empezaste con» del flujo de caja: el saldo antes del día 1, no el cierre del día 1.
                let inicio = PanelTrendSummaryLogic.periodStart(
                    accounts: calcContext.balanceAccounts,
                    transactions: calcContext.balanceTransactions,
                    currencyCode: calcContext.defaultCurrencyCode,
                    converter: calcContext.converter,
                    periodStart: calcContext.effectiveInterval.start,
                    now: .now,
                    calendar: .current
                )
                newTrendPeriodStartBalance = inicio?.value
                newTrendPeriodStartIsApproximate = inicio?.isApproximate ?? false
            }
            try await cesion.cederSiToca()
            marcasEnCurso?.etapa("tendencia.grafica.proyeccion")
            newTrendProjection = try await calculateTrendProjection(
                context: calcContext,
                realPoints: result.rawPoints,
                liveAnchorValue: result.liveAnchor?.value,
                modelContext: context,
                cesion: cesion
            )
        }

        // Categories — Distribución
        marcasEnCurso?.etapa("tendencia.widgets")
        try await cesion.cederSiToca()
        var newTopSpendingCategories = topSpendingCategories
        var newPreviousCategoriesTotal = categoriesWidget.previousTotalAmount
        var newCategoriesTotalIsApproximate = categoriesWidget.totalIsApproximate
        if categoriesVisible {
            let categoriesResult = calculateCategoriesWidget(context: calcContext)
            newTopSpendingCategories = categoriesResult.categories
            newPreviousCategoriesTotal = categoriesResult.previousTotal
            newCategoriesTotalIsApproximate = categoriesResult.totalIsApproximate
        }

        try await cesion.cederSiToca()
        // Subcategories — Distribución
        var newTopSubcategories = topSubcategories
        var newPreviousSubcategoriesTotal = subcategoriesWidget.previousTotalAmount
        var newSubcategoriesTotalIsApproximate = subcategoriesWidget.totalIsApproximate
        if subcategoriesVisible {
            let subcategoriesResult = calculateSubcategoriesWidget(context: calcContext)
            newTopSubcategories = subcategoriesResult.subcategories
            newPreviousSubcategoriesTotal = subcategoriesResult.previousTotal
            newSubcategoriesTotalIsApproximate = subcategoriesResult.totalIsApproximate
        }

        try await cesion.cederSiToca()
        // Cash Flow — Tendencias
        var newCashFlowSummary = cashFlowWidget.cashFlowSummary
        var newCashFlowPreviousNet = cashFlowWidget.previousNetFlow
        var newCashFlowPreviousNetIsApproximate = cashFlowWidget.previousNetFlowIsApproximate
        if cashFlowVisible {
            let cashFlowResult = calculateCashFlowWidget(context: calcContext)
            newCashFlowSummary = cashFlowResult.summary
            newCashFlowPreviousNet = cashFlowResult.previousNetFlow
            newCashFlowPreviousNetIsApproximate = cashFlowResult.previousNetFlowIsApproximate
        }

        try await cesion.cederSiToca()
        // Need Trend — Tendencias
        var newNeedTrendPoints = needWidget.needTrendPoints
        var newPreviousNeedTotal = needWidget.previousTotalAmount
        var newPreviousNeedAmounts = needWidget.previousAmounts
        if needVisible {
            let needResult = calculateNeedWidget(context: calcContext)
            newNeedTrendPoints = needResult.points
            newPreviousNeedTotal = needResult.previousTotal
            newPreviousNeedAmounts = needResult.previousAmounts
        }

        try await cesion.cederSiToca()
        if weekdayVisible {
            calculateWeekdayWidget(context: calcContext)
        }

        try await cesion.cederSiToca()
        if tagsVisible {
            calculateTagsWidget(context: calcContext)
        }

        try await cesion.cederSiToca()
        // Second page of the Trends carousel — same visibility guard as the trend chart
        if trendVisible {
            let metricaComparada = periodComparisonTrendType()
            let override = try await liveBalanceOverride(
                for: metricaComparada, context: calcContext, cesion: cesion, memoria: &saldoVivoDeLaCurva)
            calculatePeriodComparisonWidget(context: calcContext, liveBalanceOverride: override)
        }

        try await cesion.cederSiToca()
        // Latest Records — always computes (non-toggleable section)
        marcasEnCurso?.etapa("tendencia.saldo")
        let newLatestRecords = calculateLatestRecordsWidget(context: calcContext)
        try await cesion.cederSiToca()

        // 3. BATCH STATE UPDATE — Atomic struct assignments collapse ~21 individual
        // @Observable notifications into ~6 struct-level comparisons.
        enforceTrendLock(sessionState: sessionState)

        let newBreakdown = try await displayedBalanceInDefaultCurrency(
            accounts: accounts,
            transactions: transactions,
            defaultCurrencyCode: defaultCurrencyCode,
            cesion: cesion
        )
        let newBalance = (newBreakdown.convertedTotal as NSDecimalNumber).doubleValue
        // El saldo total del panorama debe reflejar cambios (toggle de grupos,
        // cuentas, TC) aunque el widget de Tendencias esté oculto — `trendChart`
        // de abajo solo se reasigna cuando `trendVisible`.
        if self.panelTotalBalance != newBalance { self.panelTotalBalance = newBalance }
        if !self.hasCalculatedBalance { self.hasCalculatedBalance = true }
        if self.panelTotalBalanceIsApproximate != newBreakdown.amountsAreApproximate {
            self.panelTotalBalanceIsApproximate = newBreakdown.amountsAreApproximate
        }
        if self.panelTotalAccountIDs != newBreakdown.eligibleAccountIDs {
            self.panelTotalAccountIDs = newBreakdown.eligibleAccountIDs
        }
        // Recorre las MISMAS cuentas que acaba de sumar el saldo (`eligibleAccountIDs` viaja en
        // el breakdown), así que la card explica el número de arriba y no otro parecido.
        let newFXPnL = FXPnLLogic.summary(transactions: transactions, breakdown: newBreakdown)
        if self.fxPnLSummary != newFXPnL { self.fxPnLSummary = newFXPnL }

        if trendVisible, let trendPoints = newTrendPoints {
            let newTrend = PanelTrendData(
                processedTrendPoints: trendPoints.points,
                rawTrendPoints: trendPoints.rawPoints,
                processedYDomain: trendPoints.yDomain,
                currentInterval: calcContext.effectiveInterval,
                currentPeriod: self.selectedPeriod,
                trendTotalIncome: newTrendTotalIncome,
                trendTotalExpense: newTrendTotalExpense,
                trendFinalBalance: newTrendFinalBalance,
                trendGrouping: calcContext.trendGrouping,
                dataTrendType: self.trendType,
                currentBalance: newBalance,
                trendLiveAnchor: newTrendLiveAnchor,
                trendLiveAnchorBreakdown: newTrendLiveAnchorBreakdown,
                trendLiveAnchorIsApproximate: newTrendLiveAnchorIsApproximate,
                trendFinalBalanceIsApproximate: newTrendFinalBalanceIsApproximate,
                trendProjection: newTrendProjection,
                trendPeriodStartBalance: newTrendPeriodStartBalance,
                trendPeriodStartIsApproximate: newTrendPeriodStartIsApproximate,
                trendTotalIncomeIsApproximate: newTrendTotalIncomeIsApproximate,
                trendTotalExpenseIsApproximate: newTrendTotalExpenseIsApproximate,
                trendBalanceApproximateMagnitudes: newTrendBalanceApproximateMagnitudes
            )
            if newTrend != trendChart { trendChart = newTrend }
        }

        if needVisible {
            let newNeed = PanelNeedData(
                needTrendPoints: newNeedTrendPoints,
                previousTotalAmount: newPreviousNeedTotal,
                previousAmounts: newPreviousNeedAmounts,
                needGrouping: calcContext.needGrouping
            )
            if newNeed != needWidget { needWidget = newNeed }
        }

        if cashFlowVisible {
            let newCashFlow = PanelCashFlowData(
                cashFlowSummary: newCashFlowSummary,
                cashFlowGrouping: calcContext.cashFlowGrouping,
                previousNetFlow: newCashFlowPreviousNet,
                previousNetFlowIsApproximate: newCashFlowPreviousNetIsApproximate
            )
            if newCashFlow != cashFlowWidget { cashFlowWidget = newCashFlow }
        }

        if categoriesVisible {
            let newCategories = PanelCategoriesData(
                topSpendingCategories: newTopSpendingCategories,
                previousTotalAmount: newPreviousCategoriesTotal,
                totalIsApproximate: newCategoriesTotalIsApproximate
            )
            if newCategories != categoriesWidget { categoriesWidget = newCategories }
        }

        if subcategoriesVisible {
            let newSubcategories = PanelSubcategoriesData(
                topSubcategories: newTopSubcategories,
                previousTotalAmount: newPreviousSubcategoriesTotal,
                totalIsApproximate: newSubcategoriesTotalIsApproximate
            )
            if newSubcategories != subcategoriesWidget { subcategoriesWidget = newSubcategories }
        }

        if newLatestRecords != _latestRecords { _latestRecords = newLatestRecords }

        // 4. Exchange Rate Widget Data (conditional refresh)
        updateExchangeRateDataIfNeeded(defaultCurrencyCode: defaultCurrencyCode, context: context)
    }

    // MARK: - Calculation Context Helpers

    /// Determine trend/cashFlow/need groupings based on selected period
    private func determineGroupings() -> (trend: TrendGrouping, cashFlow: TrendGrouping, need: TrendGrouping) {
        let trend = selectedPeriod.chartGrouping
        let (cashFlow, need): (TrendGrouping, TrendGrouping) = {
            switch selectedPeriod {
            case .thisWeek, .last7Days:
                return (.day, .day)
            case .thisMonth, .lastMonth, .payCycle, .lastPayCycle, .last30Days:
                return (.day, .day)
            case .thisYear, .lastYear, .allTime, .custom:
                return (.month, .month)
            }
        }()
        return (trend, cashFlow, need)
    }

    /// Las cuentas cuyos movimientos cuentan en el Panel y sus IDs: las archivadas también (su historial se ve,
    /// `Account.keepsHistory`); el saldo deja fuera las archivadas después (`PanelBalanceScopeLogic`, `LiveBalanceCalculator`).
    private func computeEligibleAccounts(from accounts: [Account]) -> (accounts: [Account], ids: Set<PersistentIdentifier>) {
        // Espeja `StatisticsViewModel.computeEligibleAccounts`: el filtro es un
        // conjunto y las dos pantallas tienen que resolverlo igual, o sus
        // números vuelven a divergir.
        let accountFilter = EntityFilter(included: selectedAccountIDs, excluded: excludedAccountIDs)
        let eligible = accounts.filter { account in
            guard account.keepsHistory else { return false }
            return accountFilter.matches(account.persistentModelID)
        }
        return (eligible, Set(eligible.map { $0.persistentModelID }))
    }

    /// Build pie chart transactions: filtered WITHOUT category/subcategory for dimming behavior
    /// Interno y no privado para `PanelPiesFilterParityTests`, que lo compara con Registros.
    func buildPieContextTransactions(
        from transactions: [TransactionItem],
        eligibleAccountIDs: Set<PersistentIdentifier>,
        effectiveInterval: DateInterval
    ) -> [TransactionItem] {
        // Toggle "incluir gastos de grupo en stats" (default ON) — cuando está OFF, los pies de
        // categoría/subcategoría excluyen las TX bridgeadas de grupo (pata real + virtual).
        let includeGroupTxs = (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
        let calendar = Calendar.current
        // Una vez, fuera del bucle: cada lectura de estos filtros recorre el catálogo de etiquetas.
        let needFilter = self.needFilter
        let tagUUIDFilter = self.tagUUIDFilter
        let currencyFilter = self.currencyFilter
        let excludedCategoryIDs = self.excludedCategoryIDs
        let excludedSubcategoryIDs = self.excludedSubcategoryIDs
        return transactions.filter { transaction in
            guard let account = transaction.account else { return false }
            if !eligibleAccountIDs.contains(account.persistentModelID) { return false }
            if !effectiveInterval.contains(transaction.date) { return false }
            guard transaction.balanceAdjustmentType == nil else { return false }

            guard BridgedTransactionFilter.shouldInclude(
                splitExpenseID: transaction.splitExpenseID,
                splitSettlementID: transaction.splitSettlementID,
                includeGroupsToggle: includeGroupTxs
            ) else { return false }

            // Focused Date Filter
            if let focus = focusedDate {
                if !calendar.isDate(transaction.date, inSameDayAs: focus) { return false }
            }

            // Lo INCLUIDO de categoría/subcategoría no recorta las tartas: las atenúa (salvo un presupuesto, que sí
            // recorta). Lo OCULTO sí sale, como en Distribución: «Ocultar Comida» la quita de la tarta.
            if selectedBudgetID != nil && !selectedSubcategoryIDs.isEmpty {
                guard let subID = transaction.subcategory?.persistentModelID,
                    selectedSubcategoryIDs.contains(subID)
                else { return false }
            }
            if let catID = transaction.category?.persistentModelID, excludedCategoryIDs.contains(catID) {
                return false
            }
            if let subID = transaction.subcategory?.persistentModelID, excludedSubcategoryIDs.contains(subID) {
                return false
            }

            // Need Filter (still applies to pie charts): incluidas y ocultas.
            // La necesidad puesta a mano manda (YAL-567): `effectiveNeed`, como la Comparativa y los presupuestos.
            if !needFilter.matches(transaction.effectiveNeed) { return false }

            // Tag Filter — CSV-mirror SSOT (sobrevive CloudKit lazy hydration).
            if tagUUIDFilter.isActive {
                let txTagUUIDs = transaction.resolvedTagIDs(scheduleBackfill: true) ?? []
                if !tagUUIDFilter.matchesAny(txTagUUIDs) { return false }
            }

            // Currency Filter: incluidas y ocultas.
            if currencyFilter.isActive,
               !currencyFilter.matches(CurrencyCode(rawValue: transaction.currencyCode)) {
                return false
            }

            // Monto: la regla de `FilterService`, sin signo. Con signo, «Mayor a 100» vaciaba las tartas de gasto
            // (ticket `panel-pies-amount-filter-uses-signed-amount`).
            if amountCondition.isActive, !amountCondition.matches(signedAmount: transaction.amount) { return false }

            // Search/Note Filter
            if !FilterService.noteMatches(transaction.note, searchText: searchText) { return false }

            return true
        }
    }

    /// Pre-compute need-filtered transactions for pie widgets
    private func buildNeedFilteredTransactions(from pieContextTransactions: [TransactionItem]) -> [TransactionItem] {
        let filter = needFilter
        guard filter.isActive else { return pieContextTransactions }
        return pieContextTransactions.filter { filter.matches($0.effectiveNeed) }
    }

    /// Pre-compute fully-filtered transactions (need + subcategory)
    private func buildFullyFilteredTransactions(from needFiltered: [TransactionItem]) -> [TransactionItem] {
        guard !selectedSubcategoryIDs.isEmpty else { return needFiltered }
        return needFiltered.filter { tx in
            guard let subID = tx.subcategory?.persistentModelID else { return false }
            return selectedSubcategoryIDs.contains(subID)
        }
    }

    /// Refresh exchange rate widget data only when needed (period change, error, or settings change)
    private func updateExchangeRateDataIfNeeded(defaultCurrencyCode: String, context: ModelContext) {
        let periodChanged = lastExchangeRatePeriod != selectedPeriod
        let hasError = exchangeRateWidgetData?.hasError == true
        let needsRefresh = SessionState.shared.needsExchangeRateWidgetRefresh
        let needsExchangeRateData = exchangeRateWidgetData == nil || periodChanged || hasError || needsRefresh
        guard needsExchangeRateData else { return }

        lastExchangeRatePeriod = selectedPeriod
        if needsRefresh {
            SessionState.shared.needsExchangeRateWidgetRefresh = false
            reloadCurrenciesFromSettings()
        }
        calculateExchangeRateData(
            preferredCurrencyCode: defaultCurrencyCode,
            context: context
        )
    }

    // MARK: - Filter Criteria Builder

    /// Builds FilterCriteria from SessionState for use with FilterService.
    /// Accounts NOT included — pre-filtered by eligibleAccountIDs (handles `Account.keepsHistory`).
    func buildFilterCriteria(
        dateInterval: DateInterval? = nil,
        includeCategories: Bool = true
    ) -> FilterCriteria {
        var criteria = FilterCriteria()
        criteria.selectedTags = selectedTags
        // CSV-mirror SSOT: poblar tagUUIDs desde el catálogo local. Sobrevive
        // CloudKit lazy hydration de la M2M `transaction.tags`.
        criteria.excludedTags = SessionState.shared.excludedTags
        criteria.populateTagUUIDs(fromCatalog: tags)
        criteria.selectedCurrencies = selectedCurrencies
        criteria.excludedCurrencies = SessionState.shared.excludedCurrencies
        criteria.amountCondition = amountCondition
        criteria.searchText = searchText
        criteria.dateInterval = dateInterval

        // Lo OCULTO sale siempre, también del período anterior (`includeCategories: false`): si no, la tarta de este
        // período no tiene «Comida» y la del anterior sí, y la variación sale bajando sin que nada bajara. Lo que
        // `includeCategories` deja fuera es lo INCLUIDO, que en las tartas atenúa en vez de recortar.
        criteria.excludedCategories = excludedCategoryIDs
        criteria.excludedSubcategories = excludedSubcategoryIDs
        criteria.excludedNeeds = SessionState.shared.excludedNeeds
        if includeCategories {
            criteria.selectedCategories = SessionState.shared.selectedCategoryIDs
            criteria.selectedSubcategories = selectedSubcategoryIDs
            criteria.selectedNeeds = SessionState.shared.selectedNeeds
        }

        return criteria
    }

    // MARK: - Calculation Context Builder

    /// «Ver proyectado» del widget de tendencia. Lee lo mismo que la curva: el saldo, las cuentas del número de arriba
    /// sin los chips (decisión del 2026-10-22); ingresos y gastos, los filtros de sesión sin recorte de fecha.
    private func calculateTrendProjection(
        context calcContext: PanelCalculationContext,
        realPoints: [BarPoint],
        liveAnchorValue: Double?,
        modelContext: ModelContext,
        cesion: CesionDelHilo,
        now: Date = .now
    ) async throws -> ProjectedFlowCalculator.Projection? {
        let calendar = Calendar.current
        let interval = calcContext.effectiveInterval
        let horizon = ProjectedFlowCalculator.horizon(for: calcContext.period, interval: interval, calendar: calendar)
        let days = ProjectedFlowCalculator.futureDays(in: horizon, today: now, calendar: calendar)
        guard !days.isEmpty else { return nil }

        let counted: [TransactionItem]
        let narrows: Bool
        let paymentFilter: ProjectedFlowBuilder.PaymentFilter
        if trendType == .balance {
            counted = calcContext.balanceTransactions
            narrows = !selectedAccountIDs.isEmpty
            paymentFilter = ProjectedFlowBuilder.PaymentFilter(
                accounts: EntityFilter(included: Set(calcContext.balanceAccounts.map(\.persistentModelID)))
            )
        } else {
            let criteria = buildFilterCriteria()
            let includeGroupTxs = (UserDefaults.standard.object(
                forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
            counted = try await cesion.porTrozos(calcContext.transactions) { $0.filter { transaction in
                guard let account = transaction.account,
                      calcContext.eligibleAccountIDs.contains(account.persistentModelID) else { return false }
                guard BridgedTransactionFilter.shouldInclude(
                    splitExpenseID: transaction.splitExpenseID,
                    splitSettlementID: transaction.splitSettlementID,
                    includeGroupsToggle: includeGroupTxs
                ) else { return false }
                return FilterService.matchesCriteria(transaction, criteria: criteria)
            } }
            narrows = ProjectedFlowBuilder.filtersNarrowData(criteria)
            paymentFilter = ProjectedFlowBuilder.paymentFilter(from: criteria)
        }

        let inputs = ProjectedFlowBuilder.Inputs(
            today: now,
            calendar: calendar,
            overdueWindowStart: ProjectedFlowBuilder.overdueWindowStart(today: now, calendar: calendar),
            days: days,
            allTransactions: calcContext.transactions,
            countedTransactions: counted,
            hasSessionFilters: narrows,
            scheduledPayments: scheduledPayments,
            paymentFilter: paymentFilter,
            currencyCode: calcContext.defaultCurrencyCode,
            adjustment: statsAdjustment,
            converter: calcContext.converter
        )
        // La conversión de los movimientos del motor del mes, por tramos que ceden el hilo (lote 7 de eficiencia): de una
        // vez eran ~0,9 s con 16 k movimientos en el iPhone 14, el tramo más largo del recálculo.
        let built = try await ProjectedFlowBuilder.build(inputs, context: modelContext, cesion: cesion)
        return ProjectedFlowBuilder.chartProjection(
            metric: trendType,
            grouping: calcContext.trendGrouping,
            realPoints: realPoints,
            liveAnchorValue: liveAnchorValue,
            result: built,
            days: days,
            today: now,
            calendar: calendar
        )
    }

    /// Builds the shared context for all widget calculations
    private func buildCalculationContext(
        accounts: [Account],
        transactions: [TransactionItem],
        defaultCurrencyCode: String,
        cesion: CesionDelHilo
    ) async throws -> PanelCalculationContext {
        let calendar = Calendar.current

        // Toggle "incluir gastos de grupo en stats" (default ON). OFF excluye las TX bridgeadas
        // de los sets de GASTO/INGRESO (`filtered` → cashflow/trend/weekday/tags/need/records;
        // `transactionsWithoutDateFilter` → comparación de período). NO se aplica a
        // `balanceTransactions` (el saldo refleja montos reales).
        let includeGroupTxs = (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true

        let (newTrendGrouping, newCashFlowGrouping, newNeedGrouping) = determineGroupings()
        let (eligibleAccounts, eligibleAccountIDs) = computeEligibleAccounts(from: accounts)

        // Filter transactions by account + date + global filters
        let fullCriteria = buildFilterCriteria(dateInterval: panelDateInterval)
        // Por trozos que ceden el hilo (lote 4): el mismo filtro, los mismos elementos y en el mismo orden.
        let filtered = try await cesion.porTrozos(transactions) { $0.filter { transaction in
            guard let account = transaction.account else { return false }
            if !eligibleAccountIDs.contains(account.persistentModelID) { return false }

            // Focused Date Filter (PanelVM-specific: chart scrubbing)
            if let focus = focusedDate {
                if !calendar.isDate(transaction.date, inSameDayAs: focus) { return false }
            }

            guard BridgedTransactionFilter.shouldInclude(
                splitExpenseID: transaction.splitExpenseID,
                splitSettlementID: transaction.splitSettlementID,
                includeGroupsToggle: includeGroupTxs
            ) else { return false }

            return FilterService.matchesCriteria(transaction, criteria: fullCriteria)
        } }

        // Transactions filtered by all criteria EXCEPT date and categories (for previous period comparison)
        // Excludes adjustments like expenseFiltered does
        let comparisonCriteria = buildFilterCriteria(includeCategories: false)
        let transactionsWithoutDateFilter = try await cesion.porTrozos(transactions) { $0.filter { transaction in
            guard transaction.balanceAdjustmentType == nil else { return false }
            guard let account = transaction.account else { return false }
            if !eligibleAccountIDs.contains(account.persistentModelID) { return false }
            guard BridgedTransactionFilter.shouldInclude(
                splitExpenseID: transaction.splitExpenseID,
                splitSettlementID: transaction.splitSettlementID,
                includeGroupsToggle: includeGroupTxs
            ) else { return false }
            return FilterService.matchesCriteria(transaction, criteria: comparisonCriteria)
        } }

        // Un saldo es lo que hay en las cuentas (decisión de Jürgen, 2026-10-22): las mismas cuentas que el número de
        // arriba —el interruptor de Grupos incluido— y todos sus movimientos, sin los chips de filtro. Hasta ese día la
        // curva de saldo y la hoja «¿Cuánto tienes hoy?» filtraban por los chips y no por el interruptor, al revés que
        // el número de arriba (`hoja-del-saldo-vivo-ignora-los-filtros-de-sesion`). INCLUYE ajustes y saldos iniciales.
        let balanceAccounts = PanelBalanceScopeLogic.accounts(
            eligible: eligibleAccounts,
            includeGroups: appPreferences?.includeGroupsInPanelTotal ?? true,
            selectedAccountIDs: selectedAccountIDs
        )
        let balanceAccountIDs = Set(balanceAccounts.map { $0.persistentModelID })
        let balanceTransactions = try await cesion.porTrozos(transactions) {
            PanelBalanceScopeLogic.transactions($0, accountIDs: balanceAccountIDs)
        }

        // Expense-filtered transactions (excludes adjustments and initial balances)
        let expenseFiltered = filtered.filter { $0.balanceAdjustmentType == nil }

        // Calculate effective interval (optimized for All Time)
        // Note: Use endOfToday (stable within the same day) instead of Date.now to prevent
        // currentInterval from changing on every recalculation, which causes unnecessary re-renders.
        let effectiveInterval: DateInterval
        if selectedPeriod == .allTime {
            // 23:59:59 de hoy, como `DetailPeriod.dateInterval()`: la medianoche de mañana contaba lo fechado mañana a
            // las 00:00 (`DateInterval` es cerrado).
            let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
            let endOfToday = calendar.date(byAdding: .second, value: -1, to: startOfTomorrow) ?? startOfTomorrow
            if let firstTxDate = filtered.map(\.date).min() {
                let start =
                    calendar.date(
                        from: calendar.dateComponents([.year, .month], from: firstTxDate))
                    ?? firstTxDate
                effectiveInterval = DateInterval(start: start, end: endOfToday)
            } else {
                let startOfYear = calendar.date(
                    from: calendar.dateComponents([.year], from: .now)) ?? .now
                effectiveInterval = DateInterval(start: startOfYear, end: endOfToday)
            }
        } else {
            effectiveInterval = self.panelDateInterval
        }

        // Context transactions for other widgets (respects all filters including category/subcategory)
        let contextTransactions = expenseFiltered.filter { txn in
            effectiveInterval.contains(txn.date)
        }

        let finalContextTransactions: [TransactionItem]
        if let focus = focusedDate {
            finalContextTransactions = contextTransactions.filter {
                Calendar.current.isDate($0.date, inSameDayAs: focus)
            }
        } else {
            finalContextTransactions = contextTransactions
        }

        let pieContextTransactions = try await cesion.porTrozos(transactions) {
            buildPieContextTransactions(
                from: $0,
                eligibleAccountIDs: eligibleAccountIDs,
                effectiveInterval: effectiveInterval
            )
        }
        let needFiltered = buildNeedFilteredTransactions(from: pieContextTransactions)
        let fullyFiltered = buildFullyFilteredTransactions(from: needFiltered)

        // Transactions for need widget - has cat/subcat filters but NO need filter
        // This allows the need widget to show ALL needs with visual dimming
        let needWidgetTxns = expenseFiltered.filter { txn in
            effectiveInterval.contains(txn.date)
        }

        return PanelCalculationContext(
            accounts: accounts,
            transactions: transactions,
            defaultCurrencyCode: defaultCurrencyCode,
            converter: currencyConverter,
            eligibleAccounts: eligibleAccounts,
            eligibleAccountIDs: eligibleAccountIDs,
            filteredTransactions: filtered,
            expenseFilteredTransactions: expenseFiltered,
            contextTransactions: finalContextTransactions,
            needFilteredTransactions: needFiltered,
            fullyFilteredTransactions: fullyFiltered,
            needWidgetTransactions: needWidgetTxns,
            transactionsWithoutDateFilter: transactionsWithoutDateFilter,
            balanceAccounts: balanceAccounts,
            balanceTransactions: balanceTransactions,
            period: selectedPeriod,
            effectiveInterval: effectiveInterval,
            trendGrouping: newTrendGrouping,
            cashFlowGrouping: newCashFlowGrouping,
            needGrouping: newNeedGrouping,
            focusedDate: focusedDate,
            selectedCategoryID: selectedCategoryID,
            selectedSubcategoryIDs: selectedSubcategoryIDs,
            selectedNeeds: selectedNeeds,
            subcategoriesWidgetFilter: subcategoriesWidgetFilter,
            selectedTransactionNatures: selectedTransactionNatures
        )
    }

    /// Fechas de las TX del período ACTUAL (dentro de `interval`) que la calculadora
    /// del widget realmente cuenta — referencia MTD para truncar el previo
    /// (`DateAlignmentHelper.alignedPreviousItems`, p20-15 fase 2). Excluye ajustes
    /// de saldo/transferencias (`balanceAdjustmentType == nil && category != nil`) y
    /// filtra por `natures` con la MISMA semántica que las calculadoras
    /// (`naturesToInclude = natures ?? [.expense]`). Importa: si el corte se derivara
    /// de un set más amplio que lo que la calculadora suma (p.ej. incluir un INGRESO
    /// tardío cuando el widget es gasto-only), el previo quedaría bajo-truncado y
    /// reintroduciría el sesgo parcial-vs-completo (cazado en /code-review). Cash flow
    /// pasa `[.income, .expense]`; los widgets de gasto pasan su `naturesFilter`
    /// (nil → gasto). Residual conocido: para Tags no se filtra "tiene tag", así que
    /// un gasto SIN etiqueta más tardío que el último gasto etiquetado puede correr
    /// el corte 1+ días (borde estrecho, conservador).
    /// La regla vive en `DistributionPreviousPeriodCalculator.currentDates`, que comparte con Distribución: el
    /// movimiento sin categoría cuenta, porque todos los widgets que la usan lo cuentan.
    private func currentPeriodDates(
        _ txs: [TransactionItem],
        in interval: DateInterval,
        natures: Set<TransactionNature>?
    ) -> [Date] {
        DistributionPreviousPeriodCalculator.currentDates(from: txs, in: interval, natures: natures)
    }

    /// Transacciones del período ANTERIOR (dentro de `previousInterval`) truncadas al
    /// mismo span de días que los datos del período ACTUAL (p20-15 fase 2). El
    /// corte se deriva de `currentSource` filtrado por `natures`, que deben coincidir
    /// con lo que la calculadora del widget cuenta. Recorta en los períodos EN CURSO
    /// que el gate `DateAlignmentHelper.aggregatePreviousNeedsAlignment` admite
    /// (`.thisMonth`, `.thisWeek`, `.thisYear`); no-op en el resto.
    /// Centraliza el pre-filtro del previo (antes duplicado en los 5 widgets) para no
    /// re-driftar el criterio de qué TX entran al período anterior.
    private func alignedPreviousTransactions(
        previousInterval: DateInterval,
        currentSource: [TransactionItem],
        natures: Set<TransactionNature>?,
        context: PanelCalculationContext
    ) -> [TransactionItem] {
        let previous = context.transactionsWithoutDateFilter.filter {
            previousInterval.contains($0.date)
        }
        return DateAlignmentHelper.alignedPreviousItems(
            previous,
            currentDates: currentPeriodDates(
                currentSource, in: context.effectiveInterval, natures: natures
            ),
            currentInterval: context.effectiveInterval,
            previousInterval: previousInterval,
            period: context.period,
            comparisonMode: .month
        ) { $0.date }
    }

    /// Calculate top spending categories with period comparison
    /// Uses needFilteredTransactions (not fullyFiltered) so that subcategory selection
    /// only dims categories visually, rather than filtering out other categories' data
    /// Returns: (categories, previousPeriodTotal)
    private func calculateCategoriesWidget(context: PanelCalculationContext)
        -> (categories: [CategorySpendingSummary], previousTotal: Double?, totalIsApproximate: Bool)
    {
        // Calculate current period data using need-filtered transactions
        // This ensures category pie shows ALL categories (selection = visual dim, not data filter)
        // Pass transactionNatures filter - empty means show expenses only (default)
        let naturesFilter: Set<TransactionNature>? = context.selectedTransactionNatures.isEmpty
            ? nil
            : context.selectedTransactionNatures

        var currentData = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: context.needFilteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            transactionNatures: naturesFilter,
            adjustment: statsAdjustment,
            converter: context.converter
        )
        let totalIsApproximate = PieTotalApproximateMark.marks(
            transactions: context.needFilteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            natures: naturesFilter,
            slices: .categories,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        // Skip previous period calculation for "All Time" (no meaningful comparison)
        guard context.period != .allTime else {
            return (currentData, nil, totalIsApproximate)
        }

        // Calculate previous period data for comparison
        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: context.period,
            mode: .month,  // Default to -1 period comparison
            customRange: nil
        )

        // Previo truncado al punto equivalente del actual; quién entra lo decide el
        // gate `DateAlignmentHelper.aggregatePreviousNeedsAlignment` (p20-15 fase 2).
        // El corte usa `naturesFilter` (mismo que la calculadora) para no correrse con ingresos.
        let previousTransactions = alignedPreviousTransactions(
            previousInterval: previousInterval,
            currentSource: context.needFilteredTransactions,
            natures: naturesFilter,
            context: context
        )

        let previousData = TopSpendingCategoriesCalculator.calculateTopSpending(
            transactions: previousTransactions,
            interval: previousInterval,
            currencyCode: context.defaultCurrencyCode,
            transactionNatures: naturesFilter,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        // Calculate the ACTUAL previous period total (sum of ALL categories from previous period)
        let previousTotal = previousData.reduce(0) { $0 + $1.amount }

        // Create lookup dictionary for previous amounts by category ID
        let previousAmounts = Dictionary(
            uniqueKeysWithValues: previousData.map { ($0.id, $0.amount) }
        )

        // Assign previousAmount to current data
        for index in currentData.indices {
            let categoryID = currentData[index].id
            currentData[index].previousAmount = previousAmounts[categoryID]
        }

        return (currentData, previousTotal > 0 ? previousTotal : nil, totalIsApproximate)
    }

    /// Calculate top subcategories with period comparison
    /// Uses needFilteredTransactions (not fullyFiltered) so that subcategory selection
    /// only dims subcategories visually, rather than filtering out other subcategories' data
    /// Returns: (subcategories, previousPeriodTotal)
    private func calculateSubcategoriesWidget(context: PanelCalculationContext)
        -> (subcategories: [SubcategorySpendingSummary], previousTotal: Double?, totalIsApproximate: Bool)
    {
        // Use pre-filtered transactions from context (need already applied)
        let effectiveCategoryFilter =
            context.selectedCategoryID ?? context.subcategoriesWidgetFilter

        // Use need-filtered transactions (category filter applies separately)
        // This ensures subcategory pie shows ALL subcategories (selection = visual dim, not data filter)
        // Pass transactionNatures filter - empty means show expenses only (default)
        let naturesFilter: Set<TransactionNature>? = context.selectedTransactionNatures.isEmpty
            ? nil
            : context.selectedTransactionNatures

        var currentData = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: context.needFilteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            categoryFilter: effectiveCategoryFilter,
            transactionNatures: naturesFilter,
            adjustment: statsAdjustment,
            converter: context.converter
        )
        // Con categoría elegida la tarta solo suma esa categoría (`categoryFilter` de la calculadora).
        let totalIsApproximate = PieTotalApproximateMark.marks(
            transactions: context.needFilteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            natures: naturesFilter,
            slices: .subcategories,
            adjustment: statsAdjustment,
            converter: context.converter,
            includes: { tx in
                guard let effectiveCategoryFilter else { return true }
                return tx.category?.persistentModelID == effectiveCategoryFilter
            }
        )

        // Skip previous period calculation for "All Time" (no meaningful comparison)
        guard context.period != .allTime else {
            return (currentData, nil, totalIsApproximate)
        }

        // Calculate previous period data for comparison
        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: context.period,
            mode: .month,  // Default to -1 period comparison
            customRange: nil
        )

        // Previo truncado al punto equivalente del actual; quién entra lo decide el
        // gate `DateAlignmentHelper.aggregatePreviousNeedsAlignment` (p20-15 fase 2).
        // El corte usa `naturesFilter` (mismo que la calculadora) para no correrse con ingresos.
        let previousTransactions = alignedPreviousTransactions(
            previousInterval: previousInterval,
            currentSource: context.needFilteredTransactions,
            natures: naturesFilter,
            context: context
        )

        let previousData = TopSubcategoriesCalculator.calculateTopSubcategories(
            transactions: previousTransactions,
            interval: previousInterval,
            currencyCode: context.defaultCurrencyCode,
            categoryFilter: effectiveCategoryFilter,
            transactionNatures: naturesFilter,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        // Calculate the ACTUAL previous period total (sum of ALL subcategories from previous period)
        let previousTotal = previousData.reduce(0) { $0 + $1.amount }

        // Create lookup dictionary for previous amounts by subcategory ID (more reliable than name)
        let previousAmounts = Dictionary(
            uniqueKeysWithValues: previousData.compactMap { summary -> (PersistentIdentifier, Double)? in
                guard let id = summary.persistentID else { return nil }
                return (id, summary.amount)
            }
        )

        // Assign previousAmount to current data
        for index in currentData.indices {
            if let id = currentData[index].persistentID {
                currentData[index].previousAmount = previousAmounts[id]
            }
        }

        return (currentData, previousTotal > 0 ? previousTotal : nil, totalIsApproximate)
    }

    /// Calculate cash flow summary (excludes adjustments/initial balances)
    private func calculateCashFlowWidget(
        context: PanelCalculationContext
    ) -> (summary: CashFlowSummary?, previousNetFlow: Double?, previousNetFlowIsApproximate: Bool) {
        let summary = CashFlowCalculator.calculateCashFlow(
            transactions: context.expenseFilteredTransactions,
            interval: context.effectiveInterval,
            grouping: context.cashFlowGrouping,
            currencyCode: context.defaultCurrencyCode,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        // Skip previous period for "All Time" (no meaningful comparison).
        guard context.period != .allTime else {
            return (summary, nil, false)
        }

        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: context.period,
            mode: .month,
            customRange: nil
        )
        // Previo truncado al punto equivalente del actual; quién entra lo decide el
        // gate `DateAlignmentHelper.aggregatePreviousNeedsAlignment` (p20-15 fase 2).
        // Cash flow cuenta ingreso+gasto → el corte incluye ambos (a diferencia de los widgets de gasto).
        let previousTransactions = alignedPreviousTransactions(
            previousInterval: previousInterval,
            currentSource: context.expenseFilteredTransactions,
            natures: [.income, .expense],
            context: context
        )
        let previousSummary = CashFlowCalculator.calculateCashFlow(
            transactions: previousTransactions,
            interval: previousInterval,
            grouping: context.cashFlowGrouping,
            currencyCode: context.defaultCurrencyCode,
            adjustment: statsAdjustment,
            converter: context.converter
        )
        let previousNet: Double? = (previousSummary.totalIncome == 0 && previousSummary.totalExpense == 0)
            ? nil
            : previousSummary.netFlow
        return (summary, previousNet, previousNet != nil && previousSummary.isApproximate(showing: .balance))
    }

    /// Calculate latest records (excludes adjustments/initial balances)
    /// In expenses-only mode, also excludes income transactions.
    private func calculateLatestRecordsWidget(context: PanelCalculationContext) -> [TransactionItem]
    {
        var filtered = context.expenseFilteredTransactions
            .filter { context.effectiveInterval.contains($0.date) }

        // In expenses-only mode, exclude income transactions
        if SessionState.shared.isExpensesOnlyMode {
            filtered = filtered.filter { !TransactionClassificationLogic.isIncome($0) }
        }

        return Array(
            filtered
                .sorted {
                    return $0.createdAt > $1.createdAt
                }
                .prefix(5)
        )
    }

    /// Calculate need trend points with period comparison
    /// Uses needWidgetTransactions (has cat/subcat filters but NO need filter)
    /// This allows the need widget to show ALL needs with visual dimming
    /// Returns: (points, previousTotal, previousAmountsByNeed)
    private func calculateNeedWidget(context: PanelCalculationContext)
        -> (points: [NeedTrendPoint], previousTotal: Double?, previousAmounts: [SubcategoryNeed: Double])
    {
        let preferredCurrency = CurrencyCode(rawValue: context.defaultCurrencyCode) ?? .pen

        let currentPoints = NeedTrendHelper.calculateTrend(
            transactions: context.needWidgetTransactions,
            grouping: context.needGrouping,
            interval: context.effectiveInterval,
            preferredCurrency: preferredCurrency,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        // Skip previous period calculation for "All Time" (no meaningful comparison)
        guard context.period != .allTime else {
            return (currentPoints, nil, [:])
        }

        // Calculate previous period data for comparison
        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: context.period,
            mode: .month,
            customRange: nil
        )

        // Previo truncado al punto equivalente del actual; quién entra lo decide el
        // gate `DateAlignmentHelper.aggregatePreviousNeedsAlignment` (p20-15 fase 2).
        // NeedTrendHelper cuenta solo gasto (excluye ingresos) → corte gasto-only.
        let previousTransactions = alignedPreviousTransactions(
            previousInterval: previousInterval,
            currentSource: context.needWidgetTransactions,
            natures: [.expense],
            context: context
        )

        let previousPoints = NeedTrendHelper.calculateTrend(
            transactions: previousTransactions,
            grouping: context.needGrouping,
            interval: previousInterval,
            preferredCurrency: preferredCurrency,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        // Calculate totals by need for previous period
        var prevNeedAmounts: [SubcategoryNeed: Double] = [:]
        var prevNeedTotal: Double = 0
        for point in previousPoints {
            prevNeedAmounts[.essential, default: 0] += point.essential
            prevNeedAmounts[.priority, default: 0] += point.priority
            prevNeedAmounts[.optional, default: 0] += point.optional
            prevNeedAmounts[.unclassified, default: 0] += point.unclassified
            prevNeedTotal += point.total
        }

        return (currentPoints, prevNeedTotal > 0 ? prevNeedTotal : nil, prevNeedAmounts)
    }

    // State for Filter Logic
    var isCategorySelectionImplicit: Bool = false

    // MARK: - Tocar un segmento: «Ver solo» / «Ocultar» (propuesta A, 2026-10-25)

    /// Lo que pregunta el Panel al tocar un segmento de una tarta o un top. «Ver solo» y «Quitar el filtro» reusan las
    /// ramas de los toggles de siempre (la categoría que se elige sola al ver solo una subcategoría, y que se va con ella);
    /// «Ocultar» va a `SessionState`.
    func segmentChoice(
        for target: SegmentFilterTarget,
        name: String,
        amountText: String?
    ) -> SegmentFilterChoice {
        let session = SessionState.shared
        let membership = session.membership(of: target)
        switch target {
        case .category(let id):
            return SegmentFilterChoice(
                target: target, name: name, amountText: amountText, membership: membership,
                showOnly: { [weak self] in
                    guard let self else { return }
                    // Las subcategorías vistas solas de OTRA categoría dejarían la pantalla en 0 (Transporte ∧
                    // Restaurantes): se van, como en Distribución. Las de esta se quedan.
                    self.dropIncludedSubcategories(outside: id)
                    self.selectedCategoryID = id
                    self.isCategorySelectionImplicit = false
                },
                hide: { [weak self] in
                    // Ocultar la categoría de una subcategoría vista sola dejaba «Solo Restaurantes» + «Sin Comida»: 0.
                    self?.dropIncludedSubcategories(inside: id)
                    if self?.selectedCategoryID == id { self?.isCategorySelectionImplicit = false }
                    session.hide(target)
                },
                clear: { [weak self] in
                    if self?.selectedCategoryID == id {
                        self?.selectedCategoryID = nil
                        self?.isCategorySelectionImplicit = false
                    }
                    session.clearFilter(target)
                }
            )
        case .subcategory(let id):
            return SegmentFilterChoice(
                target: target, name: name, amountText: amountText, membership: membership,
                showOnly: { [weak self] in
                    guard let self else { return }
                    // Desde «oculta» o sin filtro: la rama de elegir del toggle (fija la categoría implícita).
                    if !self.selectedSubcategoryIDs.contains(id) { self.toggleSubcategoryFilterFromPanel(id) }
                },
                hide: { [weak self] in
                    self?.dropImplicitCategory(ifOnlySubcategory: id)
                    session.hide(target)
                },
                clear: { [weak self] in
                    self?.dropImplicitCategory(ifOnlySubcategory: id)
                    session.clearFilter(target)
                }
            )
        case .tag(let id):
            return SegmentFilterChoice(
                target: target, name: name, amountText: amountText, membership: membership,
                showOnly: { [weak self] in self?.selectedTags = [id] }
            )
        case .need(let need):
            return SegmentFilterChoice(
                target: target, name: name, amountText: amountText, membership: membership,
                showOnly: { [weak self] in self?.selectedNeeds = [need] }
            )
        case .account(let id):
            return SegmentFilterChoice(
                target: target, name: name, amountText: amountText, membership: membership,
                showOnly: { [weak self] in self?.selectedAccountID = id }
            )
        case .currency(let code):
            return SegmentFilterChoice(
                target: target, name: name, amountText: amountText, membership: membership,
                showOnly: { [weak self] in self?.selectedCurrencies = [code] }
            )
        }
    }

    /// Quita de lo visto solo las subcategorías de esa categoría (`inside`) o de las demás (`outside`).
    private func dropIncludedSubcategories(inside categoryID: PersistentIdentifier) {
        let parents = Dictionary(allSubcategories.map { ($0.persistentModelID, $0.category?.persistentModelID) }) { a, _ in a }
        let keep = selectedSubcategoryIDs.filter { parents[$0] ?? nil != categoryID }
        if keep != selectedSubcategoryIDs { selectedSubcategoryIDs = keep }
    }

    private func dropIncludedSubcategories(outside categoryID: PersistentIdentifier) {
        let parents = Dictionary(allSubcategories.map { ($0.persistentModelID, $0.category?.persistentModelID) }) { a, _ in a }
        let keep = selectedSubcategoryIDs.filter { parents[$0] ?? nil == categoryID }
        if keep != selectedSubcategoryIDs { selectedSubcategoryIDs = keep }
    }

    /// Si la subcategoría que se quita u oculta era la única vista sola y su categoría se había elegido sola por ella,
    /// la categoría se va también: sin esto quedaba «Solo Transporte» sin que nadie lo pidiera.
    private func dropImplicitCategory(ifOnlySubcategory id: PersistentIdentifier) {
        guard isCategorySelectionImplicit, selectedSubcategoryIDs == [id] else { return }
        selectedCategoryID = nil
        isCategorySelectionImplicit = false
    }

    // Helper to toggle Category explicitly (from Widget)
    func toggleCategoryFilter(_ id: PersistentIdentifier) {
        if selectedCategoryID == id {
            selectedCategoryID = nil
            isCategorySelectionImplicit = false
        } else {
            selectedCategoryID = id
            isCategorySelectionImplicit = false
        }
    }

    /// Multi-select toggle for the Panel's TagsPie widget. Reuses
    /// `selectedTags` (backed by `SessionState.shared.selectedTags`); the
    /// Panel's filter pipeline already propagates this selection to every
    /// widget via `buildPanelCalculationContext` + `FilterCriteria.selectedTags`.
    func toggleTagFilter(_ id: PersistentIdentifier) {
        if selectedTags.contains(id) {
            selectedTags.remove(id)
        } else {
            selectedTags.insert(id)
        }
    }

    // Helper to toggle subcategory (single-select behavior for widget interaction)
    // Changed from String (name) to PersistentIdentifier to handle duplicate names across categories
    func toggleSubcategoryFilter(
        _ subcategoryID: PersistentIdentifier,
        transactions: [TransactionItem],
        accounts: [Account],
        defaultCurrencyCode: String,
        context: ModelContext,
        sessionState: SessionState
    ) {
        if selectedSubcategoryIDs.contains(subcategoryID) && selectedSubcategoryIDs.count == 1 {
            // Deselect Subcategory (only if it's the only one selected)
            selectedSubcategoryIDs.removeAll()

            if isCategorySelectionImplicit {
                // If category was auto-selected (Scenario 1), clear it too -> "All"
                selectedCategoryID = nil
                isCategorySelectionImplicit = false
            }
            // If category was explicitly selected (Scenario 2), KEEP it -> "Category X"
        } else {
            // Select New Subcategory (single-select: clear others first)
            selectedSubcategoryIDs = [subcategoryID]

            // Find parent category for this subcategory by persistentID
            if let summary = topSubcategories.first(where: { $0.persistentID == subcategoryID }),
                let cat = summary.category
            {

                if selectedCategoryID == cat.persistentModelID {
                    // We are already in this category.
                    // Keep implicit state as is (if explicit, it stays explicit. matches "Scenario 2")
                } else {
                    // Switching to a NEW category context (Scenario 3 / 1)
                    self.selectedCategoryID = cat.persistentModelID
                    self.isCategorySelectionImplicit = true
                }
            }
        }

        // Recálculo por la vía de siempre, por tramos (lote 4 de eficiencia): antes se calculaba aquí la etapa de la
        // tendencia entera de una vez, en el toque, y el cambio de filtro pedía además su propio recálculo
        // (`observeSessionFilters`); los dos se juntan en una sola vuelta.
        recalculateData()
    }

    /// Convenience for widget sections that don't have access to raw params
    func toggleSubcategoryFilterFromPanel(_ subcategoryID: PersistentIdentifier) {
        guard let sessionState, let context = modelContext else { return }
        toggleSubcategoryFilter(
            subcategoryID,
            transactions: transactions,
            accounts: accounts,
            defaultCurrencyCode: defaultCurrencyCode,
            context: context,
            sessionState: sessionState
        )
    }

    func toggleNeedFilter(_ need: SubcategoryNeed) {
        selectedNeeds = NeedSelectionLogic.toggled(need, in: selectedNeeds)
    }

    // MARK: - Exchange Rate Widget Logic

    /// Loads currency selection from secondaryCurrencies (onboarding/settings).
    /// This is the single source of truth for which currencies to display.
    private func loadExchangeRateCurrencySelection() {
        if let secondaryCurrenciesRaw = UserDefaults.standard.string(forKey: "secondaryCurrencies"),
           !secondaryCurrenciesRaw.isEmpty {
            let currencies = secondaryCurrenciesRaw
                .split(separator: ",")
                .compactMap { CurrencyCode(rawValue: String($0)) }

            selectedComparisonCurrencies = Array(currencies.prefix(2))
        } else {
            selectedComparisonCurrencies = []
        }
    }

    /// Reloads currencies from secondaryCurrencies when settings change
    private func reloadCurrenciesFromSettings() {
        loadExchangeRateCurrencySelection()
    }


    /// Calculates exchange rate data for the widget.
    func calculateExchangeRateData(
        preferredCurrencyCode: String,
        context: ModelContext
    ) {
        let preferredCurrency = CurrencyCode(rawValue: preferredCurrencyCode) ?? .pen

        // Only calculate rates for user-selected secondary currencies (2-3 max)
        // instead of all 47 currencies — huge performance win
        let targetCurrencies = selectedComparisonCurrencies.filter { $0 != preferredCurrency }

        // Determine grouping based on period
        let newGrouping: TrendGrouping = switch selectedPeriod {
        case .thisWeek, .last7Days: .day
        case .thisMonth, .lastMonth, .payCycle, .lastPayCycle, .last30Days: .week
        default: .month
        }

        // For "All Time", use the actual stored data range instead of 10 years
        let interval: DateInterval
        if selectedPeriod == .allTime {
            if let storedRange = exchangeRateService.getStoredDateRange(context: context) {
                interval = storedRange
            } else {
                interval = panelDateInterval
            }
        } else {
            interval = panelDateInterval
        }

        // Get the latest rate for current display
        let latestRate = exchangeRateService.getLatestRate(context: context)

        guard let latestRate = latestRate else {
            let newER = PanelExchangeRateData(
                exchangeRateWidgetData: ExchangeRateWidgetData(
                    preferredCurrency: preferredCurrencyCode,
                    errorMessage: L10n.ExchangeRate.loadError
                ),
                exchangeRateGrouping: newGrouping
            )
            if newER != exchangeRateWidget { exchangeRateWidget = newER }
            return
        }

        // Las tasas de las divisas elegidas; la que no traiga la fila más reciente sale de la anterior que la tenga, marcada
        // para «≈» (lote L18, `fx-widget-drops-missing-currency`).
        let current = ExchangeRateWidgetHelper.currentRates(
            preferredCurrency: preferredCurrencyCode,
            targetCurrencies: targetCurrencies.map { $0.rawValue },
            latest: ExchangeRateWidgetHelper.dayCopies(of: latestRate, context: context),
            previous: { ExchangeRateWidgetHelper.rows(before: latestRate.dateKey, context: context) }
        )

        // Use API timestamp if available, otherwise fall back to parsing dateKey
        let currentRatesDate: Date =
            latestRate.timestamp
            ?? {
                Self.dateKeyFormatter.date(from: latestRate.dateKey) ?? Date.now
            }()

        // Build chart points for selected comparison currencies only
        let chartPoints = ExchangeRateWidgetHelper.buildChartPoints(
            interval: interval,
            grouping: newGrouping,
            preferredCurrency: preferredCurrencyCode,
            targetCurrencies: targetCurrencies.map { $0.rawValue },
            context: context
        )

        let newER = PanelExchangeRateData(
            exchangeRateWidgetData: ExchangeRateWidgetData(
                preferredCurrency: preferredCurrencyCode,
                currentRates: current.rates,
                currentRatesDate: currentRatesDate,
                carriedCurrencies: current.carried,
                chartPoints: chartPoints
            ),
            exchangeRateGrouping: newGrouping
        )
        if newER != exchangeRateWidget { exchangeRateWidget = newER }
    }

    /// Updates the selected comparison currencies.
    func updateComparisonCurrencies(_ currencies: [CurrencyCode]) {
        // Limit to max 2
        selectedComparisonCurrencies = Array(currencies.prefix(2))
    }

    // MARK: - Budgets Widget Calculation

    /// Calculate budget summaries for the widget (favorite budgets first, then active)
    func calculateBudgetsWidget(
        budgets: [Budget],
        transactions: [TransactionItem],
        defaultCurrencyCode: String
    ) {
        let indice = IndiceFechasMovimientos(transactions, fecha: \.date)
        let shown = budgetsShownInWidget(budgets)
        let computed = shown.budgets.compactMap { budget -> (summary: BudgetSummary, approximate: Double)? in
            calculateBudgetSummary(budget: budget, indice: indice, defaultCurrencyCode: defaultCurrencyCode)
        }
        publishBudgetsWidget(computed, hasBudgetsButNoFavorites: shown.hasBudgetsButNoFavorites)
    }

    /// Lo mismo, por tramos (lote 4 de eficiencia): cada presupuesto mira solo los movimientos de su período (el índice,
    /// en su orden: la cifra no cambia) y entre presupuesto y presupuesto cede el hilo si toca. Con 24 presupuestos y
    /// 16.004 movimientos, cada uno recorría los 16 mil dos veces (lo gastado y lo de hoy).
    func calculateBudgetsWidget(
        budgets: [Budget],
        indice: IndiceFechasMovimientos<TransactionItem>,
        defaultCurrencyCode: String,
        cesion: CesionDelHilo
    ) async throws {
        let shown = budgetsShownInWidget(budgets)
        var computed: [(summary: BudgetSummary, approximate: Double)] = []
        for budget in shown.budgets {
            if let summary = calculateBudgetSummary(budget: budget, indice: indice, defaultCurrencyCode: defaultCurrencyCode) {
                computed.append(summary)
            }
            try await cesion.cederSiToca()
        }
        publishBudgetsWidget(computed, hasBudgetsButNoFavorites: shown.hasBudgetsButNoFavorites)
    }

    /// Qué presupuestos enseña el widget: los favoritos por su orden o, sin favoritos, los activos.
    private func budgetsShownInWidget(_ budgets: [Budget]) -> (budgets: [Budget], hasBudgetsButNoFavorites: Bool) {
        // Check if there are budgets but none are favorites
        let hasBudgets = !budgets.isEmpty
        let favoriteBudgets = budgets.filter { $0.isFavorite }
        let newHasBudgetsButNoFavorites = hasBudgets && favoriteBudgets.isEmpty

        // Get budgets to display: favorites first (sorted by order), then fill with active non-favorites
        let sortedFavorites = favoriteBudgets.sorted { $0.favoriteOrder < $1.favoriteOrder }

        // Sin favoritos, los dos presupuestos más usados (UX 2.2 · L3-13): antes el widget decía «Sin presupuestos
        // favoritos» a quien tenía presupuestos, y parecía que no se habían guardado. La estrella sigue eligiendo.
        let shown = newHasBudgetsButNoFavorites ? budgets.filter { $0.isActive } : sortedFavorites
        return (shown, newHasBudgetsButNoFavorites)
    }

    private func publishBudgetsWidget(
        _ computed: [(summary: BudgetSummary, approximate: Double)],
        hasBudgetsButNoFavorites newHasBudgetsButNoFavorites: Bool
    ) {
        let all = computed.map(\.summary)
        let summaries = newHasBudgetsButNoFavorites
            ? PanelBudgetsFallbackLogic.mostUsed(all, percentage: \.percentage)
            : all
        var magnitudes: [PersistentIdentifier: Double] = [:]
        for entry in computed where entry.approximate > 0 {
            magnitudes[entry.summary.budget.persistentModelID] = entry.approximate
        }

        let newBudgets = PanelBudgetsData(
            topBudgetSummaries: summaries,
            hasBudgetsButNoFavorites: newHasBudgetsButNoFavorites,
            spentApproximateMagnitudes: magnitudes
        )
        if newBudgets != budgetsWidget { budgetsWidget = newBudgets }
    }

    /// Calculate summary for a single budget, con la parte de lo gastado que salió de una tasa aproximada.
    private func calculateBudgetSummary(
        budget: Budget,
        indice: IndiceFechasMovimientos<TransactionItem>,
        defaultCurrencyCode: String
    ) -> (summary: BudgetSummary, approximate: Double)? {
        // Get budget period date interval
        let interval = getBudgetDateInterval(budget: budget)
        // Solo los de su período, en su orden (lote 4): lo gastado y lo de hoy filtran por dentro igual que con todos, y
        // «hoy» cae dentro del período (`DailyAllowanceLogic.todayInterval` lo recorta a él).
        let transactions = indice.elementos(en: interval)

        // Lo gastado sale de la MISMA función que Planificación (`BudgetsViewModel.calculateSpending`, que también usan
        // las alertas de presupuesto), con el neteo de gastos de grupo del Panel. Hasta el 2026-10-23 el Panel filtraba
        // por su cuenta: contaba los ajustes de saldo como gasto, ignoraba «Contar mi parte de los gastos de grupo» y
        // sumaba el gasto de grupo entero, y además restaba las categorías excluidas con el filtro de sesión, que
        // Planificación no mira. «Te quedan» podía salir distinto en las dos pantallas (ticket
        // `panel-budget-spent-diverges-from-planning`).
        // La suma con la calidad de cada conversión (`calculateSpendingChecked`, la de la lista de Planificación): la
        // misma cifra, y con ella la parte aproximada para el «≈» de la fila.
        let checked = BudgetsViewModel.calculateSpendingChecked(
            budget: budget, transactions: transactions, interval: interval, adjustment: statsAdjustment
        )
        let spent = checked.spent

        // El límite con la regla del presupuesto, de la misma función que Planificación (`LimiteDelPresupuesto`).
        let limite = LimiteDelPresupuesto.delPeriodo(budget, intervalo: interval)
        let percentage = limite.limite > 0 ? (spent / limite.limite) * 100.0 : 0.0
        let daysRemaining = getBudgetDaysRemaining(budget: budget, interval: interval)
        // El cupo del día («Hoy puedes gastar») sale de lo gastado hoy, con la misma función que Planificación.
        let spentToday = BudgetsViewModel.calculateSpentToday(
            budget: budget, transactions: transactions, period: interval,
            adjustment: statsAdjustment, calendar: userConfiguredCalendar()
        )
        let status = getBudgetStatus(budget: budget, spending: spent, limit: limite.limite)
        let (icon, color): (String, String) = {
            if let ctx = modelContext {
                return Budget.computeDisplayProperties(for: budget, in: ctx)
            }
            return budget.displayProperties
        }()

        let summary = BudgetSummary(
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
        return (summary, checked.approximateMagnitude)
    }

    /// Periodo EN CURSO del presupuesto. Cierra en su último segundo (`BudgetPeriodInterval`):
    /// con el `end` en la medianoche siguiente, un gasto de ese instante contaba en los dos periodos.
    func getBudgetDateInterval(budget: Budget) -> DateInterval {
        BudgetPeriodInterval.current(for: budget, now: Date.now, calendar: userConfiguredCalendar())
    }

    /// Días que le quedan al presupuesto, contando hoy: -1 si ya acabó, 0 si aún no empieza.
    func getBudgetDaysRemaining(budget: Budget, interval: DateInterval) -> Int {
        BudgetPeriodInterval.summaryDaysRemaining(now: Date.now, in: interval, calendar: userConfiguredCalendar())
    }

    /// Determine budget status
    private func getBudgetStatus(budget: Budget, spending: Double, limit: Double) -> BudgetStatus {
        guard budget.isActive else { return .inactive }
        // La misma regla que Planificación: pasado solo por encima del límite (decisión 23 de 2.3).
        return BudgetRemainingLogic.isOver(limit: limit, spent: spending) ? .exceeded : .active
    }

    /// Get display properties for budget

    // MARK: - Recalculation (moved from PanelView)

    /// Update default currency code — called from PanelView when @AppStorage changes
    func updateDefaultCurrencyCode(_ code: String) {
        defaultCurrencyCode = code
    }

    /// Set background state — suppresses recalculation to prevent 0x8BADF00D
    func setBackground(_ value: Bool) {
        isInBackground = value
        if value {
            // Un recálculo en vuelo que el freno corta queda a medias: la vuelta lo rehace (lote 1 de eficiencia; antes la
            // vuelta recargaba siempre y no hacía falta apuntarlo).
            if recalculateTask != nil || pendingReload || missedWhileInactive { hasInterruptedWork = true }
            recalculateTask?.cancel()
            recalculateTask = nil
            pendingReload = false
            missedWhileInactive = false
        }
    }

    /// La app pasó a activa (`UIApplication.didBecomeActiveNotification`, `PanelActivationObserver`): repite el
    /// recálculo que el freno descartó mientras no lo estaba, con la recarga si alguno la pedía. Sin nada pendiente,
    /// no hace nada: la vuelta a primer plano normal ya comprueba la firma por su cuenta (`VueltaAPrimerPlano`).
    func applicationDidBecomeActive() {
        guard missedWhileInactive, !isInBackground else { return }
        missedWhileInactive = false
        scheduleRecalculation(reload: pendingReload)
    }

    /// Cancel any pending recalculation
    func setPageShown(_ shown: Bool) {
        isPageShown = shown
    }

    /// Lo que se pidió con el Panel oculto: queda apuntado para `reloadOnAppearIfStale` (tirones 2.3.1).
    private func apuntarOculto(_ reload: Bool) {
        if reload { pendingReload = true }
        hasInterruptedWork = true
    }

    func cancelRecalculation() {
        if recalculateTask != nil || heroSliceTask != nil { hasInterruptedWork = true }
        firmaCargaEnCurso = nil
        stampCargaEnCurso = nil
        heroSliceTask?.cancel()
        heroSliceTask = nil
        recalculateTask?.cancel()
        recalculateTask = nil
    }

    /// Volver al Panel (`onAppear`). Recarga y recalcula solo si algo cambió desde la última carga; si no, lo que se ve
    /// ya es lo que hay: sus observadores siguieron recalculando con el Panel oculto (card
    /// `tablero-volver-al-panel-lo-recarga-y-recalcula-e-zpgm`). La primera aparición siempre carga.
    func reloadOnAppearIfStale() {
        let stale = isStale()
        #if DEBUG
        print("PanelViewModel: volver al Panel → \(stale ? "recarga" : "sin cambios, no recarga")")
        #endif
        if stale {
            reloadAndRecalculate()
        } else {
            LoadTimeMarks.ready(.panel)
        }
    }

    /// «Tirar para actualizar» (lote 3 de eficiencia, 26-nov-2026): recarga y recalcula solo si cambió la firma del Panel,
    /// como al volver a él. Con 16 k movimientos el recálculo entero costaba ~7 s de hilo principal por cada tirón, sin
    /// nada nuevo que enseñar. Devuelve si recargó.
    @discardableResult
    func refreshIfStale() -> Bool {
        let stale = isStale()
        #if DEBUG
        print("PanelViewModel: tirar para actualizar → \(stale ? "recarga" : "sin cambios, no recarga")")
        #endif
        if stale { reloadAndRecalculate() }
        return stale
    }

    /// ¿Cambió algo desde la última carga? (`PanelReloadFreshness`)
    private func isStale() -> Bool {
        PanelReloadFreshness.needsReload(
            lastLoad: lastLoadStamp,
            now: currentDataStamp(),
            hasUnsavedChanges: modelContext?.hasChanges ?? true,
            hasInterruptedWork: hasInterruptedWork
        )
    }

    private func currentDataStamp() -> PanelDataStamp {
        PanelReloadFreshness.stamp(
            dataVersion: sessionState?.dataVersion ?? SessionState.shared.dataVersion,
            storeSaves: StoreSaveCounter.shared.count,
            now: .now,
            calendar: .current
        )
    }

    /// `dataVersion` cambió (`PanelDataObservers`): recarga y recalcula, salvo que sea solo el empujón del final del
    /// arranque y nada haya cambiado desde que empezó la carga en marcha o la última (`EmpujonFinDeArranque`, lote 7 de
    /// eficiencia). Entonces lo que se ve ya es lo que hay: la firma se pone al día y no se pide otro cálculo completo.
    func dataVersionDidChange() {
        let enCurso = firmaCargaEnCurso
        let ahora = firma(de: currentDataStamp())
        if !hasInterruptedWork,
           EmpujonFinDeArranque.esSoloElEmpujon(
               desde: enCurso ?? firmaUltimaCarga, ahora: ahora,
               hayCambiosSinGuardar: modelContext?.hasChanges ?? true) {
            if enCurso != nil {
                firmaCargaEnCurso = ahora
                if let stamp = stampCargaEnCurso {
                    stampCargaEnCurso = PanelDataStamp(dataVersion: ahora.dataVersion, storeSaves: stamp.storeSaves, day: stamp.day)
                }
            } else {
                firmaUltimaCarga = ahora
                if let stamp = lastLoadStamp {
                    lastLoadStamp = PanelDataStamp(dataVersion: ahora.dataVersion, storeSaves: stamp.storeSaves, day: stamp.day)
                }
            }
            #if DEBUG
            debugEmpujonesAbsorbidos += 1
            print("PanelViewModel: empujón del final del arranque sin datos nuevos → no recarga")
            #endif
            return
        }
        reloadAndRecalculate()
    }

    /// La firma de `stamp` con los cambios de la nube de ahora.
    private func firma(de stamp: PanelDataStamp) -> EmpujonFinDeArranque.Firma {
        EmpujonFinDeArranque.Firma(
            dataVersion: stamp.dataVersion,
            guardados: stamp.storeSaves,
            cambiosRemotos: StoreRemoteChangeCounter.shared.count,
            dia: stamp.day
        )
    }

    #if DEBUG
    /// Empujones del final del arranque que no pidieron otro cálculo. Solo para los tests.
    @ObservationIgnored private(set) var debugEmpujonesAbsorbidos = 0
    /// Hay una carga por tramos en marcha (firma tomada, filas aún sin cargar). Solo para los tests.
    var debugHayCargaEnCurso: Bool { firmaCargaEnCurso != nil }
    #endif

    /// Debounced recalculation (150ms) — coalesces rapid onChange cascades.
    /// Does NOT reload from SwiftData — filter changes only need recalculation.
    func recalculateData() {
        scheduleRecalculation(reload: false)
    }

    // MARK: - Practice Cleanup

    func deletePracticeItem(_ item: PracticeCleanupItem) {
        guard let ctx = modelContext else { return }
        PracticeCleanupDeleter.delete(item, in: ctx)
    }

    /// Debounced reload + recalculation — used when actual data may have changed
    func reloadAndRecalculate() {
        scheduleRecalculation(reload: true)
    }

    /// Han llegado tasas nuevas a disco (`.yalaExchangeRatesUpdated`, que el Panel recibe en
    /// `PanelDataObservers`). Persistir tasas no toca ninguna fila, así que basta recalcular: el saldo
    /// vivo, su marca «≈» y la card de resultado cambiario vuelven a convertir con la caché del converter
    /// ya invalidada por el receptor del arranque, que corre al postear —el recálculo llega 150 ms
    /// después—. El widget de tipo de cambio solo se rehace con su marca: sin ella seguiría enseñando la
    /// tasa de antes. Sin esto, el Panel se quedaba con la tasa vieja y el «≈» encendido hasta que el
    /// usuario tocara algo (ticket `panel-no-recalcula-al-llegar-tasas-nuevas`).
    func exchangeRatesDidUpdate() {
        SessionState.shared.needsExchangeRateWidgetRefresh = true
        recalculateData()
    }

    /// Shared debounce (150ms). `pendingReload` ensures a reload request isn't lost
    /// if a subsequent calculate-only call arrives within the debounce window.
    /// Guarded by isInBackground to prevent 0x8BADF00D during snapshot capture.
    ///
    /// La ventana es FIJA desde la primera petición: una petición que llega con un cálculo ya esperando se suma a él y no
    /// reinicia la espera. Antes cada aviso cancelaba y volvía a esperar 150 ms, y el `incrementDataVersion()` del final
    /// del arranque retrasaba así el primer contenido del Panel (card `tablero-el-primer-contenido-del-panel-espera-a-q-h1hy`).
    /// Una ráfaga dentro de la ventana sigue siendo UN cálculo, que corre con todo lo pedido (`pendingReload`).
    private func scheduleRecalculation(reload: Bool) {
        // Con el freno puesto no se calcula, pero se apunta: la vuelta a primer plano solo recarga si su firma cambió, y un
        // recálculo de filtros o de tasas pedido con la app fuera no la cambia (lote 1 de eficiencia).
        guard !isInBackground else { hasInterruptedWork = true; return }
        // Card 7e60: un Panel de un almacén ya soltado no recalcula — sus filas en memoria son de ese almacén.
        guard !boundStore.isDetached else { return }
        // Merge 2.2 → 2.3: el freno es «primer plano» (2.3) y lo que descarta se repite al activarse (2.2).
        guard isApplicationInForeground() else {
            if reload { pendingReload = true }
            missedWhileInactive = true
            return
        }
        // Tirones 2.3.1: con otra pestaña delante no se calcula; se apunta y la vuelta al Panel lo hace.
        guard PaginaOcultaEspera.decidir(paginaVisible: isPageShown) == .calcularAhora else { return apuntarOculto(reload) }
        if reload { pendingReload = true }
        hasInterruptedWork = false
        // Un cálculo por etapas en marcha ya leyó los filtros de las etapas hechas: lo pedido ahora corre detrás de él
        // (lote 3 de eficiencia, `finishRecalculation`).
        if isCalculatingInStages { calculationRequestedMidway = true }
        guard recalculateTask == nil else { return }
        #if DEBUG
        debugRecalculationWindowsOpened += 1
        #endif
        recalculateTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            guard !Task.isCancelled, !boundStore.isDetached else { return }
            let shouldReload = pendingReload
            pendingReload = false
            if shouldReload {
                // YALA-IOS-K: los movimientos se leen por tramos y la app atiende toques entre tramo y tramo. Mientras
                // tanto `recalculateTask` sigue puesto: lo que se pida se suma a este cálculo (un recálculo lo cubre el
                // cálculo de abajo, que lee los filtros de ese momento; una recarga, la vuelta que se pide al final).
                // La firma de la carga en marcha: el empujón del final del arranque la pone al día si llega mientras se
                // lee (`dataVersionDidChange`, lote 7 de eficiencia).
                stampCargaEnCurso = currentDataStamp()
                firmaCargaEnCurso = stampCargaEnCurso.map(firma(de:))
                let stamp = currentDataStamp()
                let loaded = await fetchTransactionsInSlices()
                let stampCargado = stampCargaEnCurso ?? stamp
                // Cancelado (fondo, salir del Panel): quien canceló ya soltó la tarea; no se toca nada.
                guard !Task.isCancelled else { return }
                guard !boundStore.isDetached else {
                    recalculateTask = nil
                    return
                }
                guard let loaded else {
                    // La lectura por tramos no pudo ir (lectura fallida): la de siempre, de una vez, con su `catch`.
                    loadData(stamp: stampCargado, preloadedTransactions: nil)
                    await finishRecalculation()
                    return
                }
                // La carga, por tramos que ceden el hilo (lote 8 de eficiencia). Cortada, no se calcula: ya apuntó el
                // trabajo a medias o pidió la recarga.
                guard await cargarPorTramos(stamp: stampCargado, cargados: loaded) else { return }
            }
            await finishRecalculation()
        }
    }

    /// El final de una vuelta del recálculo: el cálculo, por etapas (lote 3 de eficiencia, `performCalculationInStages`).
    /// `recalculateTask` sigue puesto mientras dura, así que lo que se pida a medias no abre otro cálculo que se cruce con
    /// este: una recarga abre la vuelta siguiente y un recálculo, también (`calculationRequestedMidway`), porque las
    /// etapas hechas leyeron los filtros de antes.
    ///
    /// Cortado (la app se fue, se salió del Panel, cambió el almacén): quien canceló ya soltó la tarea y apuntó el trabajo
    /// a medias (`hasInterruptedWork`), así que no se toca nada más; la vuelta lo rehace por su firma.
    private func finishRecalculation() async {
        calculationRequestedMidway = false
        isCalculatingInStages = true
        calculationLostRowsToADeletion = false
        let completed = await performCalculationInStages()
        isCalculatingInStages = false
        if !completed, calculationLostRowsToADeletion, !Task.isCancelled {
            // Cortado por un borrado (lote 4): lo que tenía ya no se puede leer; la recarga trae lo de ahora.
            calculationLostRowsToADeletion = false
            recalculateTask = nil
            scheduleRecalculation(reload: true)
            return
        }
        guard completed else {
            if !Task.isCancelled {
                // Cortado sin cancelar (la app dejó de estar en primer plano antes de que llegara su `setBackground`).
                hasInterruptedWork = true
                recalculateTask = nil
            }
            return
        }
        recalculateTask = nil
        // La foto de los widgets y Spotlight del arranque esperaban a este primer cálculo (tirones 2.3.1 · 5).
        PanelConCifras.marcar()
        if isReady {
            LoadTimeMarks.ready(.coldLaunch)
            LoadTimeMarks.ready(.panel)
        }
        if pendingReload {
            scheduleRecalculation(reload: true)
        } else if calculationRequestedMidway {
            scheduleRecalculation(reload: false)
        }
        calculationRequestedMidway = false
    }

    // MARK: - Lectura de los movimientos por tramos (YALA-IOS-K, 2026-11-13)

    /// Todos los movimientos, del más nuevo al más viejo: lo que necesitan la tendencia y los saldos.
    private static var allTransactionsDescriptor: FetchDescriptor<TransactionItem> {
        FetchDescriptor<TransactionItem>(sortBy: [
            SortDescriptor(\.date, order: .reverse),
            SortDescriptor(\.createdAt, order: .reverse)
        ])
    }

    /// Movimientos por tramo. Un tramo cuesta del orden de 0,1 s en un iPhone 14; todos de una vez pasaban de los 2 s
    /// con un historial grande, con la app sin responder (Sentry YALA-IOS-K, `loadData` → `performAndWait`).
    nonisolated static let transactionSliceSize = 1_500

    /// Tramos que leyó la última carga. Testigo de `SentryHangs2026Nov`; sin uso en la app.
    @ObservationIgnored private(set) var lastLoadSlices = 0

    /// Lee TODOS los movimientos en el orden de `allTransactionsDescriptor`, por tramos de `transactionSliceSize`, y cede
    /// el hilo principal entre uno y otro. `nil` si una lectura falla (el llamador lee de una vez y su `catch` decide).
    ///
    /// Cada tramo sigue al anterior por su CLAVE de orden, no por posición: lo que se guarde entre dos tramos no desplaza
    /// a los siguientes. La clave se repite (importaciones, recurrentes con el mismo instante), así que cada tramo vuelve
    /// a pedir la del último y lo ya leído se descarta por su identidad: ni salta filas ni las cuenta dos veces. Si un
    /// tramo entero es de la misma clave y no trae nada nuevo, no hay forma de avanzar por clave y se lee el resto de una
    /// vez. Una fila cuya fecha se edita entre dos tramos puede quedarse fuera de esta carga: esa edición guarda y la firma
    /// (`lastLoadStamp`, tomada antes de leer) pide la recarga siguiente, como con un guardado justo después de leer.
    ///
    /// La lectura termina cuando un tramo no trae nada nuevo, no cuando trae menos de `transactionSliceSize`: con cambios
    /// sin guardar en el contexto un tramo puede traer una fila de más o de menos, y cortar por la cuenta dejaría fuera el
    /// resto del historial. Lo que se borró mientras se leía (otra tarea del hilo principal entre dos tramos: un borrado
    /// con «Deshacer» que vence, una página de la nube) se descarta al final: leer un `@Model` borrado aborta en el iPhone.
    func fetchTransactionsInSlices() async -> [TransactionItem]? {
        guard let context = modelContext else { return nil }
        // La lectura vive en `LecturaMovimientosPorTramos` desde el lote 7 de eficiencia: la usa también la foto de los
        // widgets. Aquí, entre tramo y tramo se cede el hilo y se comprueba que el cálculo sigue.
        let lectura = LecturaMovimientosPorTramos(context: context, tamano: Self.transactionSliceSize)
        defer { lastLoadSlices = lectura.tramos }
        while !lectura.leerTramo() {
            // Un milisegundo y no `Task.yield()`: el `yield` solo deja pasar a otras tareas del hilo principal, y lo que
            // hace falta es que el run loop atienda los toques entre tramo y tramo.
            do { try await Task.sleep(for: .milliseconds(1)) } catch { return nil }
            guard !Task.isCancelled, !boundStore.isDetached, let current = modelContext, current === context else {
                return nil
            }
        }
        if lectura.fallo != nil {
            #if DEBUG
            print("PanelViewModel: Error loading transactions (tramo \(lectura.tramos + 1)): \(String(describing: lectura.fallo))")
            #endif
            return nil
        }
        return lectura.vivos
    }

    /// Runs all widget calculations from cached data (no SwiftData fetch).
    ///
    /// Por etapas que ceden el hilo principal entre una y otra (lote 3 de eficiencia, 26-nov-2026). Con 16.004
    /// movimientos en el iPhone 14 el cálculo entero tardaba 7 s (16 s compitiendo) de una vez, y si la persona se iba
    /// a otra app en ese rato, iOS no podía tomar la foto de la escena y la cerraba a los 10 s (`0x8BADF00D` en segundo
    /// plano, `docs/qa/rendimiento-iphone14-2026-11-26/`). Entre etapa y etapa la app atiende el paso a segundo plano, y el
    /// freno (`setBackground`) corta lo que falta.
    ///
    /// Y por tramos dentro de cada etapa (lote 4 de eficiencia, 26-nov-2026): `CesionDelHilo` cede el hilo cuando un tramo
    /// pasa de 25 ms y corta si el cálculo ya no sigue (`calculationContinues`). Los recorridos por fecha de presupuestos,
    /// nota de salud y gastos por cuenta van por un índice armado una vez (`IndiceFechasMovimientos`), que devuelve los
    /// mismos movimientos y en el mismo orden: las cifras no cambian. Las marcas «Panel.performCalculation» y las de cada
    /// etapa (`MarcasRecalculoPanel`) lo miden en Instruments.
    /// `false` si se cortó: las etapas hechas ya pintan, las demás conservan lo de antes hasta el próximo cálculo.
    private func performCalculationInStages() async -> Bool {
        guard let sessionState, let context = modelContext else { return true }
        #if DEBUG
        debugCalculationsStarted += 1
        print("PanelViewModel: performCalculation #\(debugCalculationsStarted)")
        #endif
        let marcas = MarcasRecalculoPanel()
        marcasEnCurso = marcas
        savesAtCalculationCheck = StoreSaveCounter.shared.count
        let cesion = CesionDelHilo { [weak self] in
            self?.calculationContinues(context: context) ?? false
        }
        var completado = false
        defer {
            cesion.cerrar()
            marcas.terminar(completado: completado, cesion: cesion)
            marcasEnCurso = nil
        }
        marcas.etapa("indice")
        let indice: IndiceFechasMovimientos<TransactionItem>
        do {
            indice = try await IndiceFechasMovimientos.armar(transactions, fecha: \.date, cesion: cesion)
            marcas.etapa("tendencia")
            try await calculateTrendData(
                accounts: accounts,
                transactions: transactions,
                defaultCurrencyCode: defaultCurrencyCode,
                context: context,
                sessionState: sessionState,
                cesion: cesion
            )
        } catch {
            return false
        }
        guard await continuesAfterStage(context: context) else { return false }
        marcas.etapa("presupuestos")
        if isWidgetVisible(.budgets) {
            do {
                try await calculateBudgetsWidget(
                    budgets: budgets,
                    indice: indice,
                    defaultCurrencyCode: defaultCurrencyCode,
                    cesion: cesion
                )
            } catch {
                return false
            }
        }
        // Shared paidAmounts fetch between the scheduled-payments widget and the
        // Salud Financiera section when both target the current calendar month.
        // If they target different months (e.g. user navigating planification to a
        // past month), each section falls back to its own fetch.
        let scheduledVisible = isWidgetVisible(.scheduledPayments)
        let healthVisible = isSectionVisible(.health)
        var sharedPaidAmounts: [String: [PaidOccurrenceInfo]]? = nil
        let calendar = Calendar.current
        let currentMonthInterval = calendar.dateInterval(of: .month, for: .now)
        let currentMonthStart = currentMonthInterval?.start
        let planMonthStart = calendar.dateInterval(of: .month, for: scheduledPaymentsDisplayMonth)?.start
        let canShareFetch = scheduledVisible
            && healthVisible
            && currentMonthStart != nil
            && currentMonthStart == planMonthStart

        // Cache the filter once — used by both fetch branches below.
        let activePayments: [ScheduledPayment] = (canShareFetch || healthVisible)
            ? scheduledPayments.filter { $0.isActive }
            : []

        if canShareFetch, let monthStart = currentMonthStart {
            sharedPaidAmounts = ScheduledPaymentPaidStatusHelper.loadPaidAmounts(
                for: activePayments, month: monthStart, context: context
            )
        }

        if scheduledVisible {
            calculateScheduledPaymentsWidget(injectedPaidAmounts: sharedPaidAmounts)
        }
        if !hasCalculatedPlanning { hasCalculatedPlanning = true }
        guard await continuesAfterStage(context: context) else { return false }
        marcas.etapa("salud")

        if healthVisible {
            // El score Salud Financiera ahora reacciona a `selectedPeriod`. Para el
            // rango del período cargamos `paidAmounts` con el overload `interval:`.
            // Reusamos `sharedPaidAmounts` solo si el período es el mes en curso
            // (caso común — evita un fetch redundante).
            let scoreInterval = selectedPeriod.dateInterval(customRange: customDateRange)
            let paidForHealth: [String: [PaidOccurrenceInfo]]
            // «Este mes» cierra a las 23:59:59 del último día y el mes natural en la medianoche siguiente: el mismo mes.
            if let shared = sharedPaidAmounts,
               let monthInterval = currentMonthInterval,
               scoreInterval.start == monthInterval.start,
               scoreInterval.end == monthInterval.end || scoreInterval.end == monthInterval.end.addingTimeInterval(-1) {
                paidForHealth = shared
            } else {
                paidForHealth = ScheduledPaymentPaidStatusHelper.loadPaidAmounts(
                    for: activePayments, interval: scoreInterval, context: context
                )
            }
            do {
                try await calculateHealthWidget(paidAmounts: paidForHealth, indice: indice, cesion: cesion)
            } catch {
                return false
            }
        }
        guard await continuesAfterStage(context: context) else { return false }
        marcas.etapa("gastosPorCuenta")

        calculateAccountPeriodExpenses(indice: indice)
        guard await continuesAfterStage(context: context) else { return false }
        marcas.etapa("hero")
        // Hero always computes — it replaces the Panel title and cannot be
        // hidden (see epic out-of-scope). Cheap O(n) pass over `transactions`;
        // the equality guard in `calculateHeroWidget()` suppresses no-op
        // @Observable notifications when the data hasn't changed.
        let (_, heroEligibleAccountIDs) = computeEligibleAccounts(from: accounts)
        calculateHeroWidget(
            eligibleAccountIDs: heroEligibleAccountIDs,
            monthInterval: currentMonthInterval,
            periodInterval: panelDateInterval
        )
        #if DEBUG
        debugCalculationRuns += 1
        #endif
        completado = true
        return true
    }

    /// Entre dos etapas del cálculo: cede el hilo principal (un milisegundo, para que el run loop atienda el paso a
    /// segundo plano y los toques, como `fetchTransactionsInSlices`) y dice si sigue. No sigue si se canceló, si el freno
    /// está puesto o la app ya no está en primer plano, o si el almacén cambió.
    private func continuesAfterStage(context: ModelContext) async -> Bool {
        do { try await Task.sleep(for: .milliseconds(1)) } catch { return false }
        guard !Task.isCancelled, !isInBackground, isApplicationInForeground() else { return false }
        guard !boundStore.isDetached, let current = modelContext, current === context else { return false }
        return !lostRowsToADeletion()
    }

    /// Lo mismo, para los tramos de dentro de una etapa (`CesionDelHilo`, lote 4 de eficiencia), sin la espera: la
    /// cesión ya esperó.
    private func calculationContinues(context: ModelContext) -> Bool {
        guard !Task.isCancelled, !isInBackground, isApplicationInForeground() else { return false }
        guard !boundStore.isDetached, let current = modelContext, current === context else { return false }
        return !lostRowsToADeletion()
    }

    /// Guardados vistos en la última comprobación del cálculo en curso.
    @ObservationIgnored private var savesAtCalculationCheck = 0
    /// El cálculo se cortó porque un guardado borró movimientos que tenía en la mano: lo rehace una recarga.
    @ObservationIgnored private var calculationLostRowsToADeletion = false

    /// ¿Hubo un guardado desde la última comprobación y dejó borrado algún movimiento del cálculo? (lote 4 de eficiencia)
    ///
    /// Con cesiones dentro de las etapas, otra tarea del hilo principal puede borrar entre dos tramos (un «Deshacer» que
    /// vence, una página de la nube), y leer un `@Model` borrado aborta en el iPhone. Un guardado sin borrados no corta:
    /// con una importación o la sincronización en marcha el Panel no terminaría nunca.
    private func lostRowsToADeletion() -> Bool {
        let saves = StoreSaveCounter.shared.count
        guard saves != savesAtCalculationCheck else { return calculationLostRowsToADeletion }
        savesAtCalculationCheck = saves
        if transactions.contains(where: { $0.isDeleted || $0.modelContext == nil }) {
            #if DEBUG
            print("PanelViewModel: un guardado borró movimientos a mitad del cálculo → se corta y recarga")
            #endif
            calculationLostRowsToADeletion = true
        }
        return calculationLostRowsToADeletion
    }

    private func calculateWeekdayWidget(context: PanelCalculationContext) {
        let spending = WeekdaySpendingCalculator.calculate(
            transactions: context.filteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            adjustment: statsAdjustment,
            converter: currencyConverter
        )
        let newData = PanelWeekdayData(weekdaySpending: spending)
        if newData != weekdayWidget { weekdayWidget = newData }
    }

    /// TagsPie widget (Distribución). Enriches each tag summary with its
    /// previous-period amount (mirrors `calculateCategoriesWidget`/`calculateSubcategoriesWidget`)
    /// so the pie shows per-tag variation — otherwise the second calculation
    /// would be pure waste.
    private func calculateTagsWidget(context: PanelCalculationContext) {
        // Tags catalog needed to resolve UUIDs from CSV mirror → Tag objects.
        let allTags: [Tag] = (try? modelContext?.fetch(FetchDescriptor<Tag>())) ?? []

        var currentData = TagSpendingCalculator.calculateTopSpending(
            transactions: context.filteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            allTags: allTags,
            adjustment: statsAdjustment,
            converter: context.converter
        )
        let totalIsApproximate = PieTotalApproximateMark.marks(
            transactions: context.filteredTransactions,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            natures: nil,
            slices: .tags,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        guard context.period != .allTime else {
            let newData = PanelTagsData(
                topTags: currentData, previousTotalAmount: nil, totalIsApproximate: totalIsApproximate
            )
            if newData != tagsWidget { tagsWidget = newData }
            return
        }

        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: context.period,
            mode: .month,
            customRange: nil
        )
        // Previo truncado al punto equivalente del actual; quién entra lo decide el
        // gate `DateAlignmentHelper.aggregatePreviousNeedsAlignment` (p20-15 fase 2).
        // TagSpendingCalculator cuenta solo gasto etiquetado → corte gasto-only
        // (residual documentado: no filtra "tiene tag").
        let previousTransactions = alignedPreviousTransactions(
            previousInterval: previousInterval,
            currentSource: context.filteredTransactions,
            natures: [.expense],
            context: context
        )
        let previousData = TagSpendingCalculator.calculateTopSpending(
            transactions: previousTransactions,
            interval: previousInterval,
            currencyCode: context.defaultCurrencyCode,
            allTags: allTags,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        let previousTotal = previousData.reduce(0) { $0 + $1.amount }
        let previousAmounts = Dictionary(
            uniqueKeysWithValues: previousData.map { ($0.tag.persistentModelID, $0.amount) }
        )
        for index in currentData.indices {
            currentData[index].previousAmount = previousAmounts[currentData[index].tag.persistentModelID]
        }

        let newData = PanelTagsData(
            topTags: currentData,
            previousTotalAmount: previousTotal > 0 ? previousTotal : nil,
            totalIsApproximate: totalIsApproximate
        )
        if newData != tagsWidget { tagsWidget = newData }
    }

    /// Mode is `.year` for `.thisYear`, `.month` otherwise. `.allTime` disables
    /// the comparison (no bounded previous interval). Metric mirrors the trend
    /// chart via `SessionState.selectedTrendMetric`, forced to `.expense` when
    /// `isExpensesOnlyMode` is active.
    /// La métrica de la comparación con el período anterior: la de la curva, o gasto en «Solo gastos».
    private func periodComparisonTrendType() -> TrendType {
        let session = SessionState.shared
        let metric: TrendMetric = session.isExpensesOnlyMode ? .expense : session.selectedTrendMetric
        return convertMetricToTrendType(metric)
    }

    /// `LiveBalanceCalculator.liveBalanceOverride` con las cuentas y movimientos del saldo de la curva, con el saldo vivo
    /// sumado por tramos y una sola vez por cálculo (`memoria`): la misma decisión (`overrideApplies`) y el mismo ancla
    /// (`anchor(from:)`). El mismo converter que la curva: la cifra y su último punto salen de la misma regla
    /// (`panel-balance-chart-contradicts-its-own-figure`).
    private func liveBalanceOverride(
        for metric: TrendType,
        context: PanelCalculationContext,
        cesion: CesionDelHilo,
        memoria: inout LiveBalanceCalculator.Breakdown?
    ) async throws -> LiveBalanceCalculator.LiveAnchorInfo? {
        guard LiveBalanceCalculator.overrideApplies(to: metric, interval: context.effectiveInterval) else { return nil }
        if let ya = memoria { return LiveBalanceCalculator.anchor(from: ya) }
        let breakdown = try await CalculadorasPorTramos.saldoVivo(
            accounts: context.balanceAccounts,
            transactions: context.balanceTransactions,
            preferredCurrencyCode: context.defaultCurrencyCode,
            converter: context.converter,
            cesion: cesion
        )
        memoria = breakdown
        return LiveBalanceCalculator.anchor(from: breakdown)
    }

    private func calculatePeriodComparisonWidget(
        context: PanelCalculationContext, liveBalanceOverride: LiveBalanceCalculator.LiveAnchorInfo?
    ) {
        guard context.period != .allTime else {
            let newData = PanelPeriodComparisonData(supportsComparison: false)
            if newData != periodComparisonWidget { periodComparisonWidget = newData }
            return
        }

        let session = SessionState.shared
        let trendType = periodComparisonTrendType()
        let isBalance = (trendType == .balance)
        let mode: ComparisonMode = context.period == .thisYear ? .year : .month

        let previousInterval = PreviousPeriodHelper.previousInterval(
            for: context.period,
            mode: mode,
            customRange: session.customDateRange
        )

        let currentTxs: [TransactionItem]
        let previousTxs: [TransactionItem]
        if isBalance {
            // Running balance requires all transactions without date filter
            currentTxs = context.balanceTransactions
            previousTxs = context.balanceTransactions
        } else {
            currentTxs = context.filteredTransactions
            previousTxs = context.transactionsWithoutDateFilter.filter {
                previousInterval.contains($0.date)
            }
        }

        // Override solo en current; previous siempre histórico. Llega calculado (`liveBalanceOverride(for:context:…)`).

        let currentResult = TrendDataProcessor.processTrendData(
            transactions: currentTxs,
            accounts: context.eligibleAccounts,
            metric: trendType,
            period: context.period,
            grouping: .day,
            interval: context.effectiveInterval,
            currencyCode: context.defaultCurrencyCode,
            adjustment: statsAdjustment,
            liveBalanceOverride: liveBalanceOverride,
            converter: context.converter
        )

        let previousResult = TrendDataProcessor.processTrendData(
            transactions: previousTxs,
            accounts: context.eligibleAccounts,
            metric: trendType,
            period: context.period,
            grouping: .day,
            interval: previousInterval,
            currencyCode: context.defaultCurrencyCode,
            adjustment: statsAdjustment,
            converter: context.converter
        )

        let allValues = currentResult.points.map(\.value) + previousResult.points.map(\.value)
        let yDomain: ClosedRange<Double>
        if let minV = allValues.min(), let maxV = allValues.max() {
            let padding = (maxV - minV) * 0.1
            yDomain = (minV - padding)...(maxV + padding)
        } else {
            yDomain = 0...1
        }

        let currentTotal = currentResult.points.last?.value ?? 0
        // Total del período anterior ALINEADO al día equivalente del último día
        // con datos del actual (MTD-vs-MTD, p20-15): == último punto VISIBLE de la
        // curva anterior, no el fin del período anterior COMPLETO.
        // El total y su fecha salen del mismo recorte: la fecha es la que dice el chip («vs 20 oct», decisión 11 de 2.3).
        let previousReference = DateAlignmentHelper.alignedPreviousReference(
            previousPoints: previousResult.points,
            currentPoints: currentResult.points,
            currentInterval: context.effectiveInterval,
            previousInterval: previousInterval,
            period: context.period,
            comparisonMode: mode
        )
        let previousTotal: Double? = previousReference?.value

        let newData = PanelPeriodComparisonData(
            currentPoints: currentResult.points,
            previousPoints: previousResult.points,
            yDomain: yDomain,
            currentInterval: context.effectiveInterval,
            previousInterval: previousInterval,
            grouping: .day,
            comparisonMode: mode,
            trendType: trendType,
            period: context.period,
            currentTotal: currentTotal,
            previousTotal: previousTotal,
            previousReferenceDate: previousReference?.date,
            supportsComparison: true
        )
        if newData != periodComparisonWidget { periodComparisonWidget = newData }
    }

    /// Las preferencias de «Tu dinero hoy» que lee la cobertura de la nota: las de `appPreferences` si las hay.
    private var healthCoverageScope: FinancialScoreCalculator.CoverageScope {
        guard let appPreferences else { return .fromDefaults() }
        return FinancialScoreCalculator.CoverageScope(
            includeGroupsInTotal: appPreferences.includeGroupsInPanelTotal,
            moneyOverrides: PanelMoneyScopeLogic.decode(appPreferences.panelMoneyAccountOverrides)
        )
    }

    /// Pre-computes the Financial Score for the Panel 2.0 "Salud Financiera" section.
    /// Called from `performCalculation()` only when `.health` section is visible.
    /// El score reacciona a `selectedPeriod` — cada cambio de período recalcula.
    /// Por partes que ceden el hilo entre una y otra (lote 4 de eficiencia): `FinancialScoreCalculator.plan`, los mismos
    /// pasos que `calculate`.
    private func calculateHealthWidget(
        paidAmounts: [String: [PaidOccurrenceInfo]],
        indice: IndiceFechasMovimientos<TransactionItem>,
        cesion: CesionDelHilo
    ) async throws {
        let includeBridgedGroupTx = (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
        let plan = FinancialScoreCalculator.plan(
            transactions: transactions,
            budgets: budgets,
            scheduledPayments: scheduledPayments,
            accounts: accounts,
            paidAmounts: paidAmounts,
            period: selectedPeriod,
            customRange: customDateRange,
            preferredCurrencyCode: defaultCurrencyCode,
            includeBridgedGroupTx: includeBridgedGroupTx,
            adjustment: statsAdjustment,
            // La cobertura de Compromisos parte de «Tu dinero hoy» (sin tarjetas de crédito), la cifra que enseña la
            // hoja de Salud financiera (20-nov-2026).
            coverageAccounts: FinancialScoreCalculator.coverageAccounts(accounts, scope: healthCoverageScope),
            // «Lo que te queda» no cuenta en «Solo gastos»: sin ingresos no hay nada que medir (lote 2 de la nota).
            countsSavings: !SessionState.shared.isExpensesOnlyMode,
            indice: indice
        )
        for paso in plan.pasos {
            paso()
            try await cesion.cederSiToca()
        }
        let newData = PanelHealthData(score: plan.resultado())
        if newData != healthWidget { healthWidget = newData }
    }

    /// Pre-computes the Hero del mes payload (P20-04).
    ///
    /// Runs on every `performCalculation()` because the Hero replaces the
    /// Panel title and is always visible. It stays cheap:
    ///  - single O(n) pass over `transactions` restricted to the current
    ///    calendar month,
    ///  - zero new fetches (all models are already loaded),
    ///  - resuelve cada importe con `CashFlowCalculator.resolvedAmount`: el
    ///    monto guardado si se guardó en la divisa principal vigente, y una
    ///    conversión con la tasa de su fecha si se guardó en otra.
    /// Only budgets with `periodType == "monthly"` feed the total; mixing
    /// weekly/yearly would distort the ratio. Pro-rating other periodicities
    /// is a future refinement tracked in the epic.
    private func calculateHeroWidget(
        eligibleAccountIDs: Set<PersistentIdentifier>,
        monthInterval calendarMonth: DateInterval?,
        periodInterval: DateInterval
    ) {
        guard let calendarMonth else { return }
        // El mes natural de `Calendar.dateInterval(of: .month)` acaba en el día 1 del siguiente a las 00:00, y
        // `DateInterval` es cerrado: las pastillas del mes contaban lo fechado ese día a medianoche. Acaba en 23:59:59.
        let monthInterval = DateInterval(
            start: calendarMonth.start,
            end: max(calendarMonth.start, calendarMonth.end.addingTimeInterval(-1)))

        // Mes anterior natural — independiente del selectedPeriod del Panel,
        // el Hero siempre compara contra el mes calendario anterior.
        let prevStart = Calendar.current.date(byAdding: .month, value: -1, to: monthInterval.start) ?? monthInterval.start
        // -1s por la misma razon que las ramas de `PreviousPeriodHelper`: `DateInterval` es
        // CERRADO y `monthInterval.start` caeria en los dos periodos. Hoy no se nota porque
        // `HeroBucketsCalculator` usa if/else-if mutuamente excluyente para estos dos
        // buckets, pero esa proteccion vive en el CONSUMIDOR: si alguien los separa, el
        // doble conteo aparece aqui sin tocar esta linea.
        let prevEnd = Calendar.current.date(byAdding: .second, value: -1, to: monthInterval.start) ?? monthInterval.start
        let prevInterval = DateInterval(start: prevStart, end: prevEnd)

        // Todos los montos numéricos del Hero (pills del mes, trend "vs mes
        // anterior", card "Disponible · Período") respetan `eligibleAccountIDs`,
        // que engloba cuenta seleccionada + `Account.keepsHistory`. Filtros
        // finos (categoría, subcategoría, need, focused date) NO aplican al
        // Hero por decisión de producto. El estado del calculator y la IA
        // reaccionan naturalmente a estos inputs — su lógica no se modifica.
        // Ventana previa comparable (MTD-alineada) para el chip "vs período
        // anterior" del hero en Solo Gastos. Se computa siempre (barato) para
        // que el chip esté listo al instante si el usuario togglea el modo; la
        // rama de vista es la que gatea el display. `nil` en `.allTime`.
        let periodPrevInterval = HeroBucketsCalculator.periodPreviousInterval(
            period: selectedPeriod,
            currentInterval: periodInterval,
            customRange: customDateRange
        )

        // El Hero se alimenta de `transactions` directo (no del contexto de widgets), así que
        // honra el toggle "incluir gastos de grupo en stats" aquí: los buckets del Hero son
        // ingreso/gasto (NO saldo). Toggle ON (default) = identidad; OFF = excluye bridgeados.
        let includeGroupTxs = (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
        let includesInHero: (TransactionItem) -> Bool = { tx in
            BridgedTransactionFilter.shouldInclude(
                splitExpenseID: tx.splitExpenseID,
                splitSettlementID: tx.splitSettlementID,
                includeGroupsToggle: includeGroupTxs
            )
        }

        var accumulator = HeroBucketsCalculator.Accumulator(
            monthInterval: monthInterval,
            prevInterval: prevInterval,
            periodInterval: periodInterval,
            periodPrevInterval: periodPrevInterval,
            eligibleAccountIDs: eligibleAccountIDs,
            currencyCode: defaultCurrencyCode,
            adjustment: statsAdjustment,
            converter: currencyConverter
        )
        let totalMonthlyBudget = budgets
            .filter { $0.periodType == "monthly" }
            .reduce(0.0) { $0 + LimiteDelPresupuesto.limiteEnCurso($1) }

        // Sentry YALA-IOS-N (2026-11-18): la pasada recorre el historial entero leyendo cada `@Model`, y con un historial
        // grande dejaba la app sin responder. Un cálculo nuevo releva al que esté a medias.
        heroSliceTask?.cancel()
        heroSliceTask = nil
        let source = transactions
        let size = heroSliceSize
        guard source.count > size else {
            #if DEBUG
            lastHeroSlices = 1
            #endif
            accumulator.add(source.lazy.filter(includesInHero))
            publishHero(accumulator.buckets, periodPrevInterval: periodPrevInterval, totalMonthlyBudget: totalMonthlyBudget)
            return
        }
        // Por tramos, cediendo el hilo entre uno y otro, como la lectura de los movimientos (YALA-IOS-K). Las cifras son las
        // mismas: cada movimiento suma solo en lo suyo (`HeroBucketsCalculator.Accumulator`). Lo que se borró mientras se
        // esperaba se salta: leer un `@Model` borrado aborta en el iPhone (card f8rj).
        // Se arma al copiar los movimientos, no al arrancar la tarea: un aviso que llegue entre medias tiene que verse.
        let watch = HeroStoreChangeWatch(storeIdentifier: source.first?.persistentModelID.storeIdentifier)
        heroSliceTask = Task { @MainActor [weak self] in
            defer { watch.stop() }
            var accumulator = accumulator
            var start = source.startIndex
            var slices = 0
            while start < source.endIndex {
                // Cancelada: quien canceló (un cálculo nuevo, salir del Panel) ya soltó la tarea.
                guard !Task.isCancelled, let self else { return }
                guard !self.boundStore.isDetached else {
                    self.heroSliceTask = nil
                    return
                }
                // Algo pudo borrar lo que queda por leer: un guardado que borró movimientos, o el espejo de iCloud (sus
                // avisos no traen un guardado del proceso). Se recarga y el hero sale de la vuelta siguiente. Un eco del
                // motor de la nube o un ciclo vacío ya no cortan (`HeroStoreChangeWatch`).
                guard !watch.shouldCut() else {
                    #if DEBUG
                    self.debugHeroCutsByRemoteChange += 1
                    #endif
                    self.heroSliceTask = nil
                    self.scheduleRecalculation(reload: true)
                    return
                }
                let end = min(start + size, source.endIndex)
                let slice = source[start..<end].lazy.filter { !$0.isDeleted && $0.modelContext != nil }
                accumulator.add(slice.filter(includesInHero))
                slices += 1
                start = end
                guard start < source.endIndex else { break }
                // Un milisegundo y no `Task.yield()`: lo que hace falta es que el run loop atienda los toques.
                do { try await Task.sleep(for: .milliseconds(1)) } catch { return }
            }
            guard !Task.isCancelled, let self else { return }
            self.heroSliceTask = nil
            guard !self.boundStore.isDetached else { return }
            #if DEBUG
            self.lastHeroSlices = slices
            #endif
            self.publishHero(accumulator.buckets, periodPrevInterval: periodPrevInterval,
                             totalMonthlyBudget: totalMonthlyBudget)
        }
    }

    /// Movimientos por tramo del hero. Hasta este número, la pasada es de una vez, como siempre. Los tests lo cambian
    /// para comparar la pasada por tramos con la de una vez sobre las mismas filas.
    @ObservationIgnored var heroSliceSize = 1_000

    /// El hero a medias, si el historial pasa de un tramo (`calculateHeroWidget`).
    @ObservationIgnored private var heroSliceTask: Task<Void, Never>?

    #if DEBUG
    /// Tramos de la última pasada completa del hero. Testigo de `CuelguesHeroWidget`; sin uso en la app.
    @ObservationIgnored private(set) var lastHeroSlices = 0
    /// Veces que un aviso del espejo de iCloud cortó el hero a medias. Solo para los tests.
    @ObservationIgnored private(set) var debugHeroCutsByRemoteChange = 0
    /// `true` mientras el hero se calcula por tramos. Solo para los tests.
    var isHeroCalculating: Bool { heroSliceTask != nil }
    #endif

    /// Lo que el hero pinta, a partir de sus cifras.
    private func publishHero(
        _ buckets: HeroBucketsCalculator.Buckets,
        periodPrevInterval: DateInterval?,
        totalMonthlyBudget: Double
    ) {
        var newPeriod = PanelHeroPeriodData(income: buckets.periodIncome, expense: buckets.periodExpense)
        newPeriod.periodPrevExpense = periodPrevInterval == nil ? nil : buckets.periodPrevExpense
        newPeriod.incomeApproximate = buckets.periodIncomeApproximate
        newPeriod.expenseApproximate = buckets.periodExpenseApproximate
        newPeriod.amountsAreApproximate = buckets.periodNetApproximate
        newPeriod.periodHadMovements = buckets.periodHasAnyTx
        if newPeriod != heroPeriodWidget { heroPeriodWidget = newPeriod }

        let newData = HeroMonthCalculator.calculate(
            monthIncome: buckets.monthIncome,
            monthExpense: buckets.monthExpense,
            totalMonthlyBudget: totalMonthlyBudget
        )
        let wrapped = PanelHeroData(data: newData)
        if wrapped != heroWidget { heroWidget = wrapped }
    }

    /// Pre-computes total account balances (not period-dependent).
    /// Called from loadData() — only when transactions actually change.
    ///
    /// Los saldos (`AccountBalanceCalculator.SumaSaldosPorCuenta`, la suma de `batchCalculateBalances`) y las líneas de
    /// la tarjeta «Grupos» (`LineasDeLaTarjetaDeGrupos`) se suman en la MISMA pasada: antes eran dos recorridos de los
    /// 16 k movimientos (lote 8 de eficiencia).
    private func calculateAccountBalances() {
        var saldos = AccountBalanceCalculator.SumaSaldosPorCuenta(accounts: accounts)
        var lineas = LineasDeLaTarjetaDeGrupos(accounts: accounts)
        for tx in transactions {
            saldos.sumar(tx)
            lineas.sumar(tx)
        }
        publicarSaldosDeCuentas(saldos.saldos, lineas: lineas.lineas)
    }

    /// Lo mismo, por tramos que ceden el hilo (la carga del arranque, `cargarPorTramos`).
    private func calculateAccountBalances(cesion: CesionDelHilo) async throws {
        var saldos = AccountBalanceCalculator.SumaSaldosPorCuenta(accounts: accounts)
        var lineas = LineasDeLaTarjetaDeGrupos(accounts: accounts)
        try await CalculadorasPorTramos.recorrer(transactions, cesion: cesion) { tx in
            saldos.sumar(tx)
            lineas.sumar(tx)
        }
        publicarSaldosDeCuentas(saldos.saldos, lineas: lineas.lineas)
    }

    private func publicarSaldosDeCuentas(
        _ batchBalances: [PersistentIdentifier: Decimal], lineas newGroupLines: [GroupsAccountCardLogic.GroupLine]
    ) {
        let newBalances = batchBalances.mapValues { ($0 as NSDecimalNumber).doubleValue }
        if newBalances != accountBalances { accountBalances = newBalances }
        if newGroupLines != groupAccountLines { groupAccountLines = newGroupLines }
    }

    /// Pre-computes period-specific expenses per account (expenses-only mode). La regla es `AccountSpendingLogic`, la
    /// misma de la vista de cuenta: una devolución resta.
    /// Called from performCalculation() — recalculates on period/filter changes.
    /// Con `indice` (lote 4 de eficiencia), solo los movimientos del período, en su orden: `spentByAccount` filtra igual
    /// por dentro y da la misma cifra.
    private func calculateAccountPeriodExpenses(indice: IndiceFechasMovimientos<TransactionItem>? = nil) {
        let newExpenses = AccountSpendingLogic.spentByAccount(
            indice?.elementos(en: panelDateInterval) ?? transactions,
            accounts: accounts.map(\.persistentModelID),
            in: panelDateInterval,
            adjustment: statsAdjustment,
            key: \.persistentModelID
        )
        if newExpenses != accountPeriodExpenses { accountPeriodExpenses = newExpenses }
    }

    // MARK: - Scheduled Payments Widget Calculation

    /// Display month derived from selectedPeriod — mirrors logic previously in ScheduledPaymentsWidget.
    private var scheduledPaymentsDisplayMonth: Date {
        let calendar = Calendar.current
        let now = Date.now
        switch selectedPeriod {
        case .thisWeek, .last7Days, .last30Days, .thisMonth, .payCycle:
            return now
        case .lastMonth, .lastPayCycle:
            return calendar.date(byAdding: .month, value: -1, to: now) ?? now
        case .thisYear:
            return now
        case .lastYear:
            return calendar.date(byAdding: .year, value: -1, to: now) ?? now
        case .allTime:
            return now
        case .custom:
            return customDateRange?.start ?? now
        }
    }

    private func scheduledPaymentIcon(_ payment: ScheduledPayment) -> String {
        payment.subcategory?.iconName
            ?? payment.subcategory?.category?.iconName
            ?? (payment.paymentCategory == PaymentCategory.subscription.rawValue
                ? PaymentCategory.subscription.iconName
                : PaymentCategory.recurring.iconName)
    }

    private func scheduledPaymentColor(_ payment: ScheduledPayment) -> String {
        payment.subcategory?.colorHex
            ?? payment.subcategory?.category?.colorHex
            ?? AppConstants.defaultColorHex
    }

    private func formatScheduledDueDate(days: Int, date: Date) -> String {
        if days < 0 {
            return String(format: L10n.Scheduled.Widget.daysAgo, abs(days))
        } else if days == 0 {
            return L10n.Date.today
        } else if days == 1 {
            return L10n.Scheduled.Widget.tomorrow
        } else if days <= 7 {
            return String(format: L10n.Scheduled.Widget.inDays, days)
        } else {
            return Self.shortDateFormatter.string(from: date)
        }
    }

    /// Pre-computes all scheduled payments widget data from cached models.
    /// Called from performCalculation() — runs outside the SwiftUI render pass.
    ///
    /// - Parameter injectedPaidAmounts: Optional pre-computed paidAmounts map. When provided,
    ///   skips the internal fetch and uses the injected value. Used by `performCalculation()`
    ///   to share the fetch with `calculateHealthWidget()` when both sections are visible and
    ///   they target the same month. Pass `nil` to preserve the original (self-fetch) behavior.
    private func calculateScheduledPaymentsWidget(
        injectedPaidAmounts: [String: [PaidOccurrenceInfo]]? = nil
    ) {
        guard let context = modelContext else { return }

        let displayMonth = scheduledPaymentsDisplayMonth
        let calendar = Calendar.current

        // 1. Filter payments (replaces widget's filteredPayments computed property)
        let allActive = scheduledPayments.filter { $0.isActive }
        let filtered: [ScheduledPayment]
        if let categoryFilter = scheduledPaymentsWidgetFilter.paymentCategoryFilter {
            filtered = allActive.filter { $0.paymentCategory == categoryFilter }
        } else {
            filtered = allActive
        }

        // 2. Load paid amounts (use injected if provided to share with health section,
        // else fetch — moves from widget's .task(id:) to here)
        let paidAmounts: [String: [PaidOccurrenceInfo]] = injectedPaidAmounts
            ?? ScheduledPaymentPaidStatusHelper.loadPaidAmounts(
                for: filtered, month: displayMonth, context: context
            )

        // 3. Calculate monthly total + paid amount (filtered).
        var monthlyTotal: Double = 0
        var paidAmount: Double = 0
        /// Lo que falta pagar, con lo que salió de una tasa aproximada.
        var pendingByRate = ScheduledPaymentCalendarLogic.RatedSum()
        var paidByRate = ScheduledPaymentCalendarLogic.RatedSum()
        if calendar.dateInterval(of: .month, for: displayMonth) != nil {
            let converter = currencyConverter

            /// Returns (total, paid). `total` sums expense occurrences (paid at real amount, pending at planned amount).
            /// `paid` sums only the occurrences that have a `PaidOccurrenceInfo` associated.
            func accumulateMonthlyTotal(
                payments: [ScheduledPayment],
                paid: [String: [PaidOccurrenceInfo]]
            ) -> (total: Double, paid: Double) {
                var total: Double = 0
                var paidTotal: Double = 0
                let expensePayments = payments.filter { $0.transactionType != "income" }

                for payment in expensePayments {
                    let occurrences = ScheduledPaymentDateCalculator.paymentDatesInMonth(
                        params: payment.dateCalculatorParams, month: displayMonth
                    )
                    var remainingInfos = paid[payment.id.uuidString] ?? []

                    for date in occurrences.sorted() {
                        let isSkipped = payment.isDateSkipped(date)
                        let amount: Double
                        let currency: String
                        let isPaidOccurrence: Bool
                        if !remainingInfos.isEmpty && !isSkipped {
                            let info = remainingInfos.removeFirst()
                            amount = info.amount
                            currency = info.currencyCode
                            isPaidOccurrence = true
                        } else if !isSkipped {
                            amount = payment.amount
                            currency = payment.currencyCode
                            isPaidOccurrence = false
                        } else {
                            continue
                        }

                        let convertedAmount: Double
                        var isApproximate = false
                        if currency != defaultCurrencyCode, amount > 0 {
                            let converted = converter.convertCheckedWithLatestRate(
                                Decimal(amount),
                                from: currency,
                                to: defaultCurrencyCode,
                                context: context
                            )
                            convertedAmount = NSDecimalNumber(decimal: converted.amount).doubleValue
                            isApproximate = !converted.quality.isExact
                        } else {
                            convertedAmount = amount
                        }

                        total += convertedAmount
                        if isPaidOccurrence {
                            paidTotal += convertedAmount
                            paidByRate.add(convertedAmount, isApproximate: isApproximate)
                        } else {
                            pendingByRate.add(convertedAmount, isApproximate: isApproximate)
                        }
                    }
                }
                return (total, paidTotal)
            }

            let filteredResult = accumulateMonthlyTotal(payments: filtered, paid: paidAmounts)
            monthlyTotal = filteredResult.total
            paidAmount = filteredResult.paid
        }

        // 3c. PP2-06b polish: pending count filtered — definiciones con ≥1 ocurrencia
        //     no pagada/no skipped en displayMonth. Income excluido (espeja accumulateMonthlyTotal).
        var pendingCount = 0
        var pendingIsEstimate = pendingByRate.isApproximate
        var totalIsEstimate = (pendingByRate + paidByRate).isApproximate
        for payment in filtered where payment.transactionType != "income" {
            let dates = ScheduledPaymentDateCalculator.paymentDatesInMonth(
                params: payment.dateCalculatorParams, month: displayMonth
            )
            guard !dates.isEmpty else { continue }
            let paidOccurrences = paidAmounts[payment.id.uuidString]?.count ?? 0
            let skippedCount = dates.count(where: { payment.isDateSkipped($0) })
            if dates.count - paidOccurrences - skippedCount > 0 {
                pendingCount += 1
                if payment.isVariableAmount, payment.amount != 0 {
                    pendingIsEstimate = true
                    totalIsEstimate = true
                }
            }
        }

        // 4. Build upcoming payments list (moves from widget's getUpcomingPayments())
        let today = calendar.startOfDay(for: Date.now)
        var listItems: [ScheduledPaymentListItem] = []
        /// Los pagos con algo pendiente en el mes a la vista: esos no suman su vencimiento del mes siguiente.
        var paymentsWithPendingInMonth: Set<UUID> = []

        for payment in filtered {
            let dates = ScheduledPaymentDateCalculator.paymentDatesInMonth(
                params: payment.dateCalculatorParams, month: displayMonth
            )
            let paidCount = paidAmounts[payment.id.uuidString]?.count ?? 0
            var remainingPaid = paidCount

            let icon = scheduledPaymentIcon(payment)
            let color = scheduledPaymentColor(payment)

            for date in dates.sorted() {
                let dueDate = calendar.startOfDay(for: date)
                let days = calendar.dateComponents([.day], from: today, to: dueDate).day ?? 0
                let dueStatus: DueStatus = days < 0 ? .past : (days == 0 ? .today : .upcoming)
                let isSkipped = payment.isDateSkipped(date)
                let isPaid = remainingPaid > 0 && !isSkipped
                if isPaid { remainingPaid -= 1 }
                if !isPaid && !isSkipped { paymentsWithPendingInMonth.insert(payment.id) }

                listItems.append(ScheduledPaymentListItem(
                    id: "\(payment.persistentModelID)-\(date.timeIntervalSince1970)",
                    name: payment.name,
                    amount: payment.amount,
                    currencyCode: payment.currencyCode,
                    isIncome: payment.transactionType == "income",
                    isVariableAmount: payment.isVariableAmount,
                    icon: icon,
                    color: color,
                    dueDate: dueDate,
                    dueStatus: dueStatus,
                    dueDateLabel: formatScheduledDueDate(days: days, date: date),
                    isPaid: isPaid,
                    isSkipped: isSkipped
                ))
            }
        }

        // Filter to pending only
        var pendingItems = listItems.filter { !$0.isPaid && !$0.isSkipped }

        // 4b. Con el mes de hoy a la vista, cada pago que ya no tiene nada pendiente este mes suma su siguiente
        // vencimiento, aunque caiga el mes que viene (opción 1 de Jürgen, 25-nov-2026; `ScheduledPaymentsUpcomingLogic`).
        // Los totales de arriba siguen siendo del mes.
        if ScheduledPaymentsUpcomingLogic.looksAhead(displayMonth: displayMonth, now: Date.now, calendar: calendar) {
            for payment in filtered where !paymentsWithPendingInMonth.contains(payment.id) {
                guard let date = ScheduledPaymentsUpcomingLogic.nextOccurrence(
                    afterMonthOf: displayMonth, params: payment.dateCalculatorParams,
                    isSkipped: { payment.isDateSkipped($0) }, calendar: calendar)
                else { continue }
                let dueDate = calendar.startOfDay(for: date)
                let days = calendar.dateComponents([.day], from: today, to: dueDate).day ?? 0
                pendingItems.append(ScheduledPaymentListItem(
                    id: "\(payment.persistentModelID)-\(date.timeIntervalSince1970)",
                    name: payment.name,
                    amount: payment.amount,
                    currencyCode: payment.currencyCode,
                    isIncome: payment.transactionType == "income",
                    isVariableAmount: payment.isVariableAmount,
                    icon: scheduledPaymentIcon(payment),
                    color: scheduledPaymentColor(payment),
                    dueDate: dueDate,
                    dueStatus: .upcoming,
                    dueDateLabel: formatScheduledDueDate(days: days, date: date),
                    isPaid: false,
                    isSkipped: false
                ))
            }
        }

        // Sort by date, limit to 3
        let upcomingPayments = Array(
            pendingItems
                .sorted { $0.dueDate < $1.dueDate }
                .prefix(ScheduledPaymentsUpcomingLogic.maxItems)
        )

        // 5. Build calendar paymentsByDay (moves from widget's calendarGrid)
        var paymentsByDay: [Int: [ScheduledPaymentCalendarEntry]] = [:]
        for payment in filtered {
            let dates = ScheduledPaymentDateCalculator.paymentDatesInMonth(
                params: payment.dateCalculatorParams, month: displayMonth
            ).sorted()
            let paidCount = paidAmounts[payment.id.uuidString]?.count ?? 0
            var remainingPaid = paidCount

            for date in dates {
                let day = calendar.component(.day, from: date)
                let isSkipped = payment.isDateSkipped(date)
                let isPaid = remainingPaid > 0 && !isSkipped
                if isPaid { remainingPaid -= 1 }
                paymentsByDay[day, default: []].append(ScheduledPaymentCalendarEntry(
                    id: "\(payment.persistentModelID)-\(date.timeIntervalSince1970)",
                    name: payment.name,
                    isPaid: isPaid,
                    isSkipped: isSkipped
                ))
            }
        }

        // 6. Assemble and compare
        let newData = PanelScheduledPaymentsData(
            monthlyTotal: monthlyTotal,
            paidAmount: paidAmount,
            activeCount: filtered.count,
            pendingCount: pendingCount,
            pendingIsEstimate: pendingIsEstimate,
            totalIsEstimate: totalIsEstimate,
            displayMonth: displayMonth,
            periodLabel: Self.scheduledPaymentsPeriodLabel(for: displayMonth, locale: AppLocale.current),
            upcomingPayments: upcomingPayments,
            paymentsByDay: paymentsByDay
        )
        if newData != scheduledPaymentsWidget { scheduledPaymentsWidget = newData }
    }
}

// MARK: - Calendar Extension for Budget Calculations

/// Los filtros de sesión que cambian lo que pinta el Panel. Comparar la clave entera evita recalcular por una escritura
/// que deja el mismo valor (`onChange` tampoco lo hacía).
struct PanelSessionFilterKey: Equatable {
    let period: DetailPeriod
    let customDateRange: DateInterval?
    let accountIDs: Set<PersistentIdentifier>
    let categoryIDs: Set<PersistentIdentifier>
    let subcategoryIDs: Set<PersistentIdentifier>
    let needs: Set<SubcategoryNeed>
    let tags: Set<PersistentIdentifier>
    let currencies: Set<CurrencyCode>
    let natures: Set<TransactionNature>
    let amountCondition: AmountFilterCondition
    let searchText: String
    let excluded: SessionState.ExcludedFilterSets
    let trendMetric: TrendMetric

    @MainActor
    init(_ session: SessionState) {
        period = session.selectedPeriod
        customDateRange = session.customDateRange
        accountIDs = session.selectedAccountIDs
        categoryIDs = session.selectedCategoryIDs
        subcategoryIDs = session.selectedSubcategoryIDs
        needs = session.selectedNeeds
        tags = session.selectedTags
        currencies = session.selectedCurrencies
        natures = session.selectedTransactionNatures
        amountCondition = session.amountCondition
        searchText = session.searchText
        excluded = session.excludedFilterSets
        trendMetric = session.selectedTrendMetric
    }
}

/// Lo que mira el hero del Panel mientras se calcula por tramos para saber si lo que tiene en la mano pudo borrarse (card
/// `tablero-un-ciclo-de-la-nube-a-mitad-del-calculo-g4a6`, medido el 21-nov-2026 con 20.000 movimientos).
///
/// Hasta el 29-nov el hero cortaba con cualquier `NSPersistentStoreRemoteChange`, y ese aviso llega también con los
/// guardados del propio proceso: un ciclo de la nube, aunque viniera vacío, cortaba el hero y recargaba el Panel entero
/// (unos 2,9 s más). Ahora corta solo con dos cosas, las que de verdad pueden borrar algo de lo que queda por leer:
/// - **un guardado del proceso que borró movimientos** (`ModelContext.didSave` con algún `TransactionItem` en sus
///   borrados), de cualquier contexto;
/// - **avisos de cambio remoto del almacén de los movimientos que ningún guardado del proceso explica**: los funde el
///   espejo de iCloud u otro proceso, que no publican `didSave`. Un aviso de otro almacén (sync-meta, Grupos) no cuenta.
///
/// El orden en que llegan un guardado y su aviso remoto no está garantizado: un aviso sin explicar tiene que verse en dos
/// comprobaciones seguidas para cortar. El filtro por fila del hero (`isDeleted || modelContext == nil`) sigue debajo.
@MainActor
final class HeroStoreChangeWatch {

    /// Avisos remotos del almacén del hero (o de almacén sin decir) y guardados del proceso que lo tocaron.
    private(set) var remoteChanges = 0
    private(set) var ownSaves = 0
    /// Un guardado del proceso borró algún movimiento.
    private(set) var deletedTransactions = false
    /// La comprobación anterior ya vio avisos sin explicar.
    private var unexplainedAtLastCheck = false

    private let storeIdentifier: String?
    private let center: NotificationCenter
    nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

    private static let transactionEntity = String(describing: TransactionItem.self)

    init(storeIdentifier: String?, center: NotificationCenter = .default) {
        self.storeIdentifier = storeIdentifier
        self.center = center
        observers.append(center.addObserver(
            forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main
        ) { [weak self] note in
            let store = note.userInfo?[NSStoreUUIDKey] as? String
            MainActor.assumeIsolated { self?.noteRemoteChange(store: store) }
        })
        observers.append(center.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] note in
            let info = note.userInfo ?? [:]
            let ids = [ModelContext.NotificationKey.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
                .flatMap { info[$0.rawValue] as? [PersistentIdentifier] ?? [] }
            let deleted = info[ModelContext.NotificationKey.deletedIdentifiers.rawValue] as? [PersistentIdentifier] ?? []
            MainActor.assumeIsolated { self?.noteSave(touched: ids, deleted: deleted) }
        })
    }

    deinit {
        for observer in observers { center.removeObserver(observer) }
    }

    func stop() {
        for observer in observers { center.removeObserver(observer) }
        observers = []
    }

    /// ¿Hay que dejar lo que se tiene en la mano y recargar?
    func shouldCut() -> Bool {
        if deletedTransactions { return true }
        let unexplained = remoteChanges > ownSaves
        defer { unexplainedAtLastCheck = unexplained }
        return unexplained && unexplainedAtLastCheck
    }

    private func belongsToHeroStore(_ store: String?) -> Bool {
        // Sin saber de qué almacén es (un aviso sin `userInfo`, un almacén sin identificador), cuenta: el lado seguro.
        guard let store, let storeIdentifier else { return true }
        return store == storeIdentifier
    }

    private func noteRemoteChange(store: String?) {
        if belongsToHeroStore(store) { remoteChanges += 1 }
    }

    private func noteSave(touched: [PersistentIdentifier], deleted: [PersistentIdentifier]) {
        if deleted.contains(where: { $0.entityName == Self.transactionEntity }) { deletedTransactions = true }
        // Un guardado sin identificadores (no debería pasar) explica un aviso: contarlo no corta, y el borrado de
        // movimientos tiene su propia señal arriba.
        if touched.isEmpty || touched.contains(where: { belongsToHeroStore($0.storeIdentifier) }) { ownSaves += 1 }
    }
}
