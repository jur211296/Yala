//
//  ChatAssistantViewModel.swift
//  Yala
//
//  State management for Ask Yala chat assistant.
//

import Foundation
import SwiftData

@MainActor
@Observable
final class ChatAssistantViewModel {

    // MARK: - State

    private(set) var messages: [ChatMessage] = []
    private(set) var isLoading = false
    private(set) var suggestions: [ChatSuggestion] = []
    private(set) var suggestionsLoading: Bool = false
    private(set) var suggestionsFailed: Bool = false
    /// Los guiados de «Crear grupo» que esperan al servidor: la tarjeta no deja tocar nada mientras tanto, y un segundo
    /// toque (o la tarjeta rehecha al desplazarse) no crea otro grupo.
    private(set) var groupCreationsInFlight: Set<UUID> = []

    /// Qué puede hacer Yala IA ahora (decisión 42 de 2.3): sin conexión lo dice al abrir; con red y sin servidor, el
    /// mensaje de siempre. Lee `isConnected`, que en producción es `NetworkMonitor` (`@Observable`): el body que lo lea
    /// se repinta al cambiar la red.
    var availability: ChatAvailability {
        ChatAvailabilityLogic.state(isConnected: isConnected(), suggestionsFailed: suggestionsFailed)
    }

    /// El chat está disponible con red y con el LLM respondiendo. Si la primera carga del día falla, o no hay
    /// conexión, el input bar y temas se deshabilitan hasta que el user pulse "Reintentar" o vuelva la red.
    var isAIAvailable: Bool { availability == .available }
    private(set) var isRecording = false
    private(set) var isTranscribing = false
    /// Lo que duró la última grabación; el panel de dictado lo enseña mientras transcribe.
    private(set) var lastRecordingDuration: TimeInterval = 0

    /// Tiempo y nivel de voz de la grabación en curso, para el panel de dictado.
    var recordingDuration: TimeInterval { AudioRecorderService.shared.recordingDuration }
    var recordingLevel: Double { AudioRecorderService.shared.audioLevel }
    private(set) var errorMessage: String?
    var inputText: String = ""

    // MARK: - Multi-turn Memory (todos los turnos del día calendario)

    /// Hard cap defensivo. Daily limit es 75; este cap solo aplica si algún día
    /// se sube ese limit. GPT-4.1-nano (128k context) maneja 50 turnos sin problema.
    private static let maxTurns = 50

    private(set) var allTurns: [QAPair] = []

    /// Número de turnos que el LLM recuerda activamente. Para mostrar contador en la UI.
    var turnCount: Int { allTurns.count }

    // MARK: - Dependencies

    private var modelContext: ModelContext?
    private let service = ChatAssistantService.shared
    /// Inyectable para tests (suite aislada); producción usa `.standard`.
    private let defaults: UserDefaults

    /// ¿Existe ahora el camino ampliado de la nube? Inyectable para tests; producción lee el modo y el flag.
    private let cloudExploreAvailable: @MainActor () -> Bool

    /// ¿Hay conexión? Inyectable para tests; producción lee `NetworkMonitor`.
    private let isConnected: @MainActor () -> Bool

    init(
        defaults: UserDefaults = .standard,
        cloudExploreAvailable: @escaping @MainActor () -> Bool = { @MainActor in YalaIAChatRouting.cloudExploreAvailableNow() },
        isConnected: @escaping @MainActor () -> Bool = { @MainActor in NetworkMonitor.shared.isConnected }
    ) {
        self.defaults = defaults
        self.cloudExploreAvailable = cloudExploreAvailable
        self.isConnected = isConnected
        self.contextHintDismissed = defaults.bool(forKey: "hasSeenChatContextHint")
    }

    // MARK: - N1: Yala IA con tu cuenta en la nube

    /// La pregunta de N1 está en pantalla. La pinta `ChatSheetView`; la contestan los tres métodos de abajo.
    var showsCloudExploreConsent = false

    /// Lo que la persona quiso enviar cuando salió N1: sale en cuanto conteste.
    private var questionAwaitingCloudExploreConsent: (text: String, forceIntent: ChatIntent?)?

    /// «Aceptar»: se recuerda y la pregunta sale por el camino ampliado (lo decide `YalaIAChatRouteLogic`).
    func acceptCloudExploreConsent() async {
        YalaIACloudExploreConsentStore.write(.accepted, defaults)
        await sendQuestionAwaitingCloudExploreConsent()
    }

    /// «Ahora no»: se recuerda el rechazo, N1 no vuelve a salir y la pregunta sale por el camino de siempre.
    func declineCloudExploreConsent() async {
        YalaIACloudExploreConsentStore.write(.declined, defaults)
        await sendQuestionAwaitingCloudExploreConsent()
    }

    /// «Política de privacidad»: no es una respuesta. No se apunta nada, la pregunta vuelve a la caja y N1 saldrá otra
    /// vez al enviarla.
    func postponeCloudExploreConsent() {
        guard let pending = questionAwaitingCloudExploreConsent else { return }
        questionAwaitingCloudExploreConsent = nil
        if inputText.isEmpty { inputText = pending.text }
    }

    private func sendQuestionAwaitingCloudExploreConsent() async {
        guard let pending = questionAwaitingCloudExploreConsent else { return }
        questionAwaitingCloudExploreConsent = nil
        await sendQuestion(pending.text, forceIntent: pending.forceIntent)
    }

    // MARK: - Persistence (day-calendar `chat_session_<YYYY-MM-DD>`)

    private static let sessionKeyPrefix = "chat_session_"

    private static func sessionKey(for date: Date) -> String {
        sessionKeyPrefix + DayKeyFormatter.string(from: date)
    }

    #if DEBUG
    /// `-uitest-chat-conversation`: guarda una conversación de hoy en el mismo sitio y formato que `persistSession`.
    /// Con `withLinks` (`-uitest-chat-links`), la respuesta trae un tercer párrafo con dos enlaces markdown: uno a
    /// yala-app.pe, que se puede tocar, y otro a otro dominio, que sale como texto (`YalaIAAnswerLinkPolicy`).
    static func seedTodayConversationForUITest(defaults: UserDefaults = .standard, withLinks: Bool = false) {
        let now = Date.now
        // Con negritas y dos párrafos, como responde el asistente (reglas 5 y 7 de su prompt): así la captura del hilo
        // enseña la jerarquía del texto dentro de la burbuja.
        var answer = "Este mes llevas **S/ 120** en Transporte, un **20% más** que el mes pasado (antes S/ 100).\n\n"
            + "La mayor parte es **Taxi**: S/ 85 en 6 viajes."
        if withLinks {
            answer += "\n\nMás en la [ayuda de Yala](https://yala-app.pe/ayuda) o en [este enlace](https://example.com/?gasto=85)."
        }
        let messages = [
            ChatMessage(role: .user, text: "¿Cuánto gasté en transporte este mes?", timestamp: now),
            ChatMessage(role: .assistant, text: answer, timestamp: now),
        ]
        do {
            let data = try JSONEncoder().encode(ChatPersistedSession(messages: messages, allTurns: []))
            defaults.set(data, forKey: sessionKey(for: now))
        } catch {
            print("ChatAssistantViewModel: seedTodayConversationForUITest failed: \(error)")
        }
    }

