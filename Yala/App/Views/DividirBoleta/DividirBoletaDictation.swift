//
//  DividirBoletaDictation.swift
//  Yala
//
//  «O dinos cómo lo dividimos» (encargo del 29-nov-2026): abre el micrófono, transcribe lo dicho y lo suma al texto de
//  «Escribe cómo lo dividimos». La IA lo lee junto con la foto y los nombres al tocar «Repartir», en la misma lectura.
//
//  Reutiliza sin cambiarlos lo del registro de voz: `AudioRecorderService`, `VoiceTranscriptionService` y las piezas de su
//  hoja (la onda, el tiempo, la frase en vivo, el orbe). `VoiceRecordingView` no sirve tal cual: registra movimientos
//  personales. La transcripción va con la tarea de recibos (`receipt.transcribe`), del cupo diario de Grupos: gratis,
//  sin chequeo Pro (Jürgen, 29-nov-2026: todo Compartido es gratis).
//
//  La misma hoja dicta la boleta entera (YAL-942, `purpose: .wholeBill`): cambia la pista y qué se hace con el texto.
//

import SwiftUI

/// Qué se dicta: cómo dividir una boleta que ya tiene foto, o la boleta entera.
enum DividirBoletaDictationPurpose {
    case howToSplit, wholeBill

    var hint: String {
        switch self {
        case .howToSplit: L10n.DividirBoleta.voiceHint
        case .wholeBill: L10n.DividirBoleta.dictatedHint
        }
    }
}

/// La grabación y la transcripción del dictado, sin vistas.
@MainActor
@Observable
final class DividirBoletaDictation {

    enum Phase: Equatable {
        case idle
        case starting
        case listening
        case transcribing
        case failure(GroupCaptureFailure)
    }

    private(set) var phase: Phase = .idle
    private var task: Task<Void, Never>?

    /// Empieza a escuchar. Sin conexión no graba: lo dice antes, como la voz de Grupos.
    func start(isConnected: Bool) async {
        guard isConnected else {
            fail(.noConnection)
            return
        }
        phase = .starting
        #if DEBUG
        if UITestHooks.receiptSplitProfile != nil {
            phase = .listening
            return
        }
        #endif
        guard await AudioRecorderService.shared.requestMicrophonePermission() else {
            fail(.microphone)
            return
        }
        do {
            try await AudioRecorderService.shared.startRecording()
            phase = .listening
            DS.Haptic.medium()
        } catch {
            #if DEBUG
            print("DividirBoletaDictation: Error starting recording: \(error)")
            #endif
            fail(.microphone)
        }
    }

    /// «Listo»: para la grabación, la transcribe y entrega el texto.
    func finish(language: VoiceLanguage, purpose: DividirBoletaDictationPurpose = .howToSplit, onText: @escaping (String) -> Void) {
        phase = .transcribing
        task = Task {
            #if DEBUG
            if UITestHooks.receiptSplitProfile != nil {
                do {
                    try await Task.sleep(for: .milliseconds(500))
                } catch {
                    return
                }
                phase = .idle
                onText(purpose == .wholeBill ? Self.uiTestHeardBill : Self.uiTestHeard)
                return
            }
            #endif
            do {
                let audio = try await AudioRecorderService.shared.stopRecording()
                DS.Haptic.light()
                let transcription = try await VoiceTranscriptionService.shared.transcribe(
                    audioData: audio,
                    language: language,
                    task: .receiptTranscribe
                )
                guard !Task.isCancelled else { return }
                let text = transcription.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else {
                    fail(.noVoice)
                    return
                }
                phase = .idle
                DS.Haptic.success()
                onText(text)
            } catch {
                guard !Task.isCancelled else { return }
                #if DEBUG
                print("DividirBoletaDictation: Error: \(error)")
                #endif
                fail(GroupCaptureModel.failure(
                    for: error,
                    source: .voice,
                    isConnected: NetworkMonitor.shared.isConnected,
                    isPro: FeatureGateService.shared.isProUser
                ))
            }
        }
    }

