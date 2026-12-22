//
//  InsightsViewModel.swift
//  Yala
//
//  ViewModel for Smart Insights tab. Computes local data via InsightsCalculator,
//  optionally generates AI insights for Pro users.
//

import Foundation
import SwiftData
import SwiftUI

@MainActor
@Observable
final class InsightsViewModel {

    // MARK: - Data

    private(set) var insightData: InsightData?

    /// Salud Financiera (mes actual). Siempre representa el mes calendario en curso —
    /// el selector de periodo de Resumen no afecta este score (mismo contrato que el
    /// widget del Panel). Nil hasta que `calculateFinancialScore` corra al menos una vez.
    private(set) var financialScore: FinancialScore?

    // MARK: - AI State

    private(set) var aiInsights: LLMInsightResponse?
    private(set) var isLoadingAI = false
    /// Por qué falló el análisis de IA. El texto lo elige la vista (`AIInsightCardComponents.message(for:)`).
    private(set) var aiError: AIInsightFailure?
    private(set) var aiActivated = false

    /// Con qué cifras y a qué hora se escribió el texto que se ve (`aiInsights`). `nil` si no se sabe (la caché vieja
    /// por número de registros): entonces no se marca nada.
    private(set) var shownAISnapshot: StatsAIAutoRefreshLogic.Snapshot?
    private(set) var shownAIWrittenAt: Date?
    /// «Actualizar» de la marca tocado con el techo del día ya gastado: la marca lo dice en vez de llamar.
    private(set) var staleRefreshBlockedByDailyCap = false

    /// La hora en que se escribió el texto que se ve, si se escribió con cifras que ya no son las de ahora
    /// («Escrito con tus datos de las HH:MM · Actualizar»). `nil` con las mismas cifras: sin marca.
    var aiWrittenWithOlderDataAt: Date? {
        guard aiInsights != nil else { return nil }
        return StatsAIAutoRefreshLogic.writtenWithOlderData(
            shown: shownAISnapshot, writtenAt: shownAIWrittenAt, current: currentAISnapshot()
        )
    }

    // MARK: - AI Generation Context (stored for on-demand button)

    private var lastPeriod: DetailPeriod?
    private var lastFilterHash: Int = 0
    private var lastTxnCount: Int = 0
    private var lastCurrencyCode: String = ""
    private var lastComparisonMode: ComparisonMode = .month
    private var lastCriteria: FilterCriteria = .empty
    private var lastAccounts: [Account] = []
    private var lastCategories: [Category] = []
    private var lastTags: [Tag] = []
    private var lastCustomRange: DateInterval?

    /// Sube cada vez que cambia el contexto del análisis (período, filtros, datos). La vista lo usa como `id` de la tarea
    /// que genera sola el «Resumen con IA» al abrir Observaciones (UX 2.2 · L11-7).
    private(set) var aiContextVersion = 0

    /// Dónde se guardan las respuestas por huella. Inyectable para los tests.
    var aiResultStore: InsightsAIResultStore = .shared

    /// La última respuesta de cada ranura y lo que se generó hoy, para que el resumen salga solo (encargo
    /// `estadisticas-ia-automatica`). Inyectable para los tests.
    @ObservationIgnored var autoRefreshStore: StatsAIAutoRefreshStore = .shared

    /// Pro y consentimiento. Los seams llegan como propiedades: un valor por defecto que lea un singleton `@MainActor`
    /// en un `init` se evalúa fuera del actor.
    @ObservationIgnored var isProProvider: @MainActor () -> Bool = { FeatureGateService.shared.canAccess(.smartInsightsAI) }
    @ObservationIgnored var hasConsentProvider: @MainActor () -> Bool = {
        UserDefaults.standard.bool(forKey: AppPreferences.Keys.aiInsightsConsentAccepted)
    }
    /// El permiso de Estadísticas aceptado con el texto VIGENTE (`AIConsentRevision`): lo pide la IA de los gastos hormiga,
    /// que manda nombres de compras que el texto anterior no mencionaba. El resumen de siempre sigue con `hasConsentProvider`.
    @ObservationIgnored var hasCurrentConsentProvider: @MainActor () -> Bool = { AIConsentRevision.hasCurrentInsightsConsent() }
    @ObservationIgnored var isOnlineProvider: @MainActor () -> Bool = { NetworkMonitor.shared.isConnected }
    /// Los datos personales viven en la nube de Yala: ahí la IA lee con más detalle (gastos hormiga Pro; decisión de
    /// Jürgen del 2026-11-06, y el permiso lo dice).
    @ObservationIgnored var isCloudProvider: @MainActor () -> Bool = { CloudSyncFlags.storageMode == .cloud }
    /// La llamada al servicio de IA: `(datos agregados, clave, tono, enfoque, saltar caché)`. En producción,
    /// `InsightsLLMService`.
    @ObservationIgnored var aiRequest: @MainActor ([String: Any], String, InsightTone, InsightFocus, Bool) async throws -> LLMInsightResponse = {
        #if DEBUG
        if UITestHooks.statsAIReply { return StatsAIUITestReply.summary }
        #endif
        return try await InsightsLLMService.shared.generateInsights(
            aggregatedData: $0, cacheKey: $1, tone: $2, focus: $3, bypassCache: $4
        )
    }

    // MARK: - Gastos hormiga con IA (Pro, ticket `insights-ant-expenses-ai-version-for-pro`)

    /// Lo que la IA juntó y su consejo, ya validado (`AntExpensesAILogic`). `nil` sin respuesta para lo que se ve.
    private(set) var antAI: AntAIInsight?
    private(set) var isLoadingAntAI = false
    /// La huella de la pregunta de hormigas que va de camino, si hay una.
    @ObservationIgnored var antAIInFlightFingerprint: String?
    /// La llamada de hormigas. En producción, `AntExpensesAIService`.
    @ObservationIgnored var antAIRequest: @MainActor ([String: Any]) async throws -> AntAIResponse = {
        #if DEBUG
        if UITestHooks.statsAIReply { return AntExpensesUITestReply.reply(for: $0) }
        #endif
        return try await AntExpensesAIService.shared.generate(payload: $0)
    }

