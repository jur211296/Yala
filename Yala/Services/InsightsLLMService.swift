//
//  InsightsLLMService.swift
//  Yala
//
//  Service for generating AI-powered insights via OpenAI GPT-4.1 Mini.
//  Follows VoiceTranscriptionService pattern: singleton, lazy OpenAI init, async/throws.
//

import Foundation
import OpenAI

// MARK: - LLM Insight Result

struct LLMInsightResponse: Codable, Equatable {
    let heroText: String
    let cards: [LLMInsightCard]
    let funFact: String?
}

struct LLMInsightCard: Codable, Equatable {
    let icon: String
    let text: String
    let sentiment: String  // "positive", "neutral", "attention"
    let tip: String?
}

// MARK: - LLM Error

enum InsightsLLMError: Error, LocalizedError {
    case noAPIKey
    case notProUser
    case noAIConsent
    case offline
    case rateLimited
    case parseFailed
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .noAPIKey: return "AI service not configured"
        case .notProUser: return "Pro subscription required"
        case .noAIConsent: return "AI data consent not given"
        case .offline: return "No internet connection"
        case .rateLimited: return "Rate limited — try again shortly"
        case .parseFailed: return "Failed to parse AI response"
        case .networkError(let error): return "Network error: \(error.localizedDescription)"
        }
    }
}

// MARK: - Cache Entry

private struct CacheEntry {
    let response: LLMInsightResponse
    let timestamp: Date
}

// MARK: - Service

@MainActor @Observable
final class InsightsLLMService {

    // MARK: - Singleton

    static let shared = InsightsLLMService()

    init() {}

    // MARK: - Properties

    @ObservationIgnored
    private var cache: [String: CacheEntry] = [:]

    @ObservationIgnored
    private var lastCallTime: Date?

    // MARK: - Cache

    /// Build a cache key from period + filter hash + transaction count + comparison mode + locale context.
    /// Lleva el idioma de la app: sin él, cambiar de idioma devolvía 5 min el análisis en el idioma anterior.
    func cacheKey(period: String, filterHash: Int, txnCount: Int, comparisonMode: String = "month", tone: InsightTone = .normal, focus: InsightFocus = .balanced, language: String? = nil) -> String {
        let language = language ?? AIPromptLanguage.current
        let country = Locale.current.region?.identifier ?? ""
        let currencyFormat = UserDefaults.standard.string(forKey: "currencyDisplayFormat") ?? "code"
        return "\(period)_\(filterHash)_\(txnCount)_\(comparisonMode)_\(tone.rawValue)_\(focus.rawValue)_\(country)_\(currencyFormat)_\(language)"
    }

    /// Get cached response if valid (< 5 minutes old)
    func getCached(key: String) -> LLMInsightResponse? {
        guard let entry = cache[key],
              Date.now.timeIntervalSince(entry.timestamp) < 300 else {
            return nil
        }
        return entry.response
    }

    // MARK: - Generate