    /// Cancelar: se descarta sin transcribir.
    func cancel() {
        task?.cancel()
        task = nil
        if AudioRecorderService.shared.state == .recording { AudioRecorderService.shared.cancelRecording() }
        phase = .idle
    }

    private func fail(_ failure: GroupCaptureFailure) {
        phase = .failure(failure)
        DS.Haptic.error()
    }

    #if DEBUG
    /// Lo que «oye» el dictado con `-uitest-receipt-split`.
    static let uiTestHeard = "Martín pagó el lomo, la chicha entre todos y suma 10 % de propina"
    /// La boleta entera: lo que después «lee» `DividirBoletaModel.uiTestBoletaResponse`.
    static let uiTestHeardBill = "Ceviche 42 yo, lomo 48 Martín, ají 36 Carla, arroz con mariscos 45 Rocío y chicha 24 entre todos"
    #endif
}

/// La hoja del dictado: a media altura, ya escuchando al abrirse, como la voz de Grupos.
struct DividirBoletaDictationSheet: View {
    var purpose: DividirBoletaDictationPurpose = .howToSplit
    /// «Apuntarlo a mano» tras un fallo. Sin él, cierra: el campo de texto está debajo.
    var onWrite: (() -> Void)?
    let onText: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.usesLargeSheets) private var usesLargeSheets
    @Environment(AppPreferences.self) private var appPreferences

    @State private var dictation = DividirBoletaDictation()
    @State private var recorder = AudioRecorderService.shared
    @State private var networkMonitor = NetworkMonitor.shared
    /// La frase en vivo. Solo se pinta: lo que se transcribe es el audio grabado.
    @State private var livePreview = LiveSpeechPreviewService()
    @State private var waveLevels: [Double] = []
    @State private var selectedDetent: PresentationDetent = .medium
    @State private var showAIConsentAlert = false
    @State private var pendingAIInput: PendingAIInput = .voice
    @State private var showUpgrade = false

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            switch dictation.phase {
            case .idle, .starting, .listening:
                listeningContent
            case .transcribing:
                transcribingContent
            case .failure(let failure):
                GroupCaptureFailureView(
                    failure: failure,
                    source: .voice,
                    actions: GroupCaptureFailureActions(
                        tryAgainTitle: L10n.Voice.recordAgain,
                        onTryAgain: { Task { await startListening() } },
                        onClose: { dismiss() },
                        onManualEntry: {
                            onWrite?()
                            dismiss()
                        },
                        onSeePro: { showUpgrade = true },
                        onOpenSettings: GroupCaptureSystemSettings.open
                    )
                )
            }
        }
        .padding(.horizontal, DS.Spacing.xl)
        .padding(.top, DS.Spacing.xl)
        .padding(.bottom, DS.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .dsAnimation(.easeInOut(duration: 0.25), value: dictation.phase, reduceMotion: reduceMotion)
        .yalaScreenBackground(
            SelectorSheetSizing.mediumFirst.background(
                selectedDetent: selectedDetent,
                usesLargeSheets: usesLargeSheets,
                dynamicTypeSize: dynamicTypeSize
            )
        )
        .selectorSheetSizing(.mediumFirst, selectedDetent: $selectedDetent)
        .interactiveDismissDisabled(dictation.phase == .transcribing)
        .aiConsentAlert(isPresented: $showAIConsentAlert, pendingInput: $pendingAIInput) { _ in
            Task { await startListening() }
        }
        .proUpgradeSheet(isPresented: $showUpgrade, feature: .voiceInput, context: .proFeature)
        .task { await requestListening() }
        .onDisappear(perform: tearDown)
        .accessibilityIdentifier("dividir_boleta_dictation")
    }

    // MARK: - Escuchando

    private var listeningContent: some View {
        VStack(spacing: DS.Spacing.md) {
            VStack(spacing: DS.Spacing.xs) {
                Text(L10n.Chat.listening)
                    .font(DS.Typography.title3)
                    .foregroundStyle(.thPrimaryText)
                Text(purpose.hint)
                    .font(DS.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: DS.Spacing.sm) {
                VoiceWaveform(levels: waveLevels, accent: Color.primary, reduceMotion: reduceMotion)
                VoiceRecordingTimeLabel(duration: recorder.recordingDuration, reduceMotion: reduceMotion)
            }
            .padding(.top, DS.Spacing.sm)

            VoiceLiveTranscriptText(text: livePreview.text)

            Spacer(minLength: DS.Spacing.lg)

            HStack(spacing: DS.Spacing.md) {
                GroupCaptureSecondaryButton(title: L10n.Action.cancel, identifier: "dividir_boleta_dictation_cancel") {
                    stopLivePreview()
                    dictation.cancel()
                    dismiss()
                }
                .accessibilityLabel(L10n.Accessibility.discardRecording)
                GroupCapturePrimaryButton(
                    title: L10n.Action.done,
                    isEnabled: dictation.phase == .listening,
                    identifier: "dividir_boleta_dictation_done"
                ) {
                    stopLivePreview()
                    dictation.finish(language: appPreferences.voiceLanguage, purpose: purpose) { text in
                        onText(text)
                        dismiss()
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dividir_boleta_dictation_listening")
        .onChange(of: recorder.recordingDuration) { _, _ in recordWaveLevel() }
    }

    private func recordWaveLevel() {
        guard dictation.phase == .listening, recorder.state == .recording else { return }
        waveLevels = VoiceLiveListeningLogic.appending(recorder.audioLevel, to: waveLevels)
    }

    // MARK: - Transcribiendo

    private var transcribingContent: some View {
        VStack(spacing: DS.Spacing.md) {
            Text(L10n.Chat.transcribing)
                .font(DS.Typography.title3)
                .foregroundStyle(.thPrimaryText)
            VoiceListeningOrb(
                isTranscribing: true,
                duration: recorder.recordingDuration,
                level: 0,
                accent: Color.primary,
                reduceMotion: reduceMotion
            )
            .padding(.top, DS.Spacing.sm)
            Spacer(minLength: DS.Spacing.lg)
            Button(L10n.Action.cancel) {
                dictation.cancel()
                dismiss()
            }
            .font(DS.Typography.body)
            .foregroundStyle(.secondary)
            .frame(minHeight: 48) // A11Y-DT: tap target de los botones de la hoja
            .accessibilityLabel(L10n.Accessibility.cancelProcessing)
            .accessibilityIdentifier("dividir_boleta_dictation_cancel_transcribing")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dividir_boleta_dictation_transcribing")
    }

    // MARK: - Acciones

    /// El permiso de datos de IA es el de foto y voz: sin él, se pide antes de abrir el micrófono.
    private func requestListening() async {
        guard appPreferences.hasCurrentAIDataConsent else {
            pendingAIInput = .voice
            showAIConsentAlert = true
            return
        }
        await startListening()
    }

    private func startListening() async {
        waveLevels = []
        await dictation.start(isConnected: networkMonitor.isConnected)
        guard dictation.phase == .listening else { return }
        #if DEBUG
        if UITestHooks.receiptSplitProfile != nil { return }
        #endif
        livePreview.start(languageCode: appPreferences.voiceLanguage.isoCode)
    }

    /// La frase en vivo se apaga ANTES de parar la grabación: el reconocedor suelta la entrada antes de que el grabador
    /// desactive la sesión de audio.
    private func stopLivePreview() {
        livePreview.stop()
    }

    private func tearDown() {
        stopLivePreview()
        if dictation.phase != .transcribing { dictation.cancel() }
    }
}