    /// `-uitest-chat-draft`: una pregunta de registro y la respuesta del asistente con dos borradores. Necesita el
    /// contexto porque los borradores apuntan a cuentas y subcategorías reales; por eso no va en el arranque con
    /// `seedTodayConversationForUITest`, sino aquí, cuando el chat ya tiene el store. No persiste: vive en `messages`.
    private func seedDraftConversationForUITest(_ ctx: ModelContext) {
        let accounts: [Account]
        let subcategories: [Subcategory]
        do {
            accounts = try ctx.fetch(FetchDescriptor<Account>(predicate: #Predicate { !$0.isArchived }))
            subcategories = try ctx.fetch(FetchDescriptor<Subcategory>(predicate: #Predicate { $0.isVisible == true }))
        } catch {
            print("ChatAssistantViewModel: seedDraftConversationForUITest fetch failed: \(error)")
            return
        }
        // La cuenta principal en la divisa preferida (soles con la semilla de siempre, dólares o reales con `ficha` en
        // inglés o en portugués), como `uiTestReplyDrafts`.
        let preferred = CurrencyDefaults.currentPreferred
        let inPreferred = accounts.filter { $0.currencyCode == preferred }
        guard let account = inPreferred.first(where: { $0.name == L10n.DevSeed.accountMain })
            ?? inPreferred.first
            ?? accounts.first
        else { return }
        let expenseSubs = subcategories.filter { !$0.safeCategory.isIncome }
        let taxi = expenseSubs.first(where: { $0.name == L10n.Subcategory.rideshare })
            ?? expenseSubs.first(where: { $0.name.localizedCaseInsensitiveContains("taxi") })
            ?? expenseSubs.first(where: { $0.safeCategory.name == L10n.Category.transport })
            ?? expenseSubs.first
        let now = Date.now
        let drafts = [
            ChatTransactionDraft(
                amount: 45, currencyCode: account.currencyCode, isExpense: true, note: L10n.UITestDemo.Chat.draftNoteTaxi,
                date: now, accountID: account.persistentModelID, subcategoryID: taxi?.persistentModelID
            ),
            ChatTransactionDraft(
                amount: Decimal(string: "120.50"), currencyCode: account.currencyCode, isExpense: true,
                note: L10n.UITestDemo.Chat.draftNoteGroceries, date: now, accountID: account.persistentModelID,
                needsUserInput: ["subcategory"]
            ),
        ]
        messages = [
            ChatMessage(role: .user, text: L10n.UITestDemo.Chat.draftMessage, timestamp: now),
            ChatMessage(
                role: .assistant, text: L10n.Chat.Draft.confirmRegisterPlural, timestamp: now,
                attachments: [.drafts(drafts)]
            ),
        ]
    }

    /// `-uitest-chat-reply <perfil>`: la respuesta a lo que el usuario acaba de enviar, sin red. Espera un momento con
    /// el indicador de «pensando» a la vista y contesta por el mismo camino que una respuesta real (mensaje con sus
    /// borradores, turno del día y sesión guardada), así que la card y su «Guardar» son los de producción. Un perfil
    /// que no existe, o sin cuenta en la semilla, acaba como cualquier fallo: aviso genérico y el texto de vuelta en la
    /// caja.
    private func answerForUITest(profile: String, question: String, context ctx: ModelContext) async {
        do {
            try await Task.sleep(for: .milliseconds(1200))
        } catch {
            print("ChatAssistantViewModel: answerForUITest sleep cancelled: \(error)")
            return
        }
        guard let drafts = uiTestReplyDrafts(profile: profile, ctx) else {
            print("ChatAssistantViewModel: -uitest-chat-reply sin respuesta para el perfil «\(profile)»")
            handleError(.parseFailed)
            return
        }
        let text = drafts.count == 1 ? L10n.Chat.Draft.confirmRegisterSingular : L10n.Chat.Draft.confirmRegisterPlural
        let assistantMessage = ChatMessage(
            role: .assistant, text: text, timestamp: Date.now, attachments: [.drafts(drafts)]
        )
        messages.append(assistantMessage)
        allTurns.append(QAPair(
            question: question,
            response: text,
            timestamp: Date.now,
            messageID: assistantMessage.id,
            attachments: [.drafts(drafts)]
        ))
        persistSession()
    }

    /// Los borradores de cada perfil de `-uitest-chat-reply`, resueltos contra la semilla. `pizza`: un gasto en la cuenta
    /// principal de la divisa preferida (con `ficha-mx-vida`, «Cuenta principal» en MXN), en Restaurantes y con fecha
    /// de hoy, por el importe de la ficha en esa divisa (`DevSeedFicha.Cifras.pizza`: 28 dólares, 90 reales, 280 pesos).
    private func uiTestReplyDrafts(profile: String, _ ctx: ModelContext) -> [ChatTransactionDraft]? {
        guard profile == "pizza" else { return nil }
        let accounts: [Account]
        let subcategories: [Subcategory]
        do {
            accounts = try ctx.fetch(FetchDescriptor<Account>(predicate: #Predicate { !$0.isArchived }))
            subcategories = try ctx.fetch(FetchDescriptor<Subcategory>(predicate: #Predicate { $0.isVisible == true }))
        } catch {
            print("ChatAssistantViewModel: uiTestReplyDrafts fetch failed: \(error)")
            return nil
        }
        let preferred = CurrencyDefaults.currentPreferred
        let inPreferred = accounts.filter { $0.currencyCode == preferred }
        guard let account = inPreferred.first(where: { $0.name == L10n.DevSeed.accountMain })
            ?? inPreferred.first
            ?? accounts.first
        else { return nil }
        let expenseSubs = subcategories.filter { !$0.safeCategory.isIncome }
        let restaurants = expenseSubs.first(where: { $0.name == L10n.Subcategory.restaurants })
            ?? expenseSubs.first(where: { $0.name.localizedCaseInsensitiveContains("restaurant") })
            ?? expenseSubs.first(where: { $0.safeCategory.name == L10n.Category.food })
        return [
            ChatTransactionDraft(
                amount: Decimal(DevSeedFicha.cifras(forMainCurrency: account.currencyCode).pizza),
                currencyCode: account.currencyCode,
                isExpense: true, note: L10n.UITestDemo.Chat.pizzaNote,
                date: Date.now, accountID: account.persistentModelID, subcategoryID: restaurants?.persistentModelID
            ),
        ]
    }

    /// `-uitest-chat-suggestions`: las tres sugerencias del chat vacío, fijas y en el idioma de la app.
    private static var uiTestSuggestions: [ChatSuggestion] {
        [
            ChatSuggestion(text: L10n.UITestDemo.Chat.suggestionSplit, icon: "chart.pie", type: .biggestCategory),
            ChatSuggestion(text: L10n.UITestDemo.Chat.suggestionMonth, icon: "cart", type: .topMerchant),
            ChatSuggestion(text: L10n.UITestDemo.Chat.suggestionBudget, icon: "dollarsign.circle", type: .activeBudget),
        ]
    }
    #endif

    // MARK: - Setup

    /// Las preferencias de la app, que inyecta la hoja del chat (molde de `PanelViewModel.setAppPreferences`). El
    /// saldo total que ve Yala IA sigue «Grupos en el total» del Panel; sin preferencias, su default (`true`), como
    /// el Panel.
    private weak var appPreferences: AppPreferences?

    func setAppPreferences(_ prefs: AppPreferences) {
        appPreferences = prefs
    }

    /// El ajuste «Grupos en el total» con el que se pide la respuesta, leído en el momento de preguntar.
    var includeGroupsInTotal: Bool {
        appPreferences?.includeGroupsInPanelTotal ?? true
    }

    func setContext(_ ctx: ModelContext, autoLoadSuggestions: Bool = true) {
        modelContext = ctx
        loadPersistedSession()
        #if DEBUG
        if UITestHooks.chatDraft && messages.isEmpty {
            seedDraftConversationForUITest(ctx)
        }
        #endif
        // Restaurar signal persistido si NTV guardó mientras el chat estaba cerrado
        // (o la app fue matada entre NTV-save y reapertura).
        SessionState.shared.restoreChatDraftSavedSignalIfNeeded()
        consumePersistedDraftSavedSignal()
        // Cargamos sugerencias SIEMPRE — el botón [+ Temas] funciona aún con conversación previa.
        // Si están en cache del día, no llama LLM.
        // `autoLoadSuggestions: false` se usa en tests para evitar Tasks en background
        // que sobreviven al test y crashean en cleanup.
        if autoLoadSuggestions {
            Task { await loadSuggestions() }
        }
    }

    /// Lee el signal persistido (si existe), marca el card y limpia.
    /// Defensivo: corre tanto en setContext como vía .onChange en ChatSheetView.
    private func consumePersistedDraftSavedSignal() {
        guard let signal = SessionState.shared.chatDraftSavedSignal else { return }
        markDraftSaved(messageID: signal.messageID, draftID: signal.draftID, transactionID: signal.transactionID)
        SessionState.shared.chatDraftSavedSignal = nil
    }

    // MARK: - Suggestions (LLM-only — sin fallback rule-based)

    /// Carga sugerencias para el empty state. Si el LLM falla, expone el error
    /// vía `suggestionsFailed` para que la View muestre estado de no disponible.
    /// La View se encarga de deshabilitar funciones y ofrecer "Reintentar".
    func loadSuggestions() async {
        #if DEBUG
        if UITestHooks.chatSuggestions {
            suggestionsFailed = false
            suggestions = Self.uiTestSuggestions
            return
        }
        #endif
        guard let context = modelContext else { return }

        suggestionsLoading = true
        suggestionsFailed = false
        defer { suggestionsLoading = false }

        // Dos reintentos cortos antes de «no está disponible»: un primer fallo suelto apagaba el chat (lote L29).
        let llmResults = await ChatAvailabilityLogic.suggestionsWithRetries(isConnected: { isConnected() }) {
            await ChatSuggestionsLLMService.shared.fetchOrGenerate(modelContext: context)
        }

        if llmResults.isEmpty {
            suggestionsFailed = true
            suggestions = []
        } else {
            suggestions = llmResults
        }
    }

    /// La red cambió con el chat abierto. Al volver, se reactiva solo: pide las sugerencias que falten y retira el
    /// aviso de «sin conexión» de un envío anterior.
    func connectivityChanged(isConnected: Bool) async {
        guard isConnected else { return }
        if errorMessage == L10n.Chat.errorOffline { errorMessage = nil }
        guard ChatAvailabilityLogic.reloadsSuggestionsOnReconnect(
            isConnected: isConnected, hasSuggestions: !suggestions.isEmpty) else { return }
        await loadSuggestions()
    }

    // MARK: - Send Question

    /// Envía un texto al pipeline. Si `forceIntent` está presente, el classifier se salta
    /// y el service usa directamente ese intent (usado por quick-reply chips de ambiguous
    /// para no reclasificar el mismo texto retórico).
    func sendQuestion(_ text: String, forceIntent: ChatIntent? = nil) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let context = modelContext else { return }
        guard !isLoading else { return }

        // Un pedido de guiado se entiende en el teléfono y no manda nada al servidor: no pide el permiso del camino
        // ampliado (medido en el iPhone 14 el 16-nov: «quiero un presupuesto…» sacaba ese permiso antes de la tarjeta).
        let asksForAGuidedFlow = forceIntent == nil && ChatIntentClassifierService.guidedFlow(for: trimmed) != nil

        // N1 antes de la primera pregunta con el camino ampliado (decisión 1A). La respuesta se guarda en el teléfono,
        // así que sale una sola vez; sin aceptarla, la ruta es la de siempre.
        if !asksForAGuidedFlow, YalaIAChatRouteLogic.needsCloudExploreConsentPrompt(
            available: cloudExploreAvailable(),
            consent: YalaIACloudExploreConsentStore.read(defaults)
        ) {
            questionAwaitingCloudExploreConsent = (trimmed, forceIntent)
            inputText = ""
            showsCloudExploreConsent = true
            return
        }

        errorMessage = nil
        isLoading = true
        inputText = ""

        // Add user message
        let userMessage = ChatMessage(role: .user, text: trimmed, timestamp: Date.now)
        messages.append(userMessage)

        // Un pedido de crear algo que Yala IA sabe guiar abre su tarjeta, sin pasar por el servidor. La prueba de
        // cortesía (intención forzada) apunta siempre.
        if forceIntent == nil, startGuidedFlowIfAsked(trimmed, context: context) {
            isLoading = false
            return
        }

        #if DEBUG
        if let profile = UITestHooks.chatReply {
            await answerForUITest(profile: profile, question: trimmed, context: context)
            isLoading = false
            return
        }
        #endif

        do {
            let currencyCode = CurrencyDefaults.currentPreferred
            let response = try await service.processQuestion(
                question: trimmed,
                turns: allTurns,
                modelContext: context,
                currencyCode: currencyCode,
                converter: CurrencyConverter.shared,
                includeGroupsInTotal: includeGroupsInTotal,
                forceIntent: forceIntent
            )

            let assistantMessage = ChatMessage(
                role: .assistant,
                text: response.text,
                timestamp: Date.now,
                attachments: response.attachments
            )
            messages.append(assistantMessage)

            // Append turn al historial completo del día. Hard trim defensivo a maxTurns.
            // `messageID` permite a replaceDraft localizar el turno sin matchear texto
            // (frágil con multi-tx donde varios turns tienen el mismo response prefix).
            allTurns.append(QAPair(
                question: trimmed,
                response: response.text,
                timestamp: Date.now,
                messageID: assistantMessage.id,
                attachments: response.attachments
            ))
            if allTurns.count > Self.maxTurns {
                allTurns.removeFirst(allTurns.count - Self.maxTurns)
            }

            // Autosave defensivo: persiste la sesión tras cada respuesta exitosa
            persistSession()
        } catch let error as ChatAssistantError {
            handleError(error)
        } catch {
            handleError(.networkError(error))
        }

        isLoading = false
    }

    func sendSuggestion(_ suggestion: ChatSuggestion) async {
        await sendQuestion(suggestion.text)
    }

    // MARK: - Error Handling

    private func handleError(_ rawError: ChatAssistantError) {
        // Mapea errores de cuota del gateway (429) que llegan envueltos como .networkError
        // al error tipado correcto (límite diario / ráfaga). Aditivo: el resto queda igual.
        let error = ProxyErrorMapper.remap(rawError)
        switch error {
        case .timeout:
            errorMessage = L10n.Chat.errorTimeout
        case .offline:
            errorMessage = L10n.Chat.errorOffline
        case .dailyLimitReached:
            errorMessage = L10n.Chat.dailyLimitReached
        case .questionTooLong:
            errorMessage = L10n.Chat.questionTooLong
        case .rateLimited:
            errorMessage = nil // silent, just wait
        case .toolExecutionFailed:
            errorMessage = L10n.Chat.errorNoData
        default:
            errorMessage = L10n.Chat.errorGeneric
        }

        // Remove the user message if we got an error (so they can retry)
        if let last = messages.last, last.role == .user {
            inputText = last.text
            messages.removeLast()
        }
    }

    // MARK: - Context Hint (one-time, after first response)

    private var contextHintDismissed: Bool

    var showContextHint: Bool {
        !contextHintDismissed && messages.contains(where: { $0.role == .assistant })
    }

    func dismissContextHint() {
        contextHintDismissed = true
        defaults.set(true, forKey: "hasSeenChatContextHint")
    }

    // MARK: - Limits

    var questionsRemaining: Int {
        max(0, ChatAssistantService.dailyLimit - service.questionsToday)
    }

    var showQuestionCounter: Bool {
        service.questionsToday >= ChatAssistantService.dailyLimit - 10
    }

    var canAskMore: Bool {
        service.questionsToday < ChatAssistantService.dailyLimit
    }

    // MARK: - Persistence (day-calendar via UserDefaults)

    /// Persiste la sesión actual en `UserDefaults` bajo `chat_session_<today>`.
    /// Llamado desde `onDisappear` y como autosave defensivo tras cada respuesta exitosa.
    func persistSession() {
        let key = Self.sessionKey(for: Date.now)

        guard !messages.isEmpty else {
            defaults.removeObject(forKey: key)
            return
        }

        let blob = ChatPersistedSession(messages: messages, allTurns: allTurns)
        do {
            let data = try JSONEncoder().encode(blob)
            defaults.set(data, forKey: key)
        } catch {
            #if DEBUG
            print("ChatAssistantViewModel: persistSession failed: \(error)")
            #endif
        }
    }

    /// Hidrata sesión del día actual si existe; limpia claves de días anteriores.
    private func loadPersistedSession() {
        let todayKey = Self.sessionKey(for: Date.now)

        // Cleanup: borra todas las claves chat_session_* que NO sean del día actual
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix(Self.sessionKeyPrefix) && key != todayKey {
            defaults.removeObject(forKey: key)
        }

        guard let data = defaults.data(forKey: todayKey) else { return }

        do {
            let blob = try JSONDecoder().decode(ChatPersistedSession.self, from: data)
            messages = blob.messages

            // Si el blob legacy guardó messages pero no allTurns, reconstruimos los turnos
            // pareando user→assistant consecutivos. Sin esto, el LLM perdería el contexto
            // y el botón "Reiniciar contexto" no aparecería.
            //
            // Refactor context-rich: strippeamos `toolResultJSON` de los turnos rehidratados.
            // Bajo el nuevo pipeline el LLM no consume tool data inter-turno (cada turno trae
            // contexto fresh). Mantener payloads viejos solo gasta tokens.
            if blob.allTurns.isEmpty && !messages.isEmpty {
                allTurns = Self.reconstructTurns(from: messages)
            } else {
                allTurns = blob.allTurns.map { Self.stripToolPayload($0) }
            }

        } catch {
            #if DEBUG
            print("ChatAssistantViewModel: loadPersistedSession decode failed: \(error)")
            #endif
            defaults.removeObject(forKey: todayKey)
        }
    }

    /// Limpia el `toolResultJSON` de un QAPair rehidratado (siempre nil tras el refactor
    /// context-rich). Conserva todos los demás campos.
    static func stripToolPayload(_ pair: QAPair) -> QAPair {
        QAPair(
            question: pair.question,
            toolName: nil,
            toolResultJSON: nil,
            response: pair.response,
            timestamp: pair.timestamp,
            messageID: pair.messageID,
            attachments: pair.attachments
        )
    }

    /// Reconstruye `[QAPair]` a partir de `messages` pareando user→assistant consecutivos.
    /// Usado para hidratar contexto del LLM desde blobs legacy que solo guardaban `messages`.
    /// Mensajes huérfanos (sin par) se descartan.
    static func reconstructTurns(from messages: [ChatMessage]) -> [QAPair] {
        var turns: [QAPair] = []
        var i = 0
        while i < messages.count - 1 {
            let m1 = messages[i]
            let m2 = messages[i + 1]
            if m1.role == .user && m2.role == .assistant {
                turns.append(QAPair(
                    question: m1.text,
                    toolName: nil,
                    toolResultJSON: nil,
                    response: m2.text,
                    timestamp: m2.timestamp,
                    messageID: m2.id,
                    attachments: m2.attachments
                ))
                i += 2
            } else {
                i += 1
            }
        }
        return turns
    }

    /// Borra la sesión del día actual de UserDefaults.
    func clearPersistedSession() {
        defaults.removeObject(forKey: Self.sessionKey(for: Date.now))
    }

    // MARK: - Voice Input (Whisper)

    /// Inicia grabación de audio. Errores tipados → `errorMessage`.
    func startVoiceInput() async {
        errorMessage = nil
        do {
            try await AudioRecorderService.shared.startRecording()
            isRecording = true
        } catch RecordingError.microphonePermissionDenied,
                RecordingError.microphonePermissionRestricted {
            errorMessage = L10n.Chat.errorMicPermission
        } catch {
            errorMessage = L10n.Chat.errorTranscription
            #if DEBUG
            print("ChatAssistantViewModel: startVoiceInput failed: \(error)")
            #endif
        }
    }

    /// Detiene grabación, transcribe con Whisper, inserta el texto en `inputText` (no envía).
    /// Si ya hay texto tipeado, hace append con espacio (preserva lo escrito por el user).
    func stopVoiceInput() async {
        guard isRecording else { return }
        lastRecordingDuration = AudioRecorderService.shared.recordingDuration
        isRecording = false
        isTranscribing = true
        defer { isTranscribing = false }

        do {
            let audioData = try await AudioRecorderService.shared.stopRecording()
            let result = try await VoiceTranscriptionService.shared.transcribe(
                audioData: audioData,
                language: .system
            )
            let transcribed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)

            // Whisper alucina con frases de relleno (créditos de subtítulos, "Thanks for
            // watching", música) cuando el audio está vacío o sólo es silencio. Filtramos.
            guard !transcribed.isEmpty, !Self.isWhisperHallucination(transcribed) else {
                errorMessage = L10n.Chat.noVoiceDetected
                return
            }

            if inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                inputText = transcribed
            } else {
                inputText = inputText + " " + transcribed
            }
        } catch RecordingError.recordingTooShort {
            errorMessage = L10n.Chat.noVoiceDetected
        } catch {
            errorMessage = L10n.Chat.errorTranscription
            #if DEBUG
            print("ChatAssistantViewModel: stopVoiceInput failed: \(error)")
            #endif
        }
    }

    /// Detecta transcripciones alucinadas comunes de Whisper sobre audio vacío/silencioso.
    /// Lista basada en outputs reportados de whisper-1 en silencio: créditos de subtítulos
    /// (Amara.org, etc.), "Thanks for watching", música.
    private static func isWhisperHallucination(_ text: String) -> Bool {
        let normalized = text.lowercased()
        let patterns = [
            "amara.org",
            "subtítulos realizados por",
            "subtítulos por",
            "subtitles by",
            "subtitulado por",
            "thanks for watching",
            "thank you for watching",
            "gracias por ver",
            "ご視聴ありがとうございました",
            "[música]",
            "[music]",
            "[silence]"
        ]
        return patterns.contains { normalized.contains($0) }
    }

    func cancelVoiceInput() {
        AudioRecorderService.shared.cancelRecording()
        isRecording = false
        isTranscribing = false
    }

    // MARK: - Reset

    func reset() {
        messages = []
        allTurns = []
        errorMessage = nil
        inputText = ""
        isLoading = false
        clearPersistedSession()
        Task { await loadSuggestions() }
    }

    /// «Nueva conversación» (UX 2.2 · L14-7, opción C): borra el hilo y lo que la IA recuerda del día, sin preguntar.
    /// Devuelve lo borrado para el «Deshacer» del aviso; `nil` si no había nada que borrar.
    @discardableResult
    func resetConversationContext() -> ChatConversationSnapshot? {
        let snapshot = messages.isEmpty ? nil : ChatConversationSnapshot(messages: messages, allTurns: allTurns)
        messages = []
        allTurns = []
        errorMessage = nil
        clearPersistedSession()
        return snapshot
    }

    /// «Deshacer» del aviso «Conversación borrada»: devuelve el hilo tal como estaba y lo vuelve a guardar. Si desde el
    /// borrado ya se empezó otra conversación —también una pregunta en vuelo o esperando el permiso de la nube, que aún
    /// no está en el hilo—, no hace nada: mezclar las dos daría un hilo que nadie escribió.
    @discardableResult
    func restoreConversation(_ snapshot: ChatConversationSnapshot) -> Bool {
        guard messages.isEmpty, allTurns.isEmpty, !isLoading, questionAwaitingCloudExploreConsent == nil else {
            return false
        }
        messages = snapshot.messages
        allTurns = snapshot.allTurns
        persistSession()
        return true
    }

    // MARK: - Guardar los N (UX 2.2 · L14-9)

    /// Los registros de un mensaje que «Guardar los N» guardaría: pendientes y con todo lo que `saveDraft` exige.
    func draftsReadyToSave(messageID: UUID) -> [ChatTransactionDraft] {
        guard let message = messages.first(where: { $0.id == messageID }) else { return [] }
        return (message.attachments ?? []).flatMap { attachment -> [ChatTransactionDraft] in
            guard case .drafts(let drafts) = attachment else { return [] }
            return drafts.filter { $0.status == .pending && $0.isReadyToSave }
        }
    }

    /// Guarda uno tras otro, por el mismo camino que el «Guardar» de cada tarjeta. `saveDraft` marca `.saving` antes de
    /// su primer `await`, así que un segundo toque mientras corre salta los que ya están en vuelo y no duplica nada.
    func saveAllReadyDrafts(messageID: UUID) async {
        let ready = draftsReadyToSave(messageID: messageID)
        for draft in ready {
            await saveDraft(messageID: messageID, draftID: draft.id, vibrates: false)
        }
        // Un toque, una vibración: con cinco listos vibraba cinco veces seguidas (card pjum).
        if ready.contains(where: { locateDraft(messageID: messageID, draftID: $0.id)?.draft.status == .saved }) {
            DS.Haptic.success()
        }
    }

    // MARK: - Draft Lifecycle (chat → register)

    /// Save de un draft → crea TransactionItem real, mark `.saved`, persistSession.
    /// Es bloqueante visualmente: durante `.saving` el card debe deshabilitar Save/Edit.
    /// Permite retry desde `.failed` (resetea a `.saving`).
    /// `vibrates`: el éxito vibra aquí salvo que lo guarde «Guardar los N», que vibra una vez al final.
    func saveDraft(messageID: UUID, draftID: UUID, vibrates: Bool = true) async {
        guard let context = modelContext else { return }
        guard let location = locateDraft(messageID: messageID, draftID: draftID) else { return }
        var draft = location.draft

        guard draft.status == .pending || draft.status == .failed else { return }

        // Validaciones mínimas previas a Save (defensivas — la UI bloquea Save
        // cuando faltan campos, pero paths no-UI podrían intentarlo).
        guard let amount = draft.amount,
              draft.accountID != nil,
              draft.subcategoryID != nil
        else { return }
        let dbl = NSDecimalNumber(decimal: amount).doubleValue
        guard dbl.isFinite, dbl > 0, dbl < 1_000_000 else {
            errorMessage = L10n.Chat.Draft.saveFailedAmount
            draft.status = .failed
            replaceDraft(draft, at: location)
            return
        }

        // Resetea status si venía de .failed para que retry pase la guard.
        draft.status = .saving
        replaceDraft(draft, at: location)

        let accountID = draft.accountID!
        let subcategoryID = draft.subcategoryID!

        guard let account = context.model(for: accountID) as? Account else {
            #if DEBUG
            print("ChatAssistantViewModel.saveDraft: account not found for ID \(accountID)")
            #endif
            errorMessage = L10n.Chat.Draft.saveFailedAccount
            draft.status = .failed
            replaceDraft(draft, at: location)
            return
        }
        guard let subcategory = context.model(for: subcategoryID) as? Subcategory else {
            #if DEBUG
            print("ChatAssistantViewModel.saveDraft: subcategory not found for ID \(subcategoryID)")
            #endif
            errorMessage = L10n.Chat.Draft.saveFailedSubcategory
            draft.status = .failed
            replaceDraft(draft, at: location)
            return
        }

        let tags: [Tag] = draft.tagIDs.compactMap { context.model(for: $0) as? Tag }

        // Convertir Decimal → Double para TransactionItem (el modelo usa Double), ya FIRMADO.
        //
        // El signo sale de `draft.isExpense` —el mismo campo que ya decide el tipo al abrir el
        // formulario (`editDraft`) y filtra las subcategorías por naturaleza— y no de una heurística
        // nueva. Es lo que hacen las demás rutas de creación: `NewTransactionViewModel` guarda
        // `transactionType.isNegative ? -amount : amount`, y el bridge del Inbox deduce al revés
        // (`isExpense: amount < 0`), así que la magnitud sin firmar era la excepción.
        //
        // Hasta el 2026-09-08 esta ruta persistía la magnitud en crudo, y el daño NO era solo del
        // saldo. `LiveBalanceCalculator` acumula `Decimal(tx.amount)` sin mirar la categoría, así que
        // el saldo subía con cada gasto; pero los totales de Registros y Estadísticas eligen el
        // bucket por categoría y **acumulan con signo** (`expense -= amount` en `RecordsViewModel`,
        // `.reduce { $0 - … }` en `StatisticsViewModel`), de modo que ese mismo gasto RESTABA del
        // total de gastos — entraba como el reembolso que describe `TransactionClassificationLogic`:
        // «un monto de signo contrario a su categoría … REDUCE el bucket». Lo único que sí salía bien
        // era el RENDER de la fila y del detalle, donde el tipo se decide solo por categoría. De ahí
        // que el bug pareciera cosa del saldo llevando ocho superficies por delante.
        //
        // `dbl` es la magnitud que la guard de arriba ya validó (`isFinite`, `> 0`); se reusa en vez
        // de recalcularla para que esa garantía viaje en el código y no en la prosa. Y la guard es lo
        // ÚNICO que impide un doble signo: del parseo SÍ puede llegar un monto negativo —`DraftBuilder`
        // copia `parsed.amount` en crudo, a diferencia de `SiriDraftService`, que normaliza con
        // `abs()`— solo que aquí se rechaza a `.failed` en vez de llegar hasta esta línea.
        let amountDouble = draft.isExpense ? -dbl : dbl
        let preferredCurrency = CurrencyDefaults.currentPreferred
        // La divisa la pone la CUENTA, no el dictado. Hasta el 2026-09-08 esta ruta estampaba
        // `draft.currencyCode`, así que dictar «50 dólares» sin tener cuenta en dólares y elegir
        // la de soles dejaba una transacción USD dentro de una cuenta PEN. `LiveBalanceCalculator`
        // agrupa por `tx.currencyCode` y convierte cada grupo con la tasa de HOY, de modo que esa
        // cuenta enseñaba un saldo que no cuadraba y que además se movía solo al moverse el cambio.
        //
        // Es la regla que el formulario YA aplica a este mismo borrador
        // (`NewTransactionViewModel.prefill(fromChatDraft:)`): la incoherencia era que en la misma
        // tarjeta «Editar» y «Guardar» hacían lo contrario. Detalle en `effectiveCurrencyCode`.
        let effectiveCurrency = draft.effectiveCurrencyCode(account: account)
        // `on: draft.date` y no la tasa de HOY. La transacción se estampa con `draft.date`, que el
        // parseo resuelve como `parsed.date ?? Date.now`: el usuario puede dictar «un café ayer» y
        // esta ruta convertía ese gasto a la tasa de hoy. Las otras seis rutas de creación convierten
        // en la fecha que persisten, y sobre todo **el reparador también**
        // (`TransactionItem.recalculatePreferredCurrency` usa `on: date`) — así que el número que se
        // guardaba aquí no era reproducible por el proceso que existe para repararlo: al pasar por él
        // habría cambiado. Y con la fila de hoy completa, la calidad salía `.exact` y lo sellaba
        // como definitivo: una tasa de otra fecha, marcada como la buena.
        let outcome = CurrencyConverter.shared.convertChecked(
            amount,
            from: effectiveCurrency,
            to: preferredCurrency,
            on: draft.date,
            context: context
        )
        // Se firma IGUAL que el nativo, y por eso se convierte la MAGNITUD y se firma después: así el
        // número que devuelve el converter se preserva exactamente y las dos columnas quedan
        // coherentes. Las cuatro viajan juntas en el grupo de coherencia `money`.
        //
        // Ojo con cómo se detecta que alguien firme solo una de las dos: NO por la tasa. Se deriva de
        // su cociente, pero se guarda con `abs()` unas líneas más abajo, así que saldría positiva y
        // plausible. El único centinela es el test que exige esta columna NEGATIVA para un gasto.
        let magnitudeInPreferred = NSDecimalNumber(decimal: outcome.amount).doubleValue
        let amountInPreferred = draft.isExpense ? -magnitudeInPreferred : magnitudeInPreferred

        // La tasa se DERIVA del resultado que ya está aquí al lado; no se planta. Hasta el
        // 2026-09-08 esta ruta pasaba `exchangeRate: 1.0` literal mientras el monto convertido de al
        // lado sí salía de una conversión real, así que el detalle de un gasto en otra divisa decía
        // «1,00». Mismo cociente y mismo umbral que las otras rutas de creación y que el reparador
        // (`TransactionItem.recalculatePreferredCurrency`): eso es lo que hace que el número guardado
        // sea reproducible por el proceso que existe para repararlo.
        //
        // El umbral está aquí por PARIDAD con el reparador y con las otras rutas, no por necesidad
        // aritmética — y la diferencia importa. Medido el 2026-09-08: la guard de arriba ya garantiza
        // `dbl.isFinite` y `dbl > 0`, así que la división no puede dar infinito ni NaN, y `0.000372 /
        // 0.00005` son 7,44, un número perfectamente sano. Lo que el umbral hace es reproducir el
        // mismo escalón que `TransactionItem.recalculatePreferredCurrency`, para que el reparador no
        // reescriba un número distinto al pasar por la fila.
        //
        // Y tiene un residuo CONOCIDO, no un descuido: la banda `0 < monto <= 0.0001` pasa la guard de
        // arriba (que pide `> 0`, no `> 0.0001`) y cae aquí, de modo que una conversión real acaba
        // escribiendo 1.0 otra vez — la forma exacta del bug que este bloque cierra, sobreviviendo en
        // una franja estrecha. Se deja así a propósito porque el reparador tiene el mismo umbral y
        // escribiría lo mismo: romper la paridad aquí haría que el número cambiara al repararse. El
        // umbral compartido es lo que hay que mover, y eso es
        // `fx-rate-derivation-threshold-reseals-one-to-one`, no este fichero.
        let effectiveRate: Double
        if abs(amountDouble) > 0.0001 {
            effectiveRate = amountInPreferred / amountDouble
        } else {
            effectiveRate = 1.0
        }

        let transaction = TransactionItem(
            date: draft.date,
            amount: amountDouble,
            currencyCode: effectiveCurrency,
            note: draft.note.isEmpty ? nil : draft.note,
            exchangeRate: abs(effectiveRate),
            amountInPreferredCurrency: amountInPreferred,
            preferredCurrencyCode: preferredCurrency,
            isExchangeRateProvisional: !outcome.quality.isExact
        )
        AltaDeMovimiento.insertar(
            transaction, cuenta: account, categoria: subcategory.safeCategory, subcategoria: subcategory,
            etiquetas: tags, en: context)

        // Inyectar context defensivamente — TransactionService es singleton y otras
        // vistas (NTV) usan `context.insert` directo, así que no podemos asumir que
        // setContext fue llamado. Sin esto: throws `noContext` ("No ModelContext available").
        TransactionService.shared.setContext(context)

        do {
            try TransactionService.shared.create(transaction)
            // Telemetría del usuario nuevo (card 4b7h): el primer gasto o ingreso propio, apuntado desde Yala IA.
            NewUserMetrics.created(.firstExpense)
            if vibrates { DS.Haptic.success() }
            draft.status = .saved
            draft.savedTransactionID = transaction.persistentModelID
            // La divisa que REALMENTE se estampó, congelada en el borrador. La tarjeta ya guardada
            // formatea con `draft.currencyCode`, así que sin esta línea seguiría enseñando un valor
            // derivado en vivo de la cuenta mientras la fila persistida tiene el suyo congelado: al
            // editar la divisa de esa cuenta —o al archivarla— la tarjeta se reetiquetaría sola y
            // diría algo distinto de lo que hay en Registros. Con la línea, lo que se ve es lo que
            // se guardó, y deja de depender de que nada cambie después.
            draft.currencyCode = effectiveCurrency
            replaceDraft(draft, at: location)
            persistSession()
        } catch {
            #if DEBUG
            print("ChatAssistantViewModel.saveDraft: TransactionService.create failed: \(error)")
            #endif
            // Mensaje genérico al user — no exponer detalles técnicos del error.
            errorMessage = L10n.Chat.Draft.saveFailedGeneric
            draft.status = .failed
            replaceDraft(draft, at: location)
        }
    }

    /// Edit de un draft → enqueue intent para abrir NewTransactionView prefilled
    /// y dismiss del ChatSheet (lo hace la View con `@Environment(\.dismiss)`).
    /// Trackea draft+message en `pendingChatDraftEditOrigin` para que cuando NTV
    /// persista la transacción, el VM pueda marcar el card como `.saved` con el ID.
    /// Si el user CANCELA NTV, no se marca: card queda en `.pending`.
    func editDraft(messageID: UUID, draftID: UUID) {
        guard let location = locateDraft(messageID: messageID, draftID: draftID) else { return }
        let draft = location.draft

        let prefill = ChatDraftPrefill(
            originMessageID: messageID,
            originDraftID: draftID,
            accountID: draft.accountID,
            subcategoryID: draft.subcategoryID,
            amount: draft.amount,
            currencyCode: draft.currencyCode,
            note: draft.note,
            date: draft.date,
            isExpense: draft.isExpense,
            tagIDs: draft.tagIDs
        )
        RouterEntryGate.shared.submit(.presentNewTransactionFromChatDraft(prefill))
    }

    /// La cuenta de la tarjeta de `account` en `dictatedCurrency` si `account` es la cabeza de una tarjeta con líneas
    /// (`AccountCardLogic.route`); si es una línea, una cuenta sin líneas o el fetch falla, `account` tal cual.
    ///
    /// `currentAccountID` es la cuenta que el borrador tenía antes de este cambio. Si el enrutado devuelve justo esa cuenta
    /// —una línea de esta tarjeta—, tocar la tarjeta es pedir la principal y se respeta tal cual (card y1z6): al elegir la
    /// línea, `draft.currencyCode` pasa a su divisa, y enrutar la tarjeta con ella devolvía la misma línea, así que el
    /// selector parecía no responder y no había forma de volver a la principal.
    static func cardAccount(
        for account: Account, dictatedCurrency: String, currentAccountID: PersistentIdentifier? = nil,
        in context: ModelContext
    ) -> Account {
        do {
            let all = try context.fetch(FetchDescriptor<Account>())
            let nodes = all.map { AccountLineNode($0) }
            let roles = AccountLineLogic.resolve(nodes)
            guard !(roles[account.shortcutID]?.isLine ?? false),
                  let route = AccountCardLogic.route(
                    chosenID: account.shortcutID, currencyCode: dictatedCurrency, nodes: nodes),
                  let target = all.first(where: { $0.shortcutID == route.accountID }) else { return account }
            if let currentAccountID, currentAccountID != account.persistentModelID,
               target.persistentModelID == currentAccountID {
                return account
            }
            return target
        } catch {
            #if DEBUG
            print("ChatAssistantViewModel: Error: fetch de cuentas para la tarjeta: \(error)")
            #endif
            return account
        }
    }

    /// Update inline de un campo del draft (ej. user cambia monto en TextField, o
    /// elige otra cuenta en el menu picker). Recalcula `needsUserInput`.
    /// Permite update también desde `.failed` (el user puede ajustar antes de retry).
    func updateDraft(
        messageID: UUID,
        draftID: UUID,
        amount: Decimal? = nil,
        accountID: PersistentIdentifier?? = nil,
        subcategoryID: PersistentIdentifier?? = nil,
        note: String? = nil,
        date: Date? = nil,
        tagIDs: [PersistentIdentifier]? = nil
    ) {
        guard let location = locateDraft(messageID: messageID, draftID: draftID) else { return }
        var draft = location.draft
        guard draft.status == .pending || draft.status == .failed else { return }

        // Si user edita después de un fallo, resetear a pending para permitir retry.
        if draft.status == .failed { draft.status = .pending }

        if let amount {
            // Validación: monto debe ser finito y > 0 (TransactionService.create no lo
            // valida y crearía una transacción negativa). Si no cumple, se ignora.
            let dbl = NSDecimalNumber(decimal: amount).doubleValue
            if dbl.isFinite && dbl > 0 && dbl < 1_000_000 {
                draft.amount = amount
            } else {
                draft.amount = nil
            }
        }
        // Double-optional permite distinguir "no cambies" (nil-outer) de "set a nil" (.some(nil)).
        if case .some(let value) = accountID {
            let previousAccountID = draft.accountID
            draft.accountID = value
            // La divisa VIAJA con la cuenta. `updateDraft` no acepta `currencyCode` y no debe: la
            // divisa no es un campo que el usuario edite aparte, es una consecuencia de la cuenta
            // (ver `ChatTransactionDraft.effectiveCurrencyCode`). Sincronizarla aquí es lo que
            // mantiene el borrador coherente CONSIGO MISMO, y eso importa más de lo que parece:
            // mientras el borrador lleve la divisa dictada, cada consumidor tiene que recalcular la
            // efectiva por su cuenta, y basta con que dos lo hagan con criterios distintos para que
            // reaparezca el bug. Pasó, y por eso está esta línea: la tarjeta resolvía la cuenta
            // contra su `@Query` (que filtra `!isArchived`) y `saveDraft` la resuelve con
            // `context.model(for:)` (que NO filtra), así que con una cuenta archivada entre medias
            // la tarjeta enseñaba la divisa dictada y el guardado estampaba la de la cuenta — el
            // usuario confirmaba «$ 50» y se guardaba «S/ 50».
            //
            // Se resuelve contra el contexto, igual que `saveDraft`, y a propósito: si el criterio
            // fuera otro volvería la asimetría por la puerta de al lado.
            if let id = value, let context = modelContext,
                let account = context.model(for: id) as? Account
            {
                // Tarjeta con varias divisas (entrega 3, decisión 6 de Jürgen): si se eligió la TARJETA, la divisa dictada
                // decide la línea, y el borrador apunta a esa cuenta concreta. Sin línea en esa divisa, la principal y su
                // divisa, como con cualquier cuenta. Una línea elegida a propósito se respeta.
                let target = Self.cardAccount(
                    for: account, dictatedCurrency: draft.currencyCode,
                    currentAccountID: previousAccountID, in: context)
                draft.accountID = target.persistentModelID
                draft.currencyCode = target.currencyCode
            }
        }
        if case .some(let value) = subcategoryID {
            // Validación: si la subcategoría no es nil, debe matchear el tipo del draft
            // (income subcat para ingreso, expense subcat para gasto). La UI ya lo filtra,
            // pero defensivo contra paths no-UI.
            var typeMatches = true
            if let id = value, let context = modelContext {
                do {
                    let allSubs = try context.fetch(FetchDescriptor<Subcategory>())
                    if let sub = allSubs.first(where: { $0.persistentModelID == id }) {
                        typeMatches = sub.safeCategory.isIncome == !draft.isExpense
                    }
                } catch {
                    #if DEBUG
                    print("ChatAssistantViewModel: fetch de subcategorías falló: \(error)")
                    #endif
                }
            }
            if typeMatches { draft.subcategoryID = value }
        }
        if let note { draft.note = note }
        if let date { draft.date = date }
        if let tagIDs { draft.tagIDs = tagIDs }

        draft.needsUserInput = DraftBuilder.computeNeedsUserInput(
            hasAmount: draft.amount != nil,
            hasAccount: draft.accountID != nil,
            hasSubcategory: draft.subcategoryID != nil
        )
        replaceDraft(draft, at: location)
        persistSession()
    }

    /// Marca un draft como `.saved` con el ID de la transacción real. Lo usa
    /// el flujo Edit → NewTransactionView cuando NTV crea la transacción —
    /// el card del chat refleja el resultado en lugar de quedarse en `.pending`.
    /// Si el user CANCELA NTV, este método no se llama y el card sigue en `.pending`.
    func markDraftSaved(messageID: UUID, draftID: UUID, transactionID: PersistentIdentifier) {
        guard let location = locateDraft(messageID: messageID, draftID: draftID) else { return }
        var draft = location.draft
        guard draft.status != .saved else { return }
        draft.status = .saved
        draft.savedTransactionID = transactionID
        replaceDraft(draft, at: location)
        persistSession()
    }

    /// Descarta un draft `.pending` o `.failed`. Marca status `.discarded` (NO
    /// remueve — el card persiste como historial visual, dimmed y no clickeable).
    /// Si el draft ya está `.saved`, no hace nada (no se puede descartar lo
    /// persistido — usar Records para eliminar).
    func discardDraft(messageID: UUID, draftID: UUID) {
        guard let location = locateDraft(messageID: messageID, draftID: draftID) else { return }
        var draft = location.draft
        guard draft.status != .saved && draft.status != .discarded else { return }
        draft.status = .discarded
        replaceDraft(draft, at: location)
        persistSession()
        // Descartar es el borrado del borrador, sin pregunta: el toque es la confirmación (card C8; mapa de `DS.Haptic`).
        DS.Haptic.warning()
    }

    /// Tap en quick-reply chip de ambiguous → reenvía el texto con `forceIntent`
    /// bypassando el classifier. NO añade un nuevo user message a la transcripción
    /// (ya existe el original), y reemplaza el bubble ambiguous por el resultado
    /// real (drafts o respuesta ask).
    func dismissAmbiguous(triggerText: String, forceIntent: ChatIntent) async {
        guard let context = modelContext, !isLoading else { return }

        // Encontrar y remover el bubble ambiguous (assistant) más reciente para
        // que no quede colgando junto al bubble de respuesta real.
        if let lastAmbiguousIdx = messages.lastIndex(where: { msg in
            guard msg.role == .assistant, let attachments = msg.attachments else { return false }
            return attachments.contains { if case .ambiguous = $0 { return true } else { return false } }
        }) {
            let removedID = messages[lastAmbiguousIdx].id
            messages.remove(at: lastAmbiguousIdx)
            allTurns.removeAll { $0.messageID == removedID }
        }

        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            let currencyCode = CurrencyDefaults.currentPreferred
            let response = try await service.processQuestion(
                question: triggerText,
                turns: allTurns,
                modelContext: context,
                currencyCode: currencyCode,
                converter: CurrencyConverter.shared,
                includeGroupsInTotal: includeGroupsInTotal,
                forceIntent: forceIntent
            )

            let assistantMessage = ChatMessage(
                role: .assistant,
                text: response.text,
                timestamp: Date.now,
                attachments: response.attachments
            )
            messages.append(assistantMessage)
            allTurns.append(QAPair(
                question: triggerText,
                response: response.text,
                timestamp: Date.now,
                messageID: assistantMessage.id,
                attachments: response.attachments
            ))
            if allTurns.count > Self.maxTurns {
                allTurns.removeFirst(allTurns.count - Self.maxTurns)
            }

            persistSession()
        } catch let error as ChatAssistantError {
            handleError(error)
        } catch {
            handleError(.networkError(error))
        }
    }

    // MARK: - Draft locator helpers

    private struct DraftLocation {
        let messageIndex: Int
        let attachmentIndex: Int
        let draftIndex: Int
        let draft: ChatTransactionDraft
    }

    private func locateDraft(messageID: UUID, draftID: UUID) -> DraftLocation? {
        guard let mIdx = messages.firstIndex(where: { $0.id == messageID }),
              let attachments = messages[mIdx].attachments
        else { return nil }

        for (aIdx, attachment) in attachments.enumerated() {
            if case .drafts(let drafts) = attachment,
               let dIdx = drafts.firstIndex(where: { $0.id == draftID }) {
                return DraftLocation(
                    messageIndex: mIdx,
                    attachmentIndex: aIdx,
                    draftIndex: dIdx,
                    draft: drafts[dIdx]
                )
            }
        }
        return nil
    }

    private func replaceDraft(_ updated: ChatTransactionDraft, at location: DraftLocation) {
        let messageID = messages[location.messageIndex].id
        var msg = messages[location.messageIndex]
        guard var attachments = msg.attachments else { return }
        if case .drafts(var drafts) = attachments[location.attachmentIndex] {
            drafts[location.draftIndex] = updated
            attachments[location.attachmentIndex] = .drafts(drafts)
            msg.attachments = attachments
            messages[location.messageIndex] = msg
        }

        // Update allTurns localizando por messageID (estable, no colisiona en multi-tx).
        // Fallback a matching por response text para QAPairs legacy sin messageID.
        let turnIdx = allTurns.firstIndex(where: { $0.messageID == messageID })
            ?? allTurns.lastIndex(where: { $0.messageID == nil && $0.response == messages[location.messageIndex].text })
        if let turnIdx {
            var turn = allTurns[turnIdx]
            if var turnAttachments = turn.attachments,
               case .drafts(var drafts) = turnAttachments[location.attachmentIndex] {
                drafts[location.draftIndex] = updated
                turnAttachments[location.attachmentIndex] = .drafts(drafts)
                turn.attachments = turnAttachments
                allTurns[turnIdx] = turn
            }
        }
    }

}

/// Lo que «Nueva conversación» borra, para poder deshacerlo.
// MARK: - Guiados (crear un presupuesto o un pago planificado desde el chat)

extension ChatAssistantViewModel {

    /// Si la frase pide un guiado, lo abre con lo que ya dice y devuelve `true`. El turno entra en el historial del día
    /// como cualquier respuesta, para que la conversación siga teniendo sentido para el modelo.
    func startGuidedFlowIfAsked(_ text: String, context: ModelContext) -> Bool {
        guard ChatIntentClassifierService.guidedFlow(for: text) != nil || Self.mayNameGroupPeople(text, context: context)
        else { return false }
        let catalog = ChatGuidedDataSource.catalog(context: context, mainCurrency: CurrencyDefaults.currentPreferred)
        guard let detected = ChatGuidedIntentDetector.detect(text, catalog: catalog) else { return false }
        openGuidedFlow(detected, question: text, catalog: catalog, context: context)
        return true
    }

    /// Abre el guiado de lo detectado (o del atajo tocado), con las puertas de siempre: el tope de cuentas del plan y la
    /// cuenta de Yala de Grupos se dicen en una frase en vez de abrir la tarjeta.
    private func openGuidedFlow(_ detected: ChatGuidedDetection, question text: String, catalog: ChatGuidedCatalog,
                                context: ModelContext) {
        // Con el plan gratis lleno de cuentas no se abre la tarjeta: se dice antes de preguntar nada.
        if detected.kind == .account, !Self.canCreateAnotherAccount(context) {
            appendAssistantTurn(question: text, reply: L10n.IAGuiados.accountLimitReached, attachments: [])
            return
        }
        // Grupos: sin la cuenta de Yala (crear) o sin un grupo donde anotar (deuda, gasto), se dice en una frase.
        if let block = ChatGuidedDataSource.groupBlock(detected.kind, groups: catalog.groups, route: Self.groupRoute()) {
            appendAssistantTurn(question: text, reply: Self.groupBlockReply(block), attachments: [])
            return
        }
        var detection = ChatGuidedDataSource.prepareStart(detected, context: context)
        if [.group, .groupOpeningBalance, .groupExpense].contains(detection.kind) {
            detection = ChatGuidedDataSource.prepareGroupStart(
                detection, catalog: catalog, profileName: UserDefaults.standard.string(forKey: "userName"))
        }
        if detection.kind == .groupExpense {
            detection.answers = Self.withExpenseAccountRequirement(detection.answers, context: context)
        }
        let state = ChatGuidedEngine.start(detection.kind, answers: detection.answers, prefilled: detection.prefilled)
        appendAssistantTurn(question: text, reply: Self.guidedIntro(detection.kind), attachments: [.guided(state)])
    }

    /// Lo que dice Yala IA al abrir cada guiado.
    static func guidedIntro(_ kind: ChatGuidedKind) -> String {
        switch kind {
        case .budget: L10n.IAGuiados.budgetIntro
        case .scheduledPayment: L10n.IAGuiados.paymentIntro
        case .account: L10n.IAGuiados.accountIntro
        case .category: L10n.IAGuiados.categoryIntro
        case .favorite: L10n.IAGuiados.favoriteIntro
        case .group: L10n.IAGuiados.groupIntro
        case .groupOpeningBalance: L10n.IAGuiados.debtIntro
        case .groupExpense: L10n.IAGuiados.expenseIntro
        }
    }

    /// Un gasto de grupo dicho solo con los nombres de las personas («pagué 120 de la cena con Ana y Luis»): con una
    /// cifra y algún grupo, se miran tus grupos. Sin cifra o sin grupos no se lee nada más.
    static func mayNameGroupPeople(_ text: String, context: ModelContext) -> Bool {
        guard text.rangeOfCharacter(from: .decimalDigits) != nil,
              ChatGuidedDataSource.countVisibleGroups(context) > 0 else { return false }
        var catalog = ChatGuidedCatalog(mainCurrency: CurrencyDefaults.currentPreferred)
        catalog.groups = ChatGuidedDataSource.groupOptions(context)
        return ChatGuidedIntentDetector.groupExpenseByPeople(text, catalog: catalog)
    }

    /// Por dónde se crearía un grupo ahora mismo (cuenta de Yala, permiso de Grupos, canal).
    static func groupRoute() -> GroupCreateRoutingLogic.Route {
        GroupCreateRoutingLogic.route(
            flagOn: CloudSyncFlags.groupsBackendEnabled,
            hasSession: CloudAuthService.shared.hasSession,
            consentAccepted: GroupsConsentState.isAccepted
        )
    }

    static func groupBlockReply(_ block: ChatGuidedGroupBlock) -> String {
        switch block {
        case .needsGroupsAccount: L10n.IAGuiados.groupNeedsAccount
        case .channelOff: L10n.Welcome.Groups.channelOffBody
        case .noGroupForExpense: L10n.IAGuiados.expenseNoGroup
        case .noGroupForOpeningBalance: L10n.IAGuiados.debtNoGroup
        }
    }

    /// ¿Cabe otra cuenta en el plan? Sin poder contarlas, no: el creador tampoco crearía.
    static func canCreateAnotherAccount(_ context: ModelContext) -> Bool {
        guard let count = ChatGuidedDataSource.billableAccountCount(context) else { return false }
        return FeatureGateService.shared.canCreate(.accounts, currentCount: count)
    }

    /// Una opción de «Quiero crear algo» del inicio (o un atajo del saludo de antes): abre el guiado sin pasar por la
    /// frase ni por el servidor, con las mismas puertas que la frase (tope de cuentas, cuenta de Yala de Grupos). El
    /// pedido sale en el hilo como si la persona lo hubiera escrito; sin `question`, el de presupuesto o pago de siempre.
    func startGuidedFlow(_ kind: ChatGuidedKind, question asked: String? = nil) {
        guard let context = modelContext, !isLoading else { return }
        let question = asked
            ?? (kind == .budget ? L10n.IAGuiados.shortcutBudgetMessage : L10n.IAGuiados.shortcutPaymentMessage)
        messages.append(ChatMessage(role: .user, text: question, timestamp: Date.now))
        let catalog = ChatGuidedDataSource.catalog(context: context, mainCurrency: CurrencyDefaults.currentPreferred)
        var answers = ChatGuidedAnswers()
        if kind == .budget, Set(catalog.accountCurrencies + [catalog.mainCurrency]).count <= 1 {
            answers.currencyCode = catalog.mainCurrency
        }
        openGuidedFlow(ChatGuidedDetection(kind: kind, answers: answers, prefilled: []), question: question,
                       catalog: catalog, context: context)
    }

    /// Un botón del inicio de Yala IA (encargo del 17-nov): el mensaje de la persona y la respuesta de Yala entran al
    /// hilo y al historial del día sin llamar a la IA ni gastar el cupo. Devuelve el id de la respuesta, del que cuelgan
    /// las opciones que la vista pinta debajo; `nil` con una pregunta en vuelo.
    @discardableResult
    func appendLocalExchange(userText: String, reply: String) -> UUID? {
        guard !isLoading else { return nil }
        messages.append(ChatMessage(role: .user, text: userText, timestamp: Date.now))
        appendAssistantTurn(question: userText, reply: reply, attachments: [])
        return messages.last?.id
    }

    /// El guiado de un mensaje, si lo tiene.
    func guidedState(messageID: UUID) -> ChatGuidedFlowState? {
        guard let message = messages.first(where: { $0.id == messageID }) else { return nil }
        for attachment in message.attachments ?? [] {
            if case .guided(let state) = attachment { return state }
        }
        return nil
    }

    /// Contesta la pregunta de ahora: `change` escribe las respuestas y el motor pasa a la siguiente pendiente.
    func answerGuided(
        messageID: UUID,
        clearing fields: Set<ChatGuidedField> = [],
        _ change: (inout ChatGuidedAnswers) -> Void
    ) {
        let context = modelContext
        updateGuided(messageID: messageID) { state in
            var answers = state.answers
            change(&answers)
            if state.kind == .groupExpense, let context {
                answers = Self.withExpenseAccountRequirement(answers, context: context)
            }
            return ChatGuidedEngine.answer(state, with: answers, clearing: fields)
        }
    }

    /// Un gasto de grupo pide la cuenta con la que pagaste solo cuando la pide el formulario (depende de quién pagó, del
    /// grupo y de la categoría). Se recalcula con cada respuesta; una cuenta en otra moneda ya no vale.
    static func withExpenseAccountRequirement(_ answers: ChatGuidedAnswers, context: ModelContext) -> ChatGuidedAnswers {
        var answers = answers
        guard answers.groupZoneID != nil, answers.payerMemberID != nil else {
            answers.expenseAccountRequired = nil
            return answers
        }
        let required = ChatGuidedCreator.groupExpenseNeedsAccount(answers, context: context)
        answers.expenseAccountRequired = required
        if !required {
            answers.accountID = nil
        } else if let id = answers.accountID {
            // Solo una cuenta viva, sin archivar y en la moneda del gasto (las que ofrece el formulario).
            let account = ChatGuidedCreator.liveAccount(id, context: context)
            if account?.currencyCode.uppercased() != (answers.currencyCode ?? "").uppercased() { answers.accountID = nil }
        }
        return answers
    }

    func guidedBack(messageID: UUID) {
        updateGuided(messageID: messageID) { ChatGuidedEngine.back($0) }
    }

    func guidedEdit(messageID: UUID, step: ChatGuidedStep) {
        updateGuided(messageID: messageID) { ChatGuidedEngine.edit($0, step: step) }
    }

    func guidedCancel(messageID: UUID) {
        updateGuided(messageID: messageID) { ChatGuidedEngine.cancel($0) }
    }

    /// «¿Quieres revisar las opciones avanzadas?».
    func guidedAdvanced(messageID: UUID, wants: Bool) {
        updateGuided(messageID: messageID) { ChatGuidedEngine.answerAdvanced($0, wants: wants) }
    }

    /// «Crear»: guarda por los ViewModels de los editores y deja la tarjeta de éxito. Devuelve el texto del error si
    /// no se pudo (la tarjeta se queda en la confirmación para reintentar).
    func createGuided(messageID: UUID, data: ChatGuidedData) -> String? {
        guard let context = modelContext, let state = guidedState(messageID: messageID),
              ChatGuidedEngine.canCreate(state) else { return L10n.Common.saveError }
        do {
            let created = try ChatGuidedCreator.create(
                state, data: data, context: context,
                budgetAlertsEnabled: appPreferences?.budgetAlertsEnabled ?? false
            )
            updateGuided(messageID: messageID) {
                ChatGuidedEngine.markCreated($0, id: created.id, name: created.name, dueDate: created.dueDate,
                                             zoneID: created.zoneID)
            }
            applyGuidedPreferences(state)
            DS.Haptic.success()
            return nil
        } catch ChatGuidedCreationError.message(let text) {
            DS.Haptic.error()
            return text
        } catch ChatGuidedCreationError.planLimitReached {
            DS.Haptic.error()
            return state.kind == .account ? L10n.IAGuiados.accountLimitReached : L10n.IAGuiados.planLimitReached
        } catch ChatGuidedCreationError.duplicateName {
            DS.Haptic.error()
            return state.kind == .account ? L10n.IAGuiados.accountNameTaken : L10n.IAGuiados.categoryNameTaken
        } catch {
            #if DEBUG
            print("ChatAssistantViewModel: Error: creating from the guided flow: \(error)")
            #endif
            DS.Haptic.error()
            return L10n.Common.saveError
        }
    }

    /// «Crear grupo»: el único guiado que pasa por la red (el grupo se crea en el servidor). Devuelve el texto del error
    /// si no se pudo; la tarjeta se queda en la confirmación para reintentar.
    func createGuidedGroup(messageID: UUID) async -> String? {
        guard !groupCreationsInFlight.contains(messageID) else { return nil }
        guard let context = modelContext, let state = guidedState(messageID: messageID), state.kind == .group,
              ChatGuidedEngine.canCreate(state) else { return L10n.Common.saveError }
        groupCreationsInFlight.insert(messageID)
        defer { groupCreationsInFlight.remove(messageID) }
        if !SwiftDataConfiguration.isUITesting {
            await RemoteConfigClient.shared.refreshIfDue(force: true)
        }
        do {
            let created = try await ChatGuidedCreator.createGroup(
                state.answers,
                context: context,
                preferredCurrency: CurrencyDefaults.currentPreferred,
                profileName: UserDefaults.standard.string(forKey: "userName"),
                route: Self.groupRoute()
            )
            // El grupo ya existe en el servidor: termina sobre la confirmación que lo pidió, aunque la tarjeta se haya
            // movido mientras esperaba (si no, volver a «Crear» crearía otro).
            updateGuided(messageID: messageID) { _ in
                ChatGuidedEngine.markCreated(state, id: created.id, name: created.name, zoneID: created.zoneID)
            }
            DS.Haptic.success()
            return nil
        } catch ChatGuidedCreationError.message(let text) {
            DS.Haptic.error()
            return text
        } catch {
            #if DEBUG
            print("ChatAssistantViewModel: Error: creating the group from the guided flow: \(error)")
            #endif
            DS.Haptic.error()
            return L10n.Common.saveError
        }
    }

    /// Lo que las opciones avanzadas cambian fuera de lo creado, como Primeros pasos: un aviso permitido enciende las
    /// alertas de presupuesto de Ajustes, y «Sí, mostrarlo en el Panel» enseña su widget.
    private func applyGuidedPreferences(_ state: ChatGuidedFlowState) {
        guard let appPreferences else { return }
        let answers = state.answers
        if state.kind == .budget, answers.notificationsAllowed == true,
           answers.budgetAlert?.flowAlert.isEnabled == true {
            appPreferences.budgetAlertsEnabled = true
        }
        if answers.showsInPanel == true {
            PrimerosPasosPlanningCreator.showInPanel(state.kind == .budget ? .budgets : .scheduledPayments,
                                                     preferences: appPreferences)
        }
    }

    // MARK: Piezas

    private func appendAssistantTurn(question: String, reply: String, attachments: [ChatAttachment]) {
        let message = ChatMessage(role: .assistant, text: reply, timestamp: Date.now, attachments: attachments)
        messages.append(message)
        allTurns.append(QAPair(question: question, response: reply, timestamp: Date.now, messageID: message.id,
                               attachments: attachments))
        trimTurnsIfNeeded()
        persistSession()
    }

    private func trimTurnsIfNeeded() {
        if allTurns.count > Self.maxTurns {
            allTurns.removeFirst(allTurns.count - Self.maxTurns)
        }
    }

    private func replaceTurnAttachments(messageID: UUID, with attachments: [ChatAttachment]) {
        guard let turnIndex = allTurns.firstIndex(where: { $0.messageID == messageID }) else { return }
        allTurns[turnIndex].attachments = attachments
    }

    /// Cambia el guiado de un mensaje en el hilo y en el historial, y guarda la sesión.
    private func updateGuided(messageID: UUID, _ transform: (ChatGuidedFlowState) -> ChatGuidedFlowState) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }),
              var attachments = messages[index].attachments,
              let slot = attachments.firstIndex(where: { if case .guided = $0 { true } else { false } }),
              case .guided(let state) = attachments[slot] else { return }
        let updated = transform(state)
        guard updated != state else { return }
        attachments[slot] = .guided(updated)
        messages[index].attachments = attachments
        replaceTurnAttachments(messageID: messageID, with: attachments)
        persistSession()
    }
}

struct ChatConversationSnapshot {
    let messages: [ChatMessage]
    let allTurns: [QAPair]
}