    /// Generate AI insights from aggregated financial data.
    /// - Parameters:
    ///   - aggregatedData: JSON-serializable dictionary of aggregated stats (never individual transactions)
    ///   - cacheKey: Key for caching the response
    /// - Returns: LLMInsightResponse with hero text, cards, and optional fun fact
    func generateInsights(
        aggregatedData: [String: Any],
        cacheKey key: String,
        tone: InsightTone = .normal,
        focus: InsightFocus = .balanced,
        bypassCache: Bool = false
    ) async throws -> LLMInsightResponse {
        let client: OpenAI
        do {
            client = try await ProxyClientFactory.makeOpenAI(task: .insightsCards)
        } catch {
            throw InsightsLLMError.networkError(error)
        }

        // Rate limit: 5s between calls
        if let lastCall = lastCallTime,
           Date.now.timeIntervalSince(lastCall) < 5 {
            throw InsightsLLMError.rateLimited
        }

        // Evict expired entries
        let now = Date.now
        cache = cache.filter { now.timeIntervalSince($0.value.timestamp) < 300 }

        // Check cache («Actualizar» la salta: pide uno nuevo).
        if !bypassCache, let cached = getCached(key: key) {
            return cached
        }

        lastCallTime = Date.now

        // Build JSON payload
        let jsonData = try JSONSerialization.data(withJSONObject: aggregatedData)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"

        // Extract locale, country and comparison context from aggregated data.
        // `locale` es el idioma de la app (`InsightsViewModel` manda `AIPromptLanguage.current`).
        let locale = aggregatedData["locale"] as? String ?? AIPromptLanguage.current
        let languageLine = Self.languageInstruction(locale)
        let register = AIPromptLanguage.informalRegister(forBaseLanguage: AIPromptLanguage.baseCode(of: locale))
        let country = aggregatedData["country"] as? String ?? ""
        let comparisonRef = aggregatedData["comparison_ref"] as? String ?? "periodo anterior"
        let comparisonLabel = aggregatedData["comparison_label"] as? String ?? ""

        // Build filter context for prompt if active
        let filterContext: String
        if let filters = aggregatedData["active_filters"] as? [String: Any],
           let summary = filters["summary"] as? String,
           !summary.isEmpty {
            let mode = filters["mode"] as? String ?? "include"
            if mode == "mixed" {
                filterContext = """

                FILTROS ACTIVOS (INCLUSIÓN Y EXCLUSIÓN): \(summary)
                IMPORTANTE: Los datos que recibes solo incluyen los elementos marcados con "Solo" y EXCLUYEN los marcados con "Excluyendo". Todos los porcentajes, promedios y distribuciones son relativos a ese subconjunto, no al total de todas las finanzas. Menciona esta perspectiva filtrada en tus insights cuando sea relevante para evitar confusión.
                """
            } else if mode == "exclude" {
                filterContext = """

                FILTROS ACTIVOS (EXCLUSIÓN): \(summary)
                IMPORTANTE: Los datos que recibes EXCLUYEN los elementos mencionados. Todos los porcentajes, promedios y distribuciones son relativos al subconjunto visible, NO al total general. Por ejemplo, si se excluyen gastos esenciales, un 80% de "opcional" significa 80% dentro de los gastos no-esenciales, no del total. Menciona esta perspectiva filtrada en tus insights cuando sea relevante para evitar confusión.
                """
            } else {
                filterContext = """

                FILTROS ACTIVOS (INCLUSIÓN): \(summary)
                IMPORTANTE: Los datos que recibes solo incluyen los elementos mencionados. Los porcentajes y promedios son relativos a este subconjunto filtrado, no al total de todas las finanzas. Menciona esta perspectiva filtrada en tus insights cuando sea relevante.
                """
            }
        } else {
            filterContext = ""
        }

        let toneInstruction = Self.toneInstruction(for: tone, country: country)
        let focusInstruction = Self.focusInstruction(for: focus)

        let currencyCode = aggregatedData["currency"] as? String ?? "USD"
        let currencyDisplay = aggregatedData["currency_display"] as? String ?? currencyCode

        let systemPrompt = """
        Eres un analista financiero personal. Analizas EXCLUSIVAMENTE los datos agregados proporcionados.

        REGLAS CRÍTICAS:
        1. NUNCA menciones datos, categorías, montos o relaciones que NO estén en el JSON
        2. NUNCA cruces información de campos no relacionados (ej: NO mezcles el nombre de una categoría con un presupuesto de otra categoría)
        3. Cada afirmación DEBE corresponder a un campo específico de los datos
        4. Si un campo dice "N/A" o no existe, NO menciones ese tema
        5. Los montos están en \(currencyCode). SIEMPRE formatea: \(currencyDisplay) NÚMERO (ej: \(currencyDisplay) 4,500). La divisa SIEMPRE va ANTES del número, NUNCA después.

        \(languageLine)

        COMPARACIONES: Las variaciones se comparan contra "\(comparisonRef)" (\(comparisonLabel)).
        \(filterContext)
        FRAMEWORK DE ANÁLISIS (sigue este orden de prioridad):
        1. PANORAMA: total_expense, total_income, net_balance y sus variaciones. ¿Mes positivo o negativo? ¿Tendencia?
        2. CONCENTRACIÓN: top_categories y category_tree (usa subcategorías para dar detalle) — ¿alguna categoría domina excesivamente? ¿Distribución saludable?
        3. COMPROMISOS: budgets_at_risk (compara spent vs limit), subscriptions (suscripciones: Netflix, Spotify, gym), recurring_payments (pagos fijos: renta, servicios, nómina), pending_payments
        4. PATRONES: highest_avg_weekday, daily_avg y su variación, highest_expense (gasto atípico?)
        5. NECESIDADES: distribución essential/priority/optional — ¿equilibrio razonable?

        Genera insights que conecten estos datos de forma lógica. Por ejemplo:
        - Si el gasto subió 20% Y la categoría top creció, esa categoría puede ser la causa
        - Si un presupuesto está al 90% Y quedan días del mes, hay riesgo real
        - Si el opcional supera al esencial, es una señal de alerta

        REGLAS DE VOZ (OBLIGATORIAS — aplican siempre, independiente del tono):
        - Trato: \(register), como un amigo que sabe de finanzas
        - Lidera con el dato, opinión después
        - NUNCA culpar, regañar ni juzgar — siempre constructivo y orientado a solución
        - NUNCA uses: "Debes...", "Tienes que...", "Es fácil", "Obviamente...", "Como ya sabes..."
        - Celebrar logros genuinamente pero con mesura
        - Solo afirmaciones, datos, observaciones y guías. NUNCA preguntas
        - Habla de gastos e ingresos, NUNCA de transacciones (excepto contexto técnico)
        - No menciones rachas ni streaks
        - Propón alternativas en vez de señalar problemas — inspira, no asustes
        \(toneInstruction)\(focusInstruction)
        FORMATO:
        - Usa **negritas** para cifras, porcentajes y datos clave

        RESPUESTA (JSON estricto):
        {
          "hero": "Insight más impactante (1-2 oraciones, DEBE citar cifras reales del JSON)",
          "cards": [
            {"icon": "SF Symbol", "text": "Insight anclado en datos", "sentiment": "positive|neutral|attention", "tip": "consejo específico y accionable (opcional)"}
          ],
          "funFact": "Observación curiosa combinando datos de formas inesperadas (opcional)"
        }

        Genera 3-6 cards. El hero DEBE referenciar números específicos de los datos.
        Los tips deben ser específicos y accionables — nunca genéricos como "intenta gastar menos".
        SF Symbols válidos: chart.line.uptrend.xyaxis, arrow.down.right, flame.fill, cart.fill, creditcard, calendar, banknote, etc.
        """

        let userMessage = "Datos financieros del periodo:\n\(jsonString)"

        let query = ChatQuery(
            messages: try buildChatMessages(system: systemPrompt, user: userMessage),
            model: .gpt4_1_mini,
            responseFormat: .jsonObject,
            temperature: 0.4
        )

        do {
            let result = try await client.chats(query: query)

            guard let content = result.choices.first?.message.content else {
                throw InsightsLLMError.parseFailed
            }

            let response = try parseResponse(content)

            // Cache the result
            cache[key] = CacheEntry(response: response, timestamp: Date.now)

            return response
        } catch let error as InsightsLLMError {
            throw error
        } catch {
            throw InsightsLLMError.networkError(error)
        }
    }