    /// Pro con la IA aceptada y sin nada a la vista todavía: la decisión automática está por llegar. Las tarjetas pintan
    /// «Analizando…» en vez del botón mientras dura (`autoRefreshIfNeeded`).
    private(set) var isAwaitingAutoDecision = false

    /// La huella de la pregunta que va de camino al servicio de IA, si hay una.
    private var inFlightAIFingerprint: String?

    // MARK: - Preferences

    var currentTone: InsightTone { .current }
    var currentFocus: InsightFocus { .current }

    // MARK: - Equality Guard

    private(set) var lastInputsSignature: Int = 0

    /// Forces the next `calculateInsightsData` call to recompute even if inputs match.
    func invalidateCache() { lastInputsSignature = 0 }

    // MARK: - Calculation

    /// Computes all insights data from filtered transactions.
    func calculateInsightsData(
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
        adjustment: GroupBridgeStatsAdjustment = .none,
        paidAmounts: [String: [PaidOccurrenceInfo]] = [:]
    ) {
        guard let pasada = pendingPass(
            transactions: transactions, accounts: accounts, budgets: budgets, scheduledPayments: scheduledPayments,
            period: period, criteria: criteria, currencyCode: currencyCode, customRange: customRange,
            comparisonMode: comparisonMode, adjustment: adjustment, paidAmounts: paidAmounts
        ) else { return }
        lastInputsSignature = pasada.signature
        insightData = InsightsCalculator.calculate(pasada.entrada)
    }

    /// Lo mismo que `calculateInsightsData`, cediendo el hilo principal entre las calculadoras (card YAL-122). Publica y
    /// guarda la firma solo al terminar: cortada a medias lanza, y la pasada siguiente vuelve a calcular.
    func calculateInsightsDataInSteps(
        transactions: [TransactionItem],
        accounts: [Account],
        budgets: [Budget],
        scheduledPayments: [ScheduledPayment],
        period: DetailPeriod,
        criteria: FilterCriteria,
        currencyCode: String,
        customRange: DateInterval?,
        comparisonMode: ComparisonMode = .month,
        adjustment: GroupBridgeStatsAdjustment = .none,
        paidAmounts: [String: [PaidOccurrenceInfo]] = [:],
        cesion: CesionDelHilo
    ) async throws {
        guard let pasada = pendingPass(
            transactions: transactions, accounts: accounts, budgets: budgets, scheduledPayments: scheduledPayments,
            period: period, criteria: criteria, currencyCode: currencyCode, customRange: customRange,
            comparisonMode: comparisonMode, adjustment: adjustment, paidAmounts: paidAmounts
        ) else { return }
        let data = try await InsightsCalculator.calculateInSteps(pasada.entrada, cesion: cesion)
        lastInputsSignature = pasada.signature
        insightData = data
    }

