//
//  VoiceRecordingView.swift
//  Yala
//
//  El registro por voz (propuesta C, elegida por Jürgen el 2026-10-04): una hoja que ya escucha al abrirse y que, al
//  terminar, enseña lo entendido como la fila del registro para guardarlo ahí mismo.
//
//  Cuatro fases en la misma hoja, sin presentaciones encadenadas:
//  1. **Escuchando** — la onda de barras que sigue el micrófono, el tiempo y la frase que va entendiendo el iPhone
//     (propuesta A de la card tjws, 2026-10-25; `VoiceLiveListeningViews`), y Cancelar / Listo. La frase sale del
//     reconocimiento de voz del propio iPhone (`LiveSpeechPreviewService`): no se guarda ni va a la IA, que sigue
//     recibiendo el audio de `AudioRecorderService` como siempre.
//  2. **Procesando** — el orbe gira y dice el paso; Cancelar cierra.
//  3. **Lo entendido** — una `VoiceDraftReviewCard` por borrador. «Guardar» los aprueba por el camino de la Bandeja
//     (`DraftService.approveDraft`); cerrar sin guardar los deja en la Bandeja, como siempre.
//  4. **Fallo** — qué pasó en lenguaje de usuario y una salida (`VoiceEntryFailure`).
//
//  Sin pantalla de reposo ni cuenta atrás: Cancelar hace lo que hacía la cuenta atrás (arrepentirse antes de procesar).
//

import SwiftData
import SwiftUI

