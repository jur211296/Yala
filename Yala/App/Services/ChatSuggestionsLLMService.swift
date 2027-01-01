//
//  ChatSuggestionsLLMService.swift
//  Yala
//
//  Genera sugerencias de chat dinámicas y personalizadas con LLM, cacheadas por día.
//  Fallback silencioso a [] si cualquier paso falla; el VM cae a sugerencias rule-based.
//

import Foundation
import OpenAI
import SwiftData

@MainActor @Observable
final class ChatSuggestionsLLMService {

    // MARK: - Singleton

    static let shared = ChatSuggestionsLLMService()
    private init() {}

    // MARK: - Cache (UserDefaults, key chat_suggestions_<YYYY-MM-DD>_<language>)

    // El idioma forma parte de la key: si el user cambia el idioma de la app,
    // las sugerencias del día cacheadas en el idioma anterior no deben servirse.
    nonisolated private static func cacheKey(for date: Date, language: String) -> String {
        ChatSuggestionsConstants.cacheKeyPrefix + DayKeyFormatter.string(from: date) + "_" + language
    }

    nonisolated static func cachedSuggestions(
        for date: Date,
        language: String,
        defaults: UserDefaults = .standard
    ) -> [ChatSuggestion]? {
        guard let data = defaults.data(forKey: cacheKey(for: date, language: language)) else { return nil }
        return try? JSONDecoder().decode([ChatSuggestion].self, from: data)
    }

    nonisolated static func setCached(
        _ suggestions: [ChatSuggestion],
        for date: Date,
        language: String,
        defaults: UserDefaults = .standard
    ) {
        guard let data = try? JSONEncoder().encode(suggestions) else { return }
        defaults.set(data, forKey: cacheKey(for: date, language: language))
    }

    // MARK: - Public API

    /// Devuelve sugerencias del cache diario o las genera con LLM. Fallback a `[]` en cualquier error.
    /// Si el LLM genera sugerencias que mencionan elementos inexistentes (ej: budget llamado
    /// "Entretenimiento" cuando el user no lo tiene), pasa por `SuggestionsRewriterService`
    /// para reescribirlas usando solo nombres reales del user.
    func fetchOrGenerate(modelContext: ModelContext) async -> [ChatSuggestion] {
        // Idioma de la UI vía AppLocale (override in-app → Locale.preferredLanguages → en).
        // NUNCA Locale.current.identifier: refleja la región de formato (AppleLocale, ej.
        // "es_PE") aunque la app corra localizada en otro idioma — las sugerencias saldrían
        // en el idioma de la región, no en el de la interfaz.
        let language = AppLocale.current.identifier

        // Cache hit
        if let cached = Self.cachedSuggestions(for: Date.now, language: language),
           cached.count >= ChatSuggestionsConstants.minItems {
            return cached
        }

        // Generate via LLM (call 1)
        do {
            let context = buildContext(modelContext: modelContext, language: language)
            let raw = try await generate(context: context)

            // Validate + rewrite si hay inválidas (call 2 condicional)
            let whitelist = SuggestionsRewriterService.Whitelist(
                categories: context.topCategories,
                subcategories: context.subcategoryNames,
                budgets: context.activeBudgets,
                tags: context.tagNames,
                merchants: context.merchantNames
            )
            let validated = try await SuggestionsRewriterService.shared.process(
                suggestions: raw,
                whitelist: whitelist,
                language: context.language
            )
            Self.setCached(validated, for: Date.now, language: language)
            return validated
        } catch {
            return []
        }
    }

    // MARK: - Parser (estático, aislado para testing sin mockear OpenAI)

    /// Parsea el JSON `{ "suggestions": [{ "text": "…", "icon": "…" }, ...] }` y valida.
    nonisolated static func parseSuggestions(json: String) throws -> [ChatSuggestion] {
        guard let data = json.data(using: .utf8) else {
            throw ChatSuggestionsParseError.malformedJSON
        }
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw ChatSuggestionsParseError.malformedJSON
        }
        guard let dict = parsed as? [String: Any],
              let array = dict["suggestions"] as? [[String: Any]] else {
            throw ChatSuggestionsParseError.malformedJSON
        }