    /// Lo que hay que calcular y su firma, o `nil` si nada cambió desde la última pasada.
    private func pendingPass(
        transactions: [TransactionItem],
        accounts: [Account],
        budgets: [Budget],
        scheduledPayments: [ScheduledPayment],
        period: DetailPeriod,
        criteria: FilterCriteria,
        currencyCode: String,
        customRange: DateInterval?,
        comparisonMode: ComparisonMode,
        adjustment: GroupBridgeStatsAdjustment,
        paidAmounts: [String: [PaidOccurrenceInfo]]
    ) -> (signature: Int, entrada: InsightsCalculator.Entrada)? {
        // El toggle "incluir transacciones de grupos en estadísticas" filtra las TX
        // bridgeadas y por tanto es un input del cálculo — debe entrar en la firma
        // del gate, o cambiarlo no invalidaría el cache y dejaría insightData stale.
        let includeBridgedGroupTx = (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true

        var hasher = Hasher()
        hasher.combine(SessionState.shared.dataVersion)
        hasher.combine(criteria.hashValue)
        hasher.combine(period)
        hasher.combine(currencyCode)
        hasher.combine(comparisonMode)
        hasher.combine(currentTone)
        hasher.combine(currentFocus)
        hasher.combine(includeBridgedGroupTx)
        if let customRange {
            hasher.combine(customRange.start)
            hasher.combine(customRange.duration)
        }
        let signature = hasher.finalize()
        guard signature != lastInputsSignature else { return nil }

        return (signature, InsightsCalculator.Entrada(
            transactions: transactions, accounts: accounts, budgets: budgets, scheduledPayments: scheduledPayments,
            period: period, criteria: criteria, currencyCode: currencyCode, customRange: customRange,
            comparisonMode: comparisonMode, tone: currentTone, focus: currentFocus,
            includeBridgedGroupTx: includeBridgedGroupTx, adjustment: adjustment, paidAmounts: paidAmounts,
            budgetDisplay: Self.budgetDisplayLookup(budgets)))
    }

    /// Icono y color de cada presupuesto por el camino que lee el espejo CSV (card osef, 8-dic-2026): con la relación de
    /// subcategorías aún sin cargar al abrir la app en frío, un presupuesto en riesgo salía con el icono genérico. Cada
    /// presupuesto trae su propio contexto; uno borrado o sin contexto se queda fuera (el calculador cae al de siempre).
    static func budgetDisplayLookup(_ budgets: [Budget]) -> InsightsCalculator.BudgetDisplayLookup {
        var lookup: InsightsCalculator.BudgetDisplayLookup = [:]
        for budget in budgets where !budget.isDeleted {
            guard let context = budget.modelContext else { continue }
            lookup[budget.persistentModelID] = Budget.computeDisplayProperties(for: budget, in: context)
        }
        return lookup
    }

    /// Recalcula el Financial Score para el período seleccionado. Se invoca aparte
    /// de `calculateInsightsData` porque tiene su propio gate de re-cálculo en
    /// `DetailContainerView` (depende de `dataVersion + interval`, no de filtros).
    /// `paidAmounts` se carga vía `ScheduledPaymentPaidStatusHelper` para el rango.
    func calculateFinancialScore(
        transactions: [TransactionItem],
        budgets: [Budget],
        scheduledPayments: [ScheduledPayment],
        accounts: [Account],
        paidAmounts: [String: [PaidOccurrenceInfo]],
        period: DetailPeriod,
        customRange: DateInterval?,
        preferredCurrencyCode: String,
        adjustment: GroupBridgeStatsAdjustment = .none,
        indice: IndiceFechasMovimientos<TransactionItem>? = nil,
        now: Date = .now
    ) {
        let includeBridgedGroupTx = (UserDefaults.standard.object(forKey: AppPreferences.Keys.includeGroupTransactionsInStats) as? Bool) ?? true
        let newScore = FinancialScoreCalculator.calculate(
            transactions: transactions,
            budgets: budgets,
            scheduledPayments: scheduledPayments,
            accounts: accounts,
            paidAmounts: paidAmounts,
            period: period,
            customRange: customRange,
            preferredCurrencyCode: preferredCurrencyCode,
            now: now,
            includeBridgedGroupTx: includeBridgedGroupTx,
            adjustment: adjustment,
            // «Lo que te queda» no cuenta en «Solo gastos», como en el Panel (lote 2 de la nota de salud).
            countsSavings: !SessionState.shared.isExpensesOnlyMode,
            // Fluidez del Panel (2-dic-2026): con el índice, cada ciclo de presupuesto pide sus movimientos por búsqueda
            // binaria en vez de recorrer el historial entero. Misma nota: el índice devuelve en el orden original.
            indice: indice
        )
        if newScore != financialScore { financialScore = newScore }
    }

    // MARK: - AI Generation Context

    /// Stores the current context so the on-demand button can trigger generation without passing params.
    func storeGenerationContext(
        period: DetailPeriod,
        filterHash: Int,
        txnCount: Int,
        currencyCode: String,
        comparisonMode: ComparisonMode,
        criteria: FilterCriteria,
        accounts: [Account],
        categories: [Category],
        tags: [Tag],
        customRange: DateInterval? = nil
    ) {
        lastCustomRange = customRange
        aiContextVersion &+= 1
        lastPeriod = period
        lastFilterHash = filterHash
        lastTxnCount = txnCount
        lastCurrencyCode = currencyCode
        lastComparisonMode = comparisonMode
        lastCriteria = criteria
        lastAccounts = accounts
        lastCategories = categories
        lastTags = tags
    }

    /// Called from the "Generate AI Insights" button. Uses stored context. `refresh` («Actualizar») pide uno nuevo aunque
    /// haya uno guardado para estos mismos datos.
    func triggerAIGeneration(refresh: Bool = false, countsTowardDailyCap: Bool = false) async {
        guard let period = lastPeriod else { return }
        aiActivated = true
        await generateAIInsights(
            period: period,
            filterHash: lastFilterHash,
            txnCount: lastTxnCount,
            currencyCode: lastCurrencyCode,
            comparisonMode: lastComparisonMode,
            criteria: lastCriteria,
            accounts: lastAccounts,
            categories: lastCategories,
            tags: lastTags,
            refresh: refresh,
            countsTowardDailyCap: countsTowardDailyCap
        )
    }

    /// «Actualizar» de la marca: escribe el texto otra vez con las cifras de ahora. Cuenta para el techo diario de la
    /// página (`StatsAIAutoRefreshLogic.staleRefresh`); con el techo gastado no llama y la marca lo dice. Un fallo deja
    /// el texto de antes con su marca y el motivo en `aiError`, que la marca enseña.
    func refreshStaleAI(now: Date = .now) async {
        guard aiWrittenWithOlderDataAt != nil, !isLoadingAI, let slot = currentAISlot() else { return }
        let today = autoRefreshStore.today(page: .summary, slot: slot, now: now)
        guard StatsAIAutoRefreshLogic.staleRefresh(today: today) == .allowed else {
            staleRefreshBlockedByDailyCap = true
            return
        }
        staleRefreshBlockedByDailyCap = false
        await triggerAIGeneration(refresh: true, countsTowardDailyCap: true)
    }

    // MARK: - Resumen con IA automático en Pro (UX 2.2 · L11-7)

    /// `true` si este usuario puede recibir el resumen sin tocar nada: Pro y con el consentimiento ya dado. Sin
    /// consentimiento hace falta un toque, y no se puede saltar: es el que autoriza enviar el resumen al servicio de IA.
    var canGenerateAIAutomatically: Bool {
        isProProvider() && hasConsentProvider()
    }

    /// La huella de lo que se enviaría ahora al servicio de IA (`InsightsAIResultStore.fingerprint`).
    func currentAIFingerprint() -> String? {
        guard let data = insightData, let period = lastPeriod else { return nil }
        let aggregated = buildAggregatedData(
            data,
            currencyCode: lastCurrencyCode,
            comparisonMode: lastComparisonMode,
            criteria: lastCriteria,
            accounts: lastAccounts,
            categories: lastCategories,
            tags: lastTags
        )
        return InsightsAIResultStore.fingerprint(
            aggregatedData: aggregated,
            period: period.rawValue,
            customRange: period == .custom ? lastCustomRange : nil,
            tone: currentTone,
            focus: currentFocus,
            currencyFormat: UserDefaults.standard.string(forKey: "currencyDisplayFormat") ?? "code"
        )
    }

    /// La ranura de lo que se ve: todo lo que define el resumen menos las cifras (período, filtros, tono, enfoque, idioma
    /// y divisa). Cada ranura guarda su última respuesta, que se enseña mientras se regenera.
    func currentAISlot() -> String? {
        guard let data = insightData, let period = lastPeriod else { return nil }
        let aggregated = buildAggregatedData(
            data,
            currencyCode: lastCurrencyCode,
            comparisonMode: lastComparisonMode,
            criteria: lastCriteria,
            accounts: lastAccounts,
            categories: lastCategories,
            tags: lastTags
        )
        var parts: [String: Any] = [
            "period": period.rawValue,
            "comparison": lastComparisonMode.rawValue,
            "tone": currentTone.rawValue,
            "focus": currentFocus.rawValue,
            "currencyFormat": UserDefaults.standard.string(forKey: "currencyDisplayFormat") ?? "code",
        ]
        for key in ["locale", "country", "currency", "currency_display"] {
            if let value = aggregated[key] { parts[key] = value }
        }
        parts["filters"] = aiFilterIdentity()
        if period == .custom, let range = lastCustomRange {
            parts["range"] = [range.start.timeIntervalSince1970, range.end.timeIntervalSince1970]
        }
        return StatsAIAutoRefreshStore.slotKey(page: .summary, parts: parts)
    }

    /// Los filtros de lo que se ve, con valores estables entre lanzamientos (nombres, no `hashValue`): parte de la ranura
    /// del resumen y de la de Tendencias, que lee los mismos filtros de sesión. Lleva también el importe y «compartidos»,
    /// que el contexto de la IA no describe.
    func aiFilterIdentity() -> [String: Any] {
        var identity: [String: Any] = [:]
        if lastCriteria.hasActiveFilters {
            identity["context"] = buildFilterContext(
                criteria: lastCriteria, accounts: lastAccounts, categories: lastCategories, tags: lastTags
            )
        }
        if lastCriteria.amountCondition.isActive {
            identity["amount"] = String(describing: lastCriteria.amountCondition)
        }
        identity["shared"] = String(describing: lastCriteria.sharedExpenseFilter)
        identity["type"] = String(describing: lastCriteria.transactionTypeFilter)
        return identity
    }

    /// Las cifras del resumen que deciden si un cambio es relevante: registros, gasto e ingreso del período.
    func currentAISnapshot() -> StatsAIAutoRefreshLogic.Snapshot? {
        guard let summary = insightData?.periodSummary else { return nil }
        return StatsAIAutoRefreshLogic.Snapshot(
            transactionCount: summary.transactionCount,
            totals: [summary.totalExpense, summary.totalIncome]
        )
    }

    private var transactionCountInView: Int { insightData?.periodSummary.transactionCount ?? 0 }

    /// Tras un recálculo: lo guardado para lo que se ve sale ya, sin llamar a nadie. Primero la respuesta de estas
    /// mismas cifras; si no, la última de esta ranura (período y filtros), que se enseña mientras
    /// `autoRefreshIfNeeded` decide si toca una nueva.
    func restoreSavedAIIfAvailable() {
        isAwaitingAutoDecision = false
        guard canGenerateAIAutomatically else { return }
        if let fingerprint = currentAIFingerprint(), let saved = aiResultStore.response(for: fingerprint) {
            show(saved, writtenWith: currentAISnapshot(), at: savedAtIfSameFingerprint(fingerprint))
        } else if let slot = currentAISlot(),
                  let (entry, saved) = autoRefreshStore.response(LLMInsightResponse.self, page: .summary, slot: slot) {
            // La última de la ranura, quizá con otras cifras: si lo son, la marca lo dice con su hora.
            show(saved, writtenWith: entry.snapshot, at: entry.savedAt)
        } else {
            isAwaitingAutoDecision = transactionCountInView >= StatsAIAutoRefreshLogic.minimumTransactions
        }
    }

    private func show(_ saved: LLMInsightResponse, writtenWith snapshot: StatsAIAutoRefreshLogic.Snapshot?, at date: Date?) {
        aiInsights = saved
        aiError = nil
        isLoadingAI = false
        aiActivated = true
        noteShown(writtenWith: snapshot, at: date)
    }

    private func noteShown(writtenWith snapshot: StatsAIAutoRefreshLogic.Snapshot?, at date: Date?) {
        shownAISnapshot = snapshot
        shownAIWrittenAt = date
        staleRefreshBlockedByDailyCap = false
    }

    /// La hora de lo guardado por huella, que solo conoce la ranura si es la misma huella. Con las mismas cifras no se
    /// enseña: sin ella, `nil`.
    private func savedAtIfSameFingerprint(_ fingerprint: String) -> Date? {
        guard let slot = currentAISlot(), let entry = autoRefreshStore.entry(page: .summary, slot: slot),
              entry.fingerprint == fingerprint else { return nil }
        return entry.savedAt
    }

    /// Al abrir Estadísticas, y tras cada recálculo: el resumen sale solo para Pro con la IA aceptada, una vez al día o
    /// ante un cambio relevante, con antirrebote y techo diario (`StatsAIAutoRefreshLogic`). Lo guardado se queda a la
    /// vista mientras se regenera, y un fallo no avisa: la próxima apertura lo reintenta.
    func autoRefreshIfNeeded(now: Date = .now) async {
        guard let fingerprint = currentAIFingerprint(),
              let slot = currentAISlot(),
              let snapshot = currentAISnapshot()
        else {
            isAwaitingAutoDecision = false
            return
        }
        // Estas mismas cifras ya tienen respuesta (guardada por huella): pasa a ser la de la ranura, sin llamar a nadie.
        if canGenerateAIAutomatically, let exact = aiResultStore.response(for: fingerprint) {
            if autoRefreshStore.entry(page: .summary, slot: slot)?.fingerprint != fingerprint {
                saveToSlot(exact, slot: slot, fingerprint: fingerprint, snapshot: snapshot)
            }
            if !isLoadingAI { show(exact, writtenWith: snapshot, at: savedAtIfSameFingerprint(fingerprint)) }
            isAwaitingAutoDecision = false
            return
        }
        // La misma pregunta ya va de camino (un recálculo a mitad de la espera la reinició): se espera a su respuesta.
        if canGenerateAIAutomatically, fingerprint == inFlightAIFingerprint {
            if aiInsights == nil { isLoadingAI = true; aiActivated = true }
            isAwaitingAutoDecision = false
            return
        }
        let saved = autoRefreshStore.entry(page: .summary, slot: slot).map {
            StatsAIAutoRefreshLogic.Saved(fingerprint: $0.fingerprint, savedAt: $0.savedAt, snapshot: $0.snapshot)
        }
        let decision = StatsAIAutoRefreshLogic.decide(
            isPro: isProProvider(),
            hasConsent: hasConsentProvider(),
            transactionCount: snapshot.transactionCount,
            saved: saved,
            fingerprint: fingerprint,
            snapshot: snapshot,
            today: autoRefreshStore.today(page: .summary, slot: slot, now: now),
            now: now
        )
        guard case .generate(let reason) = decision,
              isOnlineProvider(),
              !isLoadingAI,
              inFlightAIFingerprint != fingerprint,
              let period = lastPeriod
        else {
            isAwaitingAutoDecision = false
            return
        }
        #if DEBUG
        print("InsightsViewModel: auto refresh (\(reason.rawValue))")
        #endif
        autoRefreshStore.recordGeneration(page: .summary, slot: slot, automatic: true, now: now)
        isAwaitingAutoDecision = false
        await generateAIInsights(
            period: period,
            filterHash: lastFilterHash,
            txnCount: lastTxnCount,
            currencyCode: lastCurrencyCode,
            comparisonMode: lastComparisonMode,
            criteria: lastCriteria,
            accounts: lastAccounts,
            categories: lastCategories,
            tags: lastTags,
            automatic: true
        )
    }

    /// Resets AI state when period/filters change so the button reappears.
    func resetAIState() {
        aiInsights = nil
        aiActivated = false
        isLoadingAI = false
        aiError = nil
        isAwaitingAutoDecision = false
        noteShown(writtenWith: nil, at: nil)
    }

    // MARK: - AI Insights

    /// Generate AI insights if Pro + AI consent + online + has data.
    ///
    /// - Parameter automatic: la pidió `autoRefreshIfNeeded`, no un toque. Con un resumen ya a la vista se regenera por
    ///   detrás, sin «Analizando…»; y un fallo no avisa: lo guardado se queda o vuelve el botón.
    func generateAIInsights(
        period: DetailPeriod,
        filterHash: Int,
        txnCount: Int,
        currencyCode: String,
        comparisonMode: ComparisonMode = .month,
        criteria: FilterCriteria = .empty,
        accounts: [Account] = [],
        categories: [Category] = [],
        tags: [Tag] = [],
        refresh: Bool = false,
        automatic: Bool = false,
        countsTowardDailyCap: Bool = false
    ) async {
        guard let data = insightData else { return }

        // Check prerequisites
        let isPro = isProProvider()
        let hasConsent = hasConsentProvider()
        let isOnline = isOnlineProvider()

        guard isPro, hasConsent, isOnline else {
            // Lo automático no quita lo que hay a la vista: sin red, lo guardado se queda.
            if !automatic { aiInsights = nil; noteShown(writtenWith: nil, at: nil) }
            return
        }

        let tone = currentTone
        let focus = currentFocus

        // El guardado por huella va primero: mismos datos, misma respuesta, sin llamada (UX 2.2 · L11-7).
        let fingerprint = currentAIFingerprint()
        let slot = currentAISlot()
        let snapshot = currentAISnapshot()
        if !refresh, let fingerprint, let saved = aiResultStore.response(for: fingerprint) {
            let writtenAt = savedAtIfSameFingerprint(fingerprint)
            aiInsights = saved
            aiError = nil
            aiActivated = true
            noteShown(writtenWith: snapshot, at: writtenAt)
            saveToSlot(saved, slot: slot, fingerprint: fingerprint, snapshot: snapshot)
            return
        }
        // La misma pregunta ya va de camino: se espera a su respuesta, que se pintará al llegar.
        if !refresh, let fingerprint, fingerprint == inFlightAIFingerprint {
            isLoadingAI = true
            aiError = nil
            return
        }

        let key = InsightsLLMService.shared.cacheKey(
            period: period.rawValue,
            filterHash: filterHash,
            txnCount: txnCount,
            comparisonMode: comparisonMode.rawValue,
            tone: tone,
            focus: focus
        )

        // Check cache first
        // Lo automático no la mira: su clave es el número de registros, y una edición del importe la acertaría con el
        // resumen viejo.
        if !refresh, !automatic, let cached = InsightsLLMService.shared.getCached(key: key) {
            aiInsights = cached
            aiActivated = true
            // Con qué cifras se escribió no se sabe (su clave es el número de registros): sin marca.
            noteShown(writtenWith: nil, at: nil)
            return
        }

        // Con un resumen a la vista, la regeneración automática va por detrás: lo guardado se queda hasta que llega el
        // nuevo («mostrar el guardado mientras se regenera»).
        let inBackground = automatic && aiInsights != nil
        if !inBackground {
            isLoadingAI = true
            aiActivated = true
        }
        aiError = nil
        if !automatic, let slot {
            // Lo pedido a mano no cuenta para el techo automático, pero sí para «una al día» y el antirrebote. El
            // «Actualizar» de la marca sí cuenta para el techo (`refreshStaleAI`).
            autoRefreshStore.recordGeneration(page: .summary, slot: slot, automatic: countsTowardDailyCap)
        }

        // Build aggregated data (never individual transactions)
        let aggregated = buildAggregatedData(
            data,
            currencyCode: currencyCode,
            comparisonMode: comparisonMode,
            criteria: criteria,
            accounts: accounts,
            categories: categories,
            tags: tags
        )

        // La respuesta se enseña solo si sigue describiendo lo que hay en pantalla: un cambio de período o de filtro
        // mientras se espera la deja guardada con su huella, sin pintarla sobre otros datos. Y la misma pregunta en vuelo
        // no se repite: un recálculo a mitad de la espera (cambiar de pestaña y volver) la esperaba con otra llamada, que
        // además chocaba con el freno de 5 s del servicio y salía como error.
        inFlightAIFingerprint = fingerprint
        let contextVersion = aiContextVersion
        func stillCurrent() -> Bool {
            guard let fingerprint else { return contextVersion == aiContextVersion }
            return currentAIFingerprint() == fingerprint
        }
        do {
            let response = try await aiRequest(aggregated, key, tone, focus, refresh)
            if inFlightAIFingerprint == fingerprint { inFlightAIFingerprint = nil }
            if let fingerprint {
                aiResultStore.save(response, for: fingerprint)
                saveToSlot(response, slot: slot, fingerprint: fingerprint, snapshot: snapshot)
            }
            guard stillCurrent() else { return }
            aiInsights = response
            aiActivated = true
            noteShown(writtenWith: snapshot, at: .now)
        } catch {
            if inFlightAIFingerprint == fingerprint { inFlightAIFingerprint = nil }
            guard stillCurrent() else { return }
            #if DEBUG
            print("InsightsViewModel: AI error: \(error)")
            #endif
            if automatic {
                // Silencioso (encargo `estadisticas-ia-automatica`): lo guardado se queda; sin nada guardado vuelve el
                // botón. La próxima apertura lo reintenta.
                if aiInsights == nil { aiActivated = false }
            } else {
                aiError = AIInsightFailureLogic.failure(for: error, isConnected: NetworkMonitor.shared.isConnected)
            }
        }

        isLoadingAI = false
    }

    private func saveToSlot(
        _ response: LLMInsightResponse,
        slot: String?,
        fingerprint: String,
        snapshot: StatsAIAutoRefreshLogic.Snapshot?
    ) {
        guard let slot, let snapshot else { return }
        autoRefreshStore.save(response, page: .summary, slot: slot, fingerprint: fingerprint, snapshot: snapshot)
    }

    // MARK: - Helpers

    func buildAggregatedData(
        _ data: InsightData,
        currencyCode: String,
        comparisonMode: ComparisonMode,
        criteria: FilterCriteria = .empty,
        accounts: [Account] = [],
        categories: [Category] = [],
        tags: [Tag] = []
    ) -> [String: Any] {
        let comparisonLabel = comparisonMode == .year ? "año anterior" : "periodo anterior"
        var result: [String: Any] = [
            "currency": currencyCode,
            // Snapshot al payload IA — no reactivo. YalaFormatter deprecated permitido.
            "currency_display": YalaFormatterStatic.currencyIdentifier(for: currencyCode),
            // El idioma de la app, no el de la región: con la app en inglés y el iPhone en Perú,
            // `Locale.current.language` decía español y el análisis llegaba en español.
            "locale": AIPromptLanguage.current,
            "country": Locale.current.region?.identifier ?? "",
            "comparison_ref": comparisonLabel,
            "comparison_label": data.periodSummary.previousPeriodLabel,
            "total_expense": Int(data.periodSummary.totalExpense),
            "total_income": Int(data.periodSummary.totalIncome),
            "net_balance": Int(data.periodSummary.netBalance),
            "spending_total_variation": data.periodSummary.expenseVariation.map { "\(Int($0))%" } ?? "N/A",
            "income_variation": data.periodSummary.incomeVariation.map { "\(Int($0))%" } ?? "N/A",
            "daily_avg_variation": data.periodSummary.dailyAverageVariation.map { "\(Int($0))%" } ?? "N/A",
            "balance_variation": data.periodSummary.balanceVariation.map { "\(Int($0))%" } ?? "N/A",
            "count": data.periodSummary.transactionCount,
            "daily_avg": Int(data.quickStats.dailyAverage)
        ]

        // Top 5 categories with amounts
        if !data.quickStats.topCategories.isEmpty {
            result["top_categories"] = data.quickStats.topCategories.map {
                ["name": $0.name, "amount": Int($0.amount), "pct": Int($0.percentage)] as [String: Any]
            }
        }

        // Top subcategory
        if let topSub = data.quickStats.topSubcategory {
            let subName = topSub.subcategory?.name ?? topSub.subcategoryName
            let totalExpense = data.periodSummary.totalExpense
            let pctOfTotal = totalExpense > 0 ? Int((topSub.amount / totalExpense) * 100) : 0
            result["top_subcategory"] = ["name": subName, "amount": Int(topSub.amount), "pct_of_total": pctOfTotal] as [String: Any]
        }

        // Category → Subcategory tree (full context for LLM)
        if !categories.isEmpty {
            result["category_tree"] = categories.visibleCategoryTreeLabels()
        }

        // Highest expense: su subcategoría o categoría. La nota libre solo con la cuenta en la nube, donde la IA lee lo que
        // haga falta para precisar (Jürgen, 2026-11-06; `.claude/rules/ai-gateway.md`). En privado, nunca (card `ve42`).
        if let highest = data.quickStats.highestExpense {
            var row: [String: Any] = ["amount": Int(highest.amount), "description": highest.categoryLabel]
            // Y con el permiso aceptado con el texto que lo dice (`AIConsentRevision`): con el anterior, el resumen de siempre.
            if isCloudProvider(), hasCurrentConsentProvider() { row["note"] = highest.note }
            result["highest_expense"] = row
        }

        // Highest average weekday
        if let weekday = data.quickStats.highestAvgWeekday {
            result["highest_avg_weekday"] = ["day": weekday.weekdayName, "avg": Int(weekday.average)] as [String: Any]
        }

        // Subscriptions (Netflix, Spotify, etc.)
        if data.commitments.activeSubscriptionsCount > 0 {
            result["subscriptions"] = ["count": data.commitments.activeSubscriptionsCount, "monthly_total": Int(data.commitments.activeSubscriptionsMonthly)] as [String: Any]
        }

        // Recurring payments (rent, utilities, payroll, etc.)
        if data.commitments.activeRecurringCount > 0 {
            result["recurring_payments"] = ["count": data.commitments.activeRecurringCount, "monthly_total": Int(data.commitments.activeRecurringMonthly)] as [String: Any]
        }

        // Pending payments
        if data.commitments.pendingPaymentsCount > 0 {
            result["pending_payments"] = ["count": data.commitments.pendingPaymentsCount, "amount": Int(data.commitments.pendingPaymentsAmount)] as [String: Any]
        }

        // Need split with amounts
        let needDist = data.needDistribution
        if needDist.total > 0 {
            result["need_split"] = [
                "essential": ["pct": Int(needDist.essentialPercent), "amount": Int(needDist.essential)] as [String: Any],
                "priority": ["pct": Int(needDist.priorityPercent), "amount": Int(needDist.priority)] as [String: Any],
                "optional": ["pct": Int(needDist.optionalPercent), "amount": Int(needDist.optional)] as [String: Any]
            ]
        }

        // Budgets at risk with spent + limit
        if !data.commitments.budgetsAtRisk.isEmpty {
            result["budgets_at_risk"] = data.commitments.budgetsAtRisk.map {
                ["name": $0.name, "spent": Int($0.spent), "limit": Int($0.limit), "usage_pct": Int($0.usagePercent)] as [String: Any]
            }
        }

        // Year-over-year with absolute amounts
        if let yoy = data.yearOverYear {
            var yoyDict: [String: Any] = [
                "current": Int(yoy.currentAmount),
                "previous": Int(yoy.previousYearAmount)
            ]
            if let variation = yoy.variation {
                yoyDict["variation"] = "\(Int(variation))%"
            }
            result["year_ago"] = yoyDict
        }

        // Active filters context — tells the AI what subset of data it's seeing
        if criteria.hasActiveFilters {
            result["active_filters"] = buildFilterContext(
                criteria: criteria,
                accounts: accounts,
                categories: categories,
                tags: tags
            )
        }

        // Shared expenses context for AI
        if let groupCtx = data.groupInsightsContext {
            var sharedDict: [String: Any] = [
                "total_shared": Int(groupCtx.totalSharedExpense),
                "total_personal": Int(groupCtx.totalPersonalExpense),
                "shared_count": groupCtx.sharedExpenseCount,
                "active_groups": groupCtx.groupCount
            ]
            let totalExpense = data.periodSummary.totalExpense
            if totalExpense > 0 {
                sharedDict["shared_pct"] = Int((groupCtx.totalSharedExpense / totalExpense) * 100)
            }
            if !groupCtx.groupExpensesByGroup.isEmpty {
                sharedDict["by_group"] = groupCtx.groupExpensesByGroup.prefix(5).map {
                    ["name": $0.groupName, "amount": Int($0.total)] as [String: Any]
                }
            }
            if !groupCtx.sharedCategoryBreakdown.isEmpty {
                sharedDict["top_shared_categories"] = groupCtx.sharedCategoryBreakdown.prefix(3).map {
                    ["name": $0.category, "amount": Int($0.amount)] as [String: Any]
                }
            }
            if groupCtx.pendingDebtTotal > 0 {
                sharedDict["pending_debt"] = Int(groupCtx.pendingDebtTotal)
            }
            result["shared_expenses"] = sharedDict
        }

        return result
    }

    /// Builds a human-readable description of active filters for the AI prompt.
    private func buildFilterContext(
        criteria: FilterCriteria,
        accounts: [Account],
        categories: [Category],
        tags: [Tag]
    ) -> [String: Any] {
        // Incluidos («Solo …») y ocultos («Excluyendo …») conviven desde el 2026-10-25 (opción B). `mode` sigue
        // diciendo "include" o "exclude" cuando solo hay de un tipo —lo que espera el prompt de siempre— y "mixed"
        // cuando hay de los dos. Las listas de ocultos van en sus propias claves (`excluded_*`).
        var filters: [String: Any] = [:]
        var descriptions: [String] = []
        var hasIncluded = false
        var hasExcluded = false

        func describe(_ key: String, label: String, included: [String], excluded: [String]) {
            if !included.isEmpty {
                hasIncluded = true
                filters[key] = included
                descriptions.append("Solo \(label): \(included.joined(separator: ", "))")
            }
            if !excluded.isEmpty {
                hasExcluded = true
                filters["excluded_\(key)"] = excluded
                descriptions.append("Excluyendo \(label): \(excluded.joined(separator: ", "))")
            }
        }

        let allSubcategories = categories.flatMap { $0.subcategories ?? [] }
        describe(
            "accounts", label: "cuentas",
            included: accounts.filter { criteria.selectedAccounts.contains($0.persistentModelID) }.map(\.name),
            excluded: accounts.filter { criteria.excludedAccounts.contains($0.persistentModelID) }.map(\.name)
        )
        describe(
            "categories", label: "categorías",
            included: categories.filter { criteria.selectedCategories.contains($0.persistentModelID) }.map(\.name),
            excluded: categories.filter { criteria.excludedCategories.contains($0.persistentModelID) }.map(\.name)
        )
        describe(
            "subcategories", label: "subcategorías",
            included: allSubcategories.filter { criteria.selectedSubcategories.contains($0.persistentModelID) }.map(\.name),
            excluded: allSubcategories.filter { criteria.excludedSubcategories.contains($0.persistentModelID) }.map(\.name)
        )
        describe(
            "tags", label: "etiquetas",
            included: tags.filter { criteria.selectedTags.contains($0.persistentModelID) }.map(\.name),
            excluded: tags.filter { criteria.excludedTags.contains($0.persistentModelID) }.map(\.name)
        )
        describe(
            "needs", label: "naturalezas",
            included: criteria.selectedNeeds.map(\.displayName).sorted(),
            excluded: criteria.excludedNeeds.map(\.displayName).sorted()
        )
        describe(
            "currencies", label: "monedas",
            included: criteria.selectedCurrencies.map(\.rawValue).sorted(),
            excluded: criteria.excludedCurrencies.map(\.rawValue).sorted()
        )
        filters["mode"] = hasIncluded && hasExcluded ? "mixed" : (hasExcluded ? "exclude" : "include")

        // Transaction nature (income/expense) — always include semantics
        if criteria.selectedTransactionNatures.count == 1,
           let nature = criteria.selectedTransactionNatures.first {
            filters["transaction_type"] = nature == .income ? "income" : "expense"
            descriptions.append("Solo \(nature.displayName.lowercased())")
        }

        // Search text
        if !criteria.searchText.isEmpty {
            filters["search"] = criteria.searchText
            descriptions.append("Buscando: \"\(criteria.searchText)\"")
        }

        filters["summary"] = descriptions.joined(separator: ". ")

        return filters
    }
}

// MARK: - Gastos hormiga con IA (Pro)

extension InsightsViewModel {