struct VoiceRecordingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SceneNavigation.self) private var navigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(\.yalaTheme) private var theme
    @Environment(VoiceTranscriptionService.self) private var voiceTranscriptionService
    @Environment(TranscriptionParserService.self) private var transcriptionParserService
    @Environment(AppPreferences.self) private var appPreferences
    @Environment(\.scenePhase) private var scenePhase
    @Environment(CurrencyConverter.self) private var currencyConverter

    @State private var recorder = AudioRecorderService.shared
    @State private var networkMonitor = NetworkMonitor.shared
    /// La frase en vivo (card tjws). Solo se pinta: lo que se transcribe y se lee sigue siendo el audio grabado.
    @State private var livePreview = LiveSpeechPreviewService()
    /// Niveles de la onda, del más viejo al más nuevo: uno por cada tick del tiempo de grabación (0,1 s).
    @State private var waveLevels: [Double] = []
    /// Seam `-uitest-voice-live`: el tiempo, el nivel y la frase de mentira mientras escucha.
    @State private var demoDuration: TimeInterval = 0
    @State private var demoText = ""
    @State private var demoTask: Task<Void, Never>?
    /// La frase en vivo tal como quedó al tocar «Listo»: la Gota la enseña mientras se procesa (card YAL-727).
    @State private var fraseDicha = ""
    /// El alto de la hoja sin sus botones y el de su cabecera: la Gota toma el sitio que queda.
    @State private var altoDeLaHoja: CGFloat = 0
    @State private var altoDeLaCabecera: CGFloat = 0

    @State private var phase: Phase = .starting
    @State private var processingStep = 0
    @State private var recordedDuration: TimeInterval = 0
    @State private var pendingAudioData: Data?
    @State private var processingTask: Task<Void, Never>?
    @State private var drafts: [InboxDraft] = []
    @State private var transcription = ""
    /// El borrador abierto con «Ver todo»: su editor completo va empujado dentro de esta misma hoja (opción A, Jürgen
    /// 2026-11-22), con ‹ para volver a lo entendido.
    @State private var editingDraft: InboxDraft?
    /// «Otra vez» con lo entendido a la vista: lo que se diga ahora se SUMA a la hoja (recorrido A, paso 4).
    @State private var appendsNextRecording = false
    /// «Lo que dijiste», desde el micro de la barra.
    @State private var showsTranscription = false
    /// Qué registros están marcados en la hoja de varios (`MultiDraftReviewList`). Todo sale marcado.
    @State private var selection = MultiDraftReviewLogic.Selection<PersistentIdentifier>()
    /// La hoja del borrador pidió convertirlo en un gasto de grupo (`DraftGroupConversionFlow`).
    @State private var conversionRequest: DraftGroupConversionRequest?
    /// Lo que pasó a un gasto de grupo: su borrador ya no existe y la fila sale de esta copia, guardada.
    @State private var registeredInGroup: [DraftRegisteredInGroup] = []
    @State private var saveFailed = false
    @State private var trialReported = false
    @State private var selectedDetent: PresentationDetent = .medium
    @State private var showUpgrade = false
    /// «Apuntarlo a mano» (UX 2.2 · L4-3): cuando la voz no puede, Nuevo registro sube encima y, al cerrarse, se cierra
    /// también esta hoja.
    @State private var showManualEntry = false
    /// Live Activities 2.4: salir de Yala pausa la grabación (no hay audio en segundo plano); «Seguir» la retoma.
    @State private var pausedInBackground = false
    @State private var pausedDuration: TimeInterval = 0
    /// «Elegir un audio» (YAL-941): Archivos abierto encima de la hoja.
    @State private var eligeAudio = false
    /// El nombre del audio elegido o compartido que se está leyendo, y su onda. `nil` con lo grabado en vivo.
    @State private var audioLeido: String?
    @State private var nivelesDelAudio: [Double] = []

    /// Para cambiar a la entrada por imagen cuando no hay conexión.
    var onSwitchToImage: (() -> Void)?

    /// Práctica guiada: se llama cuando el paso se cumple (borrador creado o aprobado), con el ID del registro, su
    /// nombre y su tipo (`.transaction` si se aprobó, `.draft` si quedó en la Bandeja).
    var onSetupTrialCompleted: ((PersistentIdentifier, String, PracticeItemKind) -> Void)?

    /// Práctica guiada: «Ahora no».
    var onSetupTrialSkipped: (() -> Void)?

    /// La prueba de cortesía de «Aprender a registrar» (Y23-09): con texto, arriba va la franja «Prueba de cortesía: la
    /// voz, una vez gratis» con «Omitir» en vez de «Ahora no». Su «Omitir» es `onSetupTrialSkipped`.
    var courtesyTrialText: String?
    /// La prueba de cortesía: los borradores de más que dejó una frase con varios gastos (se revisa el primero; los
    /// demás quedan en la Bandeja). Van a «¿Borramos los de prueba?» con los demás.
    var onCourtesyExtraDrafts: (([PersistentIdentifier]) -> Void)?

    private enum Phase: Equatable {
        /// Pidiendo el micro: se ve como escuchando, con Listo apagado.
        case starting
        case listening
        case processing
        case review
        case failure(VoiceEntryFailure)
    }

    private let buttonHeight: CGFloat = 48 // A11Y-DT: tap target de los botones de la hoja

    var body: some View {
        ZStack {
            mainColumn
            // Con «Ver todo» abierto, lo entendido sigue montado debajo pero no se ve ni se toca.
            .opacity(editingDraft == nil ? 1 : 0)
            .allowsHitTesting(editingDraft == nil)
            .accessibilityHidden(editingDraft != nil)

            if let editingDraft {
                InboxDraftEditSheet(
                    draft: editingDraft,
                    onConvertToGroupExpense: { converting, groups in
                        conversionRequest = DraftGroupConversionRequest(draft: converting, groups: groups)
                    },
                    onBack: closeEditor
                )
                .transition(.move(edge: .trailing))
                .zIndex(1)
            }
        }
        .dsAnimation(.easeInOut(duration: 0.25), value: phase, reduceMotion: reduceMotion)
        .yalaScreenBackground(
            SelectorSheetSizing.mediumFirst.background(
                selectedDetent: selectedDetent,
                usesLargeSheets: usesLargeSheets,
                dynamicTypeSize: dynamicTypeSize
            )
        )
        .selectorSheetSizing(.mediumFirst, selectedDetent: $selectedDetent)
        // «Ver todo» abre el editor a pantalla entera dentro de la hoja, y con varios registros la hoja pasa a grande sola,
        // como la de la foto (decisión 80 de la revisión 2.3; hallazgo h-8e4d4771d2): a media altura se veía una fila.
        .onChange(of: needsLargeSheet) { _, large in if large { selectedDetent = .large } }
        .growsSheetToLarge(when: needsLargeSheet)
        .interactiveDismissDisabled(isBusy)
        // Cada fase y cada fallo se anuncia a VoiceOver (decisión 62 de la revisión 2.3).
        .announcesEntryPhase(phaseAnnouncement)
        .onAppear(perform: leerLoCompartido)
        .task { if phase == .starting { await startListening() } }
        .modifier(SelectorDeAudio(abierto: $eligeAudio, alElegir: audioElegido, alCancelar: resumeAfterPause))
        .onDisappear(perform: tearDown)
        .modifier(VoiceLiveActivityHooks(
            scenePhase: scenePhase, phase: phase, liveText: liveText, request: LiveActivities24Voz.shared.peticion,
            onBackground: pauseForBackground, onPhase: reportPhaseToLiveActivity,
            onLiveText: { LiveActivities24Voz.shared.escuchando(duracion: listeningDuration, texto: $0) },
            onRequest: handleLiveActivityRequest))
        // «Convertir a gasto compartido» desde la hoja del borrador, como en la Bandeja (bug del 2026-11-03).
        .draftGroupConversionFlow($conversionRequest, onFinished: afterGroupConversion)
        .sheet(isPresented: $showManualEntry, onDismiss: { dismiss() }) {
            NewTransactionView()
        }
        // Si compra Pro ahí, al volver el micrófono ya escucha (UX 2.2 · L17-9).
        // «Apuntarlo a mano» va al mismo formulario que su botón de los fallos (mejoras necesarias 2.3 · V3).
        .proUpgradeSheet(
            isPresented: $showUpgrade, feature: .voiceInput, context: .proFeature,
            onManualEntry: { showManualEntry = true }
        ) {
            recordAgain()
        }
    }

    /// La cabecera y el contenido. Fuera de lo entendido (que lleva su propio scroll), con el molde de `swiftui-ds.md`:
    /// si cabe se ve igual que siempre; si no cabe (la prueba de cortesía a media altura en un iPhone SE), se desplaza en
    /// vez de cortar la franja por arriba (QA guiado de la 2.3, build 13).
    @ViewBuilder
    private var mainColumn: some View {
        if phase == .review {
            column.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            GeometryReader { proxy in
                ScrollView {
                    column.frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: proxy.size.height, initial: true) { _, alto in altoDeLaHoja = alto }
            }
            // Los botones de la fase no se desplazan: en un iPhone SE a media altura «Cancelar» y «Listo» quedaban
            // cortados por el borde de abajo (YAL-103).
            .safeAreaBar(edge: .bottom, spacing: DS.Spacing.none) {
                phaseButtons
                    .padding(.horizontal, DS.Spacing.xl)
                    .padding(.top, DS.Spacing.sm)
                    .padding(.bottom, DS.Spacing.lg)
            }
        }
    }

    /// Los botones de escuchar, procesar y fallar, fijos al pie. Lo entendido lleva los suyos bajo su propio scroll.
    @ViewBuilder
    private var phaseButtons: some View {
        switch phase {
        case .starting, .listening:
            VStack(spacing: DS.Spacing.sm) {
                if ofreceElegirAudio { botonElegirAudio }
                listeningButtons
            }
        case .processing:
            cancelProcessingButton
        case .failure(let failure):
            VStack(spacing: DS.Spacing.sm) {
                // Un audio ya grabado no necesita el micro.
                if failure == .micPermission, ofreceElegirAudio { botonElegirAudio }
                buttonsRow { failureActions(failure) }
            }
        case .review:
            EmptyView()
        }
    }

    /// Dos botones a la par; con texto de accesibilidad, uno debajo del otro para que ninguno parta su texto.
    private func buttonsRow<Buttons: View>(@ViewBuilder _ buttons: () -> Buttons) -> some View {
        AdaptiveRowStack(spacing: DS.Spacing.md, stackedSpacing: DS.Spacing.sm, content: buttons)
    }

    private var column: some View {
        VStack(spacing: DS.Spacing.none) {
            VStack(spacing: DS.Spacing.none) { header }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { altoDeLaCabecera = $0 }
            content
        }
        .padding(.horizontal, DS.Spacing.xl)
        // Fuera de lo entendido, el margen de abajo lo pone la barra de los botones.
        .padding(.bottom, phase == .review ? DS.Spacing.lg : DS.Spacing.none)
    }

    private var isBusy: Bool {
        phase == .starting || phase == .listening || phase == .processing
    }

    private var isSetupTrial: Bool { onSetupTrialCompleted != nil }

    // MARK: - Cabecera

    /// Cerrar solo cuando no hay un Cancelar abajo; «Ahora no» de la práctica, mientras no haya nada que revisar. En lo
    /// entendido, la barra de B1 (opción A, 2026-11-22): la X a la izquierda, el título al centro y, a la derecha, el
    /// micro que enseña lo que dijiste. Grabando otra vez para sumar, ‹ vuelve a lo entendido.
    @ViewBuilder
    private var header: some View {
        if let courtesyTrialText, let skip = onSetupTrialSkipped {
            CourtesyTrialStrip(text: courtesyTrialText) {
                stopLivePreview()
                recorder.cancelRecording()
                skip()
                dismiss()
            }
            .padding(.top, DS.Spacing.md)
        }
        if !Self.headerRowIsEmpty(
            hasCourtesyStrip: courtesyTrialText != nil, phase: phase, returnsToReview: returnsToReview) {
            // Sin botones que enseñar, el sitio de la fila es para la Gota grande.
            if conGota, phase == .starting || phase == .listening || phase == .processing,
               !returnsToReview, onSetupTrialSkipped == nil {
                Color.clear.frame(height: DS.Spacing.xl)
            } else {
                headerRow
            }
        }
    }

    /// En la prueba de cortesía, escuchando o procesando, la fila de la cabecera no lleva nada: «Omitir» está en la franja
    /// y no hay X ni título. Vacía reservaba ~60 pt, y a media altura en un iPhone de 390 × 844 la franja salía cortada
    /// por arriba (QA guiado de la 2.3, build 13).
    private static func headerRowIsEmpty(hasCourtesyStrip: Bool, phase: Phase, returnsToReview: Bool) -> Bool {
        guard hasCourtesyStrip, !returnsToReview else { return false }
        switch phase {
        case .starting, .listening, .processing: return true
        case .review, .failure: return false
        }
    }

    private var headerRow: some View {
        ZStack {
            if phase == .review {
                Text(reviewTitle)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, DS.Spacing.xxxxl + DS.Spacing.md)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("voice_review_title")
            }
            HStack {
                if returnsToReview {
                    EntrySheetBackButton(action: backToReview)
                        .accessibilityIdentifier("voice_back_to_review")
                } else if phase == .review || isFailure {
                    EntrySheetCloseButton { dismiss() }
                        .accessibilityIdentifier("voice_close")
                }
                Spacer()
                if courtesyTrialText == nil, let skip = onSetupTrialSkipped, phase != .review, phase != .processing {
                    Button(L10n.SetupChecklist.skipStep) {
                        stopLivePreview()
                        recorder.cancelRecording()
                        skip()
                        dismiss()
                    }
                    .font(DS.Typography.label)
                    .frame(minHeight: 44)
                } else if phase == .review, !transcription.isEmpty {
                    saidButton
                }
            }
        }
        .frame(minHeight: 44)
        .padding(.top, DS.Spacing.md)
    }

    /// El micro de la barra: «Lo que dijiste», en un globo.
    private var saidButton: some View {
        Button {
            showsTranscription = true
        } label: {
            Image(systemName: "mic")
                .font(DS.Typography.body.weight(.medium))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44) // A11Y-DT: misma caja que la X
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel(L10n.EstoLei.whatYouSaid)
        .accessibilityIdentifier("voice_said")
        .popover(isPresented: $showsTranscription) {
            VStack(alignment: .leading, spacing: DS.Spacing.sm) {
                Text(L10n.EstoLei.whatYouSaid)
                    .font(DS.Typography.subheadlineEmphasized)
                    .foregroundStyle(.secondary)
                Text(transcription)
                    .font(DS.Typography.body)
                    .italic()
                    .foregroundStyle(.thPrimaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("voice_said_text")
            }
            .padding(DS.Spacing.lg)
            .frame(maxWidth: 320, alignment: .leading)
            .presentationCompactAdaptation(.popover)
        }
    }

    /// Grabando otra vez para sumar a lo entendido: ‹ vuelve ahí sin grabar nada.
    private var returnsToReview: Bool {
        appendsNextRecording && !drafts.isEmpty && (phase == .starting || phase == .listening)
    }

    /// Lo que VoiceOver oye al cambiar de fase: el título y, en un fallo, su porqué. Vacío mientras pide el micro.
    private var phaseAnnouncement: String {
        switch phase {
        case .starting:
            return ""
        case .listening:
            return EntryPhaseFeedbackLogic.announcement(title: L10n.Chat.listening)
        case .processing:
            return EntryPhaseFeedbackLogic.announcement(title: processingTitle)
        case .review:
            return EntryPhaseFeedbackLogic.announcement(
                title: reviewTitle, detail: saveFailed ? L10n.Chat.Draft.saveFailedGeneric : nil)
        case .failure(let failure):
            return EntryPhaseFeedbackLogic.announcement(title: failureTitle(failure), detail: failureMessage(failure))
        }
    }

    private var isFailure: Bool {
        if case .failure = phase { return true }
        return false
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .starting, .listening:
            listeningContent
        case .processing:
            processingContent
        case .review:
            reviewContent
        case .failure(let failure):
            failureContent(failure)
        }
    }

    // MARK: - Escuchando

    private var listeningContent: some View {
        VStack(spacing: DS.Spacing.md) {
            VStack(spacing: DS.Spacing.xs) {
                // La Gota grande pone la oreja y se mueve con la voz (maqueta D1, card YAL-727).
                if conGota {
                    GotaDeEspera(estado: .escucha, lado: ladoDeLaGota(GotaDeVozYFotoLogica.ladoEscucha, resto: GotaDeVozYFotoLogica.restoEscucha),
                                 luz: .vozYFoto, nivel: nivelDeLaVoz)
                        .mascotaContexto(.bienvenida)
                    Text(tituloEscuchando)
                        .font(DS.Typography.title3)
                        .foregroundStyle(.thPrimaryText)
                } else {
                    YalaIAEscuchaTitulo(texto: tituloEscuchando, font: DS.Typography.title3, nivel: nivelDeLaVoz)
                }
                Text(returnsToReview ? L10n.EstoLei.appendNoteVoice : L10n.Chat.voiceHint)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: DS.Spacing.sm) {
                VoiceWaveform(levels: waveLevels, accent: theme.accent, reduceMotion: reduceMotion,
                              height: conGota ? GotaDeVozYFotoLogica.altoOnda : 64)
                VoiceRecordingTimeLabel(duration: listeningDuration, reduceMotion: reduceMotion)
            }
            .padding(.top, conGota ? DS.Spacing.none : DS.Spacing.sm)

            VoiceLiveTranscriptText(text: liveText, reservedHeight: conGota ? GotaDeVozYFotoLogica.altoFrase : 66)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("voice_listening_panel")
        .onChange(of: recorder.recordingDuration) { _, _ in recordWaveLevel() }
    }

    /// La Gota grande de la hoja. Con la mascota apagada, el título y el micro de siempre.
    private var conGota: Bool { appPreferences.muestraMascota(en: .ia) }

    private func ladoDeLaGota(_ base: CGFloat, resto: CGFloat) -> CGFloat {
        GotaDeVozYFotoLogica.lado(base: base, alto: altoDeLaHoja, cabecera: altoDeLaCabecera, resto: resto,
                                  tipoDeLetra: dynamicTypeSize)
    }

    private var tituloEscuchando: String {
        pausedInBackground ? LiveActivities24Texto.Voz.pausa : L10n.Chat.listening
    }

    private var nivelDeLaVoz: Double { pausedInBackground ? 0 : waveLevels.last ?? 0 }

    private var listeningButtons: some View {
        buttonsRow {
            secondaryButton(L10n.Action.cancel, identifier: "voice_cancel", action: cancelListening)
                .accessibilityLabel(L10n.Accessibility.discardRecording)
            if pausedInBackground {
                primaryButton(LiveActivities24Texto.Boton.seguir, isEnabled: true, identifier: "voice_resume") {
                    resumeAfterPause()
                }
            } else {
                primaryButton(L10n.Action.done, isEnabled: phase == .listening, identifier: "voice_done") {
                    Task { await finishListening() }
                }
            }
        }
    }

    private var listeningDuration: TimeInterval {
        if pausedInBackground { return pausedDuration }
        return demoTask != nil ? demoDuration : recorder.recordingDuration
    }

    private var liveText: String {
        demoTask != nil ? demoText : livePreview.text
    }

    /// Un nivel por tick del tiempo de grabación: así la onda corre también en silencio, que no cambia `audioLevel`.
    private func recordWaveLevel() {
        guard phase == .listening, recorder.state == .recording else { return }
        waveLevels = VoiceLiveListeningLogic.appending(recorder.audioLevel, to: waveLevels)
    }

    /// La frase en vivo y la onda se apagan ANTES de parar la grabación: el motor del reconocedor suelta la entrada
    /// antes de que el grabador desactive la sesión de audio.
    private func stopLivePreview() {
        livePreview.stop()
        demoTask?.cancel()
        demoTask = nil
    }

    #if DEBUG
    /// Seam `-uitest-voice-live`: nivel y frase de mentira, palabra a palabra, para ver y probar la hoja sin micro.
    private func startDemoLivePreview() {
        demoTask?.cancel()
        demoDuration = 0
        demoText = ""
        let words = L10n.UITestDemo.Voice.lunchTranscript.split(whereSeparator: \.isWhitespace).map(String.init)
        demoTask = Task { @MainActor in
            let start = Date.now
            while !Task.isCancelled {
                let elapsed = Date.now.timeIntervalSince(start)
                demoDuration = elapsed
                waveLevels = VoiceLiveListeningLogic.appending(VoiceLiveListeningLogic.demoLevel(elapsed: elapsed), to: waveLevels)
                let shown = VoiceLiveListeningLogic.demoWordCount(elapsed: elapsed, totalWords: words.count)
                demoText = words.prefix(shown).joined(separator: " ")
                do {
                    try await Task.sleep(for: .milliseconds(100))
                } catch {
                    return
                }
            }
        }
    }
    #endif

    // MARK: - Procesando

    private var processingContent: some View {
        VStack(spacing: DS.Spacing.md) {
            if conGota {
                VozProcesandoConGota(paso: processingStep, titulo: processingTitle, frase: fraseDicha,
                                     lado: ladoDeLaGota(GotaDeVozYFotoLogica.ladoProcesa, resto: GotaDeVozYFotoLogica.restoProcesa + (audioLeido == nil ? 0 : GotaDeVozYFotoLogica.altoOnda + DS.Spacing.md)))
            } else {
                Text(processingTitle)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                    .contentTransition(.opacity)

                VoiceListeningOrb(
                    isTranscribing: true,
                    duration: recordedDuration,
                    level: 0,
                    accent: theme.accent,
                    reduceMotion: reduceMotion
                )
                .padding(.top, DS.Spacing.sm)
            }
            if audioLeido != nil {
                // La onda es del audio entero y no se mueve: también con «Reducir movimiento».
                VoiceWaveform(levels: nivelesDelAudio, accent: theme.accent, reduceMotion: false,
                              height: GotaDeVozYFotoLogica.altoOnda)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("voice_processing")
    }

    private var cancelProcessingButton: some View {
        Button(L10n.Action.cancel, action: cancelProcessing)
            .font(DS.Typography.body)
            .foregroundStyle(.secondary)
            .frame(minHeight: buttonHeight)
            .accessibilityLabel(L10n.Accessibility.cancelProcessing)
            .accessibilityIdentifier("voice_cancel_processing")
    }

    private var processingTitle: String {
        switch processingStep {
        case 0: audioLeido.map { AudioYaGrabadoTexto.leyendo($0) } ?? L10n.Chat.transcribing
        case 1: L10n.Voice.understanding
        default: L10n.Voice.preparing
        }
    }

    // MARK: - Lo entendido

    private var pendingDrafts: [InboxDraft] {
        drafts.filter { $0.status == .pending }
    }

    /// Lo pasado a un grupo cuenta como guardado (bug del 2026-11-20).
    private var allSaved: Bool {
        DraftGroupConversionReviewLogic.allSaved(
            pending: pendingDrafts.count, drafts: drafts.count, registeredInGroup: registeredInGroup.count)
    }

    /// Las filas que enseña lo entendido: los borradores y lo que ya pasó a un grupo.
    private var rowCount: Int {
        DraftGroupConversionReviewLogic.rowCount(drafts: drafts.count, registeredInGroup: registeredInGroup.count)
    }

    /// Con varios, la hoja elige: se guarda lo marcado y lo demás se queda en la Bandeja. Cuenta también lo que pasó a un
    /// grupo, para que la hoja no cambie de forma al volver del formulario.
    private var isMulti: Bool { rowCount > 1 }

    /// Varios que revisar o «Ver todo» abierto: la hoja va a grande (molde de `ImageSelectionView`).
    private var needsLargeSheet: Bool { (phase == .review && isMulti) || editingDraft != nil }

    private var reviewItems: [MultiDraftReviewLogic.Item<PersistentIdentifier>] {
        MultiDraftReviewLogic.items(for: drafts, defaultCurrency: appPreferences.defaultCurrencyCode.rawValue)
    }

    /// Lo que «Guardar» aprueba: con varios, solo los marcados; con uno, el pendiente.
    private var draftsToSave: [InboxDraft] {
        guard isMulti else { return pendingDrafts }
        // Lo que la lógica da por marcado, no la selección cruda: un incompleto sigue en ella aunque no cuente como
        // marcado (Jürgen, 25-nov-2026), y aprobarlo falla y corta el resto.
        let ids = Set(MultiDraftReviewLogic.toSave(reviewItems, selection).map(\.id))
        return pendingDrafts.filter { ids.contains($0.persistentModelID) }
    }

    private var canSave: Bool {
        isMulti
            ? MultiDraftReviewLogic.canSave(reviewItems, selection)
            : VoiceEntryFlowLogic.canSave(pendingDrafts.map(readiness))
    }

    /// Sin nada más que hacer en la hoja: todo guardado o, con varios, lo marcado ya guardado.
    private var isFinished: Bool {
        isMulti && !drafts.isEmpty ? MultiDraftReviewLogic.isFinished(reviewItems, selection) : allSaved
    }

    private var reviewContent: some View {
        VStack(spacing: DS.Spacing.md) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    if isMulti {
                        if !drafts.isEmpty {
                            MultiDraftReviewList(drafts: drafts, selection: $selection, onShare: {
                                conversionRequest = .init(draft: $0, groups: [$1])
                            }) { openEditor($0) }
                        }
                    } else {
                        ForEach(drafts, id: \.persistentModelID) { draft in
                            VoiceDraftReviewCard(draft: draft, onShare: { conversionRequest = .init(draft: draft, groups: [$0]) }) {
                                openEditor(draft)
                            }
                        }
                    }

                    ForEach(registeredInGroup) { entry in
                        DraftRegisteredInGroupRow(entry: entry)
                    }

                    if let note = inboxNote {
                        Text(note)
                            .font(DS.Typography.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("review_inbox_note")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)

            if saveFailed {
                Text(L10n.Chat.Draft.saveFailedGeneric)
                    .font(DS.Typography.caption)
                    .foregroundStyle(DS.Semantic.errorForeground)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Siempre en una fila, nunca un botón debajo de otro (opción A): con texto grande «Otra vez» se queda en su icono
            // y «Guardar» encoge su texto en una línea.
            HStack(spacing: DS.Spacing.md) {
                if isFinished {
                    primaryButton(L10n.Action.done, isEnabled: true, identifier: "voice_finish") {
                        dismiss()
                    }
                } else {
                    compactSecondaryButton(
                        L10n.EstoLei.again, systemImage: "mic", identifier: "voice_record_again",
                        action: recordAgainTapped)
                    primaryButton(saveTitle, isEnabled: canSave, identifier: "voice_save", singleLine: true, action: saveAll)
                }
            }
        }
        .padding(.top, DS.Spacing.xs)
        .onChange(of: drafts.map(\.persistentModelID), initial: true) { _, ids in selection.sync(with: ids) }
    }

    /// Con varios y alguno sin marcar, la hoja dice que esos siguen en la Bandeja; si no, el aviso de siempre.
    private var inboxNote: String? {
        if isMulti, MultiDraftReviewLogic.leavesUnmarkedInInbox(reviewItems, selection) {
            return L10n.Voice.reviewLeftInInbox
        }
        return allSaved ? nil : L10n.Voice.reviewInboxNote
    }

    private var reviewTitle: String {
        if allSaved { return L10n.Chat.Draft.savedBadge }
        return rowCount > 1 ? L10n.Voice.reviewTitleMany(rowCount) : L10n.Voice.reviewTitle
    }

    /// Con varios, cuántos marcados y cuánto suman («Guardar 5 · S/ 224.81»); sin cifra si mezclan divisas.
    private var saveTitle: String {
        guard isMulti else {
            return pendingDrafts.count > 1 ? L10n.Voice.saveMany(pendingDrafts.count) : L10n.Chat.Draft.saveButton
        }
        let toSave = MultiDraftReviewLogic.toSave(reviewItems, selection)
        guard !toSave.isEmpty else { return L10n.Chat.Draft.saveButton }
        guard let code = MultiDraftReviewLogic.sharedCurrency(toSave) else { return L10n.Voice.saveMany(toSave.count) }
        let amount = appPreferences.currency(
            MultiDraftReviewLogic.saveTotal(reviewItems, selection), currencyCode: code, forceFullPrecision: true)
        return L10n.Voice.reviewSaveSelected(toSave.count, amount: amount)
    }

    private func readiness(_ draft: InboxDraft) -> VoiceDraftReadiness {
        VoiceDraftReadiness(
            hasAmount: draft.amount != nil,
            hasAccount: draft.account != nil,
            accountIsArchived: draft.account?.isArchived ?? false,
            hasSubcategory: draft.subcategory != nil,
            isFutureDate: DraftFutureDateLogic.isFuture(draft.effectiveDate)
        )
    }

    // MARK: - Fallo

    private func failureContent(_ failure: VoiceEntryFailure) -> some View {
        VStack(spacing: DS.Spacing.md) {
            Image(systemName: failureIcon(failure))
                .font(DS.Typography.title)
                .foregroundStyle(DS.Semantic.warningForeground)
                .frame(width: 72, height: 72) // A11Y-DT: disco del icono del fallo
                .background(Circle().fill(DS.Semantic.warningBackground))
                .accessibilityHidden(true)
                .padding(.top, DS.Spacing.sm)

            VStack(spacing: DS.Spacing.xs) {
                Text(failureTitle(failure))
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("voice_failure_title")
                Text(failureMessage(failure))
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("voice_failure")
    }

    @ViewBuilder
    private func failureActions(_ failure: VoiceEntryFailure) -> some View {
        switch failure {
        case .micPermission:
            secondaryButton(L10n.Voice.enterManually, identifier: "voice_enter_manually") { showManualEntry = true }
            primaryButton(L10n.Voice.openSettings, isEnabled: true, identifier: "voice_open_settings", action: openSystemSettings)
        case .trialUsedUp:
            secondaryButton(L10n.Action.close, identifier: "voice_failure_close") { dismiss() }
            primaryButton(L10n.Voice.trialSeePro, isEnabled: true, identifier: "voice_trial_see_pro") { showUpgrade = true }
        case .serviceUnavailable, .dailyLimit:
            secondaryButton(L10n.Action.close, identifier: "voice_failure_close") { dismiss() }
            primaryButton(L10n.Voice.enterManually, isEnabled: true, identifier: "voice_enter_manually") { showManualEntry = true }
        case .audioUnreadable, .audioTooLong:
            secondaryButton(AudioYaGrabadoTexto.grabar, identifier: "voice_record_again", action: recordAgainTapped)
            primaryButton(AudioYaGrabadoTexto.elegirOtro, isEnabled: true, identifier: "voice_choose_audio", action: abrirArchivos)
        case .noConnection where audioLeido != nil && pendingAudioData != nil:
            secondaryButton(L10n.Voice.enterManually, identifier: "voice_enter_manually") { showManualEntry = true }
            primaryButton(L10n.Action.retry, isEnabled: true, identifier: "voice_retry", action: retryProcessing)
        case .noConnection:
            if let switchToImage = onSwitchToImage {
                secondaryButton(L10n.Voice.tryImage, identifier: "voice_try_image") {
                    dismiss()
                    switchToImage()
                }
            }
            primaryButton(L10n.Voice.recordAgain, isEnabled: true, identifier: "voice_record_again", action: recordAgainTapped)
        case .noVoice where audioLeido != nil, .noAmount where audioLeido != nil:
            secondaryButton(L10n.Voice.enterManually, identifier: "voice_enter_manually") { showManualEntry = true }
            primaryButton(AudioYaGrabadoTexto.elegirOtro, isEnabled: true, identifier: "voice_choose_audio", action: abrirArchivos)
        case .noVoice, .noAmount:
            secondaryButton(L10n.Voice.enterManually, identifier: "voice_enter_manually") { showManualEntry = true }
            primaryButton(L10n.Voice.recordAgain, isEnabled: true, identifier: "voice_record_again", action: recordAgainTapped)
        case .generic, .saveFailed, .busy:
            if failure.retriesSameAudio, pendingAudioData != nil {
                secondaryButton(L10n.Voice.recordAgain, identifier: "voice_record_again", action: recordAgainTapped)
                primaryButton(L10n.Action.retry, isEnabled: true, identifier: "voice_retry", action: retryProcessing)
            } else {
                primaryButton(L10n.Voice.recordAgain, isEnabled: true, identifier: "voice_record_again", action: recordAgainTapped)
            }
        }
    }

    private func failureIcon(_ failure: VoiceEntryFailure) -> String {
        switch failure {
        case .noConnection: "wifi.slash"
        case .micPermission: "mic.slash"
        case .noVoice: "waveform.slash"
        case .noAmount: "questionmark"
        case .trialUsedUp: "sparkles"
        case .busy: "hourglass"
        case .dailyLimit: "calendar"
        case .audioUnreadable: "waveform.slash"
        case .audioTooLong: "clock"
        case .serviceUnavailable, .saveFailed, .generic: "exclamationmark"
        }
    }

    private func failureTitle(_ failure: VoiceEntryFailure) -> String {
        switch failure {
        case .noConnection: L10n.Voice.failureNoConnectionTitle
        case .micPermission: L10n.Voice.failureMicTitle
        case .noVoice: L10n.Voice.failureNoVoiceTitle
        case .noAmount: L10n.Voice.failureNoAmountTitle
        case .trialUsedUp: L10n.Voice.failureTrialUsedUpTitle
        case .busy: L10n.Voice.failureBusyTitle
        case .dailyLimit: L10n.Voice.failureDailyLimitTitle
        case .audioUnreadable: AudioYaGrabadoTexto.noSeLeeTitulo
        case .audioTooLong: AudioYaGrabadoTexto.muyLargoTitulo
        case .serviceUnavailable, .saveFailed, .generic: L10n.Voice.failureGenericTitle
        }
    }

    private func failureMessage(_ failure: VoiceEntryFailure) -> String {
        switch failure {
        case .noConnection: L10n.Voice.errorNoConnection
        case .micPermission: L10n.Voice.errorMicPermission
        case .noVoice: L10n.Voice.failureNoVoiceMessage
        case .noAmount: L10n.Voice.failureNoAmountMessage
        case .serviceUnavailable: L10n.Voice.errorNoApiKey
        case .saveFailed: L10n.Voice.errorSaveFailed
        case .generic: L10n.Voice.failureGenericMessage
        case .trialUsedUp: L10n.Voice.failureTrialUsedUpMessage
        case .busy: L10n.Voice.failureBusyMessage
        case .dailyLimit: L10n.Voice.failureDailyLimitMessage
        case .audioUnreadable: AudioYaGrabadoTexto.noSeLeeMensaje
        case .audioTooLong: AudioYaGrabadoTexto.muyLargoMensaje
        }
    }

    private func openSystemSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsURL)
    }

    // MARK: - Botones

    /// `singleLine`: en la fila de «Esto entendí» el texto no se parte («Guardar 2 · S/ 20.00»), encoge.
    private func primaryButton(
        _ title: String,
        isEnabled: Bool,
        identifier: String,
        singleLine: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.body.weight(.semibold))
                .lineLimit(singleLine ? 1 : 2)
                .minimumScaleFactor(singleLine ? 0.7 : 1)
                .multilineTextAlignment(.center)
                // Apagado se VE apagado: con fondo explícito, `.disabled` no atenúa nada (#348).
                .foregroundStyle(isEnabled ? theme.onAccent : Color.secondary)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .padding(.horizontal, DS.Spacing.sm)
                .background(
                    Capsule().fill(isEnabled ? theme.accent : DS.Semantic.disabledForeground.opacity(0.35))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityIdentifier(identifier)
    }

    private func secondaryButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(DS.Typography.body.weight(.medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.thPrimaryText)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .padding(.horizontal, DS.Spacing.sm)
                .background(Capsule().fill(Color(.tertiarySystemFill)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    /// El secundario de «Esto entendí»: icono y texto a su medida, al lado de «Guardar»; con texto de accesibilidad, solo
    /// el icono (`EstoLeiLogic.secondaryShowsTitle`).
    private func compactSecondaryButton(
        _ title: String, systemImage: String, identifier: String, action: @escaping () -> Void
    ) -> some View {
        let showsTitle = EstoLeiLogic.secondaryShowsTitle(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
        return Button(action: action) {
            HStack(spacing: DS.Spacing.xs) {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
                if showsTitle {
                    Text(title)
                        .lineLimit(1)
                }
            }
            .font(DS.Typography.body.weight(.medium))
            .foregroundStyle(.thPrimaryText)
            .frame(minWidth: buttonHeight, minHeight: buttonHeight)
            .padding(.horizontal, showsTitle ? DS.Spacing.lg : DS.Spacing.sm)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
            .contentShape(Capsule())
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Un audio ya grabado (YAL-941)

    /// No en la práctica guiada ni en la prueba de cortesía: ahí se aprende a dictar.
    private var ofreceElegirAudio: Bool { !isSetupTrial && onSetupTrialSkipped == nil && courtesyTrialText == nil }

    private var botonElegirAudio: some View {
        Button(action: abrirArchivos) {
            Label(AudioYaGrabadoTexto.elegir, systemImage: "waveform.badge.plus")
                .font(DS.Typography.body.weight(.medium))
                .foregroundStyle(theme.accent)
                .frame(minHeight: 44) // A11Y-DT: tap target
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(phase == .starting)
        .accessibilityIdentifier("voice_choose_audio")
    }

    /// La hoja se abrió por un audio compartido: se lee en vez de escuchar. En `onAppear` y no en el `.task`, para que no
    /// asome «Escuchando…» antes de «Leyendo «…»». Si el archivo ya no está (retirado por viejo), la hoja escucha.
    private func leerLoCompartido() {
        guard phase == .starting, let url = navigation.pendingSharedAudioURL else { return }
        navigation.pendingSharedAudioURL = nil
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        leerCopia(de: url, nombre: AudioCompartidoCola.nombreOriginal(url))
        // Se retira en cuanto hay copia: si se quedara, la recuperación volvería a abrirlo al volver a Yala.
        AudioCompartidoLogic.borrar(url)
    }

    /// Mientras se elige, la grabación espera en pausa: cancelar Archivos la retoma donde estaba.
    private func abrirArchivos() {
        pauseForBackground()
        eligeAudio = true
    }

    private func audioElegido(_ resultado: Result<URL, Error>) {
        stopLivePreview()
        recorder.cancelRecording()
        pausedInBackground = false
        LiveActivities24Voz.shared.cerrar()
        switch resultado {
        case .success(let url):
            let conPermiso = url.startAccessingSecurityScopedResource()
            defer { if conPermiso { url.stopAccessingSecurityScopedResource() } }
            leerCopia(de: url, nombre: url.lastPathComponent)
        case .failure(let error):
            #if DEBUG
            print("VoiceRecordingView: Error choosing audio: \(error)")
            #endif
            phase = .failure(.audioUnreadable)
        }
    }

    /// El original puede ser de otra app o de la cola compartida: se lee una copia propia, que se borra al convertirla.
    private func leerCopia(de url: URL, nombre: String) {
        let copia = FileManager.default.temporaryDirectory
            .appendingPathComponent("elegido_\(UUID().uuidString)").appendingPathExtension(url.pathExtension)
        do {
            try FileManager.default.copyItem(at: url, to: copia)
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error copying audio: \(error)")
            #endif
            phase = .failure(.audioUnreadable)
            return
        }
        audioLeido = nombre
        nivelesDelAudio = []
        fraseDicha = ""
        pendingAudioData = nil
        saveFailed = false
        processingStep = 0
        phase = .processing
        processingTask = Task { await leerAudio(copia) }
    }

    /// Convierte el audio a lo que graba la hoja y sigue por su mismo camino (`processAudio`).
    private func leerAudio(_ copia: URL) async {
        defer { AudioCompartidoLogic.borrar(copia) }
        do {
            let listo = try await AudioCompartidoLogic.preparar(copia)
            guard !Task.isCancelled else { return }
            nivelesDelAudio = listo.niveles
            recordedDuration = listo.duracion
            pendingAudioData = listo.datos
            guard networkMonitor.isConnected else {
                phase = .failure(.noConnection)
                return
            }
            await processAudio(listo.datos)
        } catch let error as AudioCompartidoError {
            guard !Task.isCancelled else { return }
            phase = .failure(VoiceEntryFlowLogic.failure(for: error))
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failure(.audioUnreadable)
        }
    }

    // MARK: - Grabar

    private func startListening() async {
        saveFailed = false
        audioLeido = nil
        guard networkMonitor.isConnected else {
            phase = .failure(.noConnection)
            return
        }
        phase = .starting
        waveLevels = []
        #if DEBUG
        if UITestHooks.voiceResult != nil {
            phase = .listening
            if UITestHooks.voiceLivePreview { startDemoLivePreview() }
            LiveActivities24Voz.shared.empezar()
            return
        }
        #endif
        do {
            try await recorder.startRecording()
            phase = .listening
            livePreview.start(languageCode: appPreferences.voiceLanguage.isoCode)
            LiveActivities24Voz.shared.empezar()
            DS.Haptic.medium()
        } catch let error as RecordingError {
            phase = .failure(VoiceEntryFlowLogic.failure(for: error))
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error starting recording: \(error)")
            #endif
            phase = .failure(.generic)
        }
    }

    private func finishListening() async {
        recordedDuration = listeningDuration
        // En pausa la frase en vivo ya se borró: no hay ninguna que enseñar.
        fraseDicha = liveText
        pausedInBackground = false
        stopLivePreview()
        #if DEBUG
        if UITestHooks.voiceResult != nil {
            startProcessing(Data())
            return
        }
        #endif
        do {
            let audioData = try await recorder.stopRecording()
            DS.Haptic.light()
            pendingAudioData = audioData
            startProcessing(audioData)
        } catch let error as RecordingError {
            phase = .failure(VoiceEntryFlowLogic.failure(for: error))
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error stopping recording: \(error)")
            #endif
            phase = .failure(.generic)
        }
    }

    /// Cancelar mientras escucha descarta sin transcribir y cierra: no hay otra cosa que hacer en esta hoja. Grabando
    /// otra vez para sumar, vuelve a lo entendido.
    private func cancelListening() {
        stopLivePreview()
        recorder.cancelRecording()
        pausedInBackground = false
        LiveActivities24Voz.shared.cerrar()
        if returnsToReview {
            backToReview()
        } else {
            dismiss()
        }
    }

    /// «Otra vez»: con lo entendido a la vista, se graba otra vez y lo nuevo se SUMA a la hoja (recorrido A, paso 4). Ya
    /// no se borra nada, así que no hay que preguntar (sustituye a la decisión 81 de la revisión 2.3 en esta hoja).
    private func recordAgainTapped() {
        if phase == .review, !drafts.isEmpty {
            appendsNextRecording = true
            pendingAudioData = nil
            saveFailed = false
            Task { await startListening() }
        } else {
            recordAgain()
        }
    }

    /// ‹ grabando otra vez: suelta el micro y vuelve a lo entendido sin sumar nada.
    private func backToReview() {
        stopLivePreview()
        if recorder.state == .recording {
            recorder.cancelRecording()
        }
        appendsNextRecording = false
        phase = .review
    }

    // MARK: - Pausa y tarjeta (Live Activities 2.4)

    /// Salir de Yala con la grabación en marcha la pausa: sin audio en segundo plano, iOS la cortaría.
    private func pauseForBackground() {
        guard phase == .listening, !pausedInBackground else { return }
        pausedDuration = listeningDuration
        pausedInBackground = true
        stopLivePreview()
        recorder.pauseRecording()
        LiveActivities24Voz.shared.pausada(duracion: pausedDuration)
    }

    /// «Seguir» (en la hoja o en la tarjeta): la misma grabación, desde donde se quedó.
    private func resumeAfterPause() {
        guard pausedInBackground else { return }
        if recorder.state == .recording {
            do {
                try recorder.resumeRecording()
            } catch {
                #if DEBUG
                print("VoiceRecordingView: Error resuming recording: \(error)")
                #endif
                pausedInBackground = false
                recorder.cancelRecording()
                phase = .failure(.generic)
                return
            }
            livePreview.start(languageCode: appPreferences.voiceLanguage.isoCode)
        }
        #if DEBUG
        if UITestHooks.voiceResult != nil, UITestHooks.voiceLivePreview { startDemoLivePreview() }
        #endif
        pausedInBackground = false
        LiveActivities24Voz.shared.reanudada(duracion: pausedDuration)
        DS.Haptic.medium()
    }

    private func handleLiveActivityRequest() {
        guard let request = LiveActivities24Voz.shared.consumir() else { return }
        switch request {
        case .seguir:
            resumeAfterPause()
        case .listo:
            guard phase == .listening, !pausedInBackground else { return }
            Task { await finishListening() }
        case .cancelar:
            guard phase == .listening || phase == .starting else { return }
            cancelListening()
        }
    }

    /// Lo entendido queda en la Bandeja: la tarjeta lo dice 2 minutos. Un fallo, también.
    private func reportPhaseToLiveActivity(_ newPhase: Phase) {
        switch newPhase {
        case .review:
            LiveActivities24Voz.shared.terminar(resumen: liveActivitySummary)
        case .failure:
            LiveActivities24Voz.shared.terminar(resumen: nil)
        case .starting, .listening, .processing:
            break
        }
    }

    private var liveActivitySummary: String {
        guard let first = drafts.first else { return "" }
        let amount = AmountPrivacy.text(YalaFormatterStatic.currency(
            value: abs(first.amount ?? 0), currencyCode: first.displayCurrencyCode ?? "", isEstimate: false),
            hidden: appPreferences.tapaMontos)
        let base = [amount, first.note].filter { !$0.isEmpty }.joined(separator: " · ")
        return drafts.count > 1 ? "\(base) (+\(drafts.count - 1))" : base
    }

    // MARK: - «Ver todo»

    /// El editor completo del borrador, empujado dentro de esta hoja (opción A).
    private func openEditor(_ draft: InboxDraft) {
        dsWithAnimation(reduceMotion) {
            editingDraft = draft
        }
    }

    /// ‹ del editor (o lo que lo cierra: guardar, descartar, pasar a un grupo). Si el borrador se borró, sin animación:
    /// el editor saliente no puede volver a pintarse con un modelo borrado (`swiftui-ds.md`, modelos borrados).
    private func closeEditor() {
        let deleted = editingDraft.map { $0.isDeleted || $0.modelContext == nil } ?? false
        if deleted || reduceMotion {
            editingDraft = nil
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                editingDraft = nil
            }
        }
        afterDetails()
    }

    /// Lo que se borra al grabar otra vez son los borradores pendientes de ESTA grabación: si se quedaran, la Bandeja
    /// acabaría con el mismo gasto dos veces. Los ya guardados no se tocan.
    private func recordAgain() {
        for draft in pendingDrafts {
            modelContext.delete(draft)
        }
        if !pendingDrafts.isEmpty {
            do {
                try modelContext.save()
            } catch {
                #if DEBUG
                print("VoiceRecordingView: Error discarding drafts to record again: \(error)")
                #endif
            }
        }
        drafts = []
        registeredInGroup = []
        transcription = ""
        pendingAudioData = nil
        Task { await startListening() }
    }

    // MARK: - Procesar

    private func startProcessing(_ audioData: Data) {
        processingStep = 0
        phase = .processing
        processingTask = Task {
            await processAudio(audioData)
        }
    }

    private func retryProcessing() {
        guard let audioData = pendingAudioData else { return }
        startProcessing(audioData)
    }

    /// Cancelar a media transcripción cierra la hoja: la petición en curso termina sola y su resultado se ignora. Sumando
    /// a lo entendido, vuelve ahí.
    private func cancelProcessing() {
        processingTask?.cancel()
        processingTask = nil
        if appendsNextRecording, !drafts.isEmpty {
            appendsNextRecording = false
            phase = .review
        } else {
            dismiss()
        }
    }

    private func processAudio(_ audioData: Data) async {
        // Telemetría propia: «usó esta función» (uno al día). Cuenta el intento, salga o no la lectura.
        MetricsService.used(.notaDeVoz)
        do {
            let (text, parsedTransactions) = try await understand(audioData)
            guard !Task.isCancelled else { return }

            let validTransactions = parsedTransactions.filter { $0.amount != nil }
            guard !validTransactions.isEmpty else {
                phase = .failure(.noAmount)
                return
            }

            processingStep = 2
            await dejarVerElPapel()
            guard !Task.isCancelled else { return }

            // Foto de los pendientes ANTES de crear los nuevos, para que el auto-insert de SwiftData no se cuele en la
            // deduplicación.
            let existingDrafts = fetchPendingDrafts()

            let newDrafts = validTransactions.map { parsed in
                createInboxDraft(from: parsed, transcription: text, insertInContext: false, batchCount: validTransactions.count)
            }
            let uniqueDrafts = DraftDeduplicationService.deduplicate(newDrafts: newDrafts, existingDrafts: existingDrafts)
            // Si todos parecen duplicados, son los propios (SwiftData pudo insertarlos ya).
            let created = uniqueDrafts.isEmpty ? newDrafts : uniqueDrafts
            #if DEBUG
            if UITestHooks.voiceResult != nil { assignUITestDemoAccount(to: created) }
            #endif
            for draft in created {
                modelContext.insert(draft)
            }
            do {
                try modelContext.save()
            } catch {
                #if DEBUG
                print("VoiceRecordingView: Error saving drafts: \(error)")
                #endif
                phase = .failure(.saveFailed)
                return
            }

            pendingAudioData = nil
            if appendsNextRecording, !drafts.isEmpty {
                // «Otra vez»: lo nuevo se suma a lo entendido, sin repetir lo que ya se enseña.
                appendsNextRecording = false
                drafts = EstoLeiLogic.appended(drafts, created, id: { $0.persistentModelID })
                transcription = EstoLeiLogic.joinedTranscription(transcription, text)
                phase = .review
                DS.Haptic.success()
                return
            }
            appendsNextRecording = false
            // La práctica guiada es de UN registro: se revisa el primero; los demás quedan en la Bandeja, como antes.
            drafts = isSetupTrial ? Array(created.prefix(1)) : created
            if isSetupTrial, created.count > 1 { onCourtesyExtraDrafts?(created.dropFirst().map(\.persistentModelID)) }
            transcription = text
            phase = .review
            DS.Haptic.success()
        } catch let error as TranscriptionError {
            if let detail = VoiceEntryFlowLogic.canaryDetail(for: error) {
                MetricsService.canaryOnce(.aiEntryReadFailed, key: detail, detail: detail)
            }
            phase = .failure(VoiceEntryFlowLogic.failure(for: error, isConnected: networkMonitor.isConnected))
        } catch let error as ParserError {
            if let detail = VoiceEntryFlowLogic.canaryDetail(for: error) {
                MetricsService.canaryOnce(.aiEntryReadFailed, key: detail, detail: detail)
            }
            phase = .failure(VoiceEntryFlowLogic.failure(for: error, isConnected: networkMonitor.isConnected))
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error processing audio: \(error)")
            #endif
            phase = .failure(VoiceEntryFlowLogic.failure(forUnknownErrorWhenConnected: networkMonitor.isConnected))
        }
    }

    /// La Gota trae el papel: preparar el registro es instantáneo y sin esto no se vería. Va antes de crear los borradores,
    /// así cancelar aquí no deja nada en la Bandeja. Con la mascota apagada, sin espera.
    private func dejarVerElPapel() async {
        guard conGota else { return }
        do {
            try await Task.sleep(for: GotaDeVozYFotoLogica.pausaAlTraerElPapel)
        } catch {
            // Cancelado: quien llama lo mira.
        }
    }

    /// Transcribe y lee el audio: el texto dicho y los registros que contiene.
    private func understand(_ audioData: Data) async throws -> (text: String, parsed: [ParsedTransaction]) {
        #if DEBUG
        if let profile = UITestHooks.voiceResult {
            // `trial-used-up`: el gateway contesta que el cupo de prueba de voz se agotó (403 yala_trial_exhausted).
            // Sin red la lectura es instantánea: con un audio elegido o compartido, un momento para ver «Leyendo «…»».
            if audioLeido != nil { try await Task.sleep(for: .seconds(6)) }
            if profile == "trial-used-up" { throw TranscriptionError.networkError(ProxyErrorMapper.trialExhaustedResponse()) }
            return uiTestResult(profile)
        }
        #endif
        processingStep = 0
        let (subcategoriesForKeywords, _) = fetchSubcategoryNames()
        let result = try await voiceTranscriptionService.transcribe(
            audioData: audioData,
            language: appPreferences.voiceLanguage,
            keywords: VoiceTranscriptionKeywords.terms(merchants: fetchFrequentMerchantNames(), subcategories: subcategoriesForKeywords)
        )
        guard !Task.isCancelled else { return (result.text, []) }

        processingStep = 1
        let (expenseSubcategories, incomeSubcategories) = fetchSubcategoryNames()
        let parsed = try await transcriptionParserService.parseMultiple(
            text: result.text,
            expenseSubcategories: expenseSubcategories,
            incomeSubcategories: incomeSubcategories,
            currency: ParserCurrencyContext.load(mainCurrency: appPreferences.defaultCurrencyCode.rawValue, context: modelContext)
        )
        return (result.text, parsed)
    }

    #if DEBUG
    /// `-uitest-voice-result`: lo que la hoja «entiende» sin red, resuelto contra los datos sembrados para que la
    /// cuenta y la subcategoría casen (la divisa principal si hay una cuenta en ella; Restaurantes si existe).
    private func uiTestResult(_ profile: String) -> (text: String, parsed: [ParsedTransaction]) {
        let currency = fetchFirstActiveAccountCurrency()
        let expenseNames = fetchSubcategoryNames().expense.sorted()
        let subcategory = expenseNames.first { $0.hasPrefix("Restaurant") } ?? expenseNames.first
        // El taxi va a su subcategoría de transporte («Taxis y apps» si está sembrada), no a la de la comida.
        let taxiSubcategory = UITestDemoSubcategoryLogic.taxiSubcategory(among: expenseNames, fallback: subcategory)
        let confidence = ParsedTransaction.TransactionConfidence(amount: 1, date: 1, merchant: 1, subcategory: 1, tags: 1)
        func expense(_ note: String, _ amount: Decimal, subcategory: String?) -> ParsedTransaction {
            ParsedTransaction(
                amount: amount, date: Date.now, note: note, isExpense: true, subcategoryHint: subcategory,
                tagHints: [], currencyHint: currency, confidence: confidence
            )
        }
        // En el idioma de la app: en español, el texto de siempre (el que leen los XCUITest).
        let lunch = L10n.UITestDemo.Voice.lunchTranscript
        switch profile {
        case "incomplete":
            return (lunch, [expense(L10n.UITestDemo.Voice.lunchNote, 25, subcategory: nil)])
        case "two":
            return (
                L10n.UITestDemo.Voice.twoTranscript,
                [
                    expense(L10n.UITestDemo.Voice.taxiNote, 12, subcategory: taxiSubcategory),
                    expense(L10n.UITestDemo.Voice.coffeeNote, 8, subcategory: subcategory),
                ]
            )
        default:
            return (lunch, [expense(L10n.UITestDemo.Voice.lunchNote, 25, subcategory: subcategory)])
        }
    }

    /// Con varias cuentas en la divisa (la semilla `ficha`) la regla real no elige; la demo dice «on my card».
    private func assignUITestDemoAccount(to drafts: [InboxDraft]) {
        guard drafts.contains(where: { $0.account == nil }), let currency = fetchFirstActiveAccountCurrency() else { return }
        let accounts: [Account]
        do {
            accounts = try modelContext.fetch(FetchDescriptor<Account>())
        } catch {
            print("VoiceRecordingView: Error fetching accounts for the UI-test seam: \(error)")
            return
        }
        guard let account = UITestDemoAccountLogic.account(for: .voice, among: accounts, currencyCode: currency) else { return }
        for draft in drafts where draft.account == nil {
            draft.account = account
            draft.needsUserInput.removeAll { $0 == DraftInputRequirement.account }
        }
    }

    private func fetchFirstActiveAccountCurrency() -> String? {
        let descriptor = FetchDescriptor<Account>(
            predicate: #Predicate<Account> { account in account.isArchived == false && account.isSystemAccount == false },
            sortBy: [SortDescriptor(\.name)]
        )
        do {
            let codes = try modelContext.fetch(descriptor).map(\.currencyCode)
            let preferred = appPreferences.defaultCurrencyCode.rawValue
            return codes.contains(preferred) ? preferred : codes.first
        } catch {
            print("VoiceRecordingView: Error fetching accounts for the UI-test seam: \(error)")
            return nil
        }
    }
    #endif

    // MARK: - Guardar

    /// Aprueba los pendientes por el mismo camino que la Bandeja: transacción, memoria del comercio, widgets y avisos de
    /// presupuesto. Si uno falla, los anteriores ya quedaron guardados y el resto sigue pendiente.
    private func saveAll() {
        saveFailed = false
        DraftService.shared.setContext(modelContext)
        for draft in draftsToSave {
            do {
                let transaction = try DraftService.shared.approveDraft(draft, currencyConverter: currencyConverter)
                reportTrial(id: transaction.persistentModelID, name: draft.note, kind: .transaction)
            } catch {
                #if DEBUG
                print("VoiceRecordingView: Error approving draft: \(error)")
                #endif
                saveFailed = true
                break
            }
        }
        if !saveFailed {
            DS.Haptic.success()
        }
    }

    /// Tras el formulario de grupo: el borrador convertido sale marcado como guardado (de su copia: el borrador ya no
    /// está) y el aviso dice adónde fue. Cancelado, nada cambia.
    private func afterGroupConversion(_ outcome: DraftGroupConversionOutcome?) {
        if let registered = outcome?.registered {
            let ids = DraftGroupConversionReviewLogic.registered(registeredInGroup.map(\.id), adding: registered.id)
            if ids.count > registeredInGroup.count { registeredInGroup.append(registered) }
        }
        afterDetails()
        if let group = outcome?.group {
            DraftGroupConversion.announce(group, navigation: navigation) { dismiss() }
        }
    }

    /// Al volver del formulario completo: si allí se aprobó, la fila ya sale guardada. Si se rechazó o se borró, sale
    /// de la lista; y si no queda ninguno, la hoja ya no tiene nada que enseñar.
    private func afterDetails() {
        // Tras guardar el borrado, `isDeleted` vuelve a `false` y el modelo se queda sin contexto: se miran los dos, y
        // antes de leer nada más del borrador (leer uno borrado aborta en el teléfono).
        drafts.removeAll { $0.isDeleted || $0.modelContext == nil || $0.status == .rejected }
        if let approved = drafts.first(where: { $0.status == .approved }), let transaction = approved.approvedTransaction {
            reportTrial(id: transaction.persistentModelID, name: approved.note, kind: .transaction)
        }
        if DraftGroupConversionReviewLogic.closesEmpty(drafts: drafts.count, registeredInGroup: registeredInGroup.count) {
            dismiss()
        }
    }

    // MARK: - Práctica guiada y cierre

    private func reportTrial(id: PersistentIdentifier, name: String, kind: PracticeItemKind) {
        guard let callback = onSetupTrialCompleted, !trialReported else { return }
        trialReported = true
        callback(id, name, kind)
    }

    /// Al cerrar: suelta el micro si seguía abierto, corta lo que se estuviera procesando y, en la práctica guiada, da
    /// el paso por cumplido con el borrador que quedó en la Bandeja.
    private func tearDown() {
        LiveActivities24Voz.shared.cerrar()
        stopLivePreview()
        if recorder.state == .recording {
            recorder.cancelRecording()
        }
        processingTask?.cancel()
        processingTask = nil
        // Cerrar sin guardar: lo entendido queda en la Bandeja, y el aviso lo dice con «Ver» (recorrido A, paso 5).
        if EstoLeiLogic.showsInboxNoticeOnClose(pendingCount: pendingDrafts.count, isSetupTrial: isSetupTrial) {
            EstoLeiInboxNotice.show(message: L10n.EstoLei.inboxNoticeVoice)
        }
        if let pending = pendingDrafts.first {
            reportTrial(id: pending.persistentModelID, name: pending.note, kind: .draft)
        }
    }

    // MARK: - Borradores

    private func createInboxDraft(
        from parsed: ParsedTransaction, transcription: String, insertInContext: Bool = true, batchCount: Int = 1
    ) -> InboxDraft {
        // Importe con signo: negativo es gasto.
        var amountDouble: Double?
        if let amount = parsed.amount {
            let value = NSDecimalNumber(decimal: amount).doubleValue
            amountDouble = parsed.isExpense ? -abs(value) : abs(value)
        }

        var matchedAccount: Account?
        var needsUserInputFields = ["account", "subcategory"]

        // El medio de pago que el usuario nombró («con yape», «en efectivo») manda sobre la divisa: es la misma regla
        // que el chat (`PaymentMethodAccountLogic`).
        let mention = PaymentMethodAccountLogic.mention(
            hint: parsed.paymentHint, hintAnswered: parsed.paymentHintAnswered, sourceText: transcription, batchCount: batchCount)
        if let mention {
            matchedAccount = DraftBuilder.findAccount(
                paymentMention: mention, dictatedCurrency: parsed.currencyHint,
                in: DraftBuilder.fetchActiveAccounts(context: modelContext))
            if matchedAccount != nil {
                needsUserInputFields.removeAll { $0 == "account" }
            }
        }

        if matchedAccount == nil, let currencyHint = parsed.currencyHint, !currencyHint.isEmpty {
            // La regla común de las capturas (`DraftBuilder.findAccount`): la voz tenía su copia y no quitaba las cuentas de
            // sistema de Grupos (entrega 3 de la tarjeta con varias divisas).
            matchedAccount = DraftBuilder.findAccount(byCurrency: currencyHint, context: modelContext)
            if matchedAccount != nil {
                needsUserInputFields.removeAll { $0 == "account" }
            }
        }

        var matchedSubcategory: Subcategory?
        if let hint = parsed.subcategoryHint, !hint.isEmpty {
            matchedSubcategory = findSubcategory(matching: hint, isExpense: parsed.isExpense)
            if matchedSubcategory != nil {
                needsUserInputFields.removeAll { $0 == "subcategory" }
            }
        }

        // Memoria del comercio: sugiere la subcategoría si el modelo no la encontró.
        if matchedSubcategory == nil && !parsed.note.trimmingCharacters(in: .whitespaces).isEmpty {
            let merchantService = MerchantMemoryService(modelContext: modelContext)
            switch merchantService.suggest(for: parsed.note, isExpense: parsed.isExpense) {
            case .suggest(let sub), .autoAssign(let sub):
                matchedSubcategory = sub
                needsUserInputFields.removeAll { $0 == "subcategory" }
            case .none:
                break
            }
        }

        var matchedTags: [Tag] = []
        var newlyCreatedTagNames: [String] = []
        if !parsed.tagHints.isEmpty {
            let result = findTags(matching: parsed.tagHints)
            matchedTags = result.tags
            newlyCreatedTagNames = result.newlyCreatedNames
        }

        let draft = InboxDraft(
            note: parsed.note,
            amount: amountDouble,
            date: parsed.date,
            account: matchedAccount,
            subcategory: matchedSubcategory,
            tags: matchedTags,
            sourceType: .voice,
            rawText: transcription,
            confidenceAmount: parsed.confidence.amount,
            confidenceDate: parsed.confidence.date,
            confidenceMerchant: parsed.confidence.merchant,
            confidenceSubcategory: matchedSubcategory != nil ? parsed.confidence.subcategory : nil,
            needsUserInput: needsUserInputFields,
            newlyCreatedTagNames: newlyCreatedTagNames
        )
        if insertInContext {
            modelContext.insert(draft)
        }
        return draft
    }

    private func fetchPendingDrafts() -> [InboxDraft] {
        let descriptor = FetchDescriptor<InboxDraft>(
            predicate: #Predicate<InboxDraft> { draft in
                draft.statusRaw == "pending"
            }
        )
        do {
            return try modelContext.fetch(descriptor)
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error fetching pending drafts: \(error)")
            #endif
            return []
        }
    }

    /// Los nombres de las subcategorías visibles, separados en gasto e ingreso, para que el modelo elija entre ellas.
    private func fetchSubcategoryNames() -> (expense: [String], income: [String]) {
        let descriptor = FetchDescriptor<Subcategory>(
            predicate: #Predicate<Subcategory> { subcategory in
                subcategory.isVisible == true
            }
        )
        let subcategories: [Subcategory]
        do {
            subcategories = try modelContext.fetch(descriptor)
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error fetching subcategory names: \(error)")
            #endif
            return ([], [])
        }
        let expenseNames = subcategories.filter { !$0.safeCategory.isIncome }.map(\.name)
        let incomeNames = subcategories.filter { $0.safeCategory.isIncome }.map(\.name)
        return (expenseNames, incomeNames)
    }

    /// Los comercios que más aprueba el usuario, con el nombre como lo escribió (no el canónico en minúsculas).
    private func fetchFrequentMerchantNames() -> [String] {
        var descriptor = FetchDescriptor<MerchantMemory>(sortBy: [SortDescriptor(\.countApproved, order: .reverse)])
        descriptor.fetchLimit = 20
        do {
            return try modelContext.fetch(descriptor).map { $0.aliases.first ?? $0.merchantCanonical }
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error fetching merchant names: \(error)")
            #endif
            return []
        }
    }

    // MARK: - Emparejar con lo que ya existe

    /// Minúsculas, sin espacios a los lados y sin tildes.
    private func normalizeForMatching(_ text: String) -> String {
        text.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: .diacriticInsensitive, locale: .current)
    }

    /// La subcategoría que coincide con la pista (exacta, luego parcial en los dos sentidos). Si hay más de una, nil:
    /// que elija el usuario.
    private func findSubcategory(matching hint: String, isExpense: Bool) -> Subcategory? {
        let normalizedHint = normalizeForMatching(hint)
        let descriptor = FetchDescriptor<Subcategory>(
            predicate: #Predicate<Subcategory> { subcategory in
                subcategory.isVisible == true
            }
        )
        let subcategories: [Subcategory]
        do {
            subcategories = try modelContext.fetch(descriptor)
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error fetching subcategories for matching: \(error)")
            #endif
            return nil
        }

        let filtered = subcategories.filter { sub in
            isExpense ? !sub.safeCategory.isIncome : sub.safeCategory.isIncome
        }

        let exactMatches = filtered.filter { normalizeForMatching($0.name) == normalizedHint }
        if exactMatches.count == 1 { return exactMatches.first }
        if exactMatches.count > 1 { return nil }

        let partialMatches = filtered.filter { normalizeForMatching($0.name).contains(normalizedHint) }
        if partialMatches.count == 1 { return partialMatches.first }
        if partialMatches.count > 1 { return nil }

        let reverseMatches = filtered.filter { normalizedHint.contains(normalizeForMatching($0.name)) }
        if reverseMatches.count == 1 { return reverseMatches.first }
        return nil
    }

    /// Las etiquetas que coinciden con las pistas; las que no existen se crean.
    private func findTags(matching hints: [String]) -> (tags: [Tag], newlyCreatedNames: [String]) {
        let descriptor = FetchDescriptor<Tag>(
            predicate: #Predicate<Tag> { tag in
                tag.isActive == true
            }
        )
        let allTags: [Tag]
        do {
            allTags = try modelContext.fetch(descriptor)
        } catch {
            #if DEBUG
            print("VoiceRecordingView: Error fetching tags: \(error)")
            #endif
            return ([], [])
        }

        var matched: [Tag] = []
        var newlyCreatedNames: [String] = []
        var usedColors = allTags.map { $0.colorHex }

        for hint in hints {
            let normalizedHint = normalizeForMatching(hint)
            guard !normalizedHint.isEmpty else { continue }

            if let exact = allTags.first(where: { normalizeForMatching($0.name) == normalizedHint }) {
                if !matched.contains(where: { $0.persistentModelID == exact.persistentModelID }) {
                    matched.append(exact)
                }
                continue
            }
            if let partial = allTags.first(where: { normalizeForMatching($0.name).contains(normalizedHint) }) {
                if !matched.contains(where: { $0.persistentModelID == partial.persistentModelID }) {
                    matched.append(partial)
                }
                continue
            }

            let capitalizedName = hint.trimmingCharacters(in: .whitespacesAndNewlines).capitalized
            let nextColor = Tag.nextAvailableColor(excluding: usedColors)
            let newTag = Tag(name: capitalizedName, colorHex: nextColor)
            usedColors.append(nextColor)
            modelContext.insert(newTag)
            matched.append(newTag)
            newlyCreatedNames.append(capitalizedName)
        }

        return (matched, newlyCreatedNames)
    }
}

#Preview {
    VoiceRecordingView()
        .previewAppPreferences()
}

/// Los observadores de la tarjeta de voz, aparte: el `body` de la hoja ya va justo para el compilador del CI (regla de
/// `swiftui-ds.md`: como mucho tres modificadores por `ViewModifier` y cierres de una línea).
private struct VoiceLiveActivityHooks<P: Equatable>: ViewModifier {
    let scenePhase: ScenePhase
    let phase: P
    let liveText: String
    let request: LiveActivities24Voz.Peticion?
    let onBackground: () -> Void
    let onPhase: (P) -> Void
    let onLiveText: (String) -> Void
    let onRequest: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, newPhase in if newPhase == .background { onBackground() } }
            .onChange(of: phase) { _, newPhase in onPhase(newPhase) }
            .modifier(VoiceLiveActivityTextHooks(liveText: liveText, request: request, onLiveText: onLiveText,
                                                 onRequest: onRequest))
    }
}

private struct VoiceLiveActivityTextHooks: ViewModifier {
    let liveText: String
    let request: LiveActivities24Voz.Peticion?
    let onLiveText: (String) -> Void
    let onRequest: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: liveText) { _, text in onLiveText(text) }
            .onChange(of: request) { _, _ in onRequest() }
            .onAppear { onRequest() }
    }
}

/// Archivos para «Elegir un audio» (YAL-941), aparte por lo mismo: el `body` de la hoja va justo para el compilador.
private struct SelectorDeAudio: ViewModifier {
    @Binding var abierto: Bool
    let alElegir: (Result<URL, Error>) -> Void
    let alCancelar: () -> Void

    func body(content: Content) -> some View {
        content.fileImporter(
            isPresented: $abierto,
            allowedContentTypes: AudioCompartidoLogic.tiposElegibles,
            allowsMultipleSelection: false,
            onCompletion: { resultado in
                switch resultado {
                case .success(let urls):
                    if let url = urls.first { alElegir(.success(url)) } else { alCancelar() }
                case .failure(let error):
                    alElegir(.failure(error))
                }
            },
            onCancellation: alCancelar
        )
    }
}