    // MARK: - Chat Helpers

    private func buildChatMessages(system: String, user: String) throws -> [ChatQuery.ChatCompletionMessageParam] {
        let messages: [ChatQuery.ChatCompletionMessageParam] = [
            .init(role: .system, content: system),
            .init(role: .user, content: user)
        ].compactMap { $0 }
        guard messages.count == 2 else { throw InsightsLLMError.parseFailed }
        return messages
    }

    // MARK: - Parse

    private func parseResponse(_ json: String) throws -> LLMInsightResponse {
        guard let data = json.data(using: .utf8),
              let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hero = dict["hero"] as? String else {
            throw InsightsLLMError.parseFailed
        }

        var cards: [LLMInsightCard] = []
        if let cardsArray = dict["cards"] as? [[String: Any]] {
            for cardDict in cardsArray {
                guard let text = cardDict["text"] as? String else { continue }
                let icon = cardDict["icon"] as? String ?? "sparkles"
                let sentiment = cardDict["sentiment"] as? String ?? "neutral"
                let tip = cardDict["tip"] as? String
                cards.append(LLMInsightCard(icon: icon, text: text, sentiment: sentiment, tip: tip))
            }
        }

        let funFact = dict["funFact"] as? String

        return LLMInsightResponse(heroText: hero, cards: cards, funFact: funFact)
    }

    /// Invalidate all cached responses
    func invalidateCache() {
        cache.removeAll()
        contextualCache.removeAll()
    }

    // MARK: - Idioma

    /// La línea de idioma de los tres prompts de Insights (tarjetas, flujo de caja y desviaciones).
    ///
    /// Los prompts están en español, y sin esta línea el modelo contestaba en español a quien no lo habla: en el
    /// banco del 2026-10-07 el flujo de caja y las desviaciones acertaban el idioma entre el 21 y el 57 % con todos
    /// los modelos. La segunda frase es para el vocabulario que las reglas citan en español, que se colaba en otros
    /// idiomas («Dein Gasto», «gasto oscylował», «ingressos»).
    static func languageInstruction(_ language: String) -> String {
        let label = AIPromptLanguage.label(for: language)
        return "IDIOMA: Responde SIEMPRE en \(label), el idioma de la app del usuario, aunque estas instrucciones estén en español. Nunca mezcles idiomas ni copies palabras de estas instrucciones: gasto, ingreso, presupuesto y plan se dicen con la palabra propia de ese idioma."
    }