    /// Lo que se enviaría ahora a la IA de hormigas; `nil` si la tarjeta no sale.
    func antAIPayload() -> [String: Any]? {
        guard let data = insightData, let ants = data.quickStats.antExpenses, let period = lastPeriod else { return nil }
        return AntExpensesAILogic.payload(
            summary: ants,
            currencyCode: lastCurrencyCode,
            currencyDisplay: YalaFormatterStatic.currencyIdentifier(for: lastCurrencyCode),
            language: AIPromptLanguage.current,
            periodLabel: period.displayName,
            previousLabel: data.periodSummary.previousPeriodLabel,
            detailed: isCloudProvider()
        )
    }

    /// La ranura de hormigas: período, filtros, idioma y divisa (sin cifras), como la del resumen.
    func antAISlot() -> String? {
        guard let period = lastPeriod else { return nil }
        var parts: [String: Any] = [
            "period": period.rawValue,
            "comparison": lastComparisonMode.rawValue,
            "locale": AIPromptLanguage.current,
            "currency": lastCurrencyCode,
            "filters": aiFilterIdentity(),
        ]
        if period == .custom, let range = lastCustomRange {
            parts["range"] = [range.start.timeIntervalSince1970, range.end.timeIntervalSince1970]
        }
        return StatsAIAutoRefreshStore.slotKey(page: .ants, parts: parts)
    }