        guard !array.isEmpty else { throw ChatSuggestionsParseError.emptyArray }

        var result: [ChatSuggestion] = []
        for item in array {
            guard let text = item["text"] as? String else { continue }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.count <= ChatSuggestionsConstants.maxTextLength else { continue }

            let rawIcon = (item["icon"] as? String) ?? "sparkles"
            let icon = ChatSuggestionsConstants.allowedIcons.contains(rawIcon) ? rawIcon : "sparkles"

            result.append(ChatSuggestion(text: trimmed, icon: icon, type: .general))
        }

        guard result.count >= ChatSuggestionsConstants.minItems else { throw ChatSuggestionsParseError.tooFewItems }
        return Array(result.prefix(ChatSuggestionsConstants.maxItems))
    }

    // MARK: - Generation

    private func generate(context: ChatSuggestionsContext) async throws -> [ChatSuggestion] {
        let client: OpenAI
        do {
            client = try await ProxyClientFactory.makeOpenAI(task: .chatSuggestions)
        } catch {
            throw ChatSuggestionsLLMError.noAPIKey
        }
        guard NetworkMonitor.shared.isConnected else { throw ChatSuggestionsLLMError.offline }

        let systemPrompt = buildSystemPrompt(language: context.language)
        let userPrompt = buildUserPrompt(context: context)

        let messages: [ChatQuery.ChatCompletionMessageParam] = [
            .init(role: .system, content: systemPrompt),
            .init(role: .user, content: userPrompt)
        ].compactMap { $0 }

        let query = ChatQuery(
            messages: messages,
            model: .gpt4_1_nano,
            responseFormat: .jsonObject,
            temperature: 0.7
        )

        let result = try await callWithTimeout(query, client: client)
        guard let content = result.choices.first?.message.content else {
            throw ChatSuggestionsLLMError.parseFailed
        }
        return try Self.parseSuggestions(json: content)
    }

    private func callWithTimeout(_ query: ChatQuery, client: OpenAI) async throws -> ChatResult {
        try await withThrowingTaskGroup(of: ChatResult.self) { group in
            group.addTask { try await client.chats(query: query) }
            group.addTask {
                try await Task.sleep(for: .seconds(ChatSuggestionsConstants.timeoutSeconds))
                throw ChatSuggestionsLLMError.timeout
            }
            guard let first = try await group.next() else {
                throw ChatSuggestionsLLMError.timeout
            }
            group.cancelAll()
            return first
        }
    }

    // MARK: - Context Builder

    private func buildContext(modelContext: ModelContext, language: String) -> ChatSuggestionsContext {
        let now = Date.now
        let calendar = Calendar.current
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now

        var topCategories: [String] = []
        var subcategoryNames: [String] = []
        var merchantNames: [String] = []
        var activeBudgets: [String] = []
        var tagNames: [String] = []
        var recurringPaidNames: [String] = []
        var totalIncome: Double = 0
        var totalExpense: Double = 0

        do {
            let descriptor = FetchDescriptor<TransactionItem>(
                predicate: #Predicate<TransactionItem> { $0.date >= monthStart },
                sortBy: [SortDescriptor(\TransactionItem.date, order: .reverse)]
            )
            let monthTxs = try modelContext.fetch(descriptor)
            // Gastos de grupo: "mi parte" y la pata de préstamo fuera, como el hero del Panel (el
            // contexto del chat aplica el ajuste pero no el interruptor de abajo). Se construye con el fetch CRUDO del mes: la pata de préstamo vive en la cuenta
            // sistema de Grupos y el ajuste necesita las dos hermanas antes de filtrar cuentas.
            let adjustment = GroupBridgeStatsAdjustment.build(from: monthTxs, context: modelContext)
            let txs = monthTxs.filter {
                $0.balanceAdjustmentType == nil && $0.account?.keepsHistory != false
            }

            // Tags: CSV-mirror SSOT via resolver + catalog construido del fetch local. Su fallo
            // solo deja sin etiquetas, como antes: el resto del contexto sigue saliendo.
            var allTagsFetched: [Tag] = []
            do {
                allTagsFetched = try modelContext.fetch(FetchDescriptor<Tag>())
            } catch {
                #if DEBUG
                print("ChatSuggestionsLLMService: tag fetch failed \(error)")
                #endif
            }
            let sums = Self.monthSums(
                txs,
                tagCatalog: Tag.byIDLookup(allTagsFetched),
                currencyCode: CurrencyDefaults.currentPreferred,
                adjustment: adjustment,
                // El interruptor que sigue el hero del Panel para ingreso/gasto (default ON).
                includeGroupTransactions: (UserDefaults.standard.object(
                    forKey: AppPreferences.Keys.includeGroupTransactionsInStats
                ) as? Bool) ?? true,
                converter: CurrencyConverter.shared
            )
            totalIncome = sums.totalIncome
            totalExpense = sums.totalExpense
            // Top 10 categorías (era top 3) — el rewriter necesita whitelist amplio.
            topCategories = sums.categories.sorted { $0.value > $1.value }.prefix(10).map(\.key)
            // Todas las subcategorías con tx>0 del mes.
            subcategoryNames = sums.subcategories.keys.sorted()
            // Top 10 merchants (era top 1), con el nombre como lo escribe el usuario y no el canónico en
            // mayúsculas: el modelo lo copia tal cual en la sugerencia (lote 12.4).
            merchantNames = sums.merchants.sorted { $0.value > $1.value }.prefix(10)
                .map { sums.displayName(forMerchant: $0.key) }
            // Top 5 tags.
            tagNames = sums.tags.sorted { $0.value > $1.value }.prefix(5).map(\.key)
        } catch {
            #if DEBUG
            print("ChatSuggestionsLLMService: fetch failed \(error)")
            #endif
        }

        // TODOS los budgets activos (era top 3).
        do {
            let budgets = try modelContext.fetch(FetchDescriptor<Budget>())
            activeBudgets = budgets.compactMap { $0.isActive ? $0.name : nil }
        } catch {
            // ignore
        }

        // Recurring paid del mes (nombres) — usa ScheduledPayment activos cuya fecha cae en el mes y <= now.
        do {
            let payments = try modelContext.fetch(FetchDescriptor<ScheduledPayment>()).filter(\.isActive)
            for payment in payments {
                let dates = ScheduledPaymentDateCalculator.paymentDatesInMonth(
                    params: payment.dateCalculatorParams,
                    month: now,
                    calendar: calendar
                )
                if dates.contains(where: { $0 <= now && !payment.isDateSkipped($0) }) {
                    recurringPaidNames.append(payment.name)
                }
            }
        } catch {
            // ignore
        }

        return ChatSuggestionsContext(
            language: language,
            topCategories: topCategories,
            subcategoryNames: subcategoryNames,
            merchantNames: merchantNames,
            activeBudgets: activeBudgets,
            tagNames: tagNames,
            recurringPaidNames: recurringPaidNames,
            totalIncome: totalIncome,
            totalExpense: totalExpense
        )
    }

    /// Sumas del mes con las que se arma el contexto de las sugerencias.
    struct MonthSums {
        var totalIncome: Double = 0
        var totalExpense: Double = 0
        var categories: [String: Double] = [:]
        var subcategories: [String: Double] = [:]
        var merchants: [String: Double] = [:]
        /// Canónico → cuántas veces aparece cada forma visible (`MerchantCanonicalizer.displayName`).
        var merchantSpellings: [String: [String: Int]] = [:]
        var tags: [String: Double] = [:]

        /// La forma visible más frecuente de un comercio; con empate, la primera en orden alfabético (determinista).
        func displayName(forMerchant canonical: String) -> String {
            let spellings = merchantSpellings[canonical] ?? [:]
            return spellings.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.first?.key
                ?? canonical
        }
    }

    /// Cada fila se resuelve con `CashFlowCalculator.resolvedAmount`, la regla de Estadísticas: una
    /// fila guardada con otra divisa principal (cambio de divisa sin recalcular) se reconvierte a
    /// `currencyCode` con la tasa de su día. Sumar su `amountInPreferredCurrency` tal cual mezclaba
    /// dos escalas en los totales y en el orden de los rankings que recibe la IA.
    ///
    /// Un gasto de grupo cuenta como en el Panel: `adjustment` lo proyecta a "mi parte" y su pata de
    /// préstamo se salta (no es un ingreso), e `includeGroupTransactions` es el interruptor de
    /// Estadísticas (`BridgedTransactionFilter`). Con `.none` el resumen sumaba el gasto entero y el
    /// préstamo como ingreso (ticket `chat-suggestions-context-counts-the-whole-group-expense`).
    static func monthSums(
        _ txs: [TransactionItem],
        tagCatalog: [UUID: Tag],
        currencyCode: String,
        adjustment: GroupBridgeStatsAdjustment,
        includeGroupTransactions: Bool,
        converter: CurrencyConverting
    ) -> MonthSums {
        var sums = MonthSums()
        for tx in txs {
            if adjustment.isSuppressed(tx) { continue }
            guard BridgedTransactionFilter.shouldInclude(
                splitExpenseID: tx.splitExpenseID,
                splitSettlementID: tx.splitSettlementID,
                includeGroupsToggle: includeGroupTransactions
            ) else { continue }
            let amount = adjustment.magnitude(CashFlowCalculator.resolvedAmount(
                tx, currencyCode: currencyCode, adjustment: adjustment, converter: converter
            ).value, of: tx)
            let isIncome = TransactionClassificationLogic.isIncome(tx)
            if isIncome {
                sums.totalIncome += amount
            } else {
                sums.totalExpense += amount
            }
            guard !isIncome else { continue }
            if let name = tx.category?.name {
                sums.categories[name, default: 0] += amount
            }
            if let name = tx.subcategory?.name {
                sums.subcategories[name, default: 0] += amount
            }
            if let note = tx.note, !note.isEmpty {
                let canonical = MerchantCanonicalizer.canonicalize(note)
                if !canonical.isEmpty {
                    sums.merchants[canonical, default: 0] += amount
                    sums.merchantSpellings[canonical, default: [:]][MerchantCanonicalizer.displayName(for: note),
                                                                    default: 0] += 1
                }
            }
            for uuid in tx.resolvedTagIDs(scheduleBackfill: true) ?? [] {
                guard let tag = tagCatalog[uuid] else { continue }
                sums.tags[tag.name, default: 0] += amount
            }
        }
        return sums
    }

    // MARK: - Prompts

    private func buildSystemPrompt(language: String) -> String {
        // El few-shot example va en el idioma del usuario (es/en cubren la base hispana
        // y el resto de locales): gpt-4.1-nano pesa el ejemplo más que la instrucción —
        // un ejemplo fijo en español producía sugerencias en español con la UI en inglés.
        let isSpanish = SupportedLocale.from(language)?.code.hasPrefix("es") ?? language.hasPrefix("es")
        let example = isSpanish
            ? """
            { "text": "¿Por qué gasté más en Restaurantes este mes?", "icon": "chart.pie" },
            { "text": "¿Cuánto me queda del presupuesto de Mercado?", "icon": "chart.bar" }
            """
            : """
            { "text": "Why did I spend more on Restaurants this month?", "icon": "chart.pie" },
            { "text": "How much is left in my Groceries budget?", "icon": "chart.bar" }
            """

        return """
        You generate personalized chat conversation starters for a personal finance app.

        CRITICAL RULES:
        - WRITE EVERY suggestion in the user's language: \(language). Do NOT translate user data names. Do NOT mix languages.
        - Output STRICT JSON: { "suggestions": [{ "text": "…", "icon": "<sf-symbol>" }, ...] }
        - Generate exactly 10 suggestions.
        - Each text ≤ 80 chars, phrased as a question the user could ask the assistant.
        - Be SPECIFIC to the user's data: cite categories, merchants or budget names provided in the user message. Avoid generic questions.
        - Mix topics: spending breakdown, budgets, comparisons, trends, projections, day-of-week patterns, recurring payments.
        - Tone: warm and close, 2nd person. Brand voice: never scold.
        - Allowed icons: chart.bar, chart.pie, chart.line.uptrend.xyaxis, calendar, arrow.left.arrow.right, creditcard, storefront, dollarsign.circle, percent, banknote, cart, sparkles.

        EXAMPLE (format reference — your output MUST be in \(language)):
        {
          "suggestions": [
            \(example)
          ]
        }
        """
    }

    // Labels del user prompt en inglés a propósito: el system prompt es inglés y
    // gpt-4.1-nano hereda el idioma del contexto que lo rodea — labels en español
    // sesgaban sugerencias al español aunque `language` pidiera otro idioma.
    // El recordatorio final de idioma pesa más que el system prompt en modelos chicos.
    private func buildUserPrompt(context: ChatSuggestionsContext) -> String {
        var parts: [String] = []
        if !context.topCategories.isEmpty {
            parts.append("Top categories: \(context.topCategories.joined(separator: ", "))")
        }
        if !context.subcategoryNames.isEmpty {
            parts.append("Subcategories: \(context.subcategoryNames.prefix(20).joined(separator: ", "))")
        }
        if !context.merchantNames.isEmpty {
            parts.append("Frequent merchants: \(context.merchantNames.joined(separator: ", "))")
        }
        if !context.activeBudgets.isEmpty {
            parts.append("Active budgets: \(context.activeBudgets.joined(separator: ", "))")
        }
        if !context.tagNames.isEmpty {
            parts.append("Tags: \(context.tagNames.joined(separator: ", "))")
        }
        if !context.recurringPaidNames.isEmpty {
            parts.append("Recurring paid this month: \(context.recurringPaidNames.joined(separator: ", "))")
        }
        parts.append("Month income: \(Int(context.totalIncome))")
        parts.append("Month expenses: \(Int(context.totalExpense))")
        parts.append("Remember: write ALL 10 suggestions in \(context.language).")
        return parts.joined(separator: "\n")
    }
}

// MARK: - Supporting Types

struct ChatSuggestionsContext {
    let language: String
    let topCategories: [String]
    let subcategoryNames: [String]
    let merchantNames: [String]
    let activeBudgets: [String]
    let tagNames: [String]
    let recurringPaidNames: [String]
    let totalIncome: Double
    let totalExpense: Double
}

enum ChatSuggestionsLLMError: Error {
    case noAPIKey
    case offline
    case timeout
    case parseFailed
}

enum ChatSuggestionsParseError: Error {
    case malformedJSON
    case emptyArray
    case tooFewItems
}

// MARK: - Constants (nonisolated para uso desde parseSuggestions / cacheKey)

nonisolated enum ChatSuggestionsConstants {
    static let cacheKeyPrefix = "chat_suggestions_"
    static let timeoutSeconds: TimeInterval = 8
    static let maxItems = 10
    static let minItems = 3
    static let maxTextLength = 80

    static let allowedIcons: Set<String> = [
        "chart.bar", "chart.pie", "chart.line.uptrend.xyaxis", "calendar",
        "arrow.left.arrow.right", "creditcard", "storefront", "dollarsign.circle",
        "percent", "banknote", "cart", "sparkles"
    ]
}