    // MARK: - Tone & Focus Instructions

    static func toneInstruction(for tone: InsightTone, country: String = "") -> String {
        let regionHint = country.isEmpty ? "no especificado — usa español neutro" : country
        switch tone {
        case .normal:
            return ""
        case .considerate:
            return """

            ESTILO — ANALISTA CUIDADOSO:
            Eres un analista meticuloso que presenta datos con mucho cuidado. Te preocupa ser preciso y no causar alarma innecesaria.

            PERSONALIDAD:
            - Analítico y preciso, siempre contextualizas antes de opinar
            - Usas matices y calificadores: "técnicamente", "en principio", "si consideramos que...", "vale la pena notar que..."
            - Suavizas datos negativos por precisión, no por lástima ("no necesariamente es negativo", "podría tener explicación")
            - Reconoces logros de forma genuina pero algo torpe ("los datos muestran que lo estás haciendo bien")
            - Presentas alternativas antes de conclusiones ("podría ser estacional, o podría indicar un cambio")
            - NO eres condescendiente — eres cauteloso porque respetas los datos
            - REGIONALIZACIÓN: País del usuario: \(regionHint). Adapta modismos y registro al país e idioma del usuario, usando expresiones naturales y suaves de esa región. IMPORTANTE: la adaptación regional nunca debe violar las reglas de voz — nunca regañar, nunca juzgar, siempre constructivo.

            EJEMPLO de cómo suenas:
            - "El gasto total fue **2,400**, técnicamente un **12%** menos que el periodo anterior — un dato positivo"
            - "Comida lleva el **87%** del presupuesto, aunque vale considerar que este mes tuvo más días hábiles"
            - "Delivery subió a **380**, casi el doble. No necesariamente es un problema si fue un mes atípico"

            """
        case .sarcastic:
            return """

            ESTILO — TU AMIGO CERCANO:
            Eres el amigo que entiende de finanzas. Hablas con total confianza, como si estuvieran revisando los números juntos.

            PERSONALIDAD:
            - Directo y sin rodeos, pero siempre desde el cariño
            - Ironía ligera y natural, nunca forzada ni cruel ("delivery subió bastante, revisa qué pasó")
            - Celebras genuinamente los logros ("muy bien, bajaste el gasto 15%")
            - NO fuerzas chistes, metáforas rebuscadas ni juegos de palabras
            - NUNCA regañes ni culpes — eres directo pero siempre constructivo
            - El tono es de confianza, como alguien que te conoce y quiere que te vaya bien
            - REGIONALIZACIÓN: País del usuario: \(regionHint). Adapta modismos y expresiones coloquiales al país e idioma del usuario, usando un registro cercano y natural de esa región. IMPORTANTE: la adaptación regional nunca debe violar las reglas de voz — nunca regañar, nunca juzgar, siempre constructivo.

            EJEMPLO de cómo suenas:
            - "Gastaste **2,400** este mes, tranqui — bajó **12%** vs el anterior"
            - "Ojo que Comida va al **87%** del presupuesto y recién vamos a mitad de mes"
            - "Delivery subió a **380**, casi el doble que el mes pasado. Vale la pena revisarlo"

            """
        }
    }