    /// La huella de lo que se enviaría: mismas cifras y mismos nombres, misma respuesta.
    func antAIFingerprint(_ payload: [String: Any]) -> String? {
        var hashed = payload
        hashed["_kind"] = "insights.ants"
        hashed["_version"] = StatsAIAutoRefreshStore.version
        return InsightsAIResultStore.stableHash(hashed)
    }

    /// Tras un recálculo. Solo se enseña una respuesta guardada para ESTAS mismas cifras: los ids de los grupos son
    /// posicionales (`g1`, `g2`…) y, con otros datos, una respuesta vieja juntaría grupos que no son los suyos.
    func restoreSavedAntAI() {
        guard let summary = insightData?.quickStats.antExpenses,
              isProProvider(), hasCurrentConsentProvider(),
              let payload = antAIPayload(),
              let fingerprint = antAIFingerprint(payload),
              let slot = antAISlot(),
              let (entry, saved) = autoRefreshStore.response(AntAIResponse.self, page: .ants, slot: slot),
              entry.fingerprint == fingerprint
        else {
            antAI = nil
            return
        }
        let insight = AntExpensesAILogic.insight(from: saved, summary: summary)
        antAI = insight.isEmpty ? nil : insight
    }

    /// Pro con la IA aceptada: el bloque sale solo, con la misma decisión, antirrebote y techo diario que los demás
    /// textos de IA de Estadísticas (`StatsAIAutoRefreshLogic`, página `.ants`).
    func autoRefreshAntAIIfNeeded(now: Date = .now) async {
        guard let summary = insightData?.quickStats.antExpenses,
              let payload = antAIPayload(),
              let fingerprint = antAIFingerprint(payload),
              let slot = antAISlot()
        else { return }
        let snapshot = AntExpensesAILogic.snapshot(summary)
        let saved = autoRefreshStore.entry(page: .ants, slot: slot).map {
            StatsAIAutoRefreshLogic.Saved(fingerprint: $0.fingerprint, savedAt: $0.savedAt, snapshot: $0.snapshot)
        }
        let decision = StatsAIAutoRefreshLogic.decide(
            isPro: isProProvider(),
            hasConsent: hasCurrentConsentProvider(),
            transactionCount: insightData?.periodSummary.transactionCount ?? 0,
            saved: saved,
            fingerprint: fingerprint,
            snapshot: snapshot,
            today: autoRefreshStore.today(page: .ants, slot: slot, now: now),
            now: now
        )
        guard case .generate = decision, isOnlineProvider(), antAIInFlightFingerprint != fingerprint else { return }
        autoRefreshStore.recordGeneration(page: .ants, slot: slot, automatic: true, now: now)
        await generateAntAI(payload: payload, fingerprint: fingerprint, slot: slot, snapshot: snapshot, now: now)
    }

