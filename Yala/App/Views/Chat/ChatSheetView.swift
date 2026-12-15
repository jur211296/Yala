//
//  ChatSheetView.swift
//  Yala
//
//  Main sheet for Ask Yala chat assistant.
//

import SwiftUI
import SwiftData

struct ChatSheetView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.yalaTheme) private var theme
    @Environment(SessionState.self) private var sessionState
    @Environment(AppPreferences.self) private var appPreferences
    @State private var viewModel = ChatAssistantViewModel()
    @State private var showAISettingsSheet = false
    @State private var showTopicsSheet = false
    /// El permiso de voz y foto que pide el micrófono antes de grabar la primera vez.
    @State private var showVoiceConsentAlert = false
    @State private var pendingVoiceConsentInput: PendingAIInput = .voice
    /// El tema elegido en la hoja de Temas sale al CERRARSE esa hoja: si toca preguntar N1, su aviso no puede pedirse
    /// con la hoja todavía arriba.
    @State private var topicAwaitingSheetDismissal: ChatTopicExample?
    /// Un ejemplo de «Anotaré un gasto» pone aquí el foco: el gasto se escribe en la caja de siempre.
    @FocusState private var isInputFocused: Bool
    /// La rama del inicio que se abrió y la respuesta de la que cuelgan sus opciones (encargo del 17-nov). Vive aquí y no
    /// en el mensaje: si el chat se cierra, al volver queda la conversación sin las opciones, un chat normal.
    @State private var inicioOffer: ChatInicioOffer?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Cómo está montado el chat. `.sheet`: la hoja de siempre, con su barra de navegación (iPhone, ventana
    /// compacta). `.column`: la columna de Yala IA junto a los datos en una ventana ancha (`yalaAIChat`). Con
    /// `insideNavigationStack` (Estadísticas, donde la columna vive dentro de otra pila) pinta su cabecera y no abre
    /// otra pila, porque dos anidadas se pisan la barra; fuera de una pila (Panel, Registros) lleva la suya, o su
    /// cabecera quedaría debajo de las pestañas de arriba del iPad (medido 2026-09-29).
    enum Presentation {
        case sheet
        case column(onClose: () -> Void, insideNavigationStack: Bool)
    }
    var presentation: Presentation = .sheet
    /// «Nuevo registro» del chat sin conexión (decisión 42 de 2.3): quien monta el chat lo cierra y abre el formulario.
    /// `nil` = sin botón (un botón que no lleva a nada es peor que ninguno).
    var onManualEntry: (() -> Void)?
    /// La prueba de cortesía de Yala IA dentro de «Aprender a registrar» (Y23-09). `nil` fuera del tutorial.
    var courtesyTrial: ChatCourtesyTrial?
    /// La guía de foco sobre «Apunta un gasto» de la prueba: se apaga al tocarla u omitirla.
    @State private var showsCourtesyGuide = true
    @State private var courtesyGuideIndex = 0
    /// Los registros guardados desde este chat que ya se avisaron a la prueba.
    @State private var reportedSavedIDs: Set<PersistentIdentifier> = []
    /// Un ejemplo de «Cómo pedirle cosas» que se escribe en la caja al abrir el chat, sin enviarlo (tutoriales 2.4, parte 3:
    /// la fila de «Aprende Yala» abre Yala IA con el ejemplo elegido). `nil` = la caja vacía de siempre.
    var initialInput: String?
    /// La hoja «Cómo pedirle cosas» del «?» (opción G1) y el ejemplo que se eligió en ella: se escribe al CERRARSE la hoja.
    @State private var showsComoPedir = false
    @State private var comoPedirElegido: String?

    var body: some View {
        Group {
            switch presentation {
            case .sheet:
                navigationWrapped(close: { dismiss() }, closesFromTrailingEdge: false)
            case .column(let onClose, insideNavigationStack: false):
                navigationWrapped(close: onClose, closesFromTrailingEdge: true)
            case .column(let onClose, insideNavigationStack: true):
                VStack(spacing: DS.Spacing.none) {
                    columnHeader(onClose: onClose)
                    chatContent
                }
                .yalaScreenBackground(.subtle)
            }
        }
        // La mascota es Yala IA misma: sus mensajes llevan su avatar salvo con la mascota apagada entera (punto 9).
        .environment(\.chatMuestraAvatarYalaIA, appPreferences.muestraMascota(en: .ia))
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            // Antes que nada: el saldo total del chat sigue «Grupos en el total» del Panel.
            viewModel.setAppPreferences(appPreferences)
            // En la prueba de cortesía no se piden las sugerencias del saludo: son `chat.suggestions`, que el plan Free
            // no tiene, y su 403 dejaba el chat en «no disponible» con la caja apagada (review del lote, Y23-09).
            viewModel.setContext(modelContext, autoLoadSuggestions: courtesyTrial == nil)
            // setContext ya consume el signal persistido en UserDefaults; aquí
            // cubrimos el caso del signal in-memory llegado mientras el sheet
            // estaba abierto pero antes del primer .onChange.
            consumeChatDraftSavedSignal()
            writeInitialInputIfAny()
        }
        .onDisappear {
            viewModel.persistSession()
            // Deshacer sobre un chat cerrado no se vería: el aviso de «Conversación borrada» se va con él, y solo ese.
            DraftDiscardUndoNotice.hide(noticeIdentifier: Self.conversationDeletedNoticeID)
        }
        .onChange(of: sessionState.chatDraftSavedSignal) { _, _ in
            consumeChatDraftSavedSignal()
        }
        .onChange(of: savedTransactionIDs) { _, ids in reportCourtesySave(ids) }
        // Al volver la conexión, el chat se reactiva solo (decisión 42 de 2.3).
        .onChange(of: NetworkMonitor.shared.isConnected) { _, connected in
            guard courtesyTrial == nil else { return }
            Task { await viewModel.connectivityChanged(isConnected: connected) }
        }
    }

    /// El chat con su propia barra: la X, el nombre y los ajustes de IA. En la hoja la X va a la izquierda, como
    /// siempre. En la columna va a la derecha, junto a los ajustes: en un iPad en vertical las pestañas comparten fila
    /// con la barra y su cápsula tapa el borde izquierdo de la columna (medido 2026-09-29, Panel en el iPad Pro 13).
    private func navigationWrapped(close: @escaping () -> Void, closesFromTrailingEdge: Bool) -> some View {
        NavigationStack {
            chatContent
                .navigationTitle(L10n.Chat.assistantName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: closesFromTrailingEdge ? .topBarTrailing : .cancellationAction) {
                        YalaToolbarButton(systemName: "xmark", label: L10n.Action.close, action: close)
                            .accessibilityIdentifier("chat_close")
                    }
                    if showsComoPedirButton {
                        ToolbarItem(placement: .topBarTrailing) {
                            comoPedirButton
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        aiSettingsButton
                    }
                }
        }
    }

    /// La conversación, la barra de escribir y sus hojas: lo mismo en la hoja y en la columna.
    private var chatContent: some View {
        VStack(spacing: DS.Spacing.none) {
            if let courtesyTrial {
                CourtesyTrialStrip(text: L10n.PrimerosPasos23.Record.trialAI, onSkip: courtesyTrial.onSkip)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.sm)
            }
            // El inicio se va y entra el hilo fundiéndose; con Reducir movimiento, en seco. `stateSwap`: el que se va
            // deja de leerse y de tocarse desde el primer fotograma (dos cabeceras del hilo en el árbol, si no).
            Group {
                if viewModel.messages.isEmpty {
                    emptyState
                        .transition(.stateSwap)
                } else {
                    messagesView
                        .transition(.stateSwap)
                }
            }
            .dsAnimation(DS.Animation.appear, value: viewModel.messages.isEmpty, reduceMotion: reduceMotion)

            // Sin conexión a mitad de conversación: la caja se apaga, así que se dice por qué y qué hacer.
            if viewModel.availability == .offline && !viewModel.messages.isEmpty {
                offlineState
                    .padding(.horizontal, DS.Spacing.lg)
                    .readableChatWidth()
            }

            if let error = viewModel.errorMessage {
                errorBanner(error)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // Las últimas diez preguntas del día llevan su contador. Con el tope alcanzado lo dice la propia caja
            // (UX 2.2 · L14-8), y esta línea se quita para no repetir «vuelve mañana».
            if viewModel.showQuestionCounter && viewModel.canAskMore {
                Text(L10n.Chat.questionsRemaining(viewModel.questionsRemaining))
                    .font(DS.Typography.captionSmall)
                    .foregroundStyle(.secondary)
                    .padding(.top, DS.Spacing.xs)
                    .accessibilityIdentifier("chat_question_counter")
            }

            chatInputBar
        }
        .modifier(ChatFeedbackModifier(
            errorMessage: viewModel.errorMessage, isRecording: viewModel.isRecording, reduceMotion: reduceMotion))
        .environment(\.chatDraftFullFormHidden, courtesyTrial != nil)
        // Un guiado en curso se contesta tocando la tarjeta: el teclado de la caja de escribir (el de la frase que lo
        // abrió) se cierra para no taparla. Va aquí y no en el hilo: el hilo aparece con el primer mensaje, y un
        // `onChange` no se dispara al aparecer.
        .onChange(of: lastGuidedProgress) { _, progress in
            if progress.hasSuffix("-\(ChatGuidedStatus.inProgress.rawValue)") { isInputFocused = false }
        }
        .dismissKeyboardOnTap()
        .yalaScreenBackground(.subtle)
        .sheet(isPresented: $showAISettingsSheet) {
            AIPersonalizationSheet()
        }
        .modifier(ComoPedir24ChatSheetModifier(
            isPresented: $showsComoPedir,
            isOffline: viewModel.availability == .offline,
            onChosen: { comoPedirElegido = $0 },
            onDismiss: writeComoPedirElegido))
        .sheet(isPresented: $showTopicsSheet, onDismiss: sendTopicAwaitingSheetDismissal) {
            // Las áreas se arman al montar la hoja con los datos del usuario (UX 2.2 · L14-6). Dentro del cierre y no
            // en un `@State` aparte: un estado que el `body` no lee fuera del cierre llega vacío a la hoja
            // (`.claude/rules/swiftui-ds.md`, medido aquí: la hoja salía sin áreas).
            ChatTopicsSheet(
                areas: ChatTopicAreasLogic.areas(for: ChatTopicAreasLogic.input(from: modelContext)),
                onSelect: { example in topicAwaitingSheetDismissal = example }
            )
        }
        .aiConsentAlert(isPresented: $showVoiceConsentAlert, pendingInput: $pendingVoiceConsentInput) { _ in
            Task { await viewModel.startVoiceInput() }
        }
        .cloudExploreConsentAlert(
            isPresented: $viewModel.showsCloudExploreConsent,
            onAccept: { Task { await viewModel.acceptCloudExploreConsent() } },
            onDecline: { Task { await viewModel.declineCloudExploreConsent() } },
            onPrivacyPolicy: { viewModel.postponeCloudExploreConsent() }
        )
    }

    /// Una pregunta se envía; un ejemplo de Apuntar se escribe en la caja con el teclado abierto, para que el usuario
    /// ponga su importe antes de enviarlo.
    private func sendTopicAwaitingSheetDismissal() {
        guard let example = topicAwaitingSheetDismissal else { return }
        topicAwaitingSheetDismissal = nil
        if example.sends {
            Task { await viewModel.sendQuestion(example.text) }
        } else {
            viewModel.inputText = example.text
            isInputFocused = true
        }
    }

    /// «Nueva conversación» (UX 2.2 · L14-7, opción C): borra sin preguntar y deja unos segundos «Conversación
    /// borrada · Deshacer», el mismo aviso que la Bandeja. Antes era «Reiniciar contexto de conversación», sin deshacer.
    private static let conversationDeletedNoticeID = "chat_conversation_deleted_notice"

    private func startNewConversation() {
        var snapshot: ChatConversationSnapshot?
        dsWithAnimation(reduceMotion, DS.Animation.appear) {
            snapshot = viewModel.resetConversationContext()
        }
        guard let snapshot else { return }
        // Borra sin preguntar: el toque es la confirmación del borrado (card C8; mapa de `DS.Haptic`).
        DS.Haptic.warning()
        let viewModel = viewModel
        let reduceMotion = reduceMotion
        DraftDiscardUndoNotice.show(
            message: L10n.UXL14D.conversationDeleted,
            systemImage: "trash",
            undoTitle: L10n.UXL8.undo,
            noticeIdentifier: Self.conversationDeletedNoticeID,
            undoIdentifier: "chat_conversation_undo"
        ) {
            var restored = false
            dsWithAnimation(reduceMotion, DS.Animation.appear) {
                restored = viewModel.restoreConversation(snapshot)
            }
            // Éxito solo si de verdad volvió: con una pregunta nueva en marcha no se repone nada.
            if restored { DS.Haptic.success() }
        }
    }

    // MARK: - Cómo pedirle cosas (tutoriales 2.4, parte 3)

    /// La prueba de cortesía de Primeros pasos solo apunta: la hoja enseñaría a preguntar y crear, que ahí no se puede.
    private var showsComoPedirButton: Bool { courtesyTrial == nil }

    private var comoPedirButton: some View {
        YalaToolbarButton(systemName: "questionmark", label: L10n.ComoPedir24.button) {
            showsComoPedir = true
        }
        .accessibilityIdentifier("chat_como_pedir")
    }

    /// El ejemplo elegido en la hoja se escribe en la caja, sin enviarlo, con el teclado abierto: la persona lo cambia y lo
    /// envía ella. Sin conexión la caja está apagada, pero el texto queda escrito y se envía al volver internet.
    private func writeComoPedirElegido() {
        guard let texto = comoPedirElegido else { return }
        comoPedirElegido = nil
        writeIntoInput(texto)
    }

    private func writeInitialInputIfAny() {
        guard let initialInput, viewModel.inputText.isEmpty else { return }
        writeIntoInput(initialInput)
    }

    private func writeIntoInput(_ texto: String) {
        viewModel.inputText = texto
        isInputFocused = true
    }

    private var aiSettingsButton: some View {
        YalaToolbarButton(systemName: "slider.horizontal.3", label: L10n.AISettings.title) {
            showAISettingsSheet = true
        }
    }

    /// La cabecera de la columna dentro de otra pila: el nombre y, a la derecha como en la otra columna, los ajustes
    /// de IA y la X.
    private func columnHeader(onClose: @escaping () -> Void) -> some View {
        HStack(spacing: DS.Spacing.sm) {
            Text(L10n.Chat.assistantName)
                .font(DS.Typography.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: DS.Spacing.none)
            if showsComoPedirButton {
                comoPedirButton
                    .buttonStyle(.glass)
            }
            aiSettingsButton
                .buttonStyle(.glass)
            YalaToolbarButton(systemName: "xmark", label: L10n.Action.close, action: onClose)
                .buttonStyle(.glass)
                .accessibilityIdentifier("chat_close")
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.vertical, DS.Spacing.sm)
    }

    private func consumeChatDraftSavedSignal() {
        guard let signal = sessionState.chatDraftSavedSignal else { return }
        viewModel.markDraftSaved(
            messageID: signal.messageID,
            draftID: signal.draftID,
            transactionID: signal.transactionID
        )
        sessionState.chatDraftSavedSignal = nil
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.lg) {
                threadHeader
                    .padding(.top, DS.Spacing.md)

                // Decisión 42 de 2.3: sin conexión se dice al abrir; con red y sin servidor, el mensaje de siempre.
                switch viewModel.availability {
                case .offline:
                    ChatGreetingBubble(suggestions: [], isPreparing: false, onSelect: sendSuggestion)
                    offlineState
                case .serverDown:
                    ChatGreetingBubble(suggestions: [], isPreparing: false, onSelect: sendSuggestion)
                    unavailableState
                case .available:
                    // Encargo del 17-nov: el saludo y solo los tres botones de color. La prueba de cortesía de Primeros
                    // pasos solo apunta y pregunta: sin «Crea conversando».
                    ChatInicioGreeting(
                        branches: courtesyTrial == nil
                            ? ChatInicioBranch.allCases : [.logExpense, .askFinances],
                        onSelect: startInicioBranch
                    )
                }
            }
            .padding(.horizontal, DS.Spacing.lg)
            .readableChatWidth()
        }
        // Prueba de Yala IA (Y23-09): la guía de foco señala «Apunta un gasto», y tocarla es seguir.
        .coachMarkOverlay(
            steps: ChatCourtesyTrial.guideSteps,
            isPresented: courtesyGuideBinding,
            currentIndex: $courtesyGuideIndex,
            onComplete: {}
        )
    }

    /// La guía solo con la prueba puesta y el chat disponible.
    private var courtesyGuideBinding: Binding<Bool> {
        courtesyTrial != nil && viewModel.availability == .available ? $showsCourtesyGuide : .constant(false)
    }

    /// Los registros guardados desde las tarjetas de borrador de este chat.
    private var savedTransactionIDs: [PersistentIdentifier] {
        viewModel.messages.flatMap { message -> [PersistentIdentifier] in
            (message.attachments ?? []).flatMap { attachment -> [PersistentIdentifier] in
                if case .drafts(let drafts) = attachment { return drafts.compactMap(\.savedTransactionID) }
                return []
            }
        }
    }

    /// Avisa a la prueba de cortesía del primer registro que se guardó de verdad desde el chat.
    private func reportCourtesySave(_ ids: [PersistentIdentifier]) {
        guard let courtesyTrial else { return }
        for id in ids where !reportedSavedIDs.contains(id) {
            reportedSavedIDs.insert(id)
            courtesyTrial.onSaved(id)
        }
    }

    private func sendSuggestion(_ suggestion: ChatSuggestion) {
        Task { await viewModel.sendSuggestion(suggestion) }
    }

    // MARK: - Inicio (encargo del 17-nov)

    /// Un botón del inicio: los tres se van, la persona «dice» lo suyo y Yala contesta en el teléfono, sin la IA.
    private func startInicioBranch(_ branch: ChatInicioBranch) {
        showsCourtesyGuide = false
        DS.Haptic.light()
        guard let replyID = viewModel.appendLocalExchange(userText: branch.userMessage, reply: branch.reply) else { return }
        inicioOffer = ChatInicioOffer(branch: branch, replyID: replyID)
    }

    /// Las opciones de la rama abierta, debajo de su respuesta, mientras sea lo último del hilo.
    private var visibleInicioOffer: ChatInicioOffer? {
        guard ChatInicioLogic.showsOptions(
            inicioOffer,
            lastMessageID: viewModel.messages.last?.id,
            isLoading: viewModel.isLoading,
            isAvailable: viewModel.isAIAvailable
        ), let inicioOffer else { return nil }
        // Sin preguntas de hoy (no llegaron, o la prueba de cortesía no las pide) no se pinta una ficha vacía.
        if inicioOffer.branch == .askFinances, viewModel.suggestions.isEmpty, !viewModel.suggestionsLoading {
            return nil
        }
        return inicioOffer
    }

    private func inicioOptions(_ offer: ChatInicioOffer) -> some View {
        ChatInicioOptionsView(
            branch: offer.branch,
            suggestions: viewModel.suggestions,
            isPreparing: viewModel.suggestions.isEmpty && viewModel.suggestionsLoading,
            onExample: { example in
                // Rellena la caja, sin enviar: la persona pone lo suyo antes.
                viewModel.inputText = example
                isInputFocused = true
            },
            onSuggestion: sendSuggestion,
            onCreate: { option in viewModel.startGuidedFlow(option.kind, question: option.userMessage) }
        )
    }

    /// Lo único que interrumpe el hilo: la fecha y, debajo, los dos avisos de la conversación en el mismo gris pequeño.
    /// Va arriba del hilo y se va con el scroll; debajo de la caja de escribir no queda nada.
    private var threadHeader: some View {
        VStack(spacing: DS.Spacing.xxs) {
            Text(daySeparatorText)
            Text(L10n.Chat.dailyResetSubtitle)
            Text(L10n.Chat.disclaimer)
        }
        .font(DS.Typography.captionSmall)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chat_thread_header")
    }

    private static let timeOfDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    private var daySeparatorText: String {
        "\(L10n.Chat.daySeparatorToday), \(Self.timeOfDayFormatter.string(from: Date.now))"
    }

    private var isVoiceActive: Bool {
        viewModel.isRecording || viewModel.isTranscribing
    }

    /// Una sola línea centrada al final del hilo: «Nueva conversación». Sin contador debajo, para que entre respuesta y
    /// respuesta no haya más interrupciones grises que la fecha de arriba.
    private var resetContextRow: some View {
        Button {
            startNewConversation()
        } label: {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: "square.and.pencil")
                Text(L10n.Chat.resetContext)
            }
            .font(DS.Typography.caption)
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.top, DS.Spacing.sm)
        .accessibilityIdentifier("chat_new_conversation")
    }

    /// Sin conexión (decisión 42 de 2.3, F1): el motivo real y una salida útil, apuntar a mano. Al volver la red el
    /// chat se reactiva solo (`connectivityChanged`).
    private var offlineState: some View {
        VStack(spacing: DS.Spacing.md) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 32)) // A11Y-DT: icono de estado, como el de «no disponible»
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(spacing: DS.Spacing.xs) {
                Text(L10n.Chat.errorOffline)
                    .font(DS.Typography.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("chat_offline_title")
                Text(L10n.Chat.offlineBody)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("chat_offline_body")
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            if let onManualEntry {
                Button(action: onManualEntry) {
                    Text(L10n.Transaction.new)
                        .font(DS.Typography.body.weight(.semibold))
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, DS.Spacing.lg)
                        .padding(.vertical, DS.Spacing.sm)
                        .background(Capsule().fill(theme.accent))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chat_offline_new_record")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.lg)
        .padding(.horizontal, DS.Spacing.lg)
    }

    private var unavailableState: some View {
        VStack(spacing: DS.Spacing.md) {
            // Punto 12 de la mascota: si el servicio falla, Yala IA pone cara de «Uy» en lugar del triángulo.
            if appPreferences.muestraMascota(en: .ia) {
                MascotaGota(estado: .iaNoPudo, lado: MascotaLado.mediano, paleta: MascotaPaleta(tema: theme), animada: true)
            } else {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 32)) // A11Y-DT: error icon
                    .foregroundStyle(.secondary)
            }

            Text(L10n.Chat.unavailable)
                .font(DS.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                Task { await viewModel.loadSuggestions() }
            } label: {
                Text(L10n.Chat.retry)
                    .font(DS.Typography.body.weight(.semibold))
                    .foregroundStyle(theme.onAccent)
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.vertical, DS.Spacing.sm)
                    .background(Capsule().fill(theme.accent))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Spacing.lg)
        .padding(.horizontal, DS.Spacing.lg)
    }

    // MARK: - Messages

    private var messagesView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: DS.Spacing.md) {
                    threadHeader
                        .padding(.bottom, DS.Spacing.xs)

                    ForEach(viewModel.messages) { message in
                        ChatMessageBubble(message: message, viewModel: viewModel)
                            .id(message.id)
                            // Cada mensaje entra subiendo y fundido, no de golpe (card pjum).
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    // Las opciones del botón del inicio, bajo su respuesta; con el mensaje siguiente se van.
                    if let offer = visibleInicioOffer {
                        inicioOptions(offer)
                            .id("inicioOptions")
                            .transition(.stateSwap)
                    }

                    if viewModel.showContextHint {
                        Text(L10n.Chat.contextHint)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, DS.Spacing.xs)
                            .onAppear { viewModel.dismissContextHint() }
                    }

                    if viewModel.isLoading {
                        ChatLoadingIndicator()
                            .id("loading")
                            .transition(.opacity)
                    }

                    // Reset contexto: aparece cuando hay turnos guardados y no está cargando.
                    // Tiene id propio para que el scrollTo lo deje visible bajo el último mensaje.
                    if !viewModel.isLoading, viewModel.turnCount > 0 {
                        resetContextRow
                            .id("resetContext")
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.vertical, DS.Spacing.md)
                // Implícitas: en la columna del iPad el chat vive junto a una pestaña, donde `withAnimation` no anima.
                .dsAnimation(DS.Animation.appear, value: viewModel.messages.count, reduceMotion: reduceMotion)
                .dsAnimation(DS.Animation.appear, value: viewModel.isLoading, reduceMotion: reduceMotion)
                // La tarjeta de un borrador que pasa a guardado, descartado o fallido (card C8): aquí y no en la tarjeta,
                // para que lo de debajo suba a la vez que ella se encoge.
                .dsAnimation(DS.Animation.appear, value: draftStatuses, reduceMotion: reduceMotion)
                .readableChatWidth()
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.messages.count) { _, _ in
                // Con Reducir movimiento, sin desplazamiento animado (card oxyr).
                withAnimation(reduceMotion ? nil : .default) {
                    // Si hay turnos completos, scroll hasta el botón de reset (último elemento del stack).
                    // Si está cargando, al indicador. Sino, al último mensaje.
                    let target: AnyHashable
                    if viewModel.isLoading {
                        target = "loading" as AnyHashable
                    } else if viewModel.turnCount > 0 {
                        target = "resetContext" as AnyHashable
                    } else if let lastID = viewModel.messages.last?.id {
                        target = lastID as AnyHashable
                    } else {
                        return
                    }
                    proxy.scrollTo(target, anchor: .bottom)
                }
            }
            .onChange(of: lastGuidedProgress) { _, _ in
                // El guiado del último mensaje cambia de pregunta: su respuesta queda a la vista, abajo.
                withAnimation(reduceMotion ? nil : .default) {
                    if viewModel.turnCount > 0 {
                        proxy.scrollTo("resetContext", anchor: .bottom)
                    } else if let lastID = viewModel.messages.last?.id {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
            .onChange(of: viewModel.isLoading) { _, isLoading in
                // Con Reducir movimiento, sin desplazamiento animado (card oxyr).
                if isLoading {
                    withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("loading", anchor: .bottom) }
                } else if viewModel.turnCount > 0 {
                    withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("resetContext", anchor: .bottom) }
                }
            }
        }
    }

    /// La pregunta y el estado del guiado del último mensaje (vacío si no tiene): al cambiar, el hilo baja hasta él.
    private var lastGuidedProgress: String {
        guard let last = viewModel.messages.last else { return "" }
        for attachment in last.attachments ?? [] {
            if case .guided(let state) = attachment { return "\(state.step.rawValue)-\(state.status.rawValue)" }
        }
        return ""
    }

    /// El estado de cada borrador del hilo, en orden: cambia cuando uno se guarda, se descarta o falla.
    private var draftStatuses: [ChatTransactionDraft.Status] {
        viewModel.messages.flatMap { message in
            (message.attachments ?? []).flatMap { attachment -> [ChatTransactionDraft.Status] in
                guard case .drafts(let drafts) = attachment else { return [] }
                return drafts.map(\.status)
            }
        }
    }

    // MARK: - Error Banner

    private func errorBanner(_ message: String) -> some View {
        Text(message)
            .font(DS.Typography.caption)
            .foregroundStyle(DS.Semantic.errorForeground)
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.vertical, DS.Spacing.sm)
            .frame(maxWidth: .infinity)
            .background(DS.Semantic.errorBackgroundSubtle)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
            .padding(.horizontal, DS.Spacing.lg)
    }

    // MARK: - Input Bar (mensajería: «+» fuera, píldora con el texto y un solo botón dentro)

    private var chatInputBar: some View {
        Group {
            if isVoiceActive {
                VoiceListeningPanel(
                    isTranscribing: viewModel.isTranscribing,
                    duration: viewModel.isTranscribing ? viewModel.lastRecordingDuration : viewModel.recordingDuration,
                    level: viewModel.recordingLevel,
                    accent: theme.accent,
                    reduceMotion: reduceMotion,
                    onCancel: { viewModel.cancelVoiceInput() },
                    onDone: {
                        // Enviar lo dictado, como enviar texto: golpe ligero (card C8).
                        DS.Haptic.light()
                        Task { await viewModel.stopVoiceInput() }
                    }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                idleInputBar
            }
        }
        // El panel de voz sube y se funde; con Reducir movimiento, en seco (card C6).
        .animation(reduceMotion ? nil : DS.Animation.appear, value: isVoiceActive)
        .animation(reduceMotion ? nil : DS.Animation.appear, value: viewModel.isTranscribing)
        .readableChatWidth()
    }

    /// Lado del micro y de enviar dentro de la píldora; con su margen, la píldora mide lo mismo que el «+».
    private let inputControlSize: CGFloat = 36 // A11Y-DT: control circular de la barra de escribir
    private let topicsButtonSize: CGFloat = 44 // A11Y-DT: tap target del «+»

    private var hasTypedText: Bool {
        !viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// El «+» de Temas fuera, a la izquierda; dentro de la píldora, el texto y UN botón: el micro mientras no hay nada
    /// escrito y enviar en cuanto lo hay, como en una app de mensajería.
    private var idleInputBar: some View {
        HStack(alignment: .bottom, spacing: DS.Spacing.sm) {
            topicsButton

            HStack(alignment: .bottom, spacing: DS.Spacing.sm) {
                if viewModel.canAskMore {
                    TextField(L10n.Chat.inputPlaceholder, text: $viewModel.inputText, axis: .vertical)
                        .font(DS.Typography.body)
                        .lineLimit(1...4)
                        .textFieldStyle(.plain)
                        .frame(minHeight: inputControlSize)
                        .disabled(!viewModel.isAIAvailable)
                        .focused($isInputFocused)
                        .accessibilityIdentifier("chat_input")

                    if hasTypedText {
                        sendButton
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        micButton
                            .transition(.scale.combined(with: .opacity))
                    }
                } else {
                    // UX 2.2 · L14-8 (opción B): con el tope la caja se apaga y dice cuándo vuelve. Antes dejaba
                    // escribir y el botón de enviar se apagaba sin más. La medianoche es la del teléfono: es su
                    // contador (`ChatAssistantService.questionsToday`) el que apaga la caja.
                    Text(L10n.UXL14D.limitBox)
                        .font(DS.Typography.subheadline)
                        .foregroundStyle(.thSecondaryText)
                        .frame(maxWidth: .infinity, minHeight: inputControlSize, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, DS.Spacing.sm)
                        .accessibilityIdentifier("chat_limit_box")
                }
            }
            .animation(.easeOut(duration: 0.15), value: hasTypedText)
            .padding(.leading, DS.Spacing.lg)
            .padding(.trailing, DS.Spacing.xs)
            .padding(.vertical, DS.Spacing.xs)
            // El fondo va en la forma, sin recortar: el recorte se comería el contorno del campo en el tema claro.
            .background(.thCard, in: ChatBubbleShape())
        }
        // Con el tope no se atenúa la barra entera: el aviso de la caja tiene que leerse (contraste AA). Se atenúa el «+».
        .opacity(viewModel.isAIAvailable ? 1 : 0.5)
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.vertical, DS.Spacing.sm)
    }

    private var topicsButton: some View {
        Button {
            showTopicsSheet = true
        } label: {
            Image(systemName: "plus")
                .font(DS.Typography.iconMedium)
                .foregroundStyle(.thPrimaryText)
                .frame(width: topicsButtonSize, height: topicsButtonSize)
                .background(Circle().fill(.thCard))
        }
        .buttonStyle(.plain)
        .disabled(isVoiceActive || !viewModel.isAIAvailable || !viewModel.canAskMore)
        .opacity(viewModel.canAskMore ? 1 : 0.5)
        .accessibilityLabel(L10n.Chat.topicsButton)
        .accessibilityIdentifier("chat_topics")
    }

    private var micButton: some View {
        Button {
            Task { await toggleVoiceInput() }
        } label: {
            Image(systemName: "mic")
                .font(.system(size: 18, weight: .medium)) // A11Y-DT: input bar control
                .foregroundStyle(.thPrimaryText)
                .frame(width: inputControlSize, height: inputControlSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isTranscribing || viewModel.isLoading || !viewModel.isAIAvailable)
        .accessibilityLabel(L10n.Accessibility.startRecording)
        .accessibilityIdentifier("chat_mic")
    }

    private var sendButton: some View {
        Button {
            DS.Haptic.light()
            // En la prueba de cortesía se apunta (Y23-09): «apuntar» solo lee la frase, que el plan Free tiene en su
            // cupo de prueba; una pregunta pediría el chat, que es solo de Pro (`gateway/src/policy.ts`).
            let forceIntent: ChatIntent? = courtesyTrial != nil ? .register : nil
            Task { await viewModel.sendQuestion(viewModel.inputText, forceIntent: forceIntent) }
        } label: {
            Image(systemName: "arrow.up")
                .font(.system(size: 16, weight: .bold)) // A11Y-DT: send icon
                .foregroundStyle(theme.onAccent)
                .frame(width: inputControlSize, height: inputControlSize)
                .background(Circle().fill(theme.accent))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.Chat.send)
        .accessibilityIdentifier("chat_send")
        .disabled(
            !hasTypedText
            || viewModel.isLoading
            || viewModel.isRecording
            || viewModel.isTranscribing
            || !viewModel.canAskMore
            || !viewModel.isAIAvailable
        )
    }

    private func toggleVoiceInput() async {
        // El audio va a transcribirse con un servicio de IA: sin el permiso de voz y foto se pide antes (decisión A de
        // Jürgen, `ChatVoiceInputGateLogic`).
        switch ChatVoiceInputGateLogic.action(
            isRecording: viewModel.isRecording,
            dataConsentAccepted: appPreferences.hasCurrentAIDataConsent
        ) {
        case .stop:
            await viewModel.stopVoiceInput()
        case .askConsent:
            pendingVoiceConsentInput = .voice
            showVoiceConsentAlert = true
        case .start:
            await viewModel.startVoiceInput()
        }
    }
}

/// El banner de error entra y sale con `.appear` y vibra `error()` al aparecer; empezar a grabar vibra `medium()`
/// (card C8; mapa de `DS.Haptic`). Aparte del `body` de `ChatSheetView`: como mucho tres modificadores por
/// `ViewModifier` y cierres de una línea, por el compilador del CI (`swiftui-ds.md`).
private struct ChatFeedbackModifier: ViewModifier {
    let errorMessage: String?
    let isRecording: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .dsAnimation(DS.Animation.appear, value: errorMessage, reduceMotion: reduceMotion)
            .onChange(of: errorMessage) { old, new in Self.errorChanged(from: old, to: new) }
            .onChange(of: isRecording) { was, now in Self.recordingChanged(from: was, to: now) }
    }

    private static func errorChanged(from old: String?, to new: String?) {
        if new != nil, new != old { DS.Haptic.error() }
    }

    private static func recordingChanged(from was: Bool, to now: Bool) {
        if now, !was { DS.Haptic.medium() }
    }
}

private extension View {
    /// El hilo y la barra de escribir no pasan del ancho legible y van centrados cuando el contenedor es ancho (una
    /// hoja grande, una ventana ancha). En la hoja del iPhone y en la columna del iPad no cambia nada: son más
    /// estrechas que el tope.
    func readableChatWidth() -> some View {
        frame(maxWidth: DS.Adaptive.readableWidth)
            .frame(maxWidth: .infinity)
    }
}

/// La hoja «Cómo pedirle cosas» del chat, en su propio modificador: la cadena del contenido del chat ya va cargada.
private struct ComoPedir24ChatSheetModifier: ViewModifier {
    @Binding var isPresented: Bool
    let isOffline: Bool
    let onChosen: (String) -> Void
    let onDismiss: () -> Void

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
            ComoPedir24Sheet(origen: .chat, tienePro: true, sinConexion: isOffline, onElegir: onChosen)
        }
    }
}