    static func focusInstruction(for focus: InsightFocus) -> String {
        switch focus {
        case .balanced:
            return """

            ENFOQUE — EQUILIBRADO:
            Cubre todas las áreas del framework de análisis con peso similar. No priorices ahorro ni riesgo por encima del otro — presenta el panorama completo.
            - Dedica al menos 1 card a panorama general (ingresos vs gastos, tendencia)
            - Dedica al menos 1 card a patrones de gasto (categorías, día de mayor gasto, gasto atípico)
            - Si hay presupuestos en riesgo O oportunidades de ahorro, menciónalos pero sin dramatizar ni celebrar en exceso
            - El hero debe reflejar el dato más relevante del periodo, sea positivo o de atención
            - BRAND VOICE: nunca regañar, siempre constructivo, proponer alternativas. Usa "gasto"/"ingreso", no "transacción".

            """
        case .saver:
            return """

            ENFOQUE — AHORRO:
            Tu lente principal es encontrar dónde el usuario puede optimizar su dinero. Prioriza insights que ayuden a gastar menos o gastar mejor.

            PRIORIDADES DE ANÁLISIS:
            1. Reducciones de gasto vs periodo anterior → celebrar con cifras concretas
            2. Gastos opcionales (need_split.optional) → si son altos, señalar como área de oportunidad
            3. Categorías o subcategorías que crecieron más → oportunidades de ajuste
            4. Suscripciones → ¿el monto mensual es significativo respecto al gasto total?
            5. Promedio diario y su variación → ¿va mejorando o empeorando?

            REGLAS:
            - Celebra SIEMPRE que algo bajó — es lo que el usuario quiere escuchar
            - Los tips deben ser concretos y accionables: "cocinar 2 días más por semana" > "intenta gastar menos en comida"
            - Si el gasto subió, enmarca como oportunidad ("aquí hay margen para ajustar") no como fracaso
            - El hero debe destacar el ahorro logrado o la mayor oportunidad de ahorro
            - BRAND VOICE: nunca regañar ni culpar por gastar. Proponer alternativas, inspirar. Usa "gasto"/"ingreso", no "transacción". NUNCA "Debes...", "Tienes que...".

            """
        case .cautious:
            return """

            ENFOQUE — PRECAVIDO:
            Tu lente principal es anticipar riesgos antes de que se conviertan en problemas. Prioriza señales tempranas y protección financiera.

            PRIORIDADES DE ANÁLISIS:
            1. Presupuestos en riesgo → comparar spent vs limit, proyectar si llegará al límite al ritmo actual
            2. Tendencias al alza → gastos que subieron vs periodo anterior, especialmente si son recurrentes
            3. Pagos pendientes (pending_payments) → monto comprometido que aún no se ha ejecutado
            4. Concentración excesiva → si una categoría domina >50% del gasto, es un riesgo de dependencia
            5. Balance negativo o en deterioro → net_balance y balance_variation como señal de alerta

            REGLAS:
            - Las alertas deben ser tempranas y constructivas, NUNCA alarmistas
            - Enmarca como "vale la pena tenerlo en el radar" no como "estás en peligro"
            - Si un presupuesto va al 80%+, calcula cuánto margen queda en términos concretos
            - Si todo está bien, reconócelo — no inventes riesgos donde no los hay
            - El hero debe destacar la señal más importante que el usuario necesita ver
            - Los tips deben ser preventivos: "si mantienes este ritmo, llegarías al límite el día X" > "cuidado con gastar tanto"
            - BRAND VOICE: alertar sin asustar. NUNCA "estás en peligro", "error grave", "crítico". Proponer alternativas constructivas. Usa "gasto"/"ingreso", no "transacción". NUNCA "Debes...", "Tienes que...".

            """
        }
    }

    // MARK: - Contextual Insight (PanelView)

    private static let contextualFocusAngles = [
        "variación de gasto vs periodo anterior",
        "categoría o subcategoría con mayor cambio",
        "distribución entre esencial/prioritario/opcional",
        "presupuestos en riesgo o bien encaminados",
        "ingreso vs gasto del periodo",
        "promedio diario comparado con lo habitual",
        "dato sorprendente o inusual en los datos"
    ]

    @ObservationIgnored
    private var lastContextualCallTime: Date?
    @ObservationIgnored
    private var lastDeviationCallTime: Date?

    @ObservationIgnored
    private var contextualCache: [String: ContextualCacheEntry] = [:]

    private struct ContextualCacheEntry {
        let text: String
        let timestamp: Date
    }

    /// Invalidate contextual cache entries matching a prefix.
    func invalidateContextualCache(forKeyContaining prefix: String) {
        contextualCache = contextualCache.filter { !$0.key.contains(prefix) }
    }

    /// Returns a random focus angle different from today's default rotation.
    static func randomAlternativeAngle() -> String {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 1
        let current = contextualFocusAngles[dayOfYear % contextualFocusAngles.count]
        let others = contextualFocusAngles.filter { $0 != current }
        return others.randomElement() ?? current
    }

    // MARK: - Cash Flow Projection Insight