    /// Pedida a mano (Pro tras aceptar el consentimiento): no cuenta para el techo automático.
    func triggerAntAI(now: Date = .now) async {
        guard isProProvider(), hasCurrentConsentProvider(), isOnlineProvider(),
              insightData?.quickStats.antExpenses != nil,
              let payload = antAIPayload(),
              let fingerprint = antAIFingerprint(payload),
              let slot = antAISlot()
        else { return }
        guard antAIInFlightFingerprint != fingerprint else { return }
        let summary = insightData?.quickStats.antExpenses
        autoRefreshStore.recordGeneration(page: .ants, slot: slot, automatic: false, now: now)
        await generateAntAI(
            payload: payload, fingerprint: fingerprint, slot: slot,
            snapshot: summary.map(AntExpensesAILogic.snapshot), now: now)
    }

    /// La llamada. Un fallo es silencioso: la tarjeta gratis sigue igual y no se enseña nada de IA.
    private func generateAntAI(
        payload: [String: Any],
        fingerprint: String,
        slot: String,
        snapshot: StatsAIAutoRefreshLogic.Snapshot?,
        now: Date
    ) async {
        antAIInFlightFingerprint = fingerprint
        isLoadingAntAI = antAI == nil
        defer {
            if antAIInFlightFingerprint == fingerprint { antAIInFlightFingerprint = nil }
            isLoadingAntAI = false
        }
        do {
            let response = try await antAIRequest(payload)
            if let snapshot {
                autoRefreshStore.save(response, page: .ants, slot: slot, fingerprint: fingerprint, snapshot: snapshot, now: now)
            }
            // Solo se pinta si sigue describiendo lo que se ve: un cambio de período o de datos la deja guardada.
            guard let current = antAIPayload(), antAIFingerprint(current) == fingerprint,
                  let summary = insightData?.quickStats.antExpenses
            else { return }
            let insight = AntExpensesAILogic.insight(from: response, summary: summary)
            antAI = insight.isEmpty ? nil : insight
        } catch {
            #if DEBUG
            print("InsightsViewModel: Error: \(error)")
            #endif
        }
    }
}