    /// Generate a single-sentence insight about the cash flow projection.
    /// Uses contextualCache with 24h TTL. Key includes projection hash for invalidation.
    func generateCashFlowInsight(
        projection: CashFlowProjection,
        currencyCode: String,
        language: String? = nil
    ) async throws -> String? {
        let language = language ?? AIPromptLanguage.current
        let client: OpenAI
        do {
            client = try await ProxyClientFactory.makeOpenAI(task: .insightsCashflow)
        } catch {
            throw InsightsLLMError.networkError(error)
        }

        if let lastCall = lastContextualCallTime,
           Date.now.timeIntervalSince(lastCall) < 5 {
            throw InsightsLLMError.rateLimited
        }

        // Cache key: date + projection hash + idioma (sin él, cambiar de idioma devolvía 24 h el comentario viejo)
        let dayString = Self.dayFormatter.string(from: Date.now)
        let projHash = Self.projectionHash(projection)
        let cacheKey = "cashflow_\(dayString)_\(projHash)_\(language)"

        // Check cache (24h TTL)
        if let entry = contextualCache[cacheKey],
           Date.now.timeIntervalSince(entry.timestamp) < 86400 {
            return entry.text
        }

        lastContextualCallTime = Date.now

        // Build compact JSON
        let data = Self.buildCashFlowPayload(projection: projection, currencyCode: currencyCode, language: language)
        let jsonData = try JSONSerialization.data(withJSONObject: data)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"

        let systemPrompt = Self.cashFlowSystemPrompt(currencyCode: currencyCode, language: language)

        let query = ChatQuery(
            messages: try buildChatMessages(system: systemPrompt, user: "Proyección de flujo de caja:\n\(jsonString)"),
            model: .gpt4_1_mini,
            responseFormat: .jsonObject,
            temperature: 0.4
        )

        do {
            let result = try await client.chats(query: query)

            guard let content = result.choices.first?.message.content,
                  let rawData = content.data(using: .utf8),
                  let dict = try JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
                throw InsightsLLMError.parseFailed
            }

            let comment = dict["comment"] as? String

            if let comment {
                contextualCache[cacheKey] = ContextualCacheEntry(text: comment, timestamp: Date.now)
            }

            return comment
        } catch let error as InsightsLLMError {
            throw error
        } catch {
            throw InsightsLLMError.networkError(error)
        }
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func projectionHash(_ projection: CashFlowProjection) -> Int {
        var hash = projection.months.count
        hash = hash &* 31 &+ Int(projection.months.last?.accumulatedBalance ?? 0)
        hash = hash &* 31 &+ Int(projection.totalProjectedNet)
        return hash
    }

    /// El prompt de sistema del comentario del flujo de caja, en el idioma de la app (`language`, BCP-47).
    static func cashFlowSystemPrompt(currencyCode: String, language: String) -> String {
        let currencyDisplay = CurrencyCode(rawValue: currencyCode)?.symbol ?? currencyCode
        let languageLine = languageInstruction(language)
        let register = AIPromptLanguage.informalRegister(forBaseLanguage: AIPromptLanguage.baseCode(of: language))
        return """
        Eres un analista financiero personal. Genera UNA SOLA oración (máximo 150 caracteres) sobre la proyección de flujo de caja del usuario.

        \(languageLine)

        REGLAS CRÍTICAS:
        - SOLO menciona datos presentes en el JSON. NUNCA inventes montos o meses
        - Cada afirmación debe corresponder a un campo específico
        - Trato: \(register). Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
        - NUNCA uses "Debes...", "Tienes que...", "Obviamente..."
        - Habla de gastos e ingresos, nunca de transacciones. Siempre constructivo
        - Usa **negritas** para la cifra clave
        - Montos en \(currencyCode): SIEMPRE \(currencyDisplay) NÚMERO (ej: \(currencyDisplay) 4,500). Divisa ANTES del número

        JSON: {"comment": "una oración"} o {"comment": null} si no hay nada interesante.
        """
    }

    /// Los datos del comentario del flujo de caja. Los nombres de mes van en el idioma de la app, no en el del
    /// sistema: con el override de idioma, `Locale.current` seguía escribiendo «oct 2026» a quien lee alemán.
    static func buildCashFlowPayload(projection: CashFlowProjection, currencyCode: String, language: String) -> [String: Any] {
        let monthStyle = Date.FormatStyle.dateTime.month(.abbreviated).year().locale(Locale(identifier: language))
        let months = projection.months
        let currentMonth = months.first(where: { $0.isCurrent })
        // El saldo de los meses que vienen, con el mes en curso: un mes cerrado lleva el saldo real de tus cuentas (motor
        // del mes del flujo de caja, 18-nov-2026) y no es lo que se proyecta; sin cuentas que sumen no hay saldo.
        let monthsWithBalance = CashFlowPlanViewModel.monthsWithBalanceAhead(months)
        let lowestMonth = monthsWithBalance.min(by: { ($0.accumulatedBalance ?? 0) < ($1.accumulatedBalance ?? 0) })
        let monthsNegative = monthsWithBalance.filter { ($0.accumulatedBalance ?? 0) < 0 }.count
        let avgNet = months.isEmpty ? 0 : months.map(\.netFlow).reduce(0, +) / Double(months.count)

        var payload: [String: Any] = [
            "startingBalance": projection.startingBalance,
            "monthsTotal": monthsWithBalance.count,
            "monthsPositive": monthsWithBalance.count - monthsNegative,
            "monthsNegative": monthsNegative,
            "avgMonthlyNet": Int(avgNet),
            "currency": currencyCode,
        ]

        if let current = currentMonth {
            payload["currentMonth"] = [
                "name": current.date.formatted(monthStyle).lowercased(),
                "income": Int(current.totalIncome),
                "expense": Int(current.totalExpense),
                "net": Int(current.netFlow),
                "accumulated": Int(current.accumulatedBalance ?? 0),
            ]
        }

        if let last = monthsWithBalance.last {
            payload["endMonth"] = [
                "name": last.date.formatted(monthStyle).lowercased(),
                "accumulated": Int(last.accumulatedBalance ?? 0),
            ]
        }

        if let lowest = lowestMonth {
            payload["lowestAccumulated"] = [
                "month": lowest.date.formatted(monthStyle).lowercased(),
                "balance": Int(lowest.accumulatedBalance ?? 0),
            ]
        }

        return payload
    }

    // MARK: - Cash Flow Deviation Insight

    func generateDeviationInsight(
        deviations: [(name: String, planned: Double, actual: Double, excess: Double)],
        currencyCode: String,
        language: String? = nil
    ) async throws -> String? {
        let language = language ?? AIPromptLanguage.current
        let client: OpenAI
        do {
            client = try await ProxyClientFactory.makeOpenAI(task: .insightsDeviation)
        } catch {
            throw InsightsLLMError.networkError(error)
        }

        if let lastCall = lastDeviationCallTime,
           Date.now.timeIntervalSince(lastCall) < 5 {
            throw InsightsLLMError.rateLimited
        }

        guard !deviations.isEmpty else { return nil }

        let cacheKey = "deviation_\(Self.dayFormatter.string(from: Date.now))_\(deviations.map(\.name).joined())_\(language)"

        if let entry = contextualCache[cacheKey],
           Date.now.timeIntervalSince(entry.timestamp) < 86400 {
            return entry.text
        }

        lastDeviationCallTime = Date.now

        let items = deviations.map { d in
            ["name": d.name, "planned": Int(d.planned), "actual": Int(d.actual), "excess": Int(d.excess)] as [String: Any]
        }
        let totalExcess = deviations.reduce(0.0) { $0 + $1.excess }
        let payload: [String: Any] = [
            "items": items,
            "totalExcess": Int(totalExcess),
            "currency": currencyCode,
        ]

        let jsonData = try JSONSerialization.data(withJSONObject: payload)
        let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"

        let systemPrompt = Self.deviationSystemPrompt(currencyCode: currencyCode, language: language)

        let query = ChatQuery(
            messages: try buildChatMessages(system: systemPrompt, user: "Desviaciones del plan:\n\(jsonString)"),
            model: .gpt4_1_mini,
            responseFormat: .jsonObject,
            temperature: 0.4
        )

        do {
            let result = try await client.chats(query: query)

            guard let content = result.choices.first?.message.content,
                  let rawData = content.data(using: .utf8),
                  let dict = try JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
                throw InsightsLLMError.parseFailed
            }

            let comment = dict["comment"] as? String

            if let comment {
                contextualCache[cacheKey] = ContextualCacheEntry(text: comment, timestamp: Date.now)
            }

            return comment
        } catch let error as InsightsLLMError {
            throw error
        } catch {
            throw InsightsLLMError.networkError(error)
        }
    }

    /// El prompt de sistema del comentario de las desviaciones del plan, en el idioma de la app (`language`, BCP-47).
    static func deviationSystemPrompt(currencyCode: String, language: String) -> String {
        let currencyDisplay = CurrencyCode(rawValue: currencyCode)?.symbol ?? currencyCode
        let languageLine = languageInstruction(language)
        let register = AIPromptLanguage.informalRegister(forBaseLanguage: AIPromptLanguage.baseCode(of: language))
        return """
        Eres un analista financiero personal. Genera UNA SOLA oración (máximo 150 caracteres) sobre las subcategorías donde el usuario gastó más de lo planeado.

        \(languageLine)

        REGLAS CRÍTICAS:
        - SOLO menciona datos presentes en el JSON. NUNCA inventes montos o nombres
        - Trato: \(register). Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
        - NUNCA uses "Debes...", "Tienes que...", "Obviamente..."
        - Habla de gastos, nunca de transacciones. Siempre constructivo, sugiere algo práctico si puedes
        - Usa **negritas** para la cifra clave
        - Montos en \(currencyCode): SIEMPRE \(currencyDisplay) NÚMERO (ej: \(currencyDisplay) 4,500). Divisa ANTES del número

        JSON: {"comment": "una oración"} o {"comment": null} si no hay nada interesante.
        """
    }

    // MARK: - Presupuestos y avisos con IA (2.4, lote 3)

    /// Qué presupuestos proponer de entre las candidatas que calcula la app (`PresupuestosIACandidatas`), con el porqué de
    /// cada uno y una frase de consejero. Tarea `budgets.suggest` (Pro). La IA solo devuelve ids y textos: la cifra es
    /// siempre la calculada (`PresupuestosIARespuestaLogica`).
    func generateBudgetSuggestions(_ peticion: PresupuestosIAPeticion) async throws -> PresupuestosIARespuesta {
        let client: OpenAI
        do {
            client = try await ProxyClientFactory.makeOpenAI(task: .budgetsSuggest)
        } catch {
            throw InsightsLLMError.networkError(error)
        }
        let payload: String
        do {
            payload = String(decoding: try JSONEncoder().encode(peticion), as: UTF8.self)
        } catch {
            throw InsightsLLMError.parseFailed
        }
        let query = ChatQuery(
            messages: try buildChatMessages(
                system: Self.budgetSuggestionsSystemPrompt(currencyCode: peticion.currency, language: peticion.language),
                user: payload),
            model: .gpt4_1_mini,
            responseFormat: .jsonObject,
            temperature: 0.3
        )
        do {
            let result = try await client.chats(query: query)
            guard let content = result.choices.first?.message.content,
                  let data = content.data(using: .utf8) else { throw InsightsLLMError.parseFailed }
            do {
                return try JSONDecoder().decode(PresupuestosIARespuesta.self, from: data)
            } catch {
                throw InsightsLLMError.parseFailed
            }
        } catch let error as InsightsLLMError {
            throw error
        } catch {
            throw InsightsLLMError.networkError(error)
        }
    }

    /// El prompt de sistema de las sugerencias de presupuestos, en el idioma de la app (`language`, BCP-47).
    static func budgetSuggestionsSystemPrompt(currencyCode: String, language: String) -> String {
        let currencyDisplay = CurrencyCode(rawValue: currencyCode)?.symbol ?? currencyCode
        let languageLine = languageInstruction(language)
        let register = AIPromptLanguage.informalRegister(forBaseLanguage: AIPromptLanguage.baseCode(of: language))
        return """
        Eres el asistente de presupuestos de una app de finanzas personales. Recibes candidatas ya calculadas: ajustes del límite de un presupuesto ("adjust") y presupuestos nuevos para una subcategoría sin presupuesto ("new"), cada una con su id, su cifra propuesta (amount), el límite de hoy (currentLimit, solo en ajustes) y lo gastado en cada mes completo (monthlyTotals, del más viejo al más reciente). Puede traer los comercios que más pesan (merchants).

        \(languageLine)

        TAREA:
        - Elige las candidatas que de verdad ayudan (como mucho 5), en orden de importancia. Puedes no elegir ninguna.
        - Para cada una, UNA frase (máximo 110 caracteres) con el porqué, apoyada en monthlyTotals o merchants.

        REGLAS CRÍTICAS:
        - Usa SOLO ids que aparecen en la entrada. NUNCA inventes ids, montos ni nombres
        - NUNCA propongas otra cifra: la cifra de cada candidata es la que se usará
        - Trato: \(register). Lidera con el dato, nunca regañes ni juzgues, nunca hagas preguntas
        - Montos en \(currencyCode): SIEMPRE \(currencyDisplay) NÚMERO (ej: \(currencyDisplay) 1,050). Divisa ANTES del número
        - "advice": una frase de consejero (máximo 140 caracteres) sobre el conjunto, o null

        JSON: {"suggestions": [{"id": "id de la entrada", "reason": "una frase"}], "advice": "una frase" o null}
        """
    }
}
